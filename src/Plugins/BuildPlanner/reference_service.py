"""Apply observed player-build differences to independent PoB candidates."""
import math
import re

from .build_io import checked_build_xml
from .errors import ToolFailure
from .references import BuildParts, differences, stats_delta


def compare_references(store, engine, xml, name, args, progress):
    base_parts = BuildParts(xml)
    baseline = engine.call("calculate_build", {"source_xml": xml, "source_name": name})
    needed_stats = [args["objective"], *(entry["stat"] for entry in args["minimums"])]
    for stat in needed_stats:
        if stat not in baseline["stats"]:
            raise ToolFailure("unavailable_metric", "Choose a finite metric from the baseline calculation.",
                              field="objective" if stat == args["objective"] else "minimums", stat=stat)
    references, catalogue = [], {}
    packages = list(args.get("packages", []))
    ids = args["reference_build_ids"]
    if len(set(ids)) != len(ids):
        raise ToolFailure("duplicate_reference", "Supply each reference build ID once.", field="reference_build_ids")
    for reference_id in ids:
        source_xml, source_name = store.get(reference_id)
        parts = BuildParts(source_xml)
        common_enemy = [{"id": "enemyIsBoss", "value": baseline["enemy_type"]},
                        {"id": "enemyLevel", "value": baseline["enemy_level"]}]
        def calculate_reference(reference_xml):
            return engine.call("plan_build", {"source_xml": reference_xml, "source_name": source_name,
                                              "configuration": common_enemy})["build"]
        report = calculate_reference(source_xml)
        normalized = None
        group = report["main_group"] - 1
        if 0 <= group < len(report["skill_groups"]) and not report["skill_groups"][group]["include_in_full_dps"]:
            normalized = BuildParts(source_xml).include_main_minions(report)
            if normalized:
                report = calculate_reference(normalized[0])
        diff = differences(base_parts, parts, baseline, report)
        row = {"build_id": reference_id, "build": report, "delta": stats_delta(report, baseline), "differences": diff}
        if normalized:
            row["enabled_main_minions_for_dps"] = normalized[1]
        if reference_id in store.origins:
            row["source_url"] = store.origins[reference_id]
        references.append(row)
        catalogue[reference_id] = (parts, row)
        if args["test_single_slots"]:
            packages.extend({"name": f"{source_name} · {row['slot']}", "reference_build_id": reference_id,
                             "slots": [row["slot"]]} for row in diff["equipment"] if row["reference"])
    ranked, rejected = [], []
    for index, package in enumerate(packages, 1):
        label = package["name"]
        try:
            reference_id = package["reference_build_id"]
            if reference_id not in catalogue:
                raise ValueError("Include the package's reference in reference_build_ids.")
            donor, reference = catalogue[reference_id]
            slots, groups = package.get("slots", []), package.get("skill_groups", [])
            steps = package.get("passive_steps", [])
            if not (slots or groups or steps):
                raise ValueError("Select at least one reference item, skill group, or passive step.")
            if len({group["target_group"] for group in groups}) != len(groups):
                raise ValueError("Choose at most one reference group for each target group.")
            trial_xml, expected_slots, counts_kept = BuildParts(xml).transplant(donor, slots, groups)
            new_name = f"{name} · {label}"[:240]
            passive_changes = []
            if steps:
                if not reference["differences"]["passives_comparable"] or baseline["class"] != reference["build"]["class"]:
                    raise ValueError("Passive transplants require matching tree versions and base classes.")
                allocation = {node["id"]: node.get("mastery_effect_id")
                              for node in reference["build"]["allocated_passives"]}
                for step in steps:
                    node = step["node_id"]
                    if node >= 65536:
                        raise ValueError("Cluster jewel nodes require the matching cluster configuration.")
                    if step.get("refund"):
                        if node in allocation:
                            raise ValueError(f"The reference still allocates passive {node}.")
                    elif node not in allocation or step.get("effect_id") != allocation[node]:
                        raise ValueError(f"The reference does not allocate this passive or mastery choice: {node}.")
                plan = engine.call("plan_build", {"source_xml": trial_xml, "name": new_name, "passive_steps": steps})
                passive_changes = plan["passive_steps"]
                for change in passive_changes:
                    if any(node not in allocation for node in change["allocated_nodes"]):
                        raise ValueError("PoB's allocation path uses passives outside the reference tree.")
                    if any(node in allocation for node in change["deallocated_nodes"]):
                        raise ValueError("This removal would disconnect a passive used by the reference.")
                trial_xml = plan["xml"]
            def calculate_trial(candidate_xml):
                return engine.call("calculate_build", {"source_xml": checked_build_xml(candidate_xml),
                                                       "source_name": new_name, "verify_slots": expected_slots})
            build = calculate_trial(trial_xml)
            capped = BuildParts(trial_xml).cap_main_minions(build)
            if capped:
                trial_xml, count_capped = capped
                build = calculate_trial(trial_xml)
            if build["main_skill"] != baseline["main_skill"] or build["main_group"] != baseline["main_group"]:
                raise ValueError("The transplant shifted the baseline's selected main skill.")
            if args["require_usable"] and not build["requirements_met"]:
                raise ValueError("PoB requirements failed: " + "; ".join(build["warnings"]))
            for limit in args["minimums"]:
                if build["stats"].get(limit["stat"], -math.inf) < limit["value"]:
                    raise ValueError(f"Below minimum {limit['stat']}.")
            score = build["stats"].get(args["objective"])
            if score is None:
                raise ValueError("The objective is unavailable after this transplant.")
            row = {"name": label, "build_id": store.add(trial_xml, new_name)["build_id"],
                   "reference_build_id": reference_id, "score": score,
                   "build": {key: build[key] for key in ("stats", "minion_stats", "requirements_met") if key in build},
                   "slots": slots, "skill_groups": groups, "kept_target_gem_counts": counts_kept,
                   "passive_steps": passive_changes,
                   "delta": stats_delta(build, baseline)}
            if capped:
                row["minion_count_capped"] = count_capped
            ranked.append(row)
        except (RuntimeError, ValueError) as exc:
            rejected.append({"name": label, "reason": re.sub(r"^.*?\.lua:\d+:\s*", "", str(exc))})
        progress(index, len(packages))
    ranked.sort(key=lambda row: row["score"], reverse=args["direction"] == "max")
    return {"baseline": baseline, "references": references, "ranked": ranked, "rejected": rejected}

