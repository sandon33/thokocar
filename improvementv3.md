# Thokocar | Improvement V3

**Local V3 build verified · Godot 4.8 · Dock Six · 2–6 drivers**

**Player priorities** — Fix kart-to-kart collisions first, slow the cars down, expand Dock Six and give the surrounding buildings more detail. Test the handling changes on the current map before enlarging it so the cause of each change is clear. Keep three-minute rounds, 2–6 drivers, the sunset rooftop and rotating garage kart. The wider GamePlan Phase 6 remains on hold.

**Package rule** — Every package is optional. Compare one change at a time against the current build. Keep it only if it improves readability or sound, fits the frame budget and has suitable distribution terms. A phase can pass using existing assets alone.

## Expanded Dock Six update

### Internet host setup

The host lobby now detects its public IPv4 address and displays `HOST IP:PORT` before and after hosting. The Windows helper [`tools/setup_windows_host.ps1`](tools/setup_windows_host.ps1) adds the UDP 7654 inbound firewall rule and prints the local address. Router port forwarding remains a manual step because routers differ and require the owner's credentials. The game reports the address to share, but it does not silently modify router settings.

The current build uses **protocol 8**. Everyone joining a room needs the same update. The earlier V3 measurements below describe the pre-expansion arena.

- The rooftop now measures 137.6 × 120 m, twice the previous area. Eight freight stacks stand outside the central court. Each of the two elevated 12 m wide roads has two 16 m approaches. The 15 pickups include four on the upper roads.
- Follow the cyan arrows to boost. Each road supports both directions with a dedicated strip per lane. Crossing against the arrow or reversing over a strip gives no boost.
- Normal speed is 15.5 m/s and boosted speed is 22 m/s. Full-speed steering reaches 125 degrees per second. The measured turn radius is 7.1 m.
- For cannon and rocket, hold the left mouse button and pull back. Drag left to aim right. A longer pull increases cannon speed and elevation. Release to shoot or right-click to cancel. Space or a click retains quick fire. The marker predicts first contact before ricochets. Moving targets can leave the predicted path. Blaster retains automatic fire and a direct reticle.
- Run `tests/aim.tscn` to compare the marker and actual first bounce. Run `tests/driving.tscn` to check both directions of all four lanes and the turn radius. Both passed, along with the two-player driving and six-player combat rematch tests under simulated delay.

## Previous V3 local build

**Play** — Open the project in Godot 4.8 or run the generated `.godot/Thokocar-V3.pck` with the Godot 4.8 executable and its `--main-pack` option. Rebuild using `python tools/build_v3_pack.py <absolute-path-to-Godot-console>`. The pack lives in the ignored Godot cache. It needs the engine and is not a standalone Windows installer. All players must use protocol 7, which separates V3 from builds with the old collision, map and weapon messages.

| Area | Final verification |
|---|---|
| Handling and collisions | Six starts each take 1.15 s to the first pickup. All four boost pads, deck, wall, drift release, reverse escape, side, rear, ramp, pinch and six-driver pileup passed. |
| Network contact | The initial 100 ms round-trip test reproduced brief client overlap. Limiting remote interpolation and smoothing at contact kept the rendered and physical gap at least 2.00 m on the guest and 2.01 m on the host in both rounds. |
| Match and soak | Six local processes passed the typical and degraded profiles. The degraded run dropped 391 of 12,888 packets. Ten rematches ended with 886 nodes, the same as the warmed baseline, and zero retained shots or effects. |
| Presentation | Checked 1280 × 720, fullscreen 1920 × 1080 and 1680 × 720. Added context-specific headings, clipped long names with ellipses, corrected the perspective floor and separated spawn immunity from the turbo weapon display. |
| Sound | Reviewed engine, skid, impact, optional alternatives and the effects-only recording. Selected the short Kenney impact for firm local contact, with a cooldown and no replay during reconciliation. Skid level follows speed. Effects peak measured −4.41 dB. |
| Packaging | The game pack excludes the store demos and unnecessary libraries. One forced frame-limit shutdown warned of two resources still in use. Four repeat runs and the simulated window-close notification with audio active exited cleanly. |

**Limits** — No public internet or separate-device session was performed. Human ratings for steering, headset directionality and map pacing are still open. The tests establish local behavior under simulated latency. Optional trials of Sky3D, PYROLUX and additional model packs were declined for this build to keep one lighting system and one effect path. No public release or source redistribution is part of this pass.

## Current issues and fixes

These findings refer to the current working tree, including the recent visual changes. “Risk” means a playtest is needed. The checklist below records the original acceptance criteria. See the progress log for partial work.

