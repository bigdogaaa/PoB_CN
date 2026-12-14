"""MCP tool descriptions and their argument contracts."""
import math
import re

from .build_io import LOCAL_FILENAME
from .references import GEAR_SLOTS


VIEWS = ("IMPORT", "NOTES", "CONFIG", "TREE", "SKILLS", "ITEMS", "CALCS", "PARTY", "COMPARE")
QUERY = {"type": "string", "maxLength": 100}
LIMIT = {"type": "integer", "minimum": 1, "maximum": 100, "default": 20,
         "description": "Maximum number of matches to return."}
TEXT_ID = {"type": "string", "minLength": 1, "maxLength": 240}
EQUIPMENT_ID = {**TEXT_ID, "description": "Exact items[].id from search_equipment.", "examples": ["Mjolner, Gavel"]}


def array_of(items):
    return {"type": "array", "items": items}


def object_schema(properties, required=None):
    return {
        "type": "object",
        "properties": {key: {"type": value} if isinstance(value, str) else value for key, value in properties.items()},
        "required": list(properties if required is None else required),
        "additionalProperties": False,
    }


def tool(name, title, description, output, properties=None, required=(), *, side_effect=None, idempotent=False):
    return {
        "name": name,
        "title": title,
        "description": description,
        "inputSchema": object_schema(properties or {}, required),
        "outputSchema": output,
        "annotations": {
            "readOnlyHint": side_effect is None,
            "destructiveHint": side_effect == "replace",
            "idempotentHint": idempotent or side_effect == "set",
            "openWorldHint": False,
        },
    }


def search_query(description, example):
    return {**QUERY, "description": description, "examples": [example]}


SLOTS = array_of(object_schema({"slot": "string", "label": "string", "item": "string"}))
STAT_KEYS = ("Life", "EnergyShield", "Mana", "TotalDPS", "CombinedDPS", "FullDPS", "TotalEHP")
STATS = object_schema(dict.fromkeys(STAT_KEYS, "number"), required=())
LAYOUT_CONTROL = object_schema(
    {"control": "string", "x": "number", "y": "number", "width": "number", "height": "number",
     "outside_window": "boolean", "text": "string"},
    ("control", "x", "y", "width", "height", "outside_window"),
)
WINDOWS_INPUT = object_schema(
    {"attached": "boolean", "ime_context": "boolean", "keyboard_language": "string", "unicode_window": "boolean"},
    ("attached",),
)
NODE_ID = {"type": "integer", "minimum": 1, "maximum": 2**53 - 1,
           "description": "Exact nodes[].id returned by search_passives for the active tree."}
EFFECT_ID = {"type": "integer", "minimum": 1, "maximum": 2**53 - 1,
             "description": "Exact mastery_effects[].id returned by inspect_passive for this node."}
NODE_IDS = array_of({"type": "integer"})
PASSIVE_POINTS = object_schema(dict.fromkeys(("passive", "ascendancy", "secondary_ascendancy", "jewel_sockets"), "integer"))
MASTERY_EFFECT = object_schema(
    {"id": "integer", "stats": array_of({"type": "string"}), "available": "boolean", "selected_at_node_id": "integer"},
    ("id", "stats", "available"),
)
PASSIVE_NODE = object_schema(
    {"node_id": "integer", "name": "string", "type": "string", "allocated": "boolean", "reachable": "boolean",
     "neighbor_ids": NODE_IDS, "allocation_path": NODE_IDS, "refund_nodes": NODE_IDS,
     "mastery_effects": array_of(MASTERY_EFFECT), "selected_effect_id": "integer", "points": PASSIVE_POINTS},
    ("node_id", "name", "type", "allocated", "reachable", "neighbor_ids", "allocation_path", "refund_nodes",
     "mastery_effects", "points"),
)
PASSIVE_CHANGE = object_schema(
    {"node_id": "integer", "allocated": "boolean", "selected_effect_id": "integer", "changed": "boolean",
     "allocated_nodes": NODE_IDS, "deallocated_nodes": NODE_IDS, "points_before": PASSIVE_POINTS, "points_after": PASSIVE_POINTS},
    ("node_id", "allocated", "changed", "allocated_nodes", "deallocated_nodes", "points_before", "points_after"),
)


def bounded_array(item, maximum, minimum=0, **keywords):
    return {**array_of(item), "minItems": minimum, "maxItems": maximum, **keywords}


