# Arcane Racer — Clean Godot 4.8 Foundation (Step 1)

Built completely from scratch with **zero legacy assets or settings** from the old prototype.

## Quick Setup
1. Extract this ZIP somewhere clean (e.g. `C:\Users\jacheampong042\Documents\arcane-racer-v2`).
2. Open **Godot 4.8** Project Manager -> click **Import** -> browse to `arcane-racer-v2/project.godot` -> **Import & Edit**.
3. Press **F5** to launch the **Step 1 DS4Windows & Settings Diagnostic**.

## DS4Windows Checklist (PS4 DualShock 4)
1. **Virtual Output:** Set your DS4Windows profile output to **Xbox 360** so Windows + Godot 4.8 deliver full native rumble (`Input.start_joy_vibration`).
2. **Prevent Double Input:** Inside DS4Windows Settings, check **Hide DS4 Controller** (or use **HidHide**). If both raw DualShock 4 and virtual Xbox 360 show up, this diagnostic will automatically flash an amber **DOUBLE-INPUT WARNING**.
3. **PlayStation Glyphs:** Notice the **Button Glyphs** selector defaults to **PlayStation** (`✕ ○ □ △ L1 R1 L2 R2`) even while DS4Windows emulates an Xbox 360 pad.
4. **Rumble Check:** Click **Curb / Drift / Spell / Boost / Crash** inside the diagnostic. If you feel nothing, open your DS4Windows profile -> **Other** tab -> confirm **Enable Vibration** is turned on / Rumble Boost >= 100%.

## What Is Included in Step 1
- `project.godot` — Clean Godot 4.8 config (**Forward+** for ACES, Volumetric Fog & Bloom; **Jolt Physics**; **Multi-Bounce Occlusion** + **Contact Shadows** enabled; `ignore_joypad_on_unfocused_application=false` during testing).
- `default_bus_layout.tres` — Pre-wired `Master`, `Music`, `SFX`, and `Ambience` audio buses.
- `autoload/game_settings.gd` — Persistent `ConfigFile` (`user://arcane_racer_settings.cfg`) covering Controls, Assists (+live Essence Bonus % up to +125%), HUD/Accessibility, Video presets (Intel Core Ultra 5 friendly), and Audio buses.
- `autoload/input_helper.gd` — Analog stick deadzone + Forza-style linearity curves, `L2`/`R2` trigger deadzones, DS4Windows double-input detector, prioritized rumble arbiter, and dynamic PlayStation/Xbox/Keyboard glyphs.
- `scenes/boot/controller_test.tscn` + `.gd` — Interactive live diagnostic screen.

## Ready for Step 2?
Once you confirm your PS4 stick, `L2`/`R2` triggers, buttons, and rumble all react cleanly in Step 1, tell me what passed (or any weirdness) and we'll build **Step 2: Arcane Theme & Forza-Style Tabbed Main Menu over a Live 3D Canyon/Garage Scene**.