### First implementation pass

- Baseline at 256b0bb plus local changes. Driving, combat and presentation passed before editing. No imported project template or editor plugin enabled.
- D1–D2 and M1 implemented for testing. Body mask 3, world-only camera, closing-speed limit, 17/24/8 m/s targets, 96 × 86 m bounds, wider pad lanes and updated radar. Opening pickups took 1.15 s from all six starts. Boosted head-on and reverse escape passed. Check pileups, slopes and side contacts with remote drivers next.
- G1 started with stepped towers, roof equipment, brickwork, glass façades and window clusters. Existing HDR sky retained.
- A2–A3 started with pooled 3D effects, Kenney engine and skid loops. Verify the mix by ear. V1–V2 separate the burst budget and use time-based camera recovery. U1–U2 cover drag ownership and the in-match dialog.
- Six local peers passed two rounds with a rematch under the typical network profile after the map and handling changes. Ten-round headless soak returned to the same node count. See the second pass for follow-up results.

### Second implementation pass

- D1 — Added rear, side, ramp, wall-pin and six-way pileup checks in `tests/contacts.tscn`. A second contact can redirect a kart into the first. Rechecking the final travel against nearby bodies raised the minimum pileup separation from 1.971 m to 2.010 m. The tests now require at least 1.995 m. These are local physics tests. Multiplayer rounds exercise the game separately.
- A2–A3 — Six simultaneous nearby explosions with engine and skids reached +8.30 dB on Effects. With a limiter and revised spatial gains the repeat measured −4.41 dB. Effects mute and engine/skid stop on KO passed. Listening on headphones remains a separate check.
- V1 — Blaster impacts have cyan sparks and a short luminous streak. Mine shockwaves expand to the 2.6 m danger perimeter, while rocket blasts retain the 4 m radius. Expired bolts disappear without a false impact. Run the same build on all peers because the shot-end message now carries an impact flag.
- G1 — The south water tower gained steel cross-braces, a service walkway, yellow handrail and tapered roof. The current HDR sky and native Godot effects remain in use.
- P1 — Corrected fullscreen measurement, 1920 × 1080, D3D12 Forward+, RTX 3060 Ti, VSync off. One rendered client with six stationary boosting karts, an active HUD and four bursts every 30 frames. After 60 warm-up frames, 240 frames measured median / p95 of 2.81 / 4.64 ms on normal and 2.29 / 4.21 ms on low. The earlier 2.59 ms result omitted the combat layer and is superseded. This short rendering test excludes network traffic.
- Packaging — A clean resource pack imported and launched with `project.godot`, the SVG icon, autoloads, game assets, gameplay scenes and the two selected OGG loops and impact clip. Excluded `addons`, external demos, racing template scenes, test scenes and the extra audio pack. No standalone executable or release was created.
- Network tests now select a separate local UDP port to avoid sending test clients into an existing room. Normal play still defaults to 7654.
- Six local peers passed a full three-minute battle, short rematch, full-lobby rejection and clean exit with simulated 40 ms one-way delay, ±5 ms jitter and about 1% loss (1,481 of 142,587 packets). Average traffic per guest was 2.17 KiB/s up and 9.63 KiB/s down. Live internet play and human feedback are still unverified.

#### Repeating the checks

Run from the project directory with Godot 4.8 available as `godot`. Pass the path to the console executable instead if needed. Run the audio check with an active audio driver and unmuted in-game effects. Test preferences are applied in memory only.

```text
godot --headless --fixed-fps 60 tests/contacts.tscn
godot --max-fps 90 tests/contacts.tscn -- levels
godot --fullscreen --resolution 1920x1080 --disable-vsync tests/contacts.tscn -- profile
godot --fullscreen --resolution 1920x1080 --disable-vsync tests/contacts.tscn -- profile low
python tests/links.py godot contact --drivers 2
python tests/links.py godot degraded --drivers 6 --battle
python tests/links.py godot typical --drivers 6 --full
```

### Issue register