def integer(minimum, maximum, **keywords):
    return {"type": "integer", "minimum": minimum, "maximum": maximum, **keywords}


def enum(*values, **keywords):
    return {"type": "string", "enum": values, **keywords}


NUMBER = {"type": "number"}
NONNEGATIVE = {**NUMBER, "minimum": 0}
SCALAR = {"anyOf": [{"type": "string", "maxLength": 4000}, NUMBER, {"type": "boolean"}]}
METRICS = {"type": "object", "additionalProperties": NUMBER}
STRINGS = array_of({"type": "string"})
SKILL_DPS = object_schema({"name": "string", "dps": "number", "count": "number", "total_dps": "number", "kind": "string",
                           "part": "string", "source": "string"})
CONFIG_CHANGE = object_schema({"id": TEXT_ID, "value": SCALAR})
WITHER = object_schema({"configured_stacks": "number", "effective_stacks": "number", "max_stacks": "integer",
                        "effect_per_stack": "number", "source": "string", "chance_on_hit": "number",
                        "passive_id": "integer", "passive_name": "string"},
                       ("configured_stacks", "effective_stacks", "max_stacks", "effect_per_stack", "source"))
POISON = object_schema({"configured_enemy_stacks": "number", "effective_enemy_stacks": "number", "origin": "string"})
SKILL_GROUP_REPORT = object_schema({
    "index": "integer", "label": "string", "enabled": "boolean", "include_in_full_dps": "boolean",
    "gems": array_of(object_schema({"id": "string", "name": "string", "level": "integer", "quality": "integer",
                                   "enabled": "boolean", "count": "number"})),
})
BUILD_REPORT = object_schema(
    {"name": "string", "class": "string", "ascendancy": "string", "level": "integer", "main_skill": "string",
     "main_group": "integer", "enemy_level": "number", "enemy_type": "string", "passive_points": "integer",
     "stats": METRICS, "minion_stats": METRICS, "full_dps_skills": array_of(SKILL_DPS), "warnings": STRINGS,
     "unbounded_stats": STRINGS, "passive_point_budget": "integer", "requirements_met": "boolean",
     "allocated_passives": array_of(object_schema({"id": "integer", "mastery_effect_id": "integer"}, ("id",))),
     "equipment": array_of(object_schema({"slot": "string", "item": "string"})),
     "skill_groups": array_of(SKILL_GROUP_REPORT), "configuration": array_of(CONFIG_CHANGE), "wither": WITHER,
     "poison": POISON},
    ("name", "class", "ascendancy", "level", "main_skill", "main_group", "enemy_level", "enemy_type", "passive_points",
     "stats", "full_dps_skills", "warnings", "unbounded_stats", "passive_point_budget", "requirements_met",
     "equipment", "skill_groups", "configuration", "wither", "poison", "allocated_passives"),
)
GEM_RESULT = object_schema({"id": "string", "name": "string", "english_name": "string",
                           "kind": "string", "natural_max_level": "integer"})
OPTION = object_schema(
    {"id": {"anyOf": [{"type": "string"}, {"type": "integer"}]}, "name": "string", "kind": "string",
     "choices": array_of(object_schema({"value": SCALAR, "label": "string"})), "description": "string",
     "value": SCALAR, "minimum": NUMBER, "maximum": NUMBER, "unit": "string"}, ("id", "name", "kind"),
)
GEM = object_schema(
    {"id": {**TEXT_ID, "description": "Exact gems[].id from search_gems."}, "level": integer(1, 100),
     "quality": integer(0, 100, default=0), "count": integer(1, 100, default=1),
     "enabled": {"type": "boolean", "default": True}, "include_vaal": {"type": "boolean", "default": False},
     "skill_part": integer(1, 100)}, ("id",),
)
SKILL_GROUP = object_schema(
    {"label": TEXT_ID, "slot": TEXT_ID, "enabled": {"type": "boolean", "default": True},
     "include_in_full_dps": {"type": "boolean", "default": True},
     "active_skill": integer(1, 100, default=1), "gems": bounded_array(GEM, 20, 1)}, ("gems",),
)
EQUIPMENT_FIELDS = {
    "unique_id": EQUIPMENT_ID,
    "item_text": {"type": "string", "minLength": 1, "maxLength": 4500,
                  "description": "English item text or Simplified Chinese PoE1 clipboard text with the Chinese plug-in enabled."},
    "remove": {"type": "boolean", "enum": (True,)},
    "active": {"type": "boolean", "description": "Flask or tincture slot activation."},
}
SELECT_ITEM = [{"required": [key]} for key in ("unique_id", "item_text", "remove")]
EQUIPMENT = {**object_schema({"slot": TEXT_ID, **EQUIPMENT_FIELDS}, ("slot",)), "oneOf": SELECT_ITEM}
EQUIPMENT_LIST = bounded_array(EQUIPMENT, 20)
BUILD_ID = {"type": "string", "pattern": "^build_[0-9a-f]{24}$",
            "description": "Session-scoped ID returned after storing, planning, or comparing builds."}
