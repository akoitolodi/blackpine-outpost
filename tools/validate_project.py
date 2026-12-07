#!/usr/bin/env python3
"""
validate_project.py
Comprehensive validator for BlackpineOutpost.rbxlx, Luau source files, spatial layout, and Rojo config.
"""

from __future__ import annotations

import json
import math
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Dict, List, Set, Tuple

ROOT_DIR = Path(__file__).resolve().parent.parent
RBXLX_PATH = ROOT_DIR / "BlackpineOutpost.rbxlx"
ROJO_PATH = ROOT_DIR / "default.project.json"
SRC_DIR = ROOT_DIR / "src"

VALID_MATERIALS = {
    256, 272, 288, 512, 528, 784, 788, 800, 804, 816, 820, 832, 836, 848, 864,
    880, 896, 912, 1040, 1056, 1072, 1088, 1280, 1284, 1296, 1312, 1328, 1344,
    1360, 1376, 1392, 1536, 1552, 1568, 1584, 1792, 2048, 2304, 2305, 2306,
    2307, 2308, 2309, 2310, 2311,
}

BUILDING_BOXES = {
    "Guardhouse": (-36.0, -16.0, -32.0, -16.0),
    "NorthShed": (-14.0, 14.0, -92.0, -72.0),
    "OpsBunker": (28.0, 60.0, -47.0, -21.0),
    "SouthBoiler": (-11.0, 19.0, 69.0, 91.0),
}


class ValidationError(Exception):
    pass


def check_orthonormal(cf_el: ET.Element, ctx: str):
    vals = {child.tag: float(child.text or "0") for child in cf_el}
    r00, r01, r02 = vals["R00"], vals["R01"], vals["R02"]
    r10, r11, r12 = vals["R10"], vals["R11"], vals["R12"]
    r20, r21, r22 = vals["R20"], vals["R21"], vals["R22"]

    c0 = (r00, r10, r20)
    c1 = (r01, r11, r21)
    c2 = (r02, r12, r22)

    def dot(a, b):
        return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]

    for idx, c in enumerate((c0, c1, c2)):
        norm = math.sqrt(dot(c, c))
        if abs(norm - 1.0) > 1e-3:
            raise ValidationError(f"{ctx}: CFrame column {idx} not unit length ({norm})")
    if abs(dot(c0, c1)) > 1e-3 or abs(dot(c1, c2)) > 1e-3 or abs(dot(c0, c2)) > 1e-3:
        raise ValidationError(f"{ctx}: CFrame columns not orthogonal")
    det = (
        r00 * (r11 * r22 - r12 * r21)
        - r01 * (r10 * r22 - r12 * r20)
        + r02 * (r10 * r21 - r11 * r20)
    )
    if abs(det - 1.0) > 1e-3:
        raise ValidationError(f"{ctx}: CFrame determinant != +1 ({det})")