| ID | Priority and evidence | Issue | Proposed fix and phase |
|---|---|---|---|
| D1 | Critical · player report and code | In `scenes/player.tscn`, kart bodies occupy layer 2 but their mask checks only layer 1. Ordinary karts can pass through one another. The turbo proximity check in `scenes/combat.gd` does not resolve physical contact. | Resolve live kart contacts on the host, reconcile clients and preserve turbo damage. V3.0A |
| D2 | High · player feedback | Forward and boost targets of 22 and 31 m/s feel too fast for controlled turns and fights. | Trial 17 and 24 m/s and retune acceleration, steering and drift. V3.0B |
| M1 | High · player feedback | The 80 × 72 m rooftop needs more maneuvering space. Slowing cars and enlarging all routes together risks long gaps between fights. | Prototype a 96 × 86 m rooftop with a compact center and wider outer routes. V3.0C |
| A1 | Closed · code review | The earlier report confused the pickup serial with remaining charges. Firing decreases charges, not the serial. | Keep the existing serial comparison. Verify one cue per collection during listening tests. |
| A2 | High · code | `cue()` lowers volume by distance but sends world sounds through non-positional players. Left and right shots at equal distance can sound identical. The mine beep already uses 3D audio. | Use bounded positional playback for world events. Keep personal confirmations centered. V3.1 |
| A3 | Medium · code | The motor uses one synthesized loop. The drift-ready cue gives no continuous sense of tire slip. | Add a smoothly pitched engine and a separate skid layer driven by grounded slip. V3.1 |
| A4 | Medium · reproduced in imported demos | Both Kenney vehicle scenes reported eight leaked objects and four resources still in use on headless exit. The logs named engine and skid streams. The main game launched cleanly. | Reuse individual clips only. Verify shutdown with actual audio and a clean scene transition. V3.0–1 |
| V1 | High · code and visual risk | In `scenes/combat.gd`, bursts share one look. The same effects list counts muzzle flashes and explosions, so rapid fire can reduce a nearby blast to its ring. | Reserve a readable impact cue per hit and budget optional embers, light and smoke separately. V3.2 |
| V2 | Medium · code | `scenes/player.gd` interpolates the camera FOV and body lean by fixed fractions per frame. Recovery time varies with frame rate. | Use delta-based smoothing and preserve reduced motion. V3.2 |
| G1 | High · player feedback and visual review | Repeated tower silhouettes and regular windows make the skyline look uniform. The east-facing sunset puts bright pavement behind pickups. | Give each side a landmark, layer the skyline and detail nearby façades. Test pickup contrast facing the sun. V3.3 |
| U1 | Medium · code | `scenes/garage.gd` keeps auto-rotating during a drag. It accepts a held mouse entering the preview even when the press started outside. | Capture drags only from the kart, pause auto-spin during input and resume after idle. V3.4 |
| U2 | Medium · code | `scenes/main.gd` shows the garage whenever the menu panel is visible, including the in-match leave confirmation. The header still says Garage. | Keep the arena behind a dimmed match dialog and show garage controls only where relevant. V3.4 |
| P1 | High · unmeasured risk | Six simultaneous drivers, overlapping effects, four-sample antialiasing and extra lights may cause frame spikes. No V3 six-client timing baseline exists yet. | Measure before enabling expensive effects. Retain a low-cost path. V3.0 and V3.5 |

## Package choices

| Installed item | Recommendation | Alternative or reason to skip |
|---|---|---|
| Kenney Starter Kit Racing | Audition `audio/engine.ogg`, `skid.ogg` and `impact.ogg` first. Try one trackside prop later. | Keep Thokocar's controller, collisions, camera and audio lifecycle. Skip the template scenes. |
| Sound FX Starter Pack Vol. 1 | Shortlist a few nonmusical impacts, movement and menu sounds from the 144 WAV files. | Keep current cues wherever they are clearer. Check the linked license before distributing clips. |
| PYROLUX Lite | Trial one rocket or mine detonation against the existing burst. | Keep native effects if too bright, costly or unsuitable for source sharing. The included license permits exported games and limits redistribution of the asset itself. |
| Sky3D 2.1 | Trial a fixed sunset only if the existing panorama still falls short. | Default to the current HDR sky. Avoid adding a second sun or changing visibility during a round. |
| ProtoForge Kit Browser 1.1.0 | Leave disabled unless browsing the model collection becomes slow for the artist. | Editor convenience only. No runtime dependency. |
| Ballistic Solutions 6.1.0 | Defer both variants. No new targeting mechanic is needed for V3. | Keep current server trajectories and hit rules. |
| Real Equation Solver 5.0.0 | Leave with the GDScript ballistics library. | No direct presentation use. Avoid breaking the existing dependency. |

## Original phase-by-phase acceptance criteria

The tables above document delivery and remaining manual checks. These original criteria are retained for future comparisons.

Each phase ends with a playable build and a short comparison against the previous one. Use Godot MCP for project checks and previews. Use Blender MCP for any mesh, scale, material or pivot work in an isolated scene. Follow the Godot and Blender workflows for each relevant change. Keep typed GDScript and avoid editing vendor originals.

### V3.0 — Establish the baseline and isolate imports

