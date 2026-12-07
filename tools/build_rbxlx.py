#!/usr/bin/env python3
"""
build_rbxlx.py
Generates a ready-to-open BlackpineOutpost.rbxlx Roblox Studio Place file
from the src/ Luau codebase and rich realistic procedural architecture.
"""

from __future__ import annotations

import math
import os
import random
import uuid
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Dict, List, Optional, Tuple

ROOT_DIR = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT_DIR / "src"
OUT_PATH = ROOT_DIR / "BlackpineOutpost.rbxlx"

# Verified Roblox Enum integer tokens
MATERIALS: Dict[str, int] = {
    "Plastic": 256,
    "SmoothPlastic": 272,
    "Neon": 288,
    "Wood": 512,
    "WoodPlanks": 528,
    "Marble": 784,
    "Basalt": 788,
    "Slate": 800,
    "Concrete": 816,
    "Granite": 832,
    "Pavement": 836,
    "Brick": 848,
    "Pebble": 864,
    "Cobblestone": 880,
    "Rock": 896,
    "CorrodedMetal": 1040,
    "DiamondPlate": 1056,
    "Metal": 1088,
    "Grass": 1280,
    "LeafyGrass": 1284,
    "Sand": 1296,
    "Fabric": 1312,
    "Mud": 1344,
    "Ground": 1360,
    "Asphalt": 1376,
    "Glass": 1568,
    "RoofShingles": 2308,
    "Rubber": 2311,
}

PART_SHAPE: Dict[str, int] = {
    "Ball": 0,
    "Block": 1,
    "Cylinder": 2,
    "Wedge": 3,
    "CornerWedge": 4,
}

NORMAL_ID: Dict[str, int] = {
    "Right": 0,
    "Top": 1,
    "Back": 2,
    "Left": 3,
    "Bottom": 4,
    "Front": 5,
}

LIGHTING_STYLE_REALISTIC = 0
REVERB_FOREST = 16
CAMERA_MODE_LOCK_FIRST_PERSON = 1

REMOTE_NAMES = [
    "GameState",
    "PlayerUpdate",
    "Notification",
    "RadioMessage",
    "ClueOpened",
    "StalkerTelemetry",
    "TriggerJumpscare",
    "WeatherEvent",
    "ClientAction",
]

CLEAR_ZONES = [
    (-144, -90, -34, 26),  # West extraction complex
    (-110, 90, -13, 13),   # Main W-E road
    (-13, 13, -96, 96),    # Main N-S road
    (-42, -10, -38, -8),   # Guardhouse
    (-20, 20, -98, -66),   # North Shed
    (20, 66, -54, -14),    # Ops Bunker
    (60, 98, -4, 40),      # East Watchtower & Gen Cage
    (-18, 26, 62, 98),     # South Boiler
    (-58, -26, 20, 50),    # Crashed Truck
    (106, 132, -145, 145), # East drainage creek
]

stats = {"parts": 0, "models": 0, "scripts": 0, "lights": 0}


def next_ref() -> str:
    return "RBX" + uuid.uuid4().hex.upper()


def cframe_from_euler(x: float, y: float, z: float, rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> Tuple[float, ...]:
    """Build CFrame in Roblox XYZ Euler order (Rx * Ry * Rz)."""
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)

    # R = Rx * Ry * Rz
    r00 = cy * cz
    r01 = -cy * sz
    r02 = sy

    r10 = cx * sz + sx * sy * cz
    r11 = cx * cz - sx * sy * sz
    r12 = -sx * cy

    r20 = sx * sz - cx * sy * cz
    r21 = sx * cz + cx * sy * sz
    r22 = cx * cy

    return (x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22)


def cframe_look_at(eye: Tuple[float, float, float], target: Tuple[float, float, float]) -> Tuple[float, ...]:
    ex, ey, ez = eye
    tx, ty, tz = target
    fx, fy, fz = tx - ex, ty - ey, tz - ez
    flen = math.sqrt(fx * fx + fy * fy + fz * fz)
    if flen < 1e-6:
        return cframe_from_euler(ex, ey, ez)
    fx, fy, fz = fx / flen, fy / flen, fz / flen
    # Forward in Roblox CFrame is -Z -> Z_axis = -Forward
    zx, zy, zz = -fx, -fy, -fz
    ux, uy, uz = 0.0, 1.0, 0.0
    # X = Up x Z
    xx = uy * zz - uz * zy
    xy = uz * zx - ux * zz
    xz = ux * zy - uy * zx
    xlen = math.sqrt(xx * xx + xy * xy + xz * xz)
    if xlen < 1e-6:
        xx, xy, xz = 1.0, 0.0, 0.0
    else:
        xx, xy, xz = xx / xlen, xy / xlen, xz / xlen
    # Y = Z x X
    yx = zy * xz - zz * xy
    yy = zz * xx - zx * xz
    yz = zx * xy - zy * xx
    return (ex, ey, ez, xx, yx, zx, xy, yy, zy, xz, yz, zz)


def cframe_mul(a: Tuple[float, ...], b: Tuple[float, ...]) -> Tuple[float, ...]:
    ax, ay, az, a00, a01, a02, a10, a11, a12, a20, a21, a22 = a
    bx, by, bz, b00, b01, b02, b10, b11, b12, b20, b21, b22 = b
    nx = ax + a00 * bx + a01 * by + a02 * bz
    ny = ay + a10 * bx + a11 * by + a12 * bz
    nz = az + a20 * bx + a21 * by + a22 * bz
    r00 = a00 * b00 + a01 * b10 + a02 * b20
    r01 = a00 * b01 + a01 * b11 + a02 * b21
    r02 = a00 * b02 + a01 * b12 + a02 * b22
    r10 = a10 * b00 + a11 * b10 + a12 * b20
    r11 = a10 * b01 + a11 * b11 + a12 * b21
    r12 = a10 * b02 + a11 * b12 + a12 * b22
    r20 = a20 * b00 + a21 * b10 + a22 * b20
    r21 = a20 * b01 + a21 * b11 + a22 * b21
    r22 = a20 * b02 + a21 * b12 + a22 * b22
    return (nx, ny, nz, r00, r01, r02, r10, r11, r12, r20, r21, r22)


def rgb_uint8(r: int, g: int, b: int) -> str:
    val = (0xFF << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF)
    return str(val)


def add_prop(props_el: ET.Element, tag: str, name: str, text: Optional[str] = None) -> ET.Element:
    el = ET.SubElement(props_el, tag, {"name": name})
    if text is not None:
        el.text = text
    return el


def add_vec3(props_el: ET.Element, name: str, x: float, y: float, z: float):
    el = ET.SubElement(props_el, "Vector3", {"name": name})
    ET.SubElement(el, "X").text = f"{x:.6g}"
    ET.SubElement(el, "Y").text = f"{y:.6g}"
    ET.SubElement(el, "Z").text = f"{z:.6g}"


