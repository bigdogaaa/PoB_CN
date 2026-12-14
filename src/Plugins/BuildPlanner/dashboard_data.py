"""Convert PoB reports and portable XML into dashboard rows."""

from collections import Counter
from functools import lru_cache
import json
from pathlib import Path
import re
import xml.etree.ElementTree as XML

from .build_io import checked_build_xml


ITEM_METADATA = re.compile(
    r"^(?:Unique ID|Item Level|LevelReq|Sockets|Quality|Quality Type|Item Class|ArmourBasePercentile|"
    r"EvasionBasePercentile|EnergyShieldBasePercentile|CatalystQuality|Catalyst|Variant|Selected Variant|"
    r"Cluster Jewel Skill|Cluster Jewel Node Count|Armour|Evasion|Energy Shield|Ward):.*$", re.MULTILINE
)
TAG = re.compile(r"\{([^{}]+)\}")


@lru_cache(maxsize=1)
def translations():
    path = Path(__file__).resolve().parents[1] / "Chinese" / "Data" / "zh-CN.json"
    try:
        return json.loads(path.read_text(encoding="utf-8-sig"))
    except (OSError, ValueError):
        return {}


def item_text(element):
    raw = (element.text or "").strip()
    lines = ITEM_METADATA.sub("", raw).splitlines()
    lines = [line.strip() for line in lines if line.strip()]
    mods = []
    rarity = lines[0].casefold() if lines else ""
    has_name = rarity.endswith(("unique", "rare", "relic"))
    header_size = 3 if has_name else 2
    if len(lines) < header_size or not rarity.startswith("rarity:"):
        return "", ""
    header = lines[:header_size]
    implicit_left = 0
    implicit, explicit = [], []
    for line in lines[header_size:]:
        if line.startswith("Implicits:"):
            implicit_left = int(line.split(":")[1].strip() or "0")
            continue
        if line == "Corrupted" or line == "Mirrored" or line.endswith(" Item"):
            mods.append(line)
            continue
        suffix = " (crafted)" if "{crafted}" in line else " (fractured)" if "{fractured}" in line else ""
        if implicit_left:
            implicit.append(TAG.sub("", line).strip() + (suffix or " (implicit)"))
            implicit_left -= 1
        else:
            explicit.append(TAG.sub("", line).strip() + suffix)
    sections = [header, implicit, explicit, mods]
    return "\n--------\n".join("\n".join(part) for part in sections if part), header[-1]


def active_section(parent, tag, attribute):
    if parent is None:
        return None
    chosen = parent.get(attribute)
    return next((node for node in parent.findall(tag) if node.get("id") == chosen),
                parent.find(tag) if parent.find(tag) is not None else parent)


def build_details(xml, report):
    root = XML.fromstring(checked_build_xml(xml))
    items = root.find("Items")
    match = active_section(items, "ItemSet", "activeItemSet")
    item_index = {item.get("id"): item for item in items.findall("Item")} if items is not None else {}
    by_slot = {slot.get("name"): slot.get("itemId") for slot in match.findall("Slot")} if match is not None else {}
    tree = root.find("Tree")
    spec = active_section(tree, "Spec", "activeSpec")
    if spec is not None and tree is not None:
        specs = tree.findall("Spec")
        ordinal = tree.get("activeSpec", "1")
        if ordinal.isdecimal() and 1 <= int(ordinal) <= len(specs):
            spec = specs[int(ordinal) - 1]
        for slot in spec.findall("./Sockets/Socket"):
            by_slot["Jewel " + slot.get("nodeId", "")] = slot.get("itemId")

    rows = []
    raw_cache = {}
    for entry in report.get("equipment", []):
        slot = entry["slot"]
        item = item_index.get(by_slot.get(slot))
        if item is not None:
            if by_slot[slot] not in raw_cache:
                raw_cache[by_slot[slot]] = item_text(item)[0]
            raw = raw_cache[by_slot[slot]]
        else:
            raw = ""
        rows.append({"id": "item:" + slot, "slot": slot, "name": entry["item"], "quantity": 1, "raw": raw})

    # PoB can duplicate a skill group for a skill granted by an item. Only
    # count enabled socketed gems, and do not treat Full DPS count as quantity.
    gems = Counter()
    skills = active_section(root.find("Skills"), "SkillSet", "activeSkillSet")
    if skills is not None:
        for group in skills.findall("Skill"):
            if group.get("enabled") == "false":
                continue
            for gem in group.findall("Gem"):
                if gem.get("enabled") == "false" or not gem.get("gemId", "").startswith("Metadata/Items/Gems/"):
                    continue
                if gem.get("source") or not gem.get("nameSpec"):
                    continue
                name = gem.get("nameSpec")
                level, quality = gem.get("level", "1"), gem.get("quality", "0")
                gems[name, level, quality] += 1
    gem_names = {gem["id"]: gem["name"] for group in report.get("skill_groups", []) for gem in group["gems"]}
    if skills is not None:
        localized = {gem.get("nameSpec"): gem_names.get(gem.get("gemId")) for gem in skills.findall("./Skill/Gem")}
    else:
        localized = {}
    if not gems:
        for group in report.get("skill_groups", []):
            if group.get("enabled") is False:
                continue
            for gem in group.get("gems", []):
                if gem.get("enabled", True) and gem.get("id", "").startswith("Metadata/Items/Gems/"):
                    gems[gem["name"], gem.get("level", 1), gem.get("quality", 0)] += 1
    for index, ((name, level, quality), quantity) in enumerate(gems.items()):
        translated = localized.get(name) or translations().get(name) or translations().get(name + " Support") or name
        rows.append({"id": f"gem:{index}", "slot": "技能石", "name": f"{translated} {level}/{quality}",
                     "quantity": quantity, "gem": {"name": translated, "level": int(level), "quality": int(quality)}})
    notes = re.sub(r"\^(?:x[0-9a-fA-F]{6}|[0-9])", "", root.findtext("Notes", default="")).strip()
    return {"rows": rows, "source_notes": notes[:16000]}


def market_listings(result):
    """Whitelist trade fields. Seller, whisper and login data stay in the tracker."""
    listings = result.get("fetch", {}).get("listings", [])
    return [{"name": row.get("display_name") or row.get("name") or row.get("type_line", ""),
             "type": row.get("type_line", ""), "amount": row.get("amount"), "currency": row.get("currency"),
             "unit": row.get("currency_display_text", ""), "age": row.get("indexed_display_text", ""),
             "corrupted": row.get("corrupted", False),
             "mods": [mod.get("description", "") for mod in row.get("mods", [])][:30]}
            for row in listings[:8] if isinstance(row.get("amount"), (int, float))]