SNAPSHOT = object_schema({"build_id": BUILD_ID, "uri": "string", "name": "string", "source_url": "string"},
                         ("build_id", "uri", "name"))
SNAPSHOT_INPUT = {**object_schema({
    "xml": {"type": "string", "maxLength": 1000000},
    "code": {"type": "string", "maxLength": 1000000, "description": "Path of Building export code."},
    "url": {"type": "string", "maxLength": 180, "description": "Public https://pobb.in/ share link."},
    "capture_current": {"type": "boolean", "enum": [True]},
    "name": TEXT_ID,
}, ()), "oneOf": [{"required": [key]} for key in ("xml", "code", "url", "capture_current")]}
PASSIVE_STEP = object_schema({"node_id": NODE_ID, "effect_id": EFFECT_ID, "refund": {"type": "boolean"}}, ("node_id",))
GEM_CHANGE = object_schema({"id": TEXT_ID, "group": integer(1, 40), "level": integer(1, 100),
                            "quality": integer(0, 100), "count": integer(1, 100), "enabled": {"type": "boolean"}},
                           ("id", "group"))
BUILD_EDITS = {
    "class_id": integer(0, 20), "ascendancy_id": integer(0, 20), "level": integer(1, 100),
    "main_group": integer(1, 40), "skill_groups": bounded_array(SKILL_GROUP, 40, 1),
    "configuration": bounded_array(CONFIG_CHANGE, 80), "equipment": EQUIPMENT_LIST,
    "passive_steps": bounded_array(PASSIVE_STEP, 150), "gem_changes": bounded_array(GEM_CHANGE, 80, 1),
}
CANDIDATE = object_schema({"name": TEXT_ID, "cost": NONNEGATIVE, "equipment": EQUIPMENT_LIST}, ("name", "equipment"))
VARIANT = object_schema({"name": TEXT_ID, "cost": NONNEGATIVE,
                         **{k: v for k, v in BUILD_EDITS.items() if k != "configuration"}}, ("name",))
