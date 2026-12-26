# SleepSplice (`somnium`)

A portrait **9:16 (270×480)** pixel-noir analog cassette repair game built with **Godot 4**.

You run a late-night repair shop for tangled dreams. Every visitor who steps through your door is a subconscious projection of someone asleep in their bed—carrying fractured memories on magnetic tape. Inspect the reel, splice the damage through tactile analog mini-games, earn **Sleep Tokens (JTN)**, build **Trust**, and expand your basement workbench into a neon-lit Night Dream Clinic.

---

## Screenshots

| Top-Down Street Hub | Late-Night Workshop | Analog Mini-Games |
| :---: | :---: | :---: |
| ![Street Hub](docs/screenshots/street_hub.png) | ![Workshop](docs/screenshots/workshop.png) | ![Mini-Game](docs/screenshots/minigame.png) |

---

## Key Features

* **12 Modular Analog Mini-Games:** Built on a decoupled `BaseMinigame` + `MinigameRegistry` architecture (`splice_wires`, `precision_cut`, `wave_sync`, `pencil_rewind`, `head_clean`, `memory_tones`, `pressure_seal`, `voltage_balance`, `micro_solder`, `gear_align`, `rem_pulse`, `static_patch`).
* **Subconscious Case Loop & Auras:** 8 distinct subconscious visitors across 4 mood-reactive aura palettes (`midnight_blue`, `violet_haze`, `crimson_alert`, `amber_fog`) with dynamic Night 3+ pooling and multi-stage repair chains.
* **3-Tier Top-Down Street Hub:** Expand your shop visually and mechanically across 3 tiers (4 → 5 → 6 nightly visitors) with live exterior/interior upgrades such as the Neon Sign, Warm Awning, and Roof REM Antenna.
* **Economy, Trust & Persistent Progression:** Manage Sleep Tokens (`JTN`), Trust (`0–100`), Technician Rank/XP, consumable supplies, Trust-locked equipment, and persistent JSON saves (`user://sleepsplice_save.json`).
* **Neon-Noir Atmosphere & Procedural Audio:** Nearest-neighbor pixel grid, animated window rain, subtle CRT scanlines, micro-shake and spark juice FX, seamless procedurally generated rain & lo-fi synth ambience (`tools/generate_sfx.py`), and a persistent Settings menu.

---

## Tech Stack & Architecture

* **Engine:** Godot 4 (GDScript, Compatibility renderer)
* **Rendering:** Native `270×480` portrait viewport, Nearest-neighbor filtering, custom `somnium_pixel.fnt` bitmap font, extended Neon-Noir pixel palette
* **Localization:** CSV-backed Turkish (`game/locales/tr.csv`) localization with glyph-validated font coverage
* **Tooling:** Python static validation suites (`tools/validate_phase*.py`) and procedural WAV audio generator (`tools/generate_sfx.py`)

---

## Running Locally

1. Clone the repository:
   ```bash
   git clone [https://github.com/hasanuzumcu/somnium.git](https://github.com/hasanuzumcu/somnium.git)
   ```
2. Open **Godot 4** and import `game/project.godot`.
3. Press **Play (`F5` / `Cmd + B`)** to launch the game.

---

## Version History

* **`v1.0.0`** — Complete core loop: 12 modular mini-games, 8 subconscious cases, Sleep Token & Trust economy, 3-tier Street Hub expansion, Neon-Noir visual overhaul, procedural ambience, and persistent settings.