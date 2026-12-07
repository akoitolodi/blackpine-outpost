#!/usr/bin/env python3
"""
publish_roblox.py
Publishes BlackpineOutpost.rbxlx to a Roblox experience using the Open Cloud Place Publishing API.

Requires ROBLOX_API_KEY in the environment (Open Cloud key with `universe-places:write`).
Usage:
    python3 tools/publish_roblox.py --universe-id <UNIVERSE_ID> --place-id <PLACE_ID>
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
DEFAULT_PLACE_FILE = ROOT_DIR / "BlackpineOutpost.rbxlx"


def publish_place(universe_id: str, place_id: str, place_file: Path, version_type: str = "Published") -> int:
    api_key = os.environ.get("ROBLOX_API_KEY", "").strip()
    if not api_key:
        print("Error: ROBLOX_API_KEY environment variable is not set.", file=sys.stderr)
        return 1

    if not place_file.exists():
        print(f"Error: Place file not found: {place_file}", file=sys.stderr)
        return 1

    data = place_file.read_bytes()
    content_type = "application/xml" if place_file.suffix.lower() == ".rbxlx" else "application/octet-stream"
    url = f"https://apis.roblox.com/universes/v1/{universe_id}/places/{place_id}/versions?versionType={version_type}"

    req = urllib.request.Request(
        url,
        data=data,
        method="POST",
        headers={
            "x-api-key": api_key,
            "Content-Type": content_type,
        },
    )

    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            body = resp.read().decode("utf-8", errors="replace")
            try:
                parsed = json.loads(body)
                version_num = parsed.get("versionNumber", "unknown")
            except json.JSONDecodeError:
                version_num = body
            print(f"Successfully published {place_file.name} -> version {version_num}")
            print(f"Play URL: https://www.roblox.com/games/{place_id}")
            return 0
    except urllib.error.HTTPError as err:
        err_body = err.read().decode("utf-8", errors="replace")
        print(f"HTTP {err.code} publishing to Roblox Open Cloud: {err_body}", file=sys.stderr)
        return 1
    except urllib.error.URLError as err:
        print(f"Network error connecting to apis.roblox.com: {err.reason}", file=sys.stderr)
        return 1


def main() -> int:
    parser = argparse.ArgumentParser(description="Publish BlackpineOutpost.rbxlx via Roblox Open Cloud.")
    parser.add_argument("--universe-id", required=True, help="Roblox Universe ID (Experience ID)")
    parser.add_argument("--place-id", required=True, help="Roblox Place ID")
    parser.add_argument("--file", default=str(DEFAULT_PLACE_FILE), help="Path to .rbxlx or .rbxl file")
    parser.add_argument("--version-type", default="Published", choices=["Published", "Saved"], help="Publish live or save draft")
    args = parser.parse_args()

    return publish_place(args.universe_id, args.place_id, Path(args.file), args.version_type)


if __name__ == "__main__":
    sys.exit(main())
