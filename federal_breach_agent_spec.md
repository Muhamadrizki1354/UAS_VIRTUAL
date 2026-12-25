# FEDERAL BREACH — GODOT 3D FPP AGENT SPEC

Target: Godot 4.x (3D FPP). Build **STRICTLY STEP-BY-STEP** (1 phase per turn). Do NOT generate all scenes/scripts at once.

## AGENT RULES (TOKEN & QUALITY CONTROL)
1. **One phase per response:** Output only the files/steps for the active phase; wait for user confirmation before next phase.
2. **Reuse & keep small:** Use `CSGBox3D`/placeholder meshes first, swap to assets in Phase 6. No multi-level open world, no complex NPC dialogue trees, no crafting.
3. **DO NOT REGENERATE EXISTING ASSETS:** If an asset (3D model, texture, audio, or placeholder scene/material) already exists in the project folder, **reuse it as-is**—do NOT overwrite, recreate, or regenerate it unless explicitly asked by the user.
4. **Mouse & Pause safety:** `MOUSE_MODE_CAPTURED` only in active gameplay; `MOUSE_MODE_VISIBLE` on Menu, Pause, Victory, Game Over. `get_tree().paused = true` on Pause.
5. **Slide compliance:** Texture/Background, Player (HP/heal/M4/Grenade), Enemies+Boss, Score (target 1000, +50/kill), >=3 buttons (Play, Tutorial, Exit + Pause), Backsound + SFX.

## GAME RULES (WIN, LOSE & MECHANICS)
* **Player Role:** FBI Agent infiltrating a mafia base camp to gather intel, eliminate guards & the Mafia Boss, plant C4, and destroy the base.
* **Win Condition (`VICTORY`):** Complete all 5 stages -> plant bomb -> move outside `safe_radius` -> press `[X]` to detonate.
* **Lose Condition (`GAME_OVER`):** Player `hp <= 0` (or optional evacuation timer runs out before leaving `safe_radius`).
* **Combat & Healing:**
  * M4 (`Left Click`): Hitscan `RayCast3D`, reload `[R]`.
  * Grenade (`[G]`): Throw `RigidBody3D`, explodes after timer with AoE damage (starts with `3`).
  * Medkit (`[H]`): Restores `+45 HP` (max `100`, starts with `3`). Show HUD prompt when `hp <= 35`.
* **Scoring & Gates:**
  * Regular enemy kill = `+50` score. Target = `1000` to unlock the Boss Gate.
  * Interrogation = `+50` (optional bonus). Need `clues_found >= 2` to advance from Stage 1.
  * Boss kill = unlocks `PlantZone` (+optional bonus score).
* **Safety Rule:** `[X]` Detonate is **locked** while `dist(player, bomb) <= safe_radius` so the player cannot accidentally self-destruct inside the base.

## GAMEPLAY FLOW (HIGH-LEVEL)
```
[MAIN MENU] (Play / Tutorial / Exit)
     |
     v  (Click Play -> Capture Mouse)
[BRIEFING] (Short FBI radio cue, auto/skip)
     |
     v
[STAGE 1: INTERROGATE]  --> Defeat/approach 2 informants -> Press [E] -> clues_found == 2
     |
     v
[STAGE 2: ASSAULT]      --> Clear base with M4 & Grenade -> Reach score >= 1000 -> Boss Gate opens
     |
     v
[STAGE 3: BOSS FIGHT]   --> Defeat Mafia Boss -> boss_defeated = true -> PlantZone active
     |
     v
[STAGE 4: PLANT BOMB]   --> Enter center PlantZone -> Press [E] -> Bomb3D spawns (beeps + red light)
     |
     v
[STAGE 5: EVACUATE]     --> Run outside safe_radius -> Press [X] -> Explosion + Camera Shake
     |
     v
[VICTORY] (Case Closed, Final Score, Restart / Main Menu)

* Any active stage with hp <= 0 (or evac timer == 0) -> [GAME OVER] (Retry / Main Menu)
* [ESC] or Pause Button in any active stage -> [PAUSED] (Mouse VISIBLE)
```

## CORE STATS & STATE MACHINE
* States: `MAIN_MENU`, `BRIEFING`, `STAGE_1_INTERROGATE`, `STAGE_2_ASSAULT`, `STAGE_3_BOSS`, `STAGE_4_PLANT`, `STAGE_5_EVACUATE`, `VICTORY`, `GAME_OVER`.
* Vars: `hp=100` (`max_hp=100`), `medkits=3` (`+45 HP` via `H`, prompt at `hp<=35`), `ammo_m4`, `grenades=3` (throw `G`), `score=0` (target `1000`, `+50`/kill), `clues_found` (`0..2`), `boss_defeated=false`, `bomb_planted=false`, `outside_safe=false`.