AXIS = object_schema({"name": TEXT_ID, "options": bounded_array(VARIANT, 12, 1)})
POOL_OPTION = {**object_schema({"name": TEXT_ID, "cost": NONNEGATIVE, **EQUIPMENT_FIELDS}, ("name",)), "oneOf": SELECT_ITEM}
POOL = object_schema({"slot": TEXT_ID, "options": bounded_array(POOL_OPTION, 16, 1)})
COMPARISON_ARGS = {
    "objective": {**TEXT_ID, "description": "Numeric stat key from calculate_build, e.g. FullDPS, TotalEHP or Life."},
    "direction": enum("max", "min", default="max"),
    "max_cost": {**NONNEGATIVE, "description": "Maximum cost in the same unit as all candidate costs."},
    "require_usable": {"type": "boolean", "default": False,
                       "description": "Exclude candidates failing checked level, attribute or passive point requirements."},
    "minimums": bounded_array(object_schema({"stat": TEXT_ID, "value": NUMBER}), 10, default=[]),
}
COMPARISON_FIELDS = {
    "baseline": BUILD_REPORT, "objective": "string", "direction": "string",
    "ranked": array_of(object_schema({"name": "string", "score": "number", "cost": "number",
                                      "build": BUILD_REPORT, "delta": METRICS}, ("name", "score", "build", "delta"))),
    "rejected": array_of(object_schema({"name": "string", "reason": "string"})), "best_xml": "string",
}
VARIANT_RESULT = object_schema({
    "baseline": BUILD_REPORT, "objective": "string", "direction": "string", "best_build_id": BUILD_ID,
    "ranked": array_of(object_schema({"name": "string", "score": "number", "cost": "number",
                                      "build_id": BUILD_ID, "delta": METRICS},
                                     ("name", "score", "build_id", "delta"))),
    "rejected": COMPARISON_FIELDS["rejected"], "evaluated": "integer", "feasible": "integer",
}, ("baseline", "objective", "direction", "ranked", "rejected", "evaluated", "feasible"))
REFERENCE_ID = {**BUILD_ID, "description": "Snapshot ID obtained by importing a shared PoB with store_build."}
GROUP_PICK = object_schema({"target_group": integer(1, 100), "reference_group": integer(1, 100)})
REFERENCE_PACKAGE = object_schema({
    "name": TEXT_ID, "reference_build_id": REFERENCE_ID,
    "slots": bounded_array(enum(*GEAR_SLOTS), len(GEAR_SLOTS)), "skill_groups": bounded_array(GROUP_PICK, 8),
    "passive_steps": bounded_array(PASSIVE_STEP, 30),
}, ("name", "reference_build_id"))
REFERENCE_DIFF = object_schema({
    "equipment": array_of(object_schema({"slot": "string", "baseline": "string", "reference": "string",
                                          "removed_modifier_lines": STRINGS, "added_modifier_lines": STRINGS,
                                          "changed_abyssal_sockets": STRINGS})),
    "matching_skill_groups_with_changes": array_of(GROUP_PICK),
    "added_passive_ids": array_of(NODE_ID), "removed_passive_ids": array_of(NODE_ID),
    "changed_mastery_node_ids": array_of(NODE_ID), "passives_comparable": "boolean",
})
REFERENCE_ROW = object_schema({"build_id": BUILD_ID, "build": BUILD_REPORT, "delta": METRICS,
                               "differences": REFERENCE_DIFF, "enabled_main_minions_for_dps": "integer",
                               "source_url": "string"},
                              ("build_id", "build", "delta", "differences"))
PACKAGE_REPORT = object_schema({"stats": METRICS, "minion_stats": METRICS, "requirements_met": "boolean"},
                               ("stats", "requirements_met"))
PACKAGE_FIELDS = {
    "name": "string", "build_id": BUILD_ID, "reference_build_id": BUILD_ID, "build": PACKAGE_REPORT,
    "slots": STRINGS, "skill_groups": array_of(GROUP_PICK), "kept_target_gem_counts": array_of(NODE_ID),
    "passive_steps": array_of(PASSIVE_CHANGE),
    "delta": METRICS, "score": "number",
}
REFERENCE_RESULT = object_schema({
    "baseline": BUILD_REPORT,
    "references": array_of(REFERENCE_ROW),
    "ranked": array_of(object_schema({**PACKAGE_FIELDS,
        "minion_count_capped": object_schema({"requested": "integer", "used": "integer"})}, PACKAGE_FIELDS)),
    "rejected": COMPARISON_FIELDS["rejected"],
})