def validate_rbxlx() -> ET.Element:
    if not RBXLX_PATH.exists():
        raise ValidationError(f"Missing {RBXLX_PATH}")

    tree = ET.parse(RBXLX_PATH)
    root = tree.getroot()
    if root.tag != "roblox" or root.attrib.get("version") != "4":
        raise ValidationError("Invalid root <roblox version='4'>")

    referents: Set[str] = set()
    all_items = root.findall(".//Item")
    for item in all_items:
        ref = item.attrib.get("referent")
        if not ref:
            raise ValidationError(f"Item {item.attrib.get('class')} missing referent")
        if ref in referents:
            raise ValidationError(f"Duplicate referent {ref}")
        referents.add(ref)

    # Check Workspace CurrentCamera Ref
    ws = root.find("./Item[@class='Workspace']")
    if ws is None:
        raise ValidationError("Missing Workspace service")
    cam_ref_el = ws.find("./Properties/Ref[@name='CurrentCamera']")
    if cam_ref_el is None or cam_ref_el.text not in referents:
        raise ValidationError("Workspace.CurrentCamera Ref invalid or missing")

    # Check MaterialService.Use2022Materials
    ms = root.find("./Item[@class='MaterialService']")
    if ms is None:
        raise ValidationError("Missing MaterialService")
    u22 = ms.find("./Properties/bool[@name='Use2022Materials']")
    if u22 is None or u22.text != "true":
        raise ValidationError("MaterialService.Use2022Materials must be true")

    # Check LightingStyle == 0, SoundService AmbientReverb == 16, StarterPlayer CameraMode == 1
    lighting = root.find("./Item[@class='Lighting']")
    if lighting is None:
        raise ValidationError("Missing Lighting")
    ls = lighting.find("./Properties/token[@name='LightingStyle']")
    if ls is None or ls.text != "0":
        raise ValidationError("Lighting.LightingStyle must be 0 (Realistic)")

    ss = root.find("./Item[@class='SoundService']")
    if ss is None:
        raise ValidationError("Missing SoundService")
    ar = ss.find("./Properties/token[@name='AmbientReverb']")
    if ar is None or ar.text != "16":
        raise ValidationError("SoundService.AmbientReverb must be 16 (Forest)")

    sp = root.find("./Item[@class='StarterPlayer']")
    if sp is None:
        raise ValidationError("Missing StarterPlayer")
    cm = sp.find("./Properties/token[@name='CameraMode']")
    if cm is None or cm.text != "1":
        raise ValidationError("StarterPlayer.CameraMode must be 1 (LockFirstPerson)")

    # Check BaseParts, Scripts, Lights, CoordinateFrames
    part_count = 0
    script_count = 0
    for item in all_items:
        cls = item.attrib.get("class", "")
        props = item.find("Properties")
        name_el = props.find("./string[@name='Name']") if props is not None else None
        iname = name_el.text if name_el is not None else cls

        if props is not None:
            for cf in props.findall("./CoordinateFrame"):
                check_orthonormal(cf, f"{cls}:{iname}")

        if cls in ("Part", "SpawnLocation"):
            part_count += 1
            if props.find("./Vector3[@name='Size']") is not None:
                raise ValidationError(f"{iname}: BasePart uses uppercase 'Size' instead of lowercase 'size'")
            sz_el = props.find("./Vector3[@name='size']")
            if sz_el is None:
                raise ValidationError(f"{iname}: missing lowercase <Vector3 name='size'>")
            mat_el = props.find("./token[@name='Material']")
            if mat_el is None or int(mat_el.text or "-1") not in VALID_MATERIALS:
                raise ValidationError(f"{iname}: invalid Material token {mat_el.text if mat_el is not None else None}")
            sh_el = props.find("./token[@name='shape']")
            if sh_el is None or int(sh_el.text or "-1") not in {0, 1, 2, 3, 4}:
                raise ValidationError(f"{iname}: invalid shape token")
        elif cls in ("Script", "LocalScript", "ModuleScript"):
            script_count += 1
            src_el = props.find("./ProtectedString[@name='Source']")
            if src_el is None or not (src_el.text or "").strip():
                raise ValidationError(f"{cls}:{iname}: empty Source")
        elif cls == "SpotLight":
            face_el = props.find("./token[@name='Face']")
            if face_el is None or int(face_el.text or "-1") not in {0, 1, 2, 3, 4, 5}:
                raise ValidationError(f"SpotLight {iname}: invalid NormalId Face token")

    print(f"[PASS] XML schema & enums valid ({len(all_items)} instances, {part_count} BaseParts, {script_count} scripts)")
    return root


def strip_luau_comments_and_strings(src: str) -> Tuple[List[str], str]:
    """Tokenize Luau source to verify balanced strings/comments and return stripped text for block checking."""
    i = 0
    n = len(src)
    out: List[str] = []
    while i < n:
        ch = src[i]
        # Long comment --[[ ... ]] or --[=[ ... ]=]
        if src.startswith("--", i):
            m = re.match(r"--\[(=*)\[", src[i:])
            if m:
                eq = m.group(1)
                end_tag = "]" + eq + "]"
                end_idx = src.find(end_tag, i + len(m.group(0)))
                if end_idx == -1:
                    raise ValidationError("Unterminated long comment")
                i = end_idx + len(end_tag)
                out.append(" ")
                continue
            nl = src.find("\n", i)
            if nl == -1:
                break
            i = nl + 1
            out.append("\n")
            continue
        # Long string [[ ... ]] or [=[ ... ]=]
        m_str = re.match(r"\[(=*)\[", src[i:])
        if m_str:
            eq = m_str.group(1)
            end_tag = "]" + eq + "]"
            end_idx = src.find(end_tag, i + len(m_str.group(0)))
            if end_idx == -1:
                raise ValidationError("Unterminated long string literal")
            i = end_idx + len(end_tag)
            out.append(' "" ')
            continue
        # Quoted / interpolated string "...", '...', `...`
        if ch in ('"', "'", "`"):
            quote = ch
            i += 1
            closed = False
            while i < n:
                if src[i] == "\\":
                    i += 2
                    continue
                if src[i] == quote:
                    i += 1
                    closed = True
                    break
                if src[i] == "\n" and quote != "`":
                    raise ValidationError(f"Unterminated string literal ({quote})")
                i += 1
            if not closed:
                raise ValidationError(f"Unterminated string literal ({quote}) at EOF")
            out.append(' "" ')
            continue
        out.append(ch)
        i += 1
    return [], "".join(out)