## STAGE DETAILS (IN-GAME)
1. **Menu & Briefing:** `MainMenu.tscn` (Play, Tutorial panel, Exit). Play -> `BRIEFING` (short FBI radio line) -> Stage 1.
2. **Stage 1 — Interrogate:** 2 informants/guards with `Area3D`. `[E]` -> SFX + 2-line intel popup + `clues_found += 1` (optional +50). Gate: `clues_found >= 2`.
3. **Stage 2 — Assault:** M4 (`RayCast3D` hitscan) + Grenade (`RigidBody3D` + timer + AoE). Reach `score >= 1000` (est. 20 kills x 50, minus any clue bonuses). Unlock boss gate.
4. **Stage 3 — Boss:** 1 Mafia Boss (`max_hp` high, distinct scale/material, HUD bar, burst fire). On death: `boss_defeated = true` (+bonus score). Enable `PlantZone`.
5. **Stage 4 — Plant:** Enter center `PlantZone` (`Area3D`), `[E]` spawns `Bomb3D` at `BombAnchor` + blinking `OmniLight3D` + beep SFX.
6. **Stage 5 — Evacuate & Detonate:** `dist(player, bomb) > safe_radius` sets `outside_safe=true`. Locked until outside; `[X]` triggers explosion, camera shake, SFX -> `VICTORY`.

## CHARACTER & ASSET SPEC (REUSE — DO NOT REGENERATE)
> **Penting:** Jika aset di bawah ini **sudah jadi / sudah ada di folder proyek**, agent **DILARANG men-generate ulang, menimpa, atau membuat duplikatnya**. Langsung gunakan ulang aset yang tersedia.

### Characters (3D)
* **Player (FBI Agent — FPP):** Viewmodel tangan/M4 + grenade saja (tanpa body mesh penuh agar tidak clipping kamera).
* **Mafia Guard (Regular Enemy):** 1 mesh low-poly + animasi dasar (`idle`, `walk`, `hit`, `death`).
* **Informant / Letnan (Interrogation):** Reuse mesh Mafia Guard dengan aksen/outline/material beda + state `stunned/surrendered`.
* **Mafia Boss:** Reuse atau mesh berbeda, skala `1.25–1.4x`, material kontras + HUD HP bar khusus.

### Environment, Props & Audio
* **3D Models:** Low-poly building/compound (lantai, dinding, pintu ruang bos, cover balok/meja), M4 viewmodel, grenade, `Bomb3D` (C4 + `OmniLight3D` merah kedip), medkit & ammo pickup. (Sumber cepat: Kenney.nl, Quaternius, Sketchfab CC0/CC-BY).
* **Textures/Sky:** Brick/concrete/wood PBR textures + `WorldEnvironment` sky/fog.
* **Audio (`.ogg`/`.wav`):** Backsound (tense/tactical loop), M4 shot/reload, grenade throw/explosion, hitmarker, radio/interrogate beep, heal, bomb tick, victory/defeat. (Sumber cepat: Freesound, Pixabay Audio).
* **UI:** Crosshair, HP/ammo/medkit/score icons, tutorial controls card.
* **Fallback Zero-Download (Phase 1–2):** Gunakan `CSGBox3D` / `StandardMaterial3D` prosedural dan placeholder audio bila aset final belum tersedia.

## STEP-BY-STEP BUILD PLAN (DO IN ORDER)
* **Phase 1 — Skeleton & State:** `Autoload/GameManager.gd`, `MainMenu.tscn` (Play/Tutorial/Exit), `Main.tscn` blockout + `WorldEnvironment` + `AudioStreamPlayer`.
* **Phase 2 — FPP Player & Combat:** `Player.tscn` (WASD, `Head`/`Camera3D`, `RayCast3D` M4, `H` heal, `G` grenade `RigidBody3D` + AoE).
* **Phase 3 — Enemies, Score & Boss:** `Enemy.tscn` (+50 score, `hp<=0` cleanup), `Boss.tscn` (HP bar, burst attack), wave spawner up to 1000.
* **Phase 4 — Interrogation & Gate:** 2 `InterrogateZone` targets, `[E]` prompt, intel HUD, gate unlock.
* **Phase 5 — Plant, Evac, Detonate & HUD:** `PlantZone`, `Bomb3D`, distance check, `[X]` explosion, Pause/Victory/GameOver overlays, mouse-mode checks.
* **Phase 6 — Polish & Export:** Swap placeholders for final assets (do NOT regenerate existing ones), wire SFX/backsound, tune `safe_radius`/HP, test PC export.