"""Compare shared PoBs and copy selected components into an independent baseline."""

from copy import deepcopy
import xml.etree.ElementTree as XML


GEAR_SLOTS = ("Weapon 1", "Weapon 2", "Helmet", "Body Armour", "Gloves", "Boots",
              "Amulet", "Ring 1", "Ring 2", "Belt")


def active_section(root, section, active_key, child_tag):
    parent = root.find(section)
    if parent is None:
        return None, None
    selected = parent.get(active_key)
    return parent, next((child for child in parent.findall(child_tag) if child.get("id") == selected), parent)


def tree_version(root):
    tree = root.find("Tree")
    if tree is None:
        return None
    specs = tree.findall("Spec")
    index = int(tree.get("activeSpec", "1")) - 1
    return specs[index].get("treeVersion") if 0 <= index < len(specs) else None


class BuildParts:
    def __init__(self, xml):
        self.root = XML.fromstring(xml)
        self.items, item_set = active_section(self.root, "Items", "activeItemSet", "ItemSet")
        self.slots = {} if item_set is None else {slot.get("name"): slot for slot in item_set.findall("Slot")}
        self.items_by_id = {} if self.items is None else {item.get("id"): item for item in self.items.findall("Item")}
        self.item_set = item_set
        _, self.skill_set = active_section(self.root, "Skills", "activeSkillSet", "SkillSet")
        self.groups = [] if self.skill_set is None else self.skill_set.findall("Skill")

    def item(self, slot):
        row = self.slots.get(slot)
        return self.items_by_id.get(row.get("itemId")) if row is not None else None

    def main_gem(self, report):
        index = report["main_group"] - 1
        if not 0 <= index < min(len(self.groups), len(report["skill_groups"])):
            return None, None
        group = self.groups[index]
        xml_gems = group.findall("Gem")
        gems = report["skill_groups"][index]["gems"]
        if len(xml_gems) != len(gems):
            return None, None
        matches = [raw for raw, gem in zip(xml_gems, gems) if gem["name"] == report["main_skill"] and gem["enabled"]]
        return (group, matches[0]) if len(matches) == 1 else (None, None)

    def include_main_minions(self, report):
        group, gem = self.main_gem(report)
        limit = int(report["stats"].get("ActiveMinionLimit", 0))
        if gem is None or limit < 1:
            return None
        group.set("includeInFullDPS", "true")
        gem.set("count", str(limit))
        return XML.tostring(self.root, encoding="unicode"), limit

    def cap_main_minions(self, report):
        _, gem = self.main_gem(report)
        limit = int(report["stats"].get("ActiveMinionLimit", 0))
        if gem is None or limit < 1:
            return None
        count = gem.get("count", "1")
        if not count.isdecimal() or int(count) <= limit:
            return None
        gem.set("count", str(limit))
        return XML.tostring(self.root, encoding="unicode"), {"requested": int(count), "used": limit}

    def socket_names(self, slot):
        return {part for part in self.slots if part.startswith(slot + " Abyssal Socket ") and self.item(part) is not None}

    def gem_signature(self, group):
        return [(gem.get("variantId") or gem.get("skillId") or gem.get("gemId"), gem.get("level"), gem.get("quality"),
                 gem.get("enabled")) for gem in group.findall("Gem")]

    def item_signature(self, slot):
        item = self.item(slot)
        if item is None:
            return None
        # Item IDs and account import IDs say nothing about the actual rolls.
        attrs = {key: value for key, value in item.attrib.items() if key != "id"}
        lines = (line.strip() for line in (item.text or "").splitlines())
        return attrs, [line for line in lines if line and not line.startswith("Unique ID:")], [
            (node.tag, node.attrib) for node in item
        ]

    def modifier_lines(self, slot):
        signature = self.item_signature(slot)
        if signature is None:
            return []
        lines = signature[1]
        offset = next((i + 1 for i, line in enumerate(lines) if line.startswith("Implicits:")), len(lines))
        return lines[offset:]

    def copy_slot(self, donor, slot):
        if self.item_set is None or self.items is None:
            raise ValueError("The baseline has no equipment section.")
        entry = self.slots.get(slot)
        if entry is None:
            entry = XML.SubElement(self.item_set, "Slot", name=slot, itemId="0")
            self.slots[slot] = entry
        item = donor.item(slot)
        if item is None:
            entry.set("itemId", "0")
            return
        new_id = str(max((int(i) for i in self.items_by_id), default=0) + 1)
        item = deepcopy(item)
        item.set("id", new_id)
        self.items.append(item)
        self.items_by_id[new_id] = item
        entry.set("itemId", new_id)
        entry.set("itemPbURL", "")

    def transplant(self, donor, slots, skill_groups):
        expected_slots = []
        for slot in dict.fromkeys(slots):
            if donor.item(slot) is None:
                raise ValueError(f"The reference has no item in {slot}.")
            for part in (slot, *sorted(self.socket_names(slot) | donor.socket_names(slot))):
                self.copy_slot(donor, part)
                expected_slots.append({"slot": part, "equipped": donor.item(part) is not None})
        counts_kept = []
        for pick in skill_groups:
            base_index, donor_index = pick["target_group"], pick["reference_group"]
            if not (1 <= base_index <= len(self.groups) and 1 <= donor_index <= len(donor.groups)):
                raise ValueError("A selected skill group is unavailable.")
            base_group, donor_group = self.groups[base_index - 1], donor.groups[donor_index - 1]
            donor_gems = donor_group.findall("Gem")
            base_gems = base_group.findall("Gem")
            if not donor_gems or not base_gems:
                raise ValueError("Both source and target skill groups must contain gems.")
            def key(gem):
                return gem.get("variantId") or gem.get("skillId") or gem.get("gemId")
            if key(base_gems[0]) != key(donor_gems[0]):
                raise ValueError("Select skill groups with the same first gem so the baseline keeps its main skill.")
            base_by_key = {key(gem): gem for gem in base_gems}
            for gem in base_gems:
                base_group.remove(gem)
            for source in donor_gems:
                gem = deepcopy(source)
                existing = base_by_key.get(key(source))
                for attr in {"count", "skillMinion", "skillPart", *[k for k in gem.attrib if k.startswith("skillMinion")]}:
                    gem.attrib.pop(attr, None)
                    if existing is not None and attr in existing.attrib:
                        gem.set(attr, existing.attrib[attr])
                base_group.append(gem)
            counts_kept.append(base_index)
        return XML.tostring(self.root, encoding="unicode"), expected_slots, counts_kept


def stats_delta(report, baseline):
    original = baseline["stats"]
    return {key: value - original[key] for key, value in report["stats"].items() if key in original and value != original[key]}


def differences(base_parts, donor_parts, baseline, reference):
    base_gear = {item["slot"]: item["item"] for item in baseline["equipment"]}
    donor_gear = {item["slot"]: item["item"] for item in reference["equipment"]}
    gear = []
    for slot in GEAR_SLOTS:
        if base_parts.item_signature(slot) != donor_parts.item_signature(slot) or (
            base_parts.socket_names(slot) != donor_parts.socket_names(slot)
            or any(base_parts.item_signature(part) != donor_parts.item_signature(part)
                   for part in base_parts.socket_names(slot) | donor_parts.socket_names(slot))
        ):
            original, adopted = base_parts.modifier_lines(slot), donor_parts.modifier_lines(slot)
            gear.append({"slot": slot, "baseline": base_gear.get(slot, ""), "reference": donor_gear.get(slot, ""),
                         "removed_modifier_lines": [line for line in original if line not in adopted],
                         "added_modifier_lines": [line for line in adopted if line not in original],
                         "changed_abyssal_sockets": sorted(
                             part for part in base_parts.socket_names(slot) | donor_parts.socket_names(slot)
                             if base_parts.item_signature(part) != donor_parts.item_signature(part))})
    baseline_nodes = {node["id"]: node.get("mastery_effect_id") for node in baseline["allocated_passives"]}
    donor_nodes = {node["id"]: node.get("mastery_effect_id") for node in reference["allocated_passives"]}
    base_version = tree_version(base_parts.root)
    comparable = base_version is not None and base_version == tree_version(donor_parts.root)
    links = []
    for i, base in enumerate(base_parts.groups, 1):
        first = base_parts.gem_signature(base)
        if not first:
            continue
        for j, donor in enumerate(donor_parts.groups, 1):
            second = donor_parts.gem_signature(donor)
            if second and first[0][0] == second[0][0] and first != second:
                links.append({"target_group": i, "reference_group": j})
    return {"equipment": gear, "matching_skill_groups_with_changes": links,
            "passives_comparable": comparable,
            "added_passive_ids": sorted(donor_nodes.keys() - baseline_nodes.keys()) if comparable else [],
            "removed_passive_ids": sorted(baseline_nodes.keys() - donor_nodes.keys()) if comparable else [],
            "changed_mastery_node_ids": sorted(node for node in donor_nodes.keys() & baseline_nodes.keys()
                                               if donor_nodes[node] != baseline_nodes[node]) if comparable else []}
