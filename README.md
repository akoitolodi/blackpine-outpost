# Blackpine Outpost

**Blackpine Outpost** is a complete, playable first-person atmospheric survival-horror Roblox experience with realistic Unified Lighting, dynamic Pacific Northwest storm weather, sculpted ravine terrain, 3D tactical flashlight viewmodel, material-aware audio, mobile touch controls, and a 5-state stalking AI (**The Hollow Warden**).

## Quick Start (Roblox Studio)

1. Open **`BlackpineOutpost.rbxlx`** directly in **Roblox Studio** (`File -> Open from File...`).
2. Press **Play (F5)** or **Play Here** — no external plugins or asset downloads required.
   - Note: For maximum realism in Studio viewport, ensure Studio **Rendering Quality Level** is set to **Level 21 / Automatic** (`File -> Studio Settings -> Rendering -> Edit Quality Level`).

## Publishing Directly via Roblox Open Cloud (No Laptop / CLI)

You can push `BlackpineOutpost.rbxlx` straight to an experience on your Roblox account using an Open Cloud API key (`universe-places:write`):

```bash
export ROBLOX_API_KEY="your-api-key"
python3 tools/publish_roblox.py --universe-id <UNIVERSE_ID> --place-id <PLACE_ID>
```

Once published, open the **Roblox** app on iOS/Android or desktop and tap **Play**.

## Using with Rojo (Optional)

If you prefer editing `.luau` files externally and syncing into Studio:

```bash
rojo serve default.project.json
# or build a fresh place file:
rojo build default.project.json -o BlackpineOutpost.rbxl
```

When synced into an empty place via Rojo, `Bootstrap.server.luau` automatically enforces Unified Realistic Lighting, generates `ReplicatedStorage.Remotes`, sculpts the Pacific Northwest ravine terrain (`TerrainBuilder.luau`), and constructs `OutpostMap` (`WorldBuilder.luau`).

To regenerate and validate the pre-built XML place file after editing `src/`:

```bash
python3 tools/build_rbxlx.py
python3 tools/validate_project.py
```

## Controls (Desktop & Mobile)

### Desktop (Keyboard & Mouse)

| Key / Input | Action |
| :--- | :--- |
| `W / A / S / D` | Move |
| `Left Shift` | Sprint (drains Stamina, louder footsteps) |
| `C` / `Left Ctrl` | Toggle Crouch (quieter, reduces creature detection range) |
| `F` / `Left Click` | Toggle Tactical Flashlight (long beam attracts creature) |
| `E` | Pick up Fuses & Batteries, Read Field Notes, Power Generators, Hide / Exit Lockers, Activate Extraction Console |
| `H` / `Tab` | Toggle Field Controls Overlay |

### Mobile / Touch (Phone & Tablet)

- **Left Thumbstick**: Move around the compound
- **Drag Screen**: Look around (and peek left/right/up/down while hiding inside a Locker)
- **`LIGHT` / `SPRINT` / `CROUCH` Buttons** (bottom-right): Toggle tactical flashlight, sprint, and stealth crouch
- **On-Screen Interaction Prompts / `EXIT LOCKER` Button**: Tap prompts near items, generators, clues, lockers, or the extraction console to interact

## Mission Objectives & Survival Tips

1. **Locate 4 Main Fuses** across the Guardhouse, North Maintenance Shed, Central Ops Bunker, and East Watchtower.
2. **Restore all 4 Diesel Generators** — each unit powers floodlights that illuminate the yard, but ignition noise draws The Hollow Warden.
3. **Break Line of Sight Before Hiding** — steel lockers keep you safe unless The Hollow Warden watches you step inside from nearby (`<= 24` studs). Move your mouse or drag on touch inside a locker to peek through the vent slits.
4. **Survive the 45-Second Blast Gate Lift** — once all 4 generators are active, pull the West Extraction Console override and evade the creature until the green strobes turn on, then sprint outside to the Armored Rescue Vehicle.

## Customizing Audio (`SoundCatalog.luau`)

All sound effects ship pre-shaped from Roblox's built-in `rbxasset://sounds/` library via DSP `SoundEffect` chains so there are zero missing/private asset permission errors. To drop in custom Creator Store Audio IDs later, edit `CustomOverrides` in `src/shared/SoundCatalog.luau` (e.g., `RainLoop = "rbxassetid://123456789"`).