- Record the current revision, local changes, machine, renderer, resolution and graphics settings. Capture garage, east-facing lane, central ramp and a busy fight from repeatable camera positions.
- Run driving, combat and presentation tests. Record frame times, active voices, live effects and memory after warm-up. Repeat with low graphics and reduced motion.
- Keep imported demos separate from the playable project flow. Review the new root README and LICENSE, demo scripts, vendor files and macOS metadata before staging anything. Record source and permitted uses for each selected file. Do not bulk-commit the downloaded folders.
- Repeat both Kenney exits normally and headlessly. If template scripts are ever reused, stop and release their audio players on teardown and repeat the check. Otherwise leave the demos outside shipping content.

**Pass when** the existing game has a documented baseline, new imports have a clear disposition and demo-only errors are distinguishable from game errors.

### V3.0A — Fix kart-to-kart collisions

- Reproduce with two peers on flat ground at current speed. Record both views and the host positions. Check chassis collider size against the wheels and bumpers.
- Make live karts block one another while retaining world collisions. Test body mask 3 on the host first. Keep the chase camera mask on the world only. Avoid resolving the same contact twice through physics and a scripted push.
- Make head-on impacts slow both drivers and side contacts slide apart. Limit impulses to prevent launches, wall clipping and repeated bouncing. Reconcile predicted movement with host results so remote karts do not snap back through each other.
- Use confirmed contact for turbo rams if physical separation prevents the existing 2.12 m check from firing. Preserve the existing damage and cooldown, with no damage from normal bumps. Exclude knocked-out karts and choose clear respawn positions.

**Pass when** head-on, rear-end, sideswipe, ramp, wall pinch and six-kart pileup tests show no pass-through, persistent overlap or stuck drivers. Repeat at full boost and simulated 100 ms round-trip latency. Confirm one valid turbo hit per eligible contact on both peers.

### V3.0B — Slow the cars and improve control

These are proposed trial values, adjustable after driving tests.

| Setting in `scenes/player.gd` | Current | First trial |
|---|---:|---:|
| Forward | 22 m/s (79 km/h) | 17 m/s (61 km/h) |
| Boost and turbo | 31 m/s (112 km/h) | 24 m/s (86 km/h) |
| Reverse | 10 m/s | 8 m/s |
| Forward acceleration | 16 m/s² | 13 m/s² |
| Drift entry | Above 10 m/s | Above 8 m/s |

- Share tuning values across host simulation and client prediction. Adjust the steering curve for the lower top speed, retain responsive braking and update the engine pitch range in `autoload/game_audio.gd`. Keep the HUD based on actual speed.
- Compare stopping distance, full-lock turns, ramp landings, consecutive crates and drift release on the original rooftop. Recheck collision behavior at the new speeds before changing map geometry.

**Pass when** drivers can take a standard corner and line up a pickup without constant braking, boost still provides a clear advantage, and steering and drift work consistently on host and client.

### V3.0C — Expand Dock Six

- Test 96 × 86 m first, about 43% more area. Keep the central ramp fight close, widen passing lanes around cover and add a connecting route on each flank. Keep all six starts equally competitive.
- Update the road, colliders, corner walls, ceiling, pads, crate points, spawn targets and skyline together. Use shared arena bounds for the minimap in `scenes/instruments.gd`, pavement markings, camera checks and respawn logic. Search for old hard-coded dimensions in scripts and tests.
- Compare two- and six-player rounds against the slower-speed baseline. Record time to first crate, first encounter and gaps between fights. If two-player rounds become quiet, draw pickups and cover inward before changing speed again.

**Pass when** all six starts reach their opening crate within 0.2 seconds of one another, every ramp and pad is usable, radar markers align at the corners and no new route traps a kart. Target a first encounter within 15 seconds for two drivers actively seeking combat. Update driving tests to use the new boundaries.

### V3.1 — Make driving and combat audible

- Confirm A1 in a listening test. Test collection, multi-shot fire, last round, KO, respawn and snapshot correction. Play exactly one pickup per successful local collection.
- Compare the existing motor with the Kenney loop at idle, acceleration, reverse and boost. Smooth pitch changes. Fade skid with slip and speed, stop it in the air, and preserve the short drift-ready cue.
- Audition `Impact Metal Hatch.wav` for heavy contact, `Whoosh Cyberwave.wav` for boost and `Force Armor.wav` for shield activation. Trim distracting tails and match perceived levels. Keep the existing sound if a candidate masks a warning.
- Route launches, bounces and detonations through a limited 3D voice pool on Effects. Prioritize nearby mine warnings and local hit confirmation over distant impacts. Keep UI feedback centered. Stop loops on KO, exit, disconnect and rematch.