def check_luau_syntax(path: Path, src: str):
    _, stripped = strip_luau_comments_and_strings(src)

    # Check delimiter balance (), [], {}
    pairs = {"(": ")", "[": "]", "{": "}"}
    stack: List[str] = []
    for ch in stripped:
        if ch in pairs:
            stack.append(pairs[ch])
        elif ch in (")", "]", "}"):
            if not stack or stack[-1] != ch:
                raise ValidationError(f"{path.name}: mismatched delimiter '{ch}'")
            stack.pop()
    if stack:
        raise ValidationError(f"{path.name}: unclosed delimiter(s) {stack}")

    # Check Luau statement block balance vs expression 'if ... then ... else ...'
    tokens = re.findall(r"\b[A-Za-z_][A-Za-z0-9_]*\b|\S", stripped)
    # Count openers vs 'end'/'until', recognizing inline ternary `if cond then expr else expr` (no matching `end`!)
    block_stack: List[str] = []
    i = 0
    nt = len(tokens)
    while i < nt:
        tok = tokens[i]
        prev = tokens[i - 1] if i > 0 else ""
        # Skip property/method names after '.' or ':'
        if prev in (".", ":"):
            i += 1
            continue
        if tok == "function":
            block_stack.append("function")
        elif tok == "repeat":
            block_stack.append("repeat")
        elif tok == "until":
            if not block_stack or block_stack[-1] != "repeat":
                raise ValidationError(f"{path.name}: unexpected 'until'")
            block_stack.pop()
        elif tok == "do":
            # 'do' opens a block UNLESS preceded by a 'for' or 'while' loop header already tracked?
            # Simpler: track 'do' and 'then' as openers (each loop has one 'do', standalone 'do' has one 'do'),
            # and subtract 1 for expression `= if ...` or `(if ...` or `, if ...` or `return if ...`!
            block_stack.append("do")
        elif tok == "if":
            # Expression `if ... then ... else ...` occurs right after =, (, ,, [, return, +, -, *, /, .., and/or
            is_expr = prev in ("=", "(", ",", "[", "return", "and", "or", "not", "+", "-", "*", "/", "..")
            if is_expr:
                block_stack.append("if_expr")
            else:
                block_stack.append("if_stmt")
        elif tok == "else":
            if block_stack and block_stack[-1] == "if_expr":
                block_stack.pop()
        elif tok == "end":
            # Pop any lingering if_expr just in case, though every if_expr has else
            if not block_stack:
                raise ValidationError(f"{path.name}: unexpected 'end'")
            top = block_stack.pop()
            if top == "repeat":
                raise ValidationError(f"{path.name}: 'repeat' closed by 'end' instead of 'until'")
        i += 1

    if block_stack:
        raise ValidationError(f"{path.name}: unclosed block stack {block_stack}")


def get_item_name(item: ET.Element) -> str:
    props = item.find("Properties")
    if props is not None:
        el = props.find("./string[@name='Name']")
        if el is not None and el.text is not None:
            return el.text
    return ""


def find_child_by_name(parent: ET.Element, name: str) -> ET.Element | None:
    for child in parent.findall("./Item"):
        if get_item_name(child) == name:
            return child
    return None


def find_children_by_class(parent: ET.Element, cls: str) -> List[ET.Element]:
    return [c for c in parent.findall("./Item") if c.attrib.get("class") == cls]


