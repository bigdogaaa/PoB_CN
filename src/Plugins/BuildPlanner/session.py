"""Application workflows and snapshot storage for one MCP session."""
import hashlib
import itertools
import math

from .build_io import checked_build_xml, decode_build, load_local_build, share_code
from .errors import ToolFailure
from .reference_service import compare_references


class Snapshots:
    prefix = "pob://builds/"
    verification_fields = ("name", "level", "class", "ascendancy", "stats", "configuration", "skill_groups",
                           "equipment", "allocated_passives")

    def __init__(self, build_directory=None):
        self.items = {}
        self.origins = {}
        self.build_directory = build_directory

    def add(self, xml, name, source_url=None):
        build_id = "build_" + hashlib.sha256((name + "\x00" + xml).encode("utf-8")).hexdigest()[:24]
        if build_id in self.items:
            xml, name = self.items.pop(build_id)
        self.items[build_id] = (xml, name)
        if source_url:
            self.origins[build_id] = source_url
        if len(self.items) > 128:
            old = next(iter(self.items))
            del self.items[old]
            self.origins.pop(old, None)
        result = {"build_id": build_id, "uri": self.prefix + build_id, "name": name}
        if build_id in self.origins:
            result["source_url"] = self.origins[build_id]
        return result

    def get(self, build_id):
        if build_id not in self.items:
            raise ToolFailure("unknown_build", "This snapshot is unavailable. Store the build again.", field="build_id")
        self.items[build_id] = self.items.pop(build_id)
        return self.items[build_id]

    def list(self):
        return [{"uri": self.prefix + build_id, "name": name, "mimeType": "application/xml"}
                for build_id, (_, name) in self.items.items()]

    def apply(self, engine, build_id, xml, name):
        expected = engine.call("calculate_build", {"source_xml": xml, "source_name": name})
        before = engine.call("calculate_build", {})
        previous_xml = engine.call("export_build", {})["xml"]
        previous = self.add(previous_xml, before["name"])
        engine.call("import_build", {"xml": xml, "name": name})
        try:
            applied = engine.call("calculate_build", {})
            if any(applied[key] != expected[key] for key in self.verification_fields):
                raise RuntimeError("The active build calculation differs from the selected snapshot.")
        except (RuntimeError, OSError, ValueError) as exc:
            try:
                engine.call("import_build", {"xml": previous_xml, "name": before["name"]})
                restored = engine.call("calculate_build", {})
                if any(restored[key] != before[key] for key in self.verification_fields):
                    raise RuntimeError("Previous build verification failed.")
            except (RuntimeError, OSError, ValueError) as rollback_error:
                raise ToolFailure("rollback_unverified", "Apply failed and restoration could not be verified.",
                                  previous_build_id=previous["build_id"]) from rollback_error
            raise ToolFailure("apply_mismatch", "PoB did not verify the applied build. The previous snapshot was restored.",
                              previous_build_id=previous["build_id"]) from exc
        return {"build_id": build_id, "previous_build_id": previous["build_id"], "build": applied}

    def call(self, engine, tool_name, args, progress):
        if tool_name == "store_local_build":
            if self.build_directory is None:
                raise ToolFailure("local_builds_disabled", "The operator must configure a local build directory.")
            xml = load_local_build(self.build_directory, args["filename"])
            return self.add(xml, args.get("name", "Local PoB snapshot"))
        if tool_name == "store_build":
            if args.get("capture_current"):
                xml = engine.call("export_build", {})["xml"]
            elif "xml" in args:
                xml = args["xml"]
            else:
                xml = decode_build(args["code"].strip() if "code" in args else share_code(args["url"]))
            return self.add(checked_build_xml(xml), args.get("name", "PoB snapshot"), args.get("url"))
        build_id = args.pop("build_id", None)
        if build_id:
            xml, name = self.get(build_id)
            if tool_name == "export_build":
                return {"xml": xml}
            if tool_name == "apply_build":
                return self.apply(engine, build_id, xml, name)
            if tool_name == "compare_reference_builds":
                return compare_references(self, engine, xml, name, args, progress)
            args.update(source_xml=xml, source_name=name)
        if tool_name == "plan_build":
            for change in args.get("configuration", []):
                if change["id"] == "multiplierWitheredStackCount":
                    value = change["value"]
                    if type(value) is not int or not 0 <= value <= 15:
                        raise ToolFailure("invalid_configuration", "Wither stacks must be between 0 and 15.",
                                          field=change["id"], minimum=0, maximum=15)
            include_xml = args.pop("include_xml", not build_id)
            result = engine.call(tool_name, args)
            result["build_id"] = self.add(result["xml"], result["build"]["name"])["build_id"]
            if not include_xml:
                del result["xml"]
            return result
        if tool_name in ("compare_build_variants", "optimize_build"):
            candidates = args.pop("candidates", None)
            if candidates is None:
                candidates = expand_variants(args.pop("axes"))
            top_k = args.pop("top_k", len(candidates))
            result = None
            for offset in range(0, len(candidates), 8):
                batch = candidates[offset:offset + 8]
                part = engine.call("compare_loadouts", {**args, "compact": True, "candidates": batch})
                if result is None:
                    result = part
                else:
                    result["ranked"].extend(part["ranked"])
                    result["rejected"].extend(part["rejected"])
                progress(offset + len(batch), len(candidates))
            result.pop("best_xml", None)
            result["ranked"].sort(key=lambda row: row["score"], reverse=args["direction"] == "max")
            result["feasible"] = len(result["ranked"])
            del result["ranked"][top_k:]
            for row in result["ranked"]:
                row["build_id"] = self.add(row.pop("xml"), name)["build_id"]
            if result["ranked"]:
                result["best_build_id"] = result["ranked"][0]["build_id"]
            result["evaluated"] = len(candidates)
            return result
        return engine.call(tool_name, args)


def expand_variants(axes):
    size = math.prod(len(axis["options"]) for axis in axes)
    if size > 64:
        raise ToolFailure("search_space_too_large", "Choose up to 64 combinations.", field="axes",
                          combinations=size, maximum=64)
    if len({axis["name"] for axis in axes}) != len(axes):
        raise ToolFailure("duplicate_axis", "Give each choice group a unique name.", field="axes")
    for axis in axes:
        if len({option["name"] for option in axis["options"]}) != len(axis["options"]):
            raise ToolFailure("duplicate_option", "Give each option in a group a unique name.", field="axes",
                              axis=axis["name"])
    candidates = []
    for choices in itertools.product(*(axis["options"] for axis in axes)):
        patch = {"name": " / ".join(f"{axis['name']}: {choice['name']}" for axis, choice in zip(axes, choices))}
        if all("cost" in choice for choice in choices):
            patch["cost"] = sum(choice["cost"] for choice in choices)
        for choice in choices:
            for key in choice.keys() - {"name", "cost"}:
                if key in ("equipment", "passive_steps", "gem_changes"):
                    patch.setdefault(key, []).extend(choice[key])
                elif key in patch:
                    raise ToolFailure("conflicting_axes", "Two choices set the same build property.", field=key)
                else:
                    patch[key] = choice[key]
        candidates.append(patch)
    return candidates


