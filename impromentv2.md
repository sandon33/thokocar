# Thokocar · Improvement Plan V2

**Status:** Full codebase & asset audit complete · Design & upgrade specification only · **No code modified in this pass**  
**Baseline commit:** `e916fb7` (Godot `4.8.stable`, Forward+ D3D12, Jolt Physics, ENet UDP `7654`, 6 players, Dock Six 80×72 m)

---

## Table of Contents
1. [Full Game Audit (Verified Findings)](#1-full-game-audit-verified-findings)
2. [Free Assets & Godot Asset Library Shortlist](#2-free-assets--godot-asset-library-shortlist)
3. [Weapon & Prop Asset Upgrades (Cannon, Rocket, Mine, Crate, Kart)](#3-weapon--prop-asset-upgrades)
4. [Map Upgrades (Dock Six → Living Industrial Arena)](#4-map-upgrades-dock-six)
5. [Visual Effects & Attack Response (Game Feel)](#5-visual-effects--attack-response)
6. [UI & HUD Overhaul](#6-ui--hud-overhaul)
7. [Audio, Controls & Architecture Suggestions](#7-audio-controls--architecture-suggestions)
8. [Recommended Implementation Order & Acceptance Checks](#8-recommended-implementation-order--acceptance-checks)

---

## 1. Full Game Audit (Verified Findings)

| Area / File | Current State | Issues Found |
| --- | --- | --- |
| **Pavement shader** · `scenes/pavement.gdshader` | 19-line procedural grid shader | **Real visual bug:** outer dark lane border is still hardcoded to `smoothstep(21.7, 22.0, max(abs(ground.x), abs(ground.y)))` — left over from the old 64×64 m square arena, so it no longer aligns with Dock Six's **80×72 m** floor (`HALF_X = 40`, `HALF_Z = 36`). |
| **Garage branding** · `scenes/garage.gd` | 3D kart turntable + procedural vector backdrop | Subtitle still reads `SWITCHYARD / KART BATTLE` instead of reflecting `DOCK SIX`. Uses `ThemeDB.fallback_font` everywhere (no display font or tabular digits). |
| **Ordnance models** · `assets/models/` | `cannon.obj` (7.5 KB), `rocket.obj` (3.8 KB), `mine.obj` (5.2 KB) | Small static OBJ meshes using flat `.mtl` colors. No PBR textures, no normal/roughness maps, no emissive domes, no muzzle/exhaust marker nodes, and no spin/recoil animation hooks. |
| **Blaster & Crate meshes** · `scenes/combat.gd` | Procedural `BoxMesh` blaster bolt (`0.16×0.16×1.1 m`) and `BoxMesh` + `Label3D` `"»"` crates | No dedicated `.glb` assets, no bolt glow/trail, no crate break-apart animation, no pickup chime flash, and no floor respawn progress ring. |
| **Freight & Map props** · `scenes/switchyard.gd` | `freight.obj` (26.1 KB) on `BoxMesh` stacks; `barrier.glb` (35.7 KB) on 2 dividers; flat `BoxMesh` boost pads | Boost chevrons do not scroll. No corner tire stacks, no safety bollards, no animated crane hook/beacons, no painted lane numbers, no upper ceiling collider to catch rare vertical launches, and skyline buildings are individual un-instanced `MeshInstance3D` nodes. |
| **Kart & Driver** · `assets/models/kart.glb`, `scenes/player.gd` | 292.6 KB paintable GLB with 4 wheel nodes | No brake lights, no headlights, no tire drift marks, no landing dust/squash-and-stretch, no chassis pitch on throttle/brake, no driver lean/recoil/flinch/victory motion, no camera shake or weapon-fire recoil. |
| **Attack response & VFX** · `scenes/combat.gd`, `scenes/instruments.gd` | Impact torus ring + simple sphere puffs (`_burst`) | **Major game-feel gap:** no shooter hit-marker flash, no floating damage numbers, no directional incoming-damage arc, no muzzle flash, no cannon bounce spark fan, no blaster impact sparks, no shield-hit ripple, no kart KO breakup debris, no low-HP edge vignette (non-flashing), no boost speed lines, and no mini-radar. |
| **UI & Controls** · `scenes/main.gd`, `scenes/instruments.gd`, `autoload/preferences.gd` | Raw `_draw()` HUD polygons + `ThemeDB.fallback_font` | No `InputMap` actions (keys are hardcoded in `player.gd`/`combat.gd`), no gamepad support, no separate **Camera Shake** toggle (bundled into `Reduce motion`), no weapon icon textures/SVGs, and no ping readout on guests (host-only ENet RTT). |
| **Audio** · `autoload/game_audio.gd` | `switchyard.ogg` (604 KB) + 12 synthesized 22 kHz sine/noise SFX | Functional but thin/retro-beepy. No layered punchy weapon/impact audio, no spatial opponent engine loops, no dedicated drift-charge-ready tone, no shield-break sound, and no distinct hit-confirm tick. |
| **Code organization** · `scenes/combat.gd` | 730+ lines in a single script | Mixes crate management, pickup rolling, weapon launching, projectile physics, mine audio, explosion VFX, KO banners, and HUD drawing state. Splitting into smaller modules will make V2 VFX/asset work far safer. |
| **App icon** · `project.godot` | `res://icon.svg` | Still the default Godot placeholder icon. |

---

## 2. Free Assets & Godot Asset Library Shortlist

> **Intake rule:** Keep every adopted asset **CC0 / MIT**, store its original license file under `assets/licenses/`, record its full SHA-256 hash and edits in `assets/ASSETS.md`, normalize scale (`1 unit = 1 m`, Y-up, forward `−Z`) in Blender MCP before importing, and **never import demo scenes or unused formats**.

### A. Godot Asset Library (Free · MIT / CC0)
Search directly inside Godot's **AssetLib** tab or on `https://godotengine.org/asset-library/asset`:
| Asset / Add-on | Use in Thokocar | Why it helps |
| --- | --- | --- |
| **DebugDraw3D** / built-in gizmos *(dev only)* | Visualize Dock Six sightlines, blast radii (4 m rocket, 2.6 m mine), and spawn safety | Speeds up map & combat tuning without touching release visuals. |
| **Godot Input Helper** *(MIT)* | Clean `InputMap` rebinding + automatic keyboard/mouse/gamepad glyph detection | Replaces hardcoded `KEY_A/D/W/S/SHIFT/SPACE` checks and unlocks controller play. |
| **Sky3D / Procedural Sky Presets** *(MIT, lightweight)* | Crisp sunlit industrial sky, atmospheric horizon haze, optional subtle drifting clouds | Big visual lift over the default two-color procedural gradient without hurting FPS. |
| **Simple Trails / TrailRenderer3D** *(MIT)* | Ribbon trails for rockets, cannonballs, blaster bolts, and rear boost jets | Much cleaner and faster than spawning dense sphere particles. |
| **Decal / Tire Skid Pool** *(MIT)* | Persistent fading tire drift marks and blast scorch decals on the asphalt | Anchors karts visually to the road and makes combat aftermath readable. |

### B. Free CC0 External Packs (Download Manually)
| Pack | Official Link | Selected Files Only | Purpose |
| --- | --- | --- | --- |
| **Kenney · City Kit Industrial** | https://kenney.nl/assets/city-kit-industrial | `shipping-container-a/b/c.glb`, chimney/silo/warehouse silhouettes | Replace plain skyline boxes & enrich freight container stacks. |
| **Kenney · Racing Kit** | https://kenney.nl/assets/racing-kit | Tire stacks, red/white corner barriers, light poles, flags, gantry | Frame curves, outer loops, and bridge approaches clearly. |
| **Kenney · Particle Pack** | https://kenney.nl/assets/particle-pack | `flame_01..04.png`, `smoke_04..07.png`, `spark_01..03.png`, `circle_05.png` | Replace sphere-mesh smoke/flame puffs with crisp soft billboard sprites. |
| **Kenney · UI Pack** | https://kenney.nl/assets/ui-pack | Check/arrow/lock/volume icons + slider/toggle polish | Upgrade settings, lobby badges, and focus states. |
| **Kenney · Input Prompts** | https://kenney.nl/assets/input-prompts | Only `W/A/S/D`, `Shift`, `Space`, `Tab`, `Esc`, `LMB`, `RMB` PNGs/SVGs | Show crisp keycap glyphs in the HUD and Options screen. |
| **Google Fonts · Rajdhani / Russo One / Space Mono** *(OFL 1.1)* | https://fonts.google.com/ | Bold display (`Russo One` or `Rajdhani Bold`) + tabular mono (`Space Mono` or `JetBrains Mono`) | Replace `ThemeDB.fallback_font` so wordmark, timer, HP, and speed look sharp. |
| **Kenney · Impact / Sci-Fi / Interface Sounds** | https://kenney.nl/assets/category:Audio | Punchy explosion layer, metallic clang/ricochet, laser pop, shield hum, UI click | Layer with or replace the thin 22 kHz synthesized sine tones. |

---

## 3. Weapon & Prop Asset Upgrades

Build or normalize all meshes in **Blender 5.2 MCP** with `blender-asset-qa` passing (`0` errors, `0` z-fighting, applied scale, clean `UVMap`):

| Asset | Current | V2 Upgrade Target |
| --- | --- | --- |
| **Ricochet Cannon (`cannon.glb`)** | Flat `cannon.obj` (7.5 KB) | Heavy chamfered industrial cannonball (`0.45 m` radius) with **high-contrast hazard stripe band**, riveted steel seam, subtle metallic sheen (`roughness 0.35`, `metallic 0.75`), and a **glowing core seam** that flashes brighter on each bounce (1→2→3). |
| **Rocket (`rocket.glb`)** | Simple `rocket.obj` (3.8 KB) | Chunkier readable silhouette with swept coral/amber tail fins, striped nose cone, rear **Nozzle** anchor node for additive flame cone + ribbon trail, and subtle spin along travel axis. |
| **Proximity Mine (`mine.glb`)** | Flat `mine.obj` (5.2 KB) | Octagonal armored base with 4 deployable anchor legs, central **`BlinkLight`** emissive dome (amber while arming → pulsing red when armed; steady bright red + icon in reduced motion), and crisp metallic collar. |
| **Blaster Bolt (`blaster_bolt.glb`)** | Stretched unshaded `BoxMesh` | Tapered energy slug with bright white-cyan core + translucent outer halo sleeve + muzzle anchor flash. |
| **Charge Crate (`charge_crate.glb`)** | Procedural `BoxMesh` + `Label3D` | Beveled gold cargo cube with recessed steel corner brackets, glowing cyan/gold lightning emblem on all 4 faces, bottom ground ring showing **8 s refill progress** while respawning, and 120 ms squash/pop fold animation on pickup. |
| **Kart (`kart.glb`)** | Good base kart (292.6 KB) | Add separate `BrakeLightL/R`, `HeadlightL/R`, `WeaponMount` (shows held weapon preview behind/beside cockpit!), and `ExhaustL/R` anchors. Keep the 4 wheel names (`FrontL`, `FrontR`, `RearL`, `RearR`) and `Paint` material intact. |
| **Driver (`driver_stylized`)** | Static helmet/arms | Seated spring-driven lean into turns, steering wheel rotation, recoil kick when firing, flinch on damage, glance on garage paint change, and victory wave on Results podium. |
| **Freight Stacks (`freight.glb`)** | `freight.obj` over `BoxMesh` | Proper single beveled corrugated container GLB with corner castings, steel locking bars on doors, E/W bay color coding (Cyan East / Coral West), and subtle grime/wear albedo texture (`512×512` shared atlas). |
| **Barrier (`barrier.glb`)** | QA-passed v1 GLB (already in!) | Add an angled corner-chevron variant and a low tire-stack bumper prop for outer-loop curves. |

---

## 4. Map Upgrades (Dock Six)

1. **Fix `pavement.gdshader` boundary bug first.** Update the dark outer-loop mask to match Dock Six's **80×72 m** rectangle (`vec2 outer = abs(ground) - vec2(32.0, 28.0)`), add subtle aggregate asphalt noise, oil/tire-wear patches near corners, and painted **bay numbers (`01`–`06`)** + crisp white drift apex lines.
2. **Animated boost pads.** Replace flat `BoxMesh` chevrons with a **scrolling unshaded cyan/lime arrow shader** (`boost_arrow.png`), side guide rails (visual only, zero snag collision), and a brief pad pulse flash whenever a kart triggers it.
3. **Corner readability & track dressing.**
   - Place **tire stacks** (visual only outside smooth bumper colliders) and **amber chevron boards** around the four rounded outer corners so drivers read turn tightness from 30 m away.
   - Add **overhead industrial light towers / floodlight poles** outside the wall casting crisp silhouettes.
   - Add a **hidden upper ceiling collider** (around `Y = 12 m`) so extreme explosions or ramps can never launch a kart out of bounds unexpectedly.
4. **Living background (frozen on Low / reduced motion).**
   - Slowly translate the north crane's suspended cargo horizontally.
   - Add a blinking red aviation beacon atop the south striped water tower.
   - Add simple wind-animated pennant flags along the north/south gantry.
5. **Rendering optimization.**
   - Batch distant skyline buildings with **`MultiMeshInstance3D`** (cuts draw calls dramatically on Low/integrated GPUs).
   - Keep zero collision on all distant scenery and decorative props.
6. **Optional 2-player tightness.**
   - Consider an optional "Compact Barrier Mode" for 2-player lobbies if human playtests find 80×72 m too quiet with only two drivers.

---

## 5. Visual Effects & Attack Response

Every combat action should give **instant, readable feedback** to the **attacker**, the **victim**, and **nearby spectators** — while staying 100% host-authoritative and never freezing physics.

| Event | Attacker Feedback | Victim Feedback | World VFX (High / Low) |
| --- | --- | --- | --- |
| **Crate pickup** | Instant weapon icon pop-in + scale bounce + chime | — | Gold shard burst + crate 120 ms fold-in + floor refill progress arc. |
| **Rocket fire** | Short muzzle flash + chassis recoil pitch + tiny camera kick | — | Exhaust cone + ribbon smoke trail + bright flame core. |
| **Rocket hit / blast** | **Crisp crosshair hit-marker flash** + subtle tick audio + floating `-60` damage popup | **Directional red damage arc** around screen center + brief chassis kick + camera shake (respects Shake toggle) | Crisp expanding **4 m blast ring** + billboard fire/smoke puff (sprite atlas, capped at 4 High / 2 Low) + fading ground **scorch decal**. |
| **Blaster fire & hit** | Alternating emitter muzzle pop + snappy hit-marker tick per bolt | Compact blue spark + micro-knock cue | Tapered cyan energy slug + soft ribbon trail + crisp wall impact spark. |
| **Cannon fire & bounce** | Cannon thump + recoil | `-55` damage popup + knockback cue + hit-marker | **Metallic spark fan** + expanding ripple + bounce flash on **each host-confirmed bounce** (keyed by `shot_id + bounce_index`). |
| **Mine deploy & trigger** | Clunk + small deploy flash | Urgent red warning border pulse if within 4 m + `-100` KO blast | Deploy animation onto floor + steady/blinking **2.6 m radius ring** + tall fiery pillar on detonation. |
| **Turbo Shield ram** | Heavy impact crunch + screen punch + cyan ripple + `+50` popup | Cyan knockback flash + directional hit arc | Expanding hexagonal/ring contact shockwave between the two karts. |
| **Shield / Immunity block** | Distinct metallic *clink* + `BLOCKED` mini-text | Gold (spawn) or cyan (turbo) bubble ripple | Localized impact ripple on the bubble surface at hit normal. |
| **Kart KO** | **Kill-confirm banner** (`KO! +1`) + celebratory brass/synth chime + brief camera zoom pulse | Helmet flinch + **non-colliding kart part breakup** (4 wheels/bumper pop away briefly) + crisp KO card with **attacker name, weapon icon silhouette, and respawn countdown** | Confetti/spark shower on attacker + clean reset on respawn. |
| **Driving & Landings** | — | — | **Rear brake lights**, fading **tire drift skid marks** (High), **landing dust ring** scaled by vertical drop speed (once per landing!), subtle **boost speed lines** at screen edges (off in Reduced Motion). |

---

## 6. UI & HUD Overhaul

1. **Typography & Theme Resource (`resources/thokocar_theme.tres`).**
   - Centralize petrol panels (`#102337`), warm white text (`#FFF7E8`), lime primaries (`#C5F34C`), cyan highlights (`#52D9F5`), orange danger (`#FF7048`), clipped-corner `StyleBoxFlat` panels, and custom bold display + tabular monospace fonts.
   - Update `garage.gd` subtitle from `SWITCHYARD / KART BATTLE` to **`DOCK SIX / KART BATTLE`**.
2. **Weapon & Slot Iconography.**
   - Create crisp 64×64 vector/SVG silhouettes for all 5 weapons (tested for instant readability at 32 px) and use them in **HUD bottom-right**, **KO feed**, and **Respawn KO card**.
   - Keep slot shapes (`● ◆ ▲ ■ ★ ✚`) paired with numbers and colors everywhere.
3. **In-Race HUD upgrades (`scenes/instruments.gd`).**
   - **Hit-marker reticle** (subtle center-screen diamond that flashes only on confirmed hit/KO).
   - **Directional damage arc** pointing toward the attacker's world bearing.
   - **Non-flashing low-HP vignette** (warm orange edge tint when HP ≤ 30).
   - **Compact corner minimap** (optional toggle) showing arena outline, deck, 9 crate states (gold = ready), nearby armed mines (red pulsing dot), and opponents (colored shape dots).
   - **Top-right KO feed** showing `<Attacker>  [weapon icon]  <Victim>` instead of plain text only.
   - **Host & Guest ping readout:** broadcast quantized RTT from host so **guests** can also see everyone's ping in the ready room (currently host-only).
4. **Options & Accessibility split.**
   - Separate **`Camera shake`** slider/toggle and **`FOV boost pulse`** toggle from **`Reduce motion`**.
   - Add **`Controls` rebinding** tab (backed by `InputMap`) + **`UI scale`** selector (`100% / 115% / 125%`).
   - Add a **`Graphics preset`**: `Low / Medium / High` (controlling shadow distance, billboard particle count, skid decals, and animated background props).
5. **Custom App Icon & Branding.**
   - Replace Godot's default `res://icon.svg` with a sharp **Thokocar** industrial crest icon (`.svg` + multi-size `.ico` for Phase 6 Windows export).

---

## 7. Audio, Controls & Architecture Suggestions

### Gameplay & Feel Suggestions
- **Drifting feel polish:** Add a clear **drift-ready chime** + brief rear-fin flash at `0.75 s` (45 ticks) so players never have to look down at the gauge to time the boost release.
- **Weapon mount preview:** Render the held weapon visibly on the back/top of every kart (rocket tube, twin blaster pods, mine rack, cannonball tray, cyan shield emitters) so rivals can **read threats in 3D** before engaging.
- **Assist / comeback pacing (subtle, fair):** Consider showing the **leader's crown icon** subtly above the #1 kart in-game — creates exciting free-for-all targeting naturally without artificial rubber-banding!
- **Warm-up / Practice drive:** Add a solo **`Test drive`** button in the Garage so a player can drift around Dock Six, test weapons against dummy targets, and tune settings without needing a second peer.
- **Gamepad support:** Map left stick/triggers + shoulder drift + A/RT fire via `InputMap` for instant controller play.

### Audio Upgrades
- **Layer real CC0 samples** over the existing synth core (`explosion`, `rocket_fire`, `blaster_shot`, `ricochet_clang`, `shield_break`, `hit_confirm`, `ko_fanfare`, `drift_ready`).
- **Spatial opponent engine loops:** Pool up to **6** distance-attenuated `AudioStreamPlayer3D` engine loops (prioritizing closest rivals) so players *hear* an ambush coming around a freight stack.
- **Duck music subtly** (`-3 dB` over 0.4 s) on nearby explosions and KO fanfare.

### Clean Code Modularization (Recommended Before V2 Features)
Break the 730-line `scenes/combat.gd` into focused scripts:
- `scripts/combat/weapon_defs.gd` — weights, speeds, damage, radii, colors, icons (single source of truth)
- `scripts/combat/projectile_sim.gd` — swept rays, cannon bounces, mine arming, blast cover checks
- `scripts/vfx/vfx_pool.gd` — pooled billboard bursts, spark fans, scorch decals, ribbon trails, and damage popups
- `scripts/ui/combat_hud.gd` — clean decoupled HUD consuming signals instead of direct field polling
- `autoload/input_actions.gd` — centralized `InputMap` registration for keyboard, mouse, and gamepad

---

## 8. Recommended Implementation Order & Acceptance Checks

| Step | Scope | Acceptance Gate |
| --- | --- | --- |
| **V2.1** | Fix `pavement.gdshader` 80×72 m lane bug, update `garage.gd` to `DOCK SIX`, add `InputMap` actions + custom `icon.svg` | Clean 6-player regression pass + visual check on High & Low. |
| **V2.2** | Modularize `combat.gd` into `weapon_defs`, `projectile_sim`, `vfx_pool` | `tests/combat.tscn`, `tests/soak.tscn`, and `typical --drivers 6 --battle` pass with zero leaks. |
| **V2.3** | Attack response & VFX pass: hit-markers, damage popups, directional damage arc, muzzle flash, bounce spark fans, landing dust, brake lights, drift skid marks, scorch decals, kart KO breakup | D3D12 battle screenshots verified on High & Low; frame time p95 ≤ 16.7 ms at 1080p. |
| **V2.4** | Blender 5.2 MCP asset upgrades: `cannon.glb`, `rocket.glb`, `mine.glb`, `blaster_bolt.glb`, `charge_crate.glb`, `freight.glb`, animated kart anchors + held weapon mount | Every new `.glb` passes `blender-asset-qa` (`0` errors, `0` z-fighting, clean UVs). |
| **V2.5** | Dock Six living map + optional Kenney CC0 intake: scrolling boost shader, tire stacks, corner chevrons, ceiling collider, `MultiMesh` skyline, crane/flag/beacon loops | All 6 spawns still hit opening crates identically; zero snagging at 31 m/s. |
| **V2.6** | UI/HUD & audio overhaul: shared `Theme`, display + tabular fonts, SVG weapon icons, minimap, KO feed icons, separate Shake/FOV toggles, layered CC0 SFX + drift-ready chime + opponent engine loops | `tests/presentation.tscn` passes at all 4 aspect ratios + 125% scale; 10-rematch soak shows `0` leaks. |
| **V2.7** | Solo **Test drive** mode, crown on #1 kart, and gamepad support | Ready for human LAN playtest and Phase 6 Windows release export. |