def add_cframe(props_el: ET.Element, name: str, cf: Tuple[float, ...]):
    el = ET.SubElement(props_el, "CoordinateFrame", {"name": name})
    names = ["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]
    for cname, val in zip(names, cf):
        ET.SubElement(el, cname).text = f"{val:.6g}"


def add_color3(props_el: ET.Element, name: str, r: int, g: int, b: int):
    el = ET.SubElement(props_el, "Color3", {"name": name})
    ET.SubElement(el, "R").text = f"{r / 255.0:.6f}"
    ET.SubElement(el, "G").text = f"{g / 255.0:.6f}"
    ET.SubElement(el, "B").text = f"{b / 255.0:.6f}"


def make_item(parent: ET.Element, cls: str, name: str, ref: Optional[str] = None) -> Tuple[ET.Element, ET.Element]:
    item = ET.SubElement(parent, "Item", {"class": cls, "referent": ref or next_ref()})
    props = ET.SubElement(item, "Properties")
    add_prop(props, "string", "Name", name)
    return item, props


def make_part(
    parent: ET.Element,
    name: str,
    size: Tuple[float, float, float],
    cf: Tuple[float, ...],
    color: Tuple[int, int, int],
    material: str = "Concrete",
    anchored: bool = True,
    can_collide: bool = True,
    transparency: float = 0.0,
    reflectance: float = 0.0,
    cast_shadow: bool = True,
    shape: str = "Block",
    class_name: str = "Part",
) -> Tuple[ET.Element, str]:
    ref = next_ref()
    item, props = make_item(parent, class_name, name, ref)
    add_prop(props, "bool", "Anchored", "true" if anchored else "false")
    add_cframe(props, "CFrame", cf)
    add_prop(props, "bool", "CanCollide", "true" if can_collide else "false")
    add_prop(props, "bool", "CastShadow", "true" if cast_shadow else "false")
    add_prop(props, "Color3uint8", "Color3uint8", rgb_uint8(*color))
    add_prop(props, "token", "Material", str(MATERIALS[material]))
    add_prop(props, "float", "Reflectance", f"{reflectance:.4g}")
    add_prop(props, "float", "Transparency", f"{transparency:.4g}")
    add_prop(props, "token", "TopSurface", "0")
    add_prop(props, "token", "BottomSurface", "0")
    add_prop(props, "token", "shape", str(PART_SHAPE[shape]))
    add_vec3(props, "size", *size)
    if class_name == "SpawnLocation":
        add_prop(props, "int", "Duration", "0")
        add_prop(props, "bool", "Enabled", "true")
    stats["parts"] += 1
    return item, ref


def make_model(parent: ET.Element, name: str) -> Tuple[ET.Element, ET.Element]:
    stats["models"] += 1
    return make_item(parent, "Model", name)


def add_point_light(
    parent: ET.Element,
    name: str,
    color: Tuple[int, int, int],
    brightness: float,
    light_range: float,
    shadows: bool = True,
    enabled: bool = True,
):
    _, props = make_item(parent, "PointLight", name)
    add_prop(props, "bool", "Enabled", "true" if enabled else "false")
    add_color3(props, "Color", *color)
    add_prop(props, "float", "Brightness", f"{brightness:.4g}")
    add_prop(props, "float", "Range", f"{light_range:.4g}")
    add_prop(props, "bool", "Shadows", "true" if shadows else "false")
    stats["lights"] += 1


def add_spot_light(
    parent: ET.Element,
    name: str,
    color: Tuple[int, int, int],
    brightness: float,
    light_range: float,
    angle: float,
    face: str = "Bottom",
    shadows: bool = True,
    enabled: bool = True,
):
    _, props = make_item(parent, "SpotLight", name)
    add_prop(props, "bool", "Enabled", "true" if enabled else "false")
    add_color3(props, "Color", *color)
    add_prop(props, "float", "Brightness", f"{brightness:.4g}")
    add_prop(props, "float", "Range", f"{light_range:.4g}")
    add_prop(props, "float", "Angle", f"{angle:.4g}")
    add_prop(props, "token", "Face", str(NORMAL_ID[face]))
    add_prop(props, "bool", "Shadows", "true" if shadows else "false")
    stats["lights"] += 1


def build_wall_with_opening(
    parent: ET.Element,
    prefix: str,
    center: Tuple[float, float, float],
    length: float,
    height: float,
    thick: float,
    along_x: bool,
    opening: Optional[dict],
    color: Tuple[int, int, int],
    material: str,
    is_window: bool,
):
    def place_seg(seg_name: str, offset_along: float, seg_len: float, y_center: float, seg_h: float):
        if seg_len <= 0.05 or seg_h <= 0.05:
            return
        pos = (center[0] + offset_along, y_center, center[2]) if along_x else (center[0], y_center, center[2] + offset_along)
        sz = (seg_len, seg_h, thick) if along_x else (thick, seg_h, seg_len)
        make_part(parent, seg_name, sz, cframe_from_euler(*pos), color, material)

    if not opening:
        place_seg(prefix, 0.0, length, center[1] + height * 0.5, height)
        return

    half_len = length * 0.5
    off = opening["Offset"]
    w = opening["Width"]
    h = opening["Height"]
    sill_y = opening.get("SillY", 0.0)
    open_min = off - w * 0.5
    open_max = off + w * 0.5
    left_len = open_min - (-half_len)
    right_len = half_len - open_max
    top_y = sill_y + h

    place_seg(prefix + "_Left", -half_len + left_len * 0.5, left_len, center[1] + height * 0.5, height)
    place_seg(prefix + "_Right", open_max + right_len * 0.5, right_len, center[1] + height * 0.5, height)
    if sill_y > 0.05:
        place_seg(prefix + "_Sill", off, w, center[1] + sill_y * 0.5, sill_y)
    header_h = height - top_y
    if header_h > 0.05:
        place_seg(prefix + "_Header", off, w, center[1] + top_y + header_h * 0.5, header_h)

    if is_window:
        gpos = (center[0] + off, center[1] + sill_y + h * 0.5, center[2]) if along_x else (center[0], center[1] + sill_y + h * 0.5, center[2] + off)
        gsz = (w - 0.28, h - 0.28, 0.22) if along_x else (0.22, h - 0.28, w - 0.28)
        make_part(parent, prefix + "_Glass", gsz, cframe_from_euler(*gpos), (110, 134, 148), "Glass", True, True, 0.55, 0.25, False)
        # Window mullion crossbars
        msz = (0.16, h - 0.2, 0.34) if along_x else (0.34, h - 0.2, 0.16)
        make_part(parent, prefix + "_Mullion", msz, cframe_from_euler(*gpos), (36, 40, 44), "Metal")
    else:
        # Doorframe steel jambs
        jpos_a = (center[0] + open_min, center[1] + h * 0.5, center[2]) if along_x else (center[0], center[1] + h * 0.5, center[2] + open_min)
        jpos_b = (center[0] + open_max, center[1] + h * 0.5, center[2]) if along_x else (center[0], center[1] + h * 0.5, center[2] + open_max)
        jsz = (0.28, h, thick + 0.2) if along_x else (thick + 0.2, h, 0.28)
        make_part(parent, prefix + "_JambA", jsz, cframe_from_euler(*jpos_a), (42, 46, 50), "Metal")
        make_part(parent, prefix + "_JambB", jsz, cframe_from_euler(*jpos_b), (42, 46, 50), "Metal")


def build_buildings(buildings_folder: ET.Element):
    defs = [
        {
            "Id": "Guardhouse",
            "Center": (-26.0, 0.0, -24.0),
            "Size": (20.0, 12.0, 16.0),
            "Thick": 2.0,
            "Mat": "Concrete",
            "Color": (86, 88, 90),
            "Doors": {"South": {"Offset": 0.0, "Width": 6.0, "Height": 8.5}},
            "Windows": {
                "West": {"Offset": 0.0, "Width": 5.0, "Height": 4.0, "SillY": 4.0},
                "East": {"Offset": 0.0, "Width": 5.0, "Height": 4.0, "SillY": 4.0},
            },
        },
        {
            "Id": "NorthShed",
            "Center": (0.0, 0.0, -82.0),
            "Size": (28.0, 12.0, 20.0),
            "Thick": 2.0,
            "Mat": "CorrodedMetal",
            "Color": (78, 84, 82),
            "Doors": {"South": {"Offset": 0.0, "Width": 7.0, "Height": 8.8}},
            "Windows": {
                "West": {"Offset": 0.0, "Width": 6.0, "Height": 3.5, "SillY": 4.5},
                "East": {"Offset": 0.0, "Width": 6.0, "Height": 3.5, "SillY": 4.5},
            },
        },
        {
            "Id": "OpsBunker",
            "Center": (44.0, 0.0, -34.0),
            "Size": (32.0, 14.0, 26.0),
            "Thick": 2.5,
            "Mat": "Concrete",
            "Color": (84, 86, 88),
            "Doors": {
                "West": {"Offset": 0.0, "Width": 6.5, "Height": 9.0},
                "South": {"Offset": 0.0, "Width": 6.5, "Height": 9.0},
            },
            "Windows": {
                "North": {"Offset": -6.0, "Width": 5.5, "Height": 3.2, "SillY": 5.5},
                "East": {"Offset": 4.0, "Width": 5.5, "Height": 3.2, "SillY": 5.5},
            },
        },
        {
            "Id": "SouthBoiler",
            "Center": (4.0, 0.0, 80.0),
            "Size": (30.0, 14.0, 22.0),
            "Thick": 2.0,
            "Mat": "Brick",
            "Color": (88, 66, 58),
            "Doors": {
                "North": {"Offset": 0.0, "Width": 6.5, "Height": 9.0},
                "East": {"Offset": 0.0, "Width": 6.5, "Height": 9.0},
            },
            "Windows": {
                "West": {"Offset": 0.0, "Width": 6.0, "Height": 3.6, "SillY": 5.2},
            },
        },
    ]

    for b in defs:
        bm, _ = make_model(buildings_folder, b["Id"])
        cx, cy, cz = b["Center"]
        w, h, d = b["Size"]
        t = b["Thick"]

        make_part(bm, "Floor", (w, 0.8, d), cframe_from_euler(cx, -0.32, cz), (62, 64, 66), "Concrete")
        make_part(bm, "Roof", (w + 2.4, 2.2, d + 2.4), cframe_from_euler(cx, h + 1.1, cz), (42, 44, 48), "Slate")
        # Roof fascia edge trim
        make_part(bm, "RoofTrim", (w + 2.8, 0.55, d + 2.8), cframe_from_euler(cx, h + 2.1, cz), (32, 36, 40), "Metal")

        for side in ("North", "South", "West", "East"):
            door = b["Doors"].get(side)
            win = b["Windows"].get(side)
            opening = door or win
            is_win = (door is None) and (win is not None)
            if side == "North":
                build_wall_with_opening(bm, "Wall_North", (cx, 0.0, cz - d * 0.5 + t * 0.5), w, h, t, True, opening, b["Color"], b["Mat"], is_win)
            elif side == "South":
                build_wall_with_opening(bm, "Wall_South", (cx, 0.0, cz + d * 0.5 - t * 0.5), w, h, t, True, opening, b["Color"], b["Mat"], is_win)
            elif side == "West":
                build_wall_with_opening(bm, "Wall_West", (cx - w * 0.5 + t * 0.5, 0.0, cz), d - t * 2, h, t, False, opening, b["Color"], b["Mat"], is_win)
            else:
                build_wall_with_opening(bm, "Wall_East", (cx + w * 0.5 - t * 0.5, 0.0, cz), d - t * 2, h, t, False, opening, b["Color"], b["Mat"], is_win)

        # Corner concrete/steel pilasters for architectural silhouette
        for sx in (-1, 1):
            for sz in (-1, 1):
                make_part(
                    bm,
                    "CornerPilaster",
                    (1.2, h, 1.2),
                    cframe_from_euler(cx + sx * (w * 0.5 + 0.1), h * 0.5, cz + sz * (d * 0.5 + 0.1)),
                    (52, 56, 60),
                    "Concrete",
                )

        # Plaque (outward facing)
        if b["Id"] == "SouthBoiler":
            plaque_cf = cframe_from_euler(cx, 9.6, cz - d * 0.5 - 0.12)
        else:
            plaque_cf = cframe_from_euler(cx, 9.6, cz + d * 0.5 + 0.12, 0.0, math.pi, 0.0)
        make_part(bm, "Plaque", (5.4, 1.4, 0.2), plaque_cf, (32, 36, 40), "Metal")

        # Interior emergency ceiling lamp
        is_guard = b["Id"] == "Guardhouse"
        lamp_col = (235, 200, 130) if is_guard else (165, 65, 55)
        lamp_item, _ = make_part(
            bm,
            "CeilingLamp",
            (3.6, 0.35, 0.9),
            cframe_from_euler(cx, h - 0.25, cz),
            lamp_col,
            "Neon",
            True,
            True,
            0.0,
            0.0,
            False,
        )
        add_point_light(
            lamp_item,
            "PointLight",
            (255, 204, 135) if is_guard else (210, 75, 55),
            1.35 if is_guard else 0.72,
            24.0,
            True,
        )

        # Building-specific furniture & realism props
        if b["Id"] == "Guardhouse":
            make_part(bm, "Desk", (7.5, 3.0, 2.8), cframe_from_euler(-21.5, 1.5, -28.0), (76, 56, 42), "WoodPlanks")
            make_part(bm, "Shelf", (4.5, 3.0, 2.5), cframe_from_euler(-31.0, 1.5, -28.0), (68, 74, 78), "Metal")
            make_part(bm, "RadioTerminal", (1.8, 1.2, 1.2), cframe_from_euler(-24.2, 3.6, -28.0, 0.0, math.pi, 0.0), (32, 36, 38), "Metal")
            make_part(bm, "Chair", (2.0, 2.2, 2.0), cframe_from_euler(-22.5, 1.1, -24.5, 0, 0.4, 0), (48, 44, 40), "Fabric")
        elif b["Id"] == "NorthShed":
            make_part(bm, "Workbench", (7.2, 3.0, 2.6), cframe_from_euler(-7.5, 1.5, -86.5), (74, 58, 44), "Wood")
            make_part(bm, "OilDrum1", (2.6, 3.4, 2.6), cframe_from_euler(10.0, 1.7, -77.5, 0, 0, math.pi * 0.5), (112, 46, 38), "CorrodedMetal", shape="Cylinder")
            make_part(bm, "Crate1", (3.2, 2.8, 3.2), cframe_from_euler(-2.0, 1.4, -87.0), (92, 74, 52), "WoodPlanks")
        elif b["Id"] == "OpsBunker":
            make_part(bm, "SupplyTable", (6.0, 3.0, 2.8), cframe_from_euler(35.5, 1.5, -41.5), (66, 70, 74), "Metal")
            make_part(bm, "RadioDesk", (7.5, 3.0, 3.0), cframe_from_euler(51.5, 1.5, -27.5), (64, 68, 72), "Metal")
            make_part(bm, "BatteryRack", (4.0, 3.0, 2.5), cframe_from_euler(34.5, 1.5, -26.5), (66, 70, 74), "Metal")
            make_part(bm, "CRTMonitor", (2.2, 1.6, 1.4), cframe_from_euler(53.2, 3.8, -27.5, 0, math.radians(-25), 0), (28, 34, 38), "Metal")
            make_part(bm, "ServerRack", (2.6, 8.2, 2.6), cframe_from_euler(55.5, 4.1, -42.5), (34, 38, 42), "Metal")
        elif b["Id"] == "SouthBoiler":
            make_part(bm, "ToolShelf", (5.5, 3.0, 2.5), cframe_from_euler(12.0, 1.5, 86.5), (68, 70, 74), "Metal")
            make_part(bm, "BoilerTank", (5.5, 6.5, 5.5), cframe_from_euler(-4.5, 3.3, 75.5, 0, 0, math.pi * 0.5), (82, 54, 44), "CorrodedMetal", shape="Cylinder")
            make_part(bm, "SteamPipe", (18.0, 0.9, 0.9), cframe_from_euler(4.0, 9.5, 76.0), (96, 72, 52), "CorrodedMetal", shape="Cylinder")

    # East Watchtower & Ground Generator Cage
    wt, _ = make_model(buildings_folder, "EastWatchtower")
    wx, _, wz = 82.0, 0.0, 14.0
    make_part(wt, "TowerDeck", (14.0, 1.5, 14.0), cframe_from_euler(wx, 16.0, wz), (72, 54, 40), "WoodPlanks")
    make_part(wt, "TowerRoof", (15.5, 2.0, 15.5), cframe_from_euler(wx, 25.5, wz), (44, 46, 50), "Slate")
    for sx in (-5.8, 5.8):
        for sz in (-5.8, 5.8):
            make_part(wt, "Pillar", (1.4, 24.5, 1.4), cframe_from_euler(wx + sx, 12.25, wz + sz), (56, 60, 64), "Metal")
    # Guardrails around lookout deck (leave west stair entry open at X=75, Z in [18..22])
    make_part(wt, "RailNorth", (13.6, 3.2, 0.4), cframe_from_euler(wx, 18.3, wz - 6.7), (58, 62, 66), "Metal")
    make_part(wt, "RailSouth", (13.6, 3.2, 0.4), cframe_from_euler(wx, 18.3, wz + 6.7), (58, 62, 66), "Metal")
    make_part(wt, "RailEast", (0.4, 3.2, 13.6), cframe_from_euler(wx + 6.7, 18.3, wz), (58, 62, 66), "Metal")
    make_part(wt, "LookoutDesk", (7.0, 3.0, 2.8), cframe_from_euler(83.5, 18.25, 11.5), (76, 58, 42), "WoodPlanks")
    wt_lamp, _ = make_part(wt, "LookoutLamp", (1.4, 0.4, 1.4), cframe_from_euler(wx, 24.3, wz), (235, 195, 125), "Neon", True, True, 0, 0, False)
    add_point_light(wt_lamp, "PointLight", (255, 200, 130), 1.4, 22.0, True)

    # Walkable Switchback Stairs (clear of SW pillar)
    for step in range(1, 11):
        y = step * 0.8
        z = 20.6 - (step - 1) * 1.4
        make_part(wt, f"StepL_{step}", (4.0, 0.8, 1.8), cframe_from_euler(68.5, y - 0.4, z), (68, 72, 76), "DiamondPlate")
    make_part(wt, "MidLanding", (8.5, 0.8, 5.0), cframe_from_euler(70.5, 8.0, 6.0), (68, 72, 76), "DiamondPlate")
    for step in range(1, 11):
        y = 8.0 + step * 0.8
        z = 7.5 + (step - 1) * 1.0
        make_part(wt, f"StepU_{step}", (4.0, 0.8, 1.6), cframe_from_euler(72.8, y - 0.4, z), (68, 72, 76), "DiamondPlate")
    make_part(wt, "EntryBridge", (3.2, 0.8, 4.2), cframe_from_euler(74.2, 16.35, 16.5), (68, 72, 76), "DiamondPlate")

    # Ground Generator Cage
    gx, gz = 76.0, 28.0
    make_part(wt, "CageFloor", (14.0, 0.6, 12.0), cframe_from_euler(gx, -0.2, gz), (62, 64, 66), "Concrete")
    make_part(wt, "CageRoof", (14.5, 2.0, 12.5), cframe_from_euler(gx, 9.8, gz), (54, 58, 60), "CorrodedMetal")
    for bx in (gx - 6.6, gx + 6.6):
        for bz in (gz - 5.6, gz + 5.6):
            make_part(wt, "CagePost", (0.8, 9.2, 0.8), cframe_from_euler(bx, 4.6, bz), (52, 56, 60), "Metal")
    make_part(wt, "CageWallNorth", (13.6, 8.8, 0.6), cframe_from_euler(gx, 4.4, gz - 5.6), (58, 62, 66), "CorrodedMetal")
    make_part(wt, "CageWallEast", (0.6, 8.8, 11.2), cframe_from_euler(gx + 6.6, 4.4, gz), (58, 62, 66), "CorrodedMetal")


def is_in_clear_zone(x: float, z: float) -> bool:
    for min_x, max_x, min_z, max_z in CLEAR_ZONES:
        if min_x <= x <= max_x and min_z <= z <= max_z:
            return True
    return False


def build_outpost_map(workspace_el: ET.Element):
    map_folder, _ = make_item(workspace_el, "Folder", "OutpostMap")

    # Base ground inside compound & West Extraction pocket
    make_part(map_folder, "CompoundGround", (232.0, 1.2, 232.0), cframe_from_euler(0.0, -0.68, 0.0), (36, 42, 32), "Ground")
    make_part(map_folder, "WestRoadGround", (44.0, 1.2, 48.0), cframe_from_euler(-124.0, -0.68, 0.0), (38, 40, 35), "Ground")

    # Roads & Curbs
    roads, _ = make_item(map_folder, "Folder", "Roads")
    make_part(roads, "MainRoadWE", (224.0, 0.24, 15.0), cframe_from_euler(-24.0, -0.02, 0.0), (32, 34, 38), "Asphalt")
    make_part(roads, "MainRoadNS", (15.0, 0.24, 148.0), cframe_from_euler(0.0, -0.01, -2.0), (32, 34, 38), "Asphalt")
    make_part(roads, "BunkerApron", (28.0, 0.24, 18.0), cframe_from_euler(22.0, -0.01, -34.0), (40, 42, 46), "Asphalt")
    make_part(roads, "WatchtowerSpur", (24.0, 0.24, 14.0), cframe_from_euler(72.0, -0.01, 20.0), (38, 40, 44), "Asphalt")

    # Dashed yellow center road lines
    for rx in range(-124, 82, 12):
        if abs(rx) > 8:
            make_part(roads, f"StripeWE_{rx}", (5.0, 0.04, 0.4), cframe_from_euler(float(rx), 0.11, 0.0), (168, 134, 48), "SmoothPlastic", True, False)
    for rz in range(-66, 66, 12):
        if abs(rz) > 8:
            make_part(roads, f"StripeNS_{rz}", (0.4, 0.04, 5.0), cframe_from_euler(0.0, 0.11, float(rz)), (168, 134, 48), "SmoothPlastic", True, False)

    # Wet glossy puddles
    puddles, _ = make_item(map_folder, "Folder", "Puddles")
    for idx, (px, py, pz) in enumerate([
        (-66.0, 0.11, 2.5),
        (-32.0, 0.11, -3.0),
        (8.0, 0.11, 4.0),
        (44.0, 0.11, -2.0),
        (-2.0, 0.11, -48.0),
        (2.0, 0.11, 44.0),
    ], start=1):
        make_part(puddles, f"Puddle_{idx}", (8.5, 0.04, 6.0), cframe_from_euler(px, py, pz, 0.0, idx * 0.6, 0.0), (22, 28, 34), "Glass", True, False, 0.35, 0.72, False)

    # Buildings
    buildings_folder, _ = make_item(map_folder, "Folder", "Buildings")
    build_buildings(buildings_folder)

    # Signpost
    sign_m, _ = make_model(map_folder, "Signpost")
    make_part(sign_m, "Post", (0.7, 9.0, 0.7), cframe_from_euler(-11.0, 4.5, -11.0), (66, 52, 38), "Wood")
    make_part(sign_m, "DirectionBoard", (4.8, 3.0, 0.4), cframe_from_euler(-11.0, 7.2, -11.0, 0.0, math.radians(45), 0.0), (32, 36, 40), "Metal")

    # Crashed Utility Truck
    truck, _ = make_model(map_folder, "CrashedTruck")
    tc = cframe_from_euler(-42.0, 0.0, 34.0, 0.0, math.radians(-24.0), 0.0)
    make_part(truck, "Chassis", (14.0, 1.8, 6.2), cframe_mul(tc, cframe_from_euler(0.0, 1.4, 0.0)), (54, 62, 56), "CorrodedMetal")
    make_part(truck, "Cab", (5.0, 4.2, 5.8), cframe_mul(tc, cframe_from_euler(4.2, 3.8, 0.0)), (58, 68, 60), "CorrodedMetal")
    make_part(truck, "Windshield", (0.25, 1.8, 5.0), cframe_mul(tc, cframe_from_euler(6.65, 4.5, 0.0)), (100, 120, 134), "Glass", True, True, 0.45, 0.35, False)
    make_part(truck, "HoodSmokeAnchor", (1.0, 1.0, 1.0), cframe_mul(tc, cframe_from_euler(6.8, 2.6, 0.0)), (40, 40, 40), "Metal", True, False, 1.0, 0.0, False)
    for wx in (-4.2, 4.2):
        for wz in (-3.1, 3.1):
            make_part(truck, "Tire", (1.2, 2.4, 2.4), cframe_mul(tc, cframe_from_euler(wx, 1.2, wz, 0.0, math.pi * 0.5, 0.0)), (22, 24, 26), "Rubber", shape="Cylinder")
    head, _ = make_part(truck, "Headlight", (0.3, 0.8, 1.2), cframe_mul(tc, cframe_from_euler(6.9, 2.1, -2.0)), (255, 224, 175), "Neon", True, True, 0, 0, False)
    add_spot_light(head, "SpotLight", (255, 224, 175), 3.2, 54.0, 55.0, "Right", True)

    # Extraction Complex
    ext_folder, _ = make_item(map_folder, "Folder", "Extraction")
    gate_m, _ = make_model(ext_folder, "Gate")
    make_part(gate_m, "PillarNorth", (4.0, 14.0, 4.0), cframe_from_euler(-106.0, 7.0, -9.5), (58, 62, 66), "Concrete")
    make_part(gate_m, "PillarSouth", (4.0, 14.0, 4.0), cframe_from_euler(-106.0, 7.0, 9.5), (58, 62, 66), "Concrete")
    make_part(gate_m, "Gantry", (4.2, 2.5, 23.0), cframe_from_euler(-106.0, 13.5, 0.0), (52, 56, 60), "Metal")
    make_part(gate_m, "BlastDoor", (1.8, 12.2, 14.2), cframe_from_euler(-106.0, 6.1, 0.0), (72, 76, 80), "DiamondPlate")
    gate_sl, _ = make_part(gate_m, "GateStatusLight", (1.2, 1.2, 1.2), cframe_from_euler(-103.8, 13.5, 0.0), (220, 45, 45), "Neon", True, True, 0, 0, False)
    add_point_light(gate_sl, "Light", (220, 45, 45), 2.0, 28.0, False)

    tower_m, _ = make_model(ext_folder, "RadioTower")
    make_part(tower_m, "Mast", (2.2, 48.0, 2.2), cframe_from_euler(-94.0, 24.0, -24.0), (72, 76, 80), "Metal")
    make_part(tower_m, "MastBase", (6.5, 2.0, 6.5), cframe_from_euler(-94.0, 1.0, -24.0), (56, 60, 64), "Concrete")
    beacon, _ = make_part(tower_m, "BeaconBulb", (1.6, 1.6, 1.6), cframe_from_euler(-94.0, 49.0, -24.0), (255, 40, 40), "Neon", True, True, 0, 0, False, "Ball")
    add_point_light(beacon, "PointLight", (255, 45, 45), 2.8, 36.0, False)

    console_m, _ = make_model(ext_folder, "Console")
    make_part(console_m, "PromptPart", (3.2, 4.4, 2.4), cframe_from_euler(-98.0, 2.2, -11.0), (54, 58, 62), "Metal")
    c_led, _ = make_part(console_m, "StatusLED", (0.8, 0.8, 0.3), cframe_from_euler(-98.0, 4.0, -9.75), (220, 45, 45), "Neon", True, True, 0, 0, False)
    add_point_light(c_led, "PointLight", (220, 45, 45), 1.4, 12.0, False)
    make_part(console_m, "StatusDisplay", (4.4, 2.2, 0.3), cframe_from_euler(-98.0, 5.6, -11.0), (24, 28, 32), "Metal")

    rescue_m, _ = make_model(ext_folder, "RescueVehicle")
    make_part(rescue_m, "APCBody", (15.0, 5.4, 7.2), cframe_from_euler(-124.0, 3.0, 0.0), (48, 56, 50), "Metal")
    for wx in (-129.0, -124.0, -119.0):
        for wz in (-3.6, 3.6):
            make_part(rescue_m, "APCTire", (1.3, 2.6, 2.6), cframe_from_euler(wx, 1.3, wz, 0.0, math.pi * 0.5, 0.0), (20, 22, 24), "Rubber", shape="Cylinder")
    apc_head, _ = make_part(rescue_m, "Headlight", (0.4, 1.0, 4.6), cframe_from_euler(-116.4, 2.5, 0.0), (255, 240, 200), "Neon", True, True, 0, 0, False)
    add_spot_light(apc_head, "SpotLight", (255, 238, 196), 3.5, 64.0, 55.0, "Right", True)
    make_part(rescue_m, "ZoneTrigger", (16.0, 10.0, 14.0), cframe_from_euler(-122.0, 3.0, 0.0), (80, 220, 120), "Neon", True, False, 1.0, 0.0, False)

    # Generators
    gens_f, _ = make_item(map_folder, "Folder", "Generators")
    for gid, gx, gz, gyaw in [
        ("GEN_1", 7.0, -84.5, -90.0),
        ("GEN_2", 52.5, -39.5, -90.0),
        ("GEN_3", 76.0, 27.5, 180.0),
        ("GEN_4", -4.0, 84.0, 90.0),
    ]:
        gm, _ = make_model(gens_f, gid)
        gcf = cframe_from_euler(gx, 0.0, gz, 0.0, math.radians(gyaw), 0.0)
        make_part(gm, "PromptPart", (5.6, 4.2, 3.6), cframe_mul(gcf, cframe_from_euler(0.0, 2.1, 0.0)), (128, 102, 42), "CorrodedMetal")
        make_part(gm, "ExhaustAnchor", (0.8, 2.2, 0.8), cframe_mul(gcf, cframe_from_euler(1.8, 5.2, 0.0)), (54, 56, 60), "Metal")
        led, _ = make_part(gm, "StatusLED", (0.7, 0.7, 0.7), cframe_mul(gcf, cframe_from_euler(0.0, 4.5, 1.4)), (220, 45, 45), "Neon", True, True, 0, 0, False, "Ball")
        add_point_light(led, "Light", (220, 45, 45), 1.3, 14.0, False)
        area, _ = make_part(gm, "AreaLightPart", (0.8, 0.8, 0.8), cframe_mul(gcf, cframe_from_euler(0.0, 7.5, 0.0)), (255, 220, 165), "Neon", True, False, 0.2, 0, False)
        add_point_light(area, "FloodLight", (255, 220, 165), 2.6, 32.0, True, False)

    # Fuses
    fuses_f, _ = make_item(map_folder, "Folder", "Fuses")
    for fid, fx, fy, fz in [
        ("FUSE_1", -20.0, 3.45, -28.0),
        ("FUSE_2", -9.0, 3.45, -86.5),
        ("FUSE_3", 35.5, 3.45, -41.5),
        ("FUSE_4", 85.0, 20.15, 11.5),
    ]:
        fm, _ = make_model(fuses_f, fid)
        fp, _ = make_part(fm, "PromptPart", (1.4, 0.7, 0.7), cframe_from_euler(fx, fy, fz), (225, 145, 45), "Neon", True, False, 0, 0, False)
        add_point_light(fp, "PointLight", (255, 175, 70), 1.0, 8.0, False)

    # Batteries
    batts_f, _ = make_item(map_folder, "Folder", "Batteries")
    for bid, bx, by, bz in [
        ("BATT_1", -31.0, 3.35, -28.0),
        ("BATT_2", -45.5, 2.8, 31.6),
        ("BATT_3", 34.5, 3.35, -26.5),
        ("BATT_4", 12.0, 3.35, 86.5),
    ]:
        bm, _ = make_model(batts_f, bid)
        bp, _ = make_part(bm, "PromptPart", (0.8, 1.0, 0.8), cframe_from_euler(bx, by, bz), (70, 195, 140), "Metal", True, False)
        add_point_light(bp, "PointLight", (85, 225, 155), 0.85, 7.0, False)

    # Clues
    clues_f, _ = make_item(map_folder, "Folder", "Clues")
    for cid, cx, cy, cz, cyaw in [
        ("CLUE_1", -23.0, 3.12, -28.0, 8.0),
        ("CLUE_2", -6.0, 3.12, -86.5, -12.0),
        ("CLUE_3", 50.0, 3.12, -27.5, 18.0),
        ("CLUE_4", 81.8, 19.87, 11.5, -6.0),
        ("CLUE_5", -44.2, 2.4, 34.1, 22.0),
    ]:
        cm, _ = make_model(clues_f, cid)
        cp, _ = make_part(cm, "PromptPart", (1.5, 0.14, 1.9), cframe_from_euler(cx, cy, cz, 0.0, math.radians(cyaw), 0.0), (222, 214, 190), "Plastic", True, False)
        add_point_light(cp, "PointLight", (225, 215, 185), 0.7, 6.0, False)

    # Lockers (hollow steel cabinets with real vent slits & non-colliding PromptPart)
    lockers_f, _ = make_item(map_folder, "Folder", "Lockers")
    for lid, lx, ly, lz, lyaw in [
        ("LOCKER_1", -32.2, 3.6, -20.5, -90.0),
        ("LOCKER_2", -10.2, 3.6, -77.5, -90.0),
        ("LOCKER_3", 41.0, 3.6, -42.6, 180.0),
        ("LOCKER_4", 15.2, 3.6, 73.5, 90.0),
    ]:
        lm, _ = make_model(lockers_f, lid)
        lcf = cframe_from_euler(lx, ly, lz, 0.0, math.radians(lyaw), 0.0)
        make_part(lm, "PromptPart", (3.2, 7.2, 2.8), lcf, (64, 72, 76), "Metal", True, False, 1.0, 0.0, False)
        lcol = (58, 66, 70)
        make_part(lm, "BasePlate", (3.2, 0.2, 2.8), cframe_mul(lcf, cframe_from_euler(0.0, -3.5, 0.0)), lcol, "Metal")
        make_part(lm, "RoofCap", (3.2, 0.2, 2.8), cframe_mul(lcf, cframe_from_euler(0.0, 3.5, 0.0)), lcol, "Metal")
        make_part(lm, "BackWall", (3.2, 7.2, 0.2), cframe_mul(lcf, cframe_from_euler(0.0, 0.0, 1.3)), lcol, "Metal")
        make_part(lm, "LeftWall", (0.2, 7.2, 2.8), cframe_mul(lcf, cframe_from_euler(-1.5, 0.0, 0.0)), lcol, "Metal")
        make_part(lm, "RightWall", (0.2, 7.2, 2.8), cframe_mul(lcf, cframe_from_euler(1.5, 0.0, 0.0)), lcol, "Metal")
        make_part(lm, "DoorLower", (2.8, 4.5, 0.16), cframe_mul(lcf, cframe_from_euler(0.0, -1.25, -1.32)), lcol, "Metal")
        make_part(lm, "DoorUpper", (2.8, 1.6, 0.16), cframe_mul(lcf, cframe_from_euler(0.0, 2.7, -1.32)), lcol, "Metal")
        make_part(lm, "LouverBar1", (2.8, 0.08, 0.14), cframe_mul(lcf, cframe_from_euler(0.0, 1.25, -1.32)), (36, 42, 46), "Metal")
        make_part(lm, "LouverBar2", (2.8, 0.08, 0.14), cframe_mul(lcf, cframe_from_euler(0.0, 1.65, -1.32)), (36, 42, 46), "Metal")
        make_part(lm, "LockerHandle", (0.2, 0.9, 0.22), cframe_mul(lcf, cframe_from_euler(1.0, 0.2, -1.44)), (120, 126, 132), "Metal")

    # 14 Streetlamps
    lamps_f, _ = make_item(map_folder, "Folder", "Streetlamps")
    for lid, sx, sz, syaw in [
        ("LAMP_1", -88, -9, 0),
        ("LAMP_2", -88, 9, 180),
        ("LAMP_3", -56, -9, 0),
        ("LAMP_4", -56, 9, 180),
        ("LAMP_5", -20, -9, 0),
        ("LAMP_6", -20, 9, 180),
        ("LAMP_7", 16, -9, 0),
        ("LAMP_8", 16, 9, 180),
        ("LAMP_9", -9, -42, 90),
        ("LAMP_10", -9, -64, 90),
        ("LAMP_11", 22, -34, 90),
        ("LAMP_12", 56, 9, 180),
        ("LAMP_13", 62, 26, 90),
        ("LAMP_14", -9, 44, 90),
    ]:
        sm, _ = make_model(lamps_f, lid)
        scf = cframe_from_euler(float(sx), 0.0, float(sz), 0.0, math.radians(syaw), 0.0)
        make_part(sm, "Plinth", (1.4, 1.2, 1.4), cframe_mul(scf, cframe_from_euler(0.0, 0.6, 0.0)), (62, 66, 70), "Concrete")
        make_part(sm, "Pole", (0.65, 16.0, 0.65), cframe_mul(scf, cframe_from_euler(0.0, 8.0, 0.0)), (48, 52, 56), "Metal")
        make_part(sm, "Arm", (0.5, 0.5, 3.8), cframe_mul(scf, cframe_from_euler(0.0, 15.8, 1.7)), (48, 52, 56), "Metal")
        bulb, _ = make_part(sm, "Bulb", (1.1, 0.4, 1.4), cframe_mul(scf, cframe_from_euler(0.0, 15.4, 3.2)), (255, 206, 145), "Neon", True, True, 0, 0, False)
        add_spot_light(bulb, "SpotLight", (255, 200, 138), 2.6, 42.0, 72.0, "Bottom", True)

    # Perimeter Chainlink / Steel Post Fence (leaving West Gate [-10..10] open!)
    fence_f, _ = make_item(map_folder, "Folder", "PerimeterFence")
    for p in range(-106, 108, 14):
        make_part(fence_f, "FenceN", (14.0, 7.5, 0.45), cframe_from_euler(float(p), 3.75, -106.0), (48, 52, 54), "CorrodedMetal")
        make_part(fence_f, "FenceS", (14.0, 7.5, 0.45), cframe_from_euler(float(p), 3.75, 106.0), (48, 52, 54), "CorrodedMetal")
        make_part(fence_f, "FenceE", (0.45, 7.5, 14.0), cframe_from_euler(106.0, 3.75, float(p)), (48, 52, 54), "CorrodedMetal")
        if abs(p) > 12:
            make_part(fence_f, "FenceW", (0.45, 7.5, 14.0), cframe_from_euler(-106.0, 3.75, float(p)), (48, 52, 54), "CorrodedMetal")

    # Pacific Northwest Pine Trees & Wet Boulders (strictly outside ClearZones)
    nature_f, _ = make_item(map_folder, "Folder", "Nature")
    rng = random.Random(4209)
    placed_trees = 0
    attempts = 0
    while placed_trees < 85 and attempts < 800:
        attempts += 1
        tx = rng.uniform(-160.0, 160.0)
        tz = rng.uniform(-160.0, 160.0)
        # Keep inside scenic compound pockets or perimeter forest, avoid fence line & clear zones
        if abs(abs(tx) - 106.0) < 5.0 or abs(abs(tz) - 106.0) < 5.0:
            continue
        if is_in_clear_zone(tx, tz):
            continue
        # Only place on flat compound or low outskirts so trees don't float
        if abs(tx) > 102.0 or abs(tz) > 102.0:
            continue
        placed_trees += 1
        tm, _ = make_model(nature_f, f"PineTree_{placed_trees}")
        scale = rng.uniform(0.85, 1.35)
        trunk_h = 16.0 * scale
        make_part(tm, "Trunk", (trunk_h, 1.5 * scale, 1.5 * scale), cframe_from_euler(tx, trunk_h * 0.5, tz, 0.0, 0.0, math.pi * 0.5), (56, 40, 30), "Wood", shape="Cylinder")
        for tier_idx, (ty_frac, rad) in enumerate([(0.42, 7.2), (0.62, 5.8), (0.82, 4.2), (0.98, 2.5)]):
            make_part(
                tm,
                f"Canopy_{tier_idx}",
                (rad * scale, 3.6 * scale, rad * scale),
                cframe_from_euler(tx, trunk_h * ty_frac + 1.5, tz, 0.0, rng.uniform(0, 3.14), 0.0),
                (26 + tier_idx * 3, 42 + tier_idx * 4, 28 + tier_idx * 2),
                "LeafyGrass",
            )

    for b_idx in range(1, 18):
        bx = rng.uniform(-98.0, 98.0)
        bz = rng.uniform(-98.0, 98.0)
        if not is_in_clear_zone(bx, bz):
            sz = rng.uniform(2.8, 5.2)
            make_part(nature_f, f"Boulder_{b_idx}", (sz * 1.2, sz * 0.75, sz), cframe_from_euler(bx, sz * 0.3, bz, rng.uniform(-0.2, 0.2), rng.uniform(0, 3.14), 0.0), (58, 62, 66), "Rock")

    # Guardhouse SpawnLocation
    make_part(map_folder, "GuardhouseSpawn", (6.0, 0.25, 6.0), cframe_from_euler(-26.0, 0.2, -23.0), (80, 80, 80), "SmoothPlastic", True, False, 1.0, 0.0, False, "Block", "SpawnLocation")


def add_script_item(parent: ET.Element, file_path: Path):
    name = file_path.name
    if name.endswith(".server.luau"):
        cls = "Script"
        inst_name = name[: -len(".server.luau")]
    elif name.endswith(".client.luau"):
        cls = "LocalScript"
        inst_name = name[: -len(".client.luau")]
    elif name.endswith(".luau"):
        cls = "ModuleScript"
        inst_name = name[: -len(".luau")]
    else:
        return

    src = file_path.read_text(encoding="utf-8")
    _, props = make_item(parent, cls, inst_name)
    # Safeguard CDATA end sequence if present
    safe_src = src.replace("]]>", "]]]]><![CDATA[>")
    el = ET.SubElement(props, "ProtectedString", {"name": "Source"})
    el.text = safe_src
    stats["scripts"] += 1


def build_place():
    root = ET.Element(
        "roblox",
        {
            "xmlns:xmime": "http://www.w3.org/2005/05/xmlmime",
            "xmlns:xsi": "http://www.w3.org/2001/XMLSchema-instance",
            "xsi:noNamespaceSchemaLocation": "http://www.roblox.com/roblox.xsd",
            "version": "4",
        },
    )
    ext1 = ET.SubElement(root, "External")
    ext1.text = "null"
    ext2 = ET.SubElement(root, "External")
    ext2.text = "nil"

    # 1. Workspace
    cam_ref = next_ref()
    ws_item, ws_props = make_item(root, "Workspace", "Workspace")
    add_prop(ws_props, "Ref", "CurrentCamera", cam_ref)
    add_prop(ws_props, "bool", "FilteringEnabled", "true")
    add_prop(ws_props, "float", "Gravity", "196.2")

    _, cam_props = make_item(ws_item, "Camera", "Camera", cam_ref)
    add_cframe(cam_props, "CFrame", cframe_look_at((-72.0, 19.0, 26.0), (-28.0, 8.0, -12.0)))
    add_prop(cam_props, "token", "CameraType", "0")
    add_prop(cam_props, "float", "FieldOfView", "68")

    terrain_item, terrain_props = make_item(ws_item, "Terrain", "Terrain")
    add_prop(terrain_props, "bool", "Decoration", "true")
    _, clouds_props = make_item(terrain_item, "Clouds", "Clouds")
    add_prop(clouds_props, "float", "Cover", "0.84")
    add_prop(clouds_props, "float", "Density", "0.78")
    add_color3(clouds_props, "Color", 38, 44, 54)

    build_outpost_map(ws_item)

    # 2. MaterialService
    _, ms_props = make_item(root, "MaterialService", "MaterialService")
    add_prop(ms_props, "bool", "Use2022Materials", "true")

    # 3. Lighting (Unified Realistic + Storm Atmosphere + Post-Processing)
    light_item, l_props = make_item(root, "Lighting", "Lighting")
    add_prop(l_props, "token", "Technology", "4")
    add_prop(l_props, "token", "LightingStyle", str(LIGHTING_STYLE_REALISTIC))
    add_prop(l_props, "bool", "PrioritizeLightingQuality", "true")
    add_prop(l_props, "bool", "GlobalShadows", "true")
    add_prop(l_props, "float", "ShadowSoftness", "0.28")
    add_prop(l_props, "float", "ClockTime", "22.85")
    add_prop(l_props, "float", "Brightness", "0.35")
    add_prop(l_props, "float", "EnvironmentDiffuseScale", "0.85")
    add_prop(l_props, "float", "EnvironmentSpecularScale", "1")
    add_prop(l_props, "float", "ExposureCompensation", "-0.2")
    add_color3(l_props, "Ambient", 16, 20, 26)
    add_color3(l_props, "OutdoorAmbient", 24, 30, 38)
    add_color3(l_props, "ColorShift_Top", 38, 48, 66)
    add_color3(l_props, "ColorShift_Bottom", 12, 16, 20)

    _, atmo_p = make_item(light_item, "Atmosphere", "StormAtmosphere")
    add_prop(atmo_p, "float", "Density", "0.48")
    add_prop(atmo_p, "float", "Offset", "0.12")
    add_color3(atmo_p, "Color", 36, 44, 54)
    add_color3(atmo_p, "Decay", 20, 25, 32)
    add_prop(atmo_p, "float", "Glare", "0.18")
    add_prop(atmo_p, "float", "Haze", "2.6")

    _, sky_p = make_item(light_item, "Sky", "StormSky")
    add_prop(sky_p, "bool", "CelestialBodiesShown", "true")
    add_prop(sky_p, "float", "MoonAngularSize", "14")
    add_prop(sky_p, "int", "StarCount", "1200")

    _, bloom_p = make_item(light_item, "BloomEffect", "CinematicBloom")
    add_prop(bloom_p, "bool", "Enabled", "true")
    add_prop(bloom_p, "float", "Intensity", "0.65")
    add_prop(bloom_p, "float", "Size", "26")
    add_prop(bloom_p, "float", "Threshold", "1.05")

    _, cc_p = make_item(light_item, "ColorCorrectionEffect", "HorrorGrading")
    add_prop(cc_p, "bool", "Enabled", "true")
    add_prop(cc_p, "float", "Brightness", "-0.04")
    add_prop(cc_p, "float", "Contrast", "0.16")
    add_prop(cc_p, "float", "Saturation", "-0.28")
    add_color3(cc_p, "TintColor", 228, 236, 248)

    _, dof_p = make_item(light_item, "DepthOfFieldEffect", "CinematicDOF")
    add_prop(dof_p, "bool", "Enabled", "true")
    add_prop(dof_p, "float", "FarIntensity", "0.24")
    add_prop(dof_p, "float", "FocusDistance", "24")
    add_prop(dof_p, "float", "InFocusRadius", "30")
    add_prop(dof_p, "float", "NearIntensity", "0.08")

    _, blur_p = make_item(light_item, "BlurEffect", "TensionBlur")
    add_prop(blur_p, "bool", "Enabled", "true")
    add_prop(blur_p, "float", "Size", "0")

    # 4. SoundService
    _, ss_props = make_item(root, "SoundService", "SoundService")
    add_prop(ss_props, "token", "AmbientReverb", str(REVERB_FOREST))

    # 5. ReplicatedStorage (Modules + Remotes)
    rs_item, _ = make_item(root, "ReplicatedStorage", "ReplicatedStorage")
    mods_item, _ = make_item(rs_item, "Folder", "Modules")
    for fp in sorted((SRC_DIR / "shared").glob("*.luau")):
        add_script_item(mods_item, fp)

    rems_item, _ = make_item(rs_item, "Folder", "Remotes")
    for rname in REMOTE_NAMES:
        make_item(rems_item, "RemoteEvent", rname)

    # 6. ServerScriptService
    sss_item, _ = make_item(root, "ServerScriptService", "ServerScriptService")
    for fp in sorted((SRC_DIR / "server").glob("*.luau")):
        add_script_item(sss_item, fp)

    # 7. StarterPlayer
    sp_item, sp_props = make_item(root, "StarterPlayer", "StarterPlayer")
    add_prop(sp_props, "token", "CameraMode", str(CAMERA_MODE_LOCK_FIRST_PERSON))
    add_prop(sp_props, "float", "CameraMinZoomDistance", "0.5")
    add_prop(sp_props, "float", "CameraMaxZoomDistance", "0.5")
    add_prop(sp_props, "bool", "EnableMouseLockOption", "false")
    add_prop(sp_props, "float", "CharacterWalkSpeed", "11")
    add_prop(sp_props, "bool", "CharacterUseJumpPower", "true")
    add_prop(sp_props, "float", "CharacterJumpPower", "32")

    sps_item, _ = make_item(sp_item, "StarterPlayerScripts", "StarterPlayerScripts")
    for fp in sorted((SRC_DIR / "client").glob("*.luau")):
        add_script_item(sps_item, fp)

    scs_item, _ = make_item(sp_item, "StarterCharacterScripts", "StarterCharacterScripts")
    for fp in sorted((SRC_DIR / "character").glob("*.luau")):
        add_script_item(scs_item, fp)

    # Serialize XML with genuine CDATA blocks for ProtectedString
    raw_xml = ET.tostring(root, encoding="unicode")
    # Convert escaped ProtectedString text back into real CDATA sections safely
    # Build via clean ElementTree walk or post-process: ElementTree escapes < & > inside element text,
    # so let's serialize ProtectedString bodies cleanly by replacing them with exact CDATA blocks!
    out_tree = ET.ElementTree(root)
    ET.indent(out_tree, space="  ")
    pretty_xml = ET.tostring(root, encoding="unicode")

    # Replace escaped ProtectedString contents cleanly using the exact source strings from disk
    # Wait: let's do exact regex-free tag reconstruction for ProtectedString elements so no escaping issues happen!
    # We'll put unique sentinel placeholders in ProtectedString during ElementTree serialization, then swap in <![CDATA[...]]>
    return pretty_xml


def write_rbxlx():
    # Use unique sentinel tokens inside ProtectedString during ET serialization so CDATA stays 100% raw & verbatim
    cdata_map: Dict[str, str] = {}

    orig_add_script_item = add_script_item

    def add_script_with_sentinel(parent: ET.Element, file_path: Path):
        name = file_path.name
        if name.endswith(".server.luau"):
            cls = "Script"
            inst_name = name[: -len(".server.luau")]
        elif name.endswith(".client.luau"):
            cls = "LocalScript"
            inst_name = name[: -len(".client.luau")]
        elif name.endswith(".luau"):
            cls = "ModuleScript"
            inst_name = name[: -len(".luau")]
        else:
            return
        src = file_path.read_text(encoding="utf-8").replace("]]>", "]]]]><![CDATA[>")
        sentinel = f"__CDATA_SENTINEL_{uuid.uuid4().hex}__"
        cdata_map[sentinel] = f"<![CDATA[{src}]]>"
        _, props = make_item(parent, cls, inst_name)
        el = ET.SubElement(props, "ProtectedString", {"name": "Source"})
        el.text = sentinel
        stats["scripts"] += 1

    globals()["add_script_item"] = add_script_with_sentinel
    try:
        xml_text = build_place()
    finally:
        globals()["add_script_item"] = orig_add_script_item

    for sentinel, cdata_block in cdata_map.items():
        xml_text = xml_text.replace(sentinel, cdata_block, 1)

    OUT_PATH.write_text(xml_text, encoding="utf-8")
    print(
        f"Generated {OUT_PATH} ({OUT_PATH.stat().st_size:,} bytes): "
        f"{stats['parts']} parts, {stats['models']} models, "
        f"{stats['lights']} lights, {stats['scripts']} scripts."
    )


if __name__ == "__main__":
    write_rbxlx()