**Pass when** a listener can distinguish left and right attacks without looking, firing never triggers pickup, Effects mute silences all new cues, and ten rematches leave no stuck sounds or growing player count. Verify with speakers or headphones because headless mode skips audio playback.

### V3.2 — Give each weapon a readable signature

| Event | Visual direction | Keep visible at low settings |
|---|---|---|
| Rocket | Narrow amber exhaust, bright core, quick expanding shock ring | Projectile and impact ring |
| Blaster | Thin cyan streak and short contact spark | Clearly separated hits |
| Mine | Amber arming cue, red danger perimeter and low dust burst | Armed state and exact perimeter |
| Cannon | Heavy projectile silhouette, directional sparks on bounce | Bounce point and travel direction |
| Turbo shield | Cyan rim and paired exhaust jets, distinct from gold spawn protection | Shield color and active state |

- Drive visuals from existing confirmed events. Deduplicate by round and shot or event identity. Keep damage, collision radius, timers and network traffic unchanged.
- Compare native and PYROLUX explosions side by side. Never stack both full effects. Pool transient objects, limit nearby flash lights and fade smoke before it covers the next threat.
- Tune drift smoke, brake glow and boost recovery at 30, 60 and 120 FPS. Reduced motion suppresses shake, FOV kicks and intense flashes while retaining danger cues.

**Pass when** simultaneous blaster fire and a mine detonation preserve the warning perimeter, the next crate and the local kart silhouette. Check that host and client see one impact per event.

### V3.3 — Detail the buildings around the expanded rooftop

- First vary building setbacks, roof equipment, lit floors and distant haze in `scenes/switchyard.gd` and `scenes/towers.gdshader`. Preserve the open sunset sightline. Add subtle surface wear and check the fence for shimmer at speed.
- Give each direction a recognizable silhouette. Build a north freight terminal with a lattice crane and gantry, a south utility building with a braced water tower and pipes, east glass offices with stepped roofs framing the sun, and west brick warehouses with fire escapes and loading bays.
- Add parapets, vents, ducts, antennae, service doors, ledges and recessed windows to the closest buildings. Use varied façade materials and clusters of lit floors in `scenes/towers.gdshader`. Keep distant towers simpler and hazier. Reuse meshes and materials, limit shadow casting and retain the four landmarks on low graphics.
- Compare views from all six spawns and moving laps in both directions. Check that signs and window lights cannot be mistaken for crates or weapon warnings. Keep decoration outside the playable space and preserve the layout validated in V3.0C.
- Compare the current panorama and optional Sky3D from the same six starts. Choose one environment. Retain the simpler option if the difference is marginal.

**Pass when** players can identify each side by its buildings, every opening crate is recognizable at speed, no prop obscures an opponent or clips the camera, and the V3.0C driving checks still pass.

### V3.4 — Polish the garage and HUD

- Keep the 12-second full turn and paint preview. Start rotation gestures only inside the preview, release on focus loss, and resume automatic motion after two idle seconds. Reduced motion keeps manual rotation available.
- Give menu, ready room, results and match confirmation accurate headings. Keep keyboard focus on actionable controls. Preserve the match view during confirmation without implying the network round pauses.
- Check long names, six standings, low hull, shield countdown and empty weapon hints together. Pair color with symbols and keep the central aiming area clear.

**Pass when** the garage completes a full turn, dragging from a text field never spins the kart, and all controls remain reachable at 1280×720, 1920×1080 and ultrawide. Extend `tests/presentation.gd` for drag ownership and match confirmation.

### V3.5 — Validate six-player play and choose what ships

- Run a host and five clients through a full round, simultaneous boosts, overlapping explosions, disconnect and rematch. Compare host and client scores, damage, ammo and respawns. Repeat with low graphics and reduced motion.
- On the recorded target PC, aim for 60 FPS at 1080p with the 95th percentile frame time at or below 16.7 ms. Measure one rendered client separately from a machine running all six. Record deviations rather than claiming an unmeasured pass.
- If performance slips, remove extra lights first, then reduce distant particles, skyline detail and sky complexity. Preserve hazard markers, hit feedback and audio warnings.
- Repeat driving, combat, presentation and ten-rematch checks. Verify a clean export includes only selected, permitted resources and starts without editor plugins. Record screenshots, timing, audio observations and any deferred issues.

**Decision** — Keep only improvements that pass their checks. A failed package trial reverts to the prior implementation without blocking unrelated phases. V3 ends with a reviewed build and a list of retained assets. Publishing and the wider release phase require a separate decision.