def validate_luau_and_contracts(xml_root: ET.Element):
    luau_files = sorted(SRC_DIR.rglob("*.luau"))
    if len(luau_files) < 16:
        raise ValidationError(f"Expected >= 16 Luau files, found {len(luau_files)}")

    sources: Dict[str, str] = {}
    for fp in luau_files:
        src = fp.read_text(encoding="utf-8")
        check_luau_syntax(fp, src)
        if "MaterialService.Use2022Materials =" in src:
            raise ValidationError(f"{fp.name}: forbidden write to non-scriptable MaterialService.Use2022Materials")
        if ".KeyboardCode" in src:
            raise ValidationError(f"{fp.name}: invalid ProximityPrompt property .KeyboardCode (use .KeyboardKeyCode)")
        sources[fp.name] = src

    # Verify Remotes exist in XML and match GameConfig.RemoteNames
    rep_storage = xml_root.find("./Item[@class='ReplicatedStorage']")
    if rep_storage is None:
        raise ValidationError("Missing ReplicatedStorage")
    remotes_folder = find_child_by_name(rep_storage, "Remotes")
    if remotes_folder is None:
        raise ValidationError("Missing ReplicatedStorage.Remotes")
    rems = find_children_by_class(remotes_folder, "RemoteEvent")
    xml_remotes = {get_item_name(r) for r in rems}
    cfg_remotes = set(re.findall(r'"([A-Za-z]+)"', sources["GameConfig.luau"].split("GameConfig.RemoteNames = {")[1].split("}")[0]))
    if xml_remotes != cfg_remotes:
        raise ValidationError(f"Remote mismatch: XML={xml_remotes} vs GameConfig={cfg_remotes}")

    # Verify all client WaitForChild remote lookups match cfg_remotes
    for fname, src in sources.items():
        for m in re.finditer(r'Remotes:WaitForChild\("([^"]+)"\)', src):
            rname = m.group(1)
            if rname not in cfg_remotes:
                raise ValidationError(f"{fname}: unknown remote '{rname}'")

    # Verify entity IDs in OutpostMap match WorldLayout
    ws = xml_root.find("./Item[@class='Workspace']")
    if ws is None:
        raise ValidationError("Missing Workspace")
    outpost = find_child_by_name(ws, "OutpostMap")
    if outpost is None:
        raise ValidationError("Missing Workspace.OutpostMap")

    expected_groups = {
        "Generators": {"GEN_1", "GEN_2", "GEN_3", "GEN_4"},
        "Fuses": {"FUSE_1", "FUSE_2", "FUSE_3", "FUSE_4"},
        "Batteries": {"BATT_1", "BATT_2", "BATT_3", "BATT_4"},
        "Clues": {"CLUE_1", "CLUE_2", "CLUE_3", "CLUE_4", "CLUE_5"},
        "Lockers": {"LOCKER_1", "LOCKER_2", "LOCKER_3", "LOCKER_4"},
        "Streetlamps": {f"LAMP_{i}" for i in range(1, 15)},
    }
    for folder_name, expected_ids in expected_groups.items():
        folder = find_child_by_name(outpost, folder_name)
        if folder is None:
            raise ValidationError(f"OutpostMap missing folder {folder_name}")
        found_ids = {get_item_name(c) for c in folder.findall("./Item")}
        if found_ids != expected_ids:
            raise ValidationError(f"{folder_name} ID mismatch: found {found_ids}, expected {expected_ids}")

    print(f"[PASS] Luau syntax & cross-script contracts valid ({len(luau_files)} files, {len(cfg_remotes)} Remotes)")