TOOLS = {entry["name"]: entry for entry in (
    tool("get_build", "Read current build", "Read the active build, equipped items and finite calculated stats.",
         object_schema({"name": "string", "level": "integer", "view": "string", "stats": STATS, "equipment": SLOTS})),
    tool("set_view", "Switch PoB tab", "Change the visible tab in the current session.",
         object_schema({"view": "string"}), {"view": {"type": "string", "enum": VIEWS}}, ("view",),
         side_effect="set"),
    tool("import_build", "Import build XML", "Replace the active in-memory build. Export first to keep its current state.",
         object_schema({"queued": "boolean"}),
         {"xml": {"type": "string", "maxLength": 1000000, "description": "Complete Path of Building XML."},
          "name": {**TEXT_ID, "description": "Optional display name for the imported build."}},
         ("xml",), side_effect="replace"),
    tool("export_build", "Export build XML", "Return XML for build_id or the active build. No file is written.",
         object_schema({"xml": "string"}), {"build_id": BUILD_ID}),
    {**tool("store_build", "Store a PoB build snapshot",
         "Import a public pobb.in URL, export code, XML or capture_current. Use store_local_build for private files "
         "when it is available. Retain a snapshot for calculation, "
         "planning or comparison without replacing the active build.", SNAPSHOT, side_effect="set"),
         "inputSchema": SNAPSHOT_INPUT, "annotations": {
             "readOnlyHint": False, "destructiveHint": False, "idempotentHint": False, "openWorldHint": True}},
    tool("store_local_build", "Load a local PoB build for analysis",
         "Read a PoB XML or export-code text file from the directory configured by the server operator. "
         "Returns a session snapshot ID after stripping known PoB import metadata and notes. "
         "Makes no web requests and leaves the source file and active build untouched. "
         "Pass build_id to calculate_build, plan_build, or compare_build_variants.",
         SNAPSHOT, {"filename": {"type": "string", "pattern": LOCAL_FILENAME,
                                "description": "Exact filename in the configured directory, such as baseline.xml."},
                    "name": TEXT_ID}, ("filename",), side_effect="add"),
    tool("apply_build", "Apply a stored build snapshot",
         "Replace the active in-memory build with the selected snapshot. Returns its ID, the previous snapshot for rollback "
         "and stats read back from the active PoB process.",
         object_schema({"build_id": BUILD_ID, "previous_build_id": BUILD_ID, "build": BUILD_REPORT}),
         {"build_id": BUILD_ID}, ("build_id",), side_effect="replace"),
    tool("search_equipment", "Search unique equipment",
         "Search Chinese or English equipment text using the equipment database's active filters. "
         "Pass a returned items[].id to inspect_equipment or equip_unique.",
         object_schema({"query": "string", "items": array_of(object_schema({"id": "string", "name": "string", "base": "string"}))}),
         {"query": search_query("Equipment name, base or modifier text.", "沉默之雷"), "limit": LIMIT}, ("query",)),
    tool("inspect_equipment", "Inspect equipment tooltip",
         "Read localized tooltip lines and dimensions. Each line indicates whether it is a modifier.",
         object_schema({"id": "string", "width": "number", "height": "number",
                        "lines": array_of(object_schema({"text": "string", "modifier": "boolean"}))}),
         {"id": EQUIPMENT_ID}, ("id",)),
    tool("equip_unique", "Equip unique item",
         "Add a copy of the item and replace the item in the chosen slot. Call get_build for recalculated stats.",
         object_schema({"item_id": "integer", "slot": "string"}),
         {"id": EQUIPMENT_ID, "slot": {**TEXT_ID, "description": "Exact PoB slot. Omit to use the item's default."}},
         ("id",), side_effect="replace"),
    tool("search_passives", "Search passive tree",
         "Search the active passive tree in Chinese or English. Pass a returned nodes[].id to inspect_passive to "
         "find a path, preview refunds or discover mastery effect IDs.",
         object_schema({"query": "string", "nodes": array_of(object_schema(
             {"id": "integer", "name": "string", "type": "string", "stats": array_of({"type": "string"}),
              "allocated": "boolean"}))}),
         {"query": search_query("Passive node name or stat text.", "最大生命"), "limit": LIMIT,
          "build_id": BUILD_ID}, ("query",)),
    tool("inspect_passive", "Inspect passive graph node",
         "Read connected node IDs and the active tree's ordered allocation path to this node. "
         "For an allocated node, refund_nodes previews which nodes will be removed. "
         "For a mastery, read mastery_effects and selected_effect_id.",
         PASSIVE_NODE, {"node_id": NODE_ID, "build_id": BUILD_ID}, ("node_id",)),
    tool("allocate_passive", "Allocate passive node",
         "Allocate a passive and its prerequisites via PoB's current path. A mutually exclusive choice can replace "
         "an existing choice. Use inspect_passive to preview the path. "
         "For mastery nodes use select_mastery. Returns actual node and point changes.",
         PASSIVE_CHANGE, {"node_id": NODE_ID}, ("node_id",), side_effect="replace", idempotent=True),
    tool("deallocate_passive", "Refund passive node",
         "Refund the node and any allocated nodes that lose their connection. Preview refund_nodes in inspect_passive first. "
         "Returns actual removed nodes and point totals.",
         PASSIVE_CHANGE, {"node_id": NODE_ID}, ("node_id",), side_effect="replace", idempotent=True),
    tool("select_mastery", "Select mastery effect",
         "Select an available mastery effect using its effect ID. Allocates the mastery and its prerequisites when needed, "
         "or replaces its existing effect. Returns the verified selection and actual node and point changes.",
         PASSIVE_CHANGE, {"node_id": NODE_ID, "effect_id": EFFECT_ID}, ("node_id", "effect_id"),
         side_effect="replace", idempotent=True),
    tool("search_modifiers", "Search configuration modifiers",
         "Search the configuration modifier browser. Results include the localized label and canonical parser text.",
         object_schema({"modifiers": array_of(object_schema({"text": "string", "display": "string"}))}),
         {"query": search_query("Modifier text in Chinese or English.", "最大生命"), "limit": LIMIT}, ("query",)),
    tool("search_gems", "Search skill and support gems",
         "Search PoB's supported gems in Chinese or English. Pass a returned gem ID to plan_build.",
         object_schema({"gems": array_of(GEM_RESULT)}),
         {"query": search_query("Name or ID of a gem.", "火球"), "kind": enum("all", "active", "support", default="all"),
          "limit": LIMIT}, ("query",)),
    tool("search_build_options", "Discover build settings",
         "Find class and ascendancy IDs, configuration keys and valid values, equipment slots, or ranking metrics. "
         "Use the returned IDs and values in plan_build.",
         object_schema({"options": array_of(OPTION)}),
         {"kind": enum("class", "config", "slot", "metric"), "query": search_query("Filter options by ID or label.", "敌人"),
          "limit": LIMIT, "build_id": BUILD_ID}, ("kind", "query")),
    tool("calculate_build", "Calculate damage and defence",
         "Read current PoB main skill and Full DPS, hit and ailment metrics, minion metrics when available, "
         "defences and enemy context. Full DPS includes the groups marked for aggregation.",
         BUILD_REPORT, {"build_id": BUILD_ID}),
    tool("plan_build", "Plan a PoB build",
         "Construct and calculate a detached build from scratch or from the active build. Apply passive steps in listed "
         "order; replacing skill_groups rebuilds the active skill set. build_id selects a stored baseline. "
         "Set include_xml=false to return only a snapshot ID and the calculated results. Apply with apply_build.",
         object_schema({"build": BUILD_REPORT, "passive_steps": array_of(PASSIVE_CHANGE), "xml": "string",
                        "build_id": BUILD_ID}, ("build", "passive_steps", "build_id")),
         {"base": enum("new", "current", default="new"), "name": TEXT_ID, "build_id": BUILD_ID,
          "include_xml": {"type": "boolean", "description": "Defaults to false with build_id; otherwise true."}, **BUILD_EDITS}),
    tool("compare_build_variants", "Compare skill, passive, and equipment variants",
         "Rank independent edits to a stored build at the same fight conditions. Each candidate can change skills, "
         "passive allocation or refunds, mastery, equipment or level. Supply candidate costs when using a price cap. "
         "Returns snapshot IDs and deltas. Apply a selected ID with apply_build.",
         VARIANT_RESULT, {**COMPARISON_ARGS, "build_id": BUILD_ID, "candidates": bounded_array(VARIANT, 16, 1)},
         ("build_id", "objective", "candidates")),
    tool("optimize_build", "Search combinations of build changes",
         "Exhaustively try up to 64 combinations from choices grouped by skill links, passives or gear. "
         "For each group include an unchanged option if desired. Fights use the baseline configuration. "
         "Supply costs for every option when using a price cap. Returns top snapshot IDs, deltas and search coverage.",
         VARIANT_RESULT, {**COMPARISON_ARGS, "build_id": BUILD_ID,
                          "axes": bounded_array(AXIS, 8, 1), "top_k": integer(1, 16, default=5)},
         ("build_id", "objective", "axes")),
    tool("compare_reference_builds", "Compare shared player builds and transplant selected parts",
         "Compare full shared PoBs at the baseline enemy type and level, each using its own build and other settings. "
         "If a reference does not include its main minion group in Full DPS, include it at the actual cap and flag it. "
         "Read their equipment, comparable skill-group and passive differences. Then provide packages of exact donor slots "
         "linked gems or selected passive steps to trial on the baseline with its combat settings. "
         "Set test_single_slots to screen changed gear from the shared PoBs. No prices are inferred.",
         REFERENCE_RESULT,
         {"build_id": BUILD_ID, "reference_build_ids": bounded_array(REFERENCE_ID, 3, 1),
          "objective": COMPARISON_ARGS["objective"], "direction": COMPARISON_ARGS["direction"],
          "minimums": COMPARISON_ARGS["minimums"], "require_usable": { "type": "boolean", "default": True },
          "packages": bounded_array(REFERENCE_PACKAGE, 12),
          "test_single_slots": {"type": "boolean", "default": False}},
         ("build_id", "reference_build_ids", "objective")),
    tool("compare_loadouts", "Compare equipment on the same build",
         "Calculate independent gear candidates at the active build's fixed level, skills, passives and configuration. "
         "Rank by objective subject to optional thresholds and cost. Use best_xml with import_build to apply the winner.",
         object_schema(COMPARISON_FIELDS, ("baseline", "objective", "direction", "ranked", "rejected")),
         {**COMPARISON_ARGS, "candidates": bounded_array(CANDIDATE, 16, 1)}, ("objective", "candidates")),
    tool("optimize_equipment", "Find the best combination in equipment pools",
         "Exhaustively compare up to 16 combinations from supplied slot pools. Costs are supplied by the caller. "
         "Returns ranked feasible builds, rejected combinations and the winning XML.",
         object_schema({**COMPARISON_FIELDS, "combinations": "integer"},
                       ("baseline", "objective", "direction", "ranked", "rejected", "combinations")),
         {**COMPARISON_ARGS, "pools": bounded_array(POOL, 12, 1)}, ("objective", "pools")),
    tool("inspect_layout", "Inspect visible PoB controls",
         "Read the active viewport and key controls, including the actual search field text when visible.",
         object_schema({"view": "string", "width": "number", "height": "number",
                        "controls": array_of(LAYOUT_CONTROL), "windows_input": WINDOWS_INPUT},
                       ("view", "width", "height", "controls"))),
    tool("set_search", "Set visible search field",
         "Switch to the selected tab and replace its search text. Use the dedicated search tools to retrieve matches.",
         object_schema({"query": "string"}),
         {"view": {"type": "string", "enum": ("CONFIG", "ITEMS", "TREE")},
          "query": search_query("Search text. Use an empty string to clear the field.", "最大生命")},
         ("view", "query"), side_effect="set"),
)}


