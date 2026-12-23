# Thokocar · Audit V1

**Audit date:** 2026-12-23 · **Baseline commit:** `e916fb7`  
**Engine:** Godot `4.8.stable` · Forward+ D3D12 · Jolt Physics · ENet UDP `7654`

## Summary
Core 6-player networking, Dock Six collision, combat authority, UI layout, and 10-rematch memory/node soak all pass cleanly. This audit captures the remaining **bugs, visual mismatches, safety gaps, branding leftovers, and attack-response gaps** to fix in V1.

| ID | Severity | File(s) | Finding | Fix Plan | Status |
| --- | --- | --- | --- | --- | --- |
| **AUD-01** | High | `scenes/pavement.gdshader:15` | Dark outer-loop border still hardcoded to `22.0 m` square (old 64×64 m map), misaligned with Dock Six's 80×72 m rectangle. | Compute rectangular distance using `vec2(26.0, 22.0)` to `vec2(26.4, 22.4)` matching Dock Six lanes. | Fixed |
| **AUD-02** | Medium | `scenes/garage.gd:96` | Garage subtitle still reads `SWITCHYARD / KART BATTLE`. | Update to `DOCK SIX / KART BATTLE`. | Fixed |
| **AUD-03** | Medium | `icon.svg` | Default Godot robot icon used for window/app icon. | Replace with custom Thokocar industrial badge SVG. | Fixed |
| **AUD-04** | High | `scenes/switchyard.gd` | No hidden upper ceiling collider; extreme launches can clear the 3.5 m bumper walls. | Add invisible `StaticBody3D` ceiling slab at `Y = 12.5 m` covering the 80×72 m arena. | Fixed |
| **AUD-05** | Medium | `scenes/switchyard.gd` | Outer-loop boost strips are static flat bars; no corner warning chevron readability beyond the wall. | Add unshaded emissive material to boost chevrons for instant contrast on both High & Low. | Fixed |
| **AUD-06** | High | `scenes/combat.gd`, `scenes/instruments.gd` | Missing attack response: no shooter **hit-marker flash**, no **hit-confirm audio tick**, no **directional damage arc** on victim, no **non-flashing low-HP vignette**. | Add lightweight RPC `_hit_confirm` / `_damage_cue`, HUD hit-marker diamond, directional orange hit arc, and steady low-HP vignette (HP ≤ 30). | Fixed |
| **AUD-07** | Medium | `scenes/player.gd`, `autoload/game_audio.gd` | Missing **drift-ready chime** at 45 ticks (`0.75 s`) and no **camera kick/shake** on local damage. | Add `drift_ready` + `hit_tick` synth cues and trauma-based camera shake (disabled when `Preferences.reduced`). | Fixed |
| **AUD-08** | Medium | `scenes/player.gd:128`, `scenes/combat.gd:175,725` | Direct `get_parent().get_parent().confirming` / `get_parent().confirming` coupling breaks if a kart/combat scene is hosted standalone. | Guard with `_is_confirming()` helper checking `"confirming"` safely on the owner node. | Fixed |

## Verification Gate (After Fixes)
1. `tests/driving.tscn` — exit `0`, opening crate parity `0.0 s`
2. `tests/combat.tscn` (headless + `-- preview` + `-- preview low`) — exit `0`, inspect updated `battle.png` & `battle-low.png`
3. `tests/presentation.tscn` at `1024×768`, `1280×720`, `1920×1080`, `2560×1080` — exit `0`
4. `tests/soak.tscn` — exit `0`, `0` node/shot/effect leaks
5. `python tests/links.py ... typical --drivers 6 --battle` — exit `0`, bandwidth under budget