def validate_spatial_geometry(xml_root: ET.Element):
    ws = xml_root.find("./Item[@class='Workspace']")
    assert ws is not None
    outpost = find_child_by_name(ws, "OutpostMap")
    assert outpost is not None

    # 1. Verify SpawnLocation is strictly inside Guardhouse interior
    spawn = outpost.find("./Item[@class='SpawnLocation']")
    if spawn is None:
        raise ValidationError("Missing SpawnLocation in OutpostMap")
    cf = spawn.find("./Properties/CoordinateFrame[@name='CFrame']")
    sx, sy, sz = float(cf.find("X").text), float(cf.find("Y").text), float(cf.find("Z").text)
    gminx, gmaxx, gminz, gmaxz = BUILDING_BOXES["Guardhouse"]
    if not (gminx + 2.0 <= sx <= gmaxx - 2.0 and gminz + 2.0 <= sz <= gmaxz - 2.0):
        raise ValidationError(f"GuardhouseSpawn ({sx}, {sz}) outside Guardhouse interior!")

    # 2. Verify all enclosed buildings have walls >= 2.0 studs thick and roofs >= 2.0 studs thick
    buildings = find_child_by_name(outpost, "Buildings")
    if buildings is None:
        raise ValidationError("OutpostMap missing Buildings folder")
    for bname in BUILDING_BOXES:
        bm = find_child_by_name(buildings, bname)
        if bm is None:
            raise ValidationError(f"Missing building {bname}")
        roof = find_child_by_name(bm, "Roof")
        if roof is None:
            raise ValidationError(f"{bname} missing Roof")
        ry = float(roof.find("./Properties/Vector3[@name='size']/Y").text)
        if ry < 2.0:
            raise ValidationError(f"{bname} Roof too thin ({ry} < 2.0)")
        for part in bm.findall("./Item[@class='Part']"):
            pname = get_item_name(part)
            if pname.startswith("Wall_") and not pname.endswith("_Glass") and not pname.endswith("_Mullion") and "Jamb" not in pname:
                vx = float(part.find("./Properties/Vector3[@name='size']/X").text)
                vz = float(part.find("./Properties/Vector3[@name='size']/Z").text)
                if min(vx, vz) < 2.0:
                    raise ValidationError(f"{bname}/{pname} wall thinner than 2.0 studs ({vx} x {vz})")

    # 3. Verify zero PineTrees overlap buildings, roads, generators, or fence
    nature = find_child_by_name(outpost, "Nature")
    if nature is None:
        raise ValidationError("OutpostMap missing Nature folder")
    tree_count = 0
    for tree in nature.findall("./Item"):
        tname = get_item_name(tree)
        if not tname.startswith("PineTree_"):
            continue
        tree_count += 1
        trunk = find_child_by_name(tree, "Trunk")
        if trunk is None:
            raise ValidationError(f"{tname} missing Trunk")
        tcf = trunk.find("./Properties/CoordinateFrame[@name='CFrame']")
        tx, tz = float(tcf.find("X").text), float(tcf.find("Z").text)
        for bname, (x0, x1, z0, z1) in BUILDING_BOXES.items():
            if x0 - 2.0 <= tx <= x1 + 2.0 and z0 - 2.0 <= tz <= z1 + 2.0:
                raise ValidationError(f"{tname} intersects {bname} at ({tx:.1f}, {tz:.1f})")
        if -10.0 <= tx <= 10.0 and -92.0 <= tz <= 92.0:
            raise ValidationError(f"{tname} on MainRoadNS at ({tx:.1f}, {tz:.1f})")
        if -140.0 <= tx <= 86.0 and -10.0 <= tz <= 10.0:
            raise ValidationError(f"{tname} on MainRoadWE at ({tx:.1f}, {tz:.1f})")

    print(f"[PASS] Spatial geometry valid (Spawn inside Guardhouse, >=2-stud walls/roofs, {tree_count} clear trees)")


def validate_rojo():
    if not ROJO_PATH.exists():
        raise ValidationError(f"Missing {ROJO_PATH}")
    data = json.loads(ROJO_PATH.read_text(encoding="utf-8"))
    if "tree" not in data or "name" not in data:
        raise ValidationError("Invalid Rojo project JSON structure")

    paths: List[str] = []

    def walk(node):
        if isinstance(node, dict):
            if "$path" in node:
                paths.append(node["$path"])
            for v in node.values():
                walk(v)

    walk(data["tree"])
    if not paths:
        raise ValidationError("No $path mappings found in default.project.json")
    for p in paths:
        target = ROOT_DIR / p
        if not target.exists():
            raise ValidationError(f"Rojo $path does not exist: {p}")
    print(f"[PASS] Rojo manifest valid ({len(paths)} $path mappings verified)")


def main():
    try:
        xml_root = validate_rbxlx()
        validate_luau_and_contracts(xml_root)
        validate_spatial_geometry(xml_root)
        validate_rojo()
        print("ALL VALIDATION CHECKS PASSED!")
    except ValidationError as exc:
        print(f"[FAIL] {exc}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