def validated(value, schema, path):
    if "anyOf" in schema:
        for option in schema["anyOf"]:
            try:
                return validated(value, option, path)
            except ValueError:
                continue
        raise ValueError(f"{path} does not match any of its accepted types.")
    kind = schema["type"]
    valid = False
    if kind == "string":
        valid = (isinstance(value, str) and "\x00" not in value
                 and schema.get("minLength", 0) <= len(value) <= schema.get("maxLength", math.inf))
        if valid and "pattern" in schema:
            valid = bool(re.fullmatch(schema["pattern"], value))
    elif kind in ("integer", "number"):
        valid = type(value) is int or (kind == "number" and type(value) is float and math.isfinite(value))
        valid = valid and schema.get("minimum", -math.inf) <= value <= schema.get("maximum", math.inf)
    elif kind == "boolean":
        valid = type(value) is bool
    elif kind == "array" and isinstance(value, list):
        if schema.get("minItems", 0) <= len(value) <= schema.get("maxItems", math.inf):
            return [validated(item, schema["items"], f"{path}[{i}]") for i, item in enumerate(value)]
    elif kind == "object" and isinstance(value, dict):
        properties = schema["properties"]
        unexpected = value.keys() - properties.keys()
        missing = set(schema["required"]) - value.keys()
        if unexpected or missing:
            raise ValueError(f"{path} unknown fields: {sorted(unexpected)}. Missing fields: {sorted(missing)}.")
        if "oneOf" in schema:
            alternatives = [choice["required"][0] for choice in schema["oneOf"]]
            if sum(key in value for key in alternatives) != 1:
                raise ValueError(f"{path} requires exactly one of: {', '.join(alternatives)}.")
        result = {key: field["default"] for key, field in properties.items() if "default" in field}
        result.update({key: validated(item, properties[key], f"{path}.{key}") for key, item in value.items()})
        return result
    if not valid or ("enum" in schema and value not in schema["enum"]):
        hint = schema.get("description") or str(schema.get("enum") or kind)
        raise ValueError(f"Invalid value for {path}. {hint}")
    return value


def arguments_for(name, arguments):
    return validated(arguments, TOOLS[name]["inputSchema"], "arguments")


