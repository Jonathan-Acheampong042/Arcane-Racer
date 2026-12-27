# Arcane Racer — Step 2 (Theme, Menu & Live 3D Canyon Showcase)

Builds cleanly on top of Step 1 (`arcane-racer-v2`) with zero legacy assets.

## How to Open
1. Extract into a fresh folder (or overwrite `arcane-racer-v2`).
2. Open **Godot 4.8** -> **Import** `project.godot` -> press **F5**.
3. You should land straight inside the **horizontal tabbed Main Menu** over a live **3D Grand Canyon turntable showcase**.

## What's New in Step 2
- **`themes/arcane_theme.gd`** — Reusable obsidian-glass theme with chamfered rune corners (`corner_detail = 1`) and kinetic skews.
- **`autoload/ui_sound.gd`** — Zero-asset procedural arcane UI synth routed through the `SFX` bus (so the Audio sliders already work!).
- **`shaders/terrain/canyon_sand.gdshader`** — Procedural noise sand & strata, rock crack normal perturbation, roughness split, and crevice AO.
- **`shaders/vehicle/arcane_car_body.gdshader`** — Chrome vs. rust roughness mask + Fresnel rim light.
- **`shaders/vfx/banner_sss.gdshader`** — Wind-animated fabric flags with backlit subsurface scattering (`BACKLIGHT`).
- **`scenes/garage/canyon_backdrop.tscn` + `.gd`** — Live ACES Filmic tone mapping, Volumetric Fog, Emissive Bloom, SSAO, soft directional shadows, floating diegetic Spell Orb, Right Stick / mouse orbit in `GARAGE`, and smooth camera choreography per tab.
- **`scenes/menus/main_menu.tscn` + `.gd`** — Full **L1 / R1** tabbed menu: `PLAY`, `GARAGE`, `GRIMOIRE`, `CODEX` (try cheat codes: `SUNSTORM`, `GOLDCHROME`, `PURE`, `LOWGRAV`), and `SETTINGS` (Controls, Assists + live Essence Bonus %, HUD w/ Moving Backgrounds toggle, Video w/ live Preset + Volumetric Fog + FOV, Audio).
- **`scenes/boot/controller_test.tscn`** — Still accessible right from `PLAY -> DS4Windows Diagnostic` or `SETTINGS -> Controls`.

## Test Checklist (Report Back Before Step 3!)
1. Press **L1 / R1** on your PS4 controller — confirm tabs switch smoothly AND the 3D camera glides to a new angle for each tab.
2. In **GARAGE**, click paint swatches (especially **Canyon Rust** vs **Chrome Mirage**) and tilt the **Right Stick** (or drag mouse) to orbit around the car.
3. In **GRIMOIRE**, click a **Pilot Relic** and confirm the glowing floating orb behind the car changes color.
4. In **CODEX**, type **`SUNSTORM`** and hit Enter — confirm the dust storm sunlight intensifies.
5. In **SETTINGS -> Video**, check the **FPS** readout (top-right pill) under **Performance** vs **Balanced** vs **Quality** on your Intel Core Ultra 5 laptop, and test **Moving 3D Backgrounds** toggle in **HUD**.
