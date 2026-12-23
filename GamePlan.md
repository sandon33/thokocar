# Thokocar

**A three-minute kart brawl for 2–4 friends.** Drift around a freight yard, cut across the loading deck for a pickup, then spend your drift boost to line up a shot or escape. The player with the most knockouts wins.

**First release** — Windows desktop, private rooms by IP, one arena, one free-for-all mode, five pickups. One player hosts and plays. Keep the first playable match smaller still, with two karts, one rocket pickup, a clock, scoring and a rematch.

The [Smash Karts controls](https://smashkarts.io/) are a reference for how quickly someone can start driving and firing. Thokocar gets its own karts, track layout, drift reward, industrial signs, sounds and interface. A browser release, public matchmaking, accounts, progression, AI drivers, mobile controls and host migration are outside this first release.

[Audit](#1-project-audit) · [Rules](#2-one-round) · [Network](#3-responsive-multiplayer) · [Arena](#4-switchyard) · [UI](#5-interface) · [Art and sound](#6-art-and-sound) · [Build order](#7-implementation-order) · [Tests and release](#8-verification-and-release)

## 1. Project audit

**Phase 5 desktop checkpoint** — Private rooms, Switchyard driving, five weighted pickups, ranked results and rematch. The presentation pass includes a 3D garage, keyboard navigation, combat instruments, audio, effects and accessibility controls. Phase 6 covers Windows export, independent devices and performance measurements.

| Inspected file | Current behavior | Next change |
| --- | --- | --- |
| `project.godot` | Godot 4.8, Forward+, D3D12 on Windows, Jolt, `Net` and `GameState` autoloads, `res://scenes/main.tscn` at startup. | Add driving actions and a custom icon later. |
| `autoload/net.gd`, `autoload/game_state.gd` | ENet UDP 7654, three guests plus host, protocol 5. Reliable lifecycle, input batches and kart snapshots on separate channels. | Use matching builds. Measure real LAN and internet performance. |
| `scenes/main.tscn`, `main.gd` | Four-slot spawner, Switchyard blockout, ready room and ranked results. | Polish results during Phase 5. |
| `scenes/combat.gd` | Nine crates, weighted host rolls, pickup tokens, fire sequences, swept shots, mines, rams, HP and immunity. | Add weapon icons, impact feedback and audio mixing. |
| `scenes/player.tscn`, `player.gd` | Host simulation, local replay, remote interpolation, boost and chase camera. F3 shows correction size and pending inputs. Life IDs isolate respawns. | Add extra weapon effects in Phase 4. |
| `assets/models/kart.glb` | Paintable Blender kart with four animated wheels. Rebuild from repo root with `blender -b --factory-startup -P tools/build_kart.py`. | Replace blockout scenery during the art pass. |

Loopback tests do not establish internet latency, four-player throughput or frame rate under combat load.

### Decisions that fix the original draft

- **One movement owner.** A host that accepts client positions cannot reliably judge a disputed pickup or hit. The host will simulate karts from input. The local player sees a predicted kart immediately.
- **One kart scene.** Upgrade `scenes/player.tscn` in place so the existing preload in `main.gd` stays valid.
- **One ranking rule.** KOs decide the winner. Remove the conflicting score penalty and redundant score column. Define exact ties, hazards and the last tick below.
- **One clock.** Use host ticks for rounds, immunity, fire rates and crate returns. Never pause network simulation for menus or hit effects.
- **One desktop target first.** ENet already listens on available interfaces by default. Forcing IPv4 and automatically changing router settings do not improve steering latency. Web delivery requires a separate transport and rendering test.

## 2. One round

### Session and match flow

`MENU → CONNECTING → LOBBY → LOADING → COUNTDOWN → ACTIVE → RESULTS`. A successful host goes straight to the lobby. A client joins the lobby after the host accepts its profile. Only the host advances the shared match.

| State | Rule | Exit and recovery |
| --- | --- | --- |
| Menu / connecting | Host or enter an IP and Join. Lock duplicate submissions. Keep Cancel available. | Cancel or a 10 s timeout closes the pending peer. Preserve the IP and profile for retry. |
| Lobby | Host is ready by default. Each guest confirms Ready. Require 2–4 players. Show why Start is disabled. | A new guest starts unready. Changing paint or name clears that guest's ready flag. Only the host can start. |
| Loading | Lock admission. Send round ID, arena ID and roster. Each peer loads the arena and reports ready for that ID. | Wait for all, including host. On failure, departure or 15 s timeout, unload and return everyone to the lobby with a reason. |
| Countdown | Spawn once per slot using the accepted roster. Freeze karts and weapons for 180 ticks. Show 3, 2, 1 and GO at release. | A departure before GO cancels to lobby. Ignore queued fire presses. |
| Active | Run for 10,800 physics ticks at 60 Hz. Allow driving, collecting, firing and respawning. | At the end tick, freeze the table before further simulation. If fewer than two remain, cancel to lobby without a winner. |
| Results | Show final ranks and a short winner camera shot. Shared winners get a group shot. Allow guests to opt into rematch or leave. | Host may return all to lobby or start a rematch when all remaining guests agree and at least two players remain. Rematch goes through loading. |

- Accept joins only in the lobby. Show a specific refusal if the host can send one. If ENet refuses before a reason arrives, offer retry and explain the room may be full or unreachable.
- A departing guest loses their kart, projectiles, mines and pending inputs. Keep their row marked **Left** and unranked for the active round. A departure after results cannot change the frozen result. Host departure sends guests to the menu. No automatic promotion.
- On rematch, increment `round_id`. Clear scores, health effects, weapons, inputs, interpolation history, projectiles, crate timers, camera offsets, feed and transient audio. Keep connected profiles. Reject old-round packets.

### Driving and camera

| Input action | Default | Starting tune |
| --- | --- | --- |
| Accelerate | W / Up | Accelerate at 16 m/s² to 22 m/s. Coast down at 7 m/s². |
| Brake / reverse | S / Down | Brake at 28 m/s² before reversing to 10 m/s. Opposing pedals brake. |
| Steer | A, D / Left, Right | No pivot at rest. Ramp to 135°/s at 8 m/s, taper to 95°/s at top speed. Invert when reversing. |
| Drift | Shift / right mouse | Above 10 m/s on the ground, hold a turn to add 35% yaw and reduce lateral grip. |
| Use pickup | Space / left mouse | One press uses one charge. Hold for blaster only. Consume input in UI first. |
| Standings | Hold Tab | Expand the table during play. Tab navigates controls when menus are focused. |
| Options / leave | Escape | Suppress local driving and fire. Send neutral input. The match continues. Confirm before closing a hosted room. |

**Drift release.** Hold a grounded drift with meaningful steer (absolute input ≥ 0.5) for 0.75 s. Rear fins light one segment at a time. Release while charged for 0.65 s of boost. A wall crash, KO or leaving the ground clears charge. Require a fresh drift to charge again. Pad, drift and shield boosts share a 31 m/s cap and use the latest expiry, never additive speed. Ramp down to normal speed after a boost.

Use a `CharacterBody3D` with a simple rounded collider, local forward −Z, ground snap on descents, gravity in air and limited air steering. Slide along walls while reducing speed into the wall. Use soft separation between karts on the host. Ordinary bumps deal no damage. Tune acceleration, grip, snap and yaw in one shared resource.

Mount a collision-aware chase camera about 6 m back and 2.8 m up. Follow yaw with damping, keep the horizon stable and look ahead along travel. Ease vertical FOV from 68° to 76° during boosts. Shorten the camera arm against cover, ignore the local collider and reset smoothing on respawn. Reduced motion keeps FOV fixed and disables shake.

### Combat and scoring

Start at **100 HP** with an empty slot. A kart with a held weapon passes through crates without consuming them. The host awards a pickup once, hides the pad and restores it after **8 s**. For a same-tick contest, nearest kart center wins, then lowest slot index. Roll once on the host using the weights below. All nine pads share the table. The center is valuable for its lines of fire.

| ID / pickup | Weight | Charges and timing | Host resolution |
| --- | ---: | --- | --- |
| `rocket` / Rocket | 30% | 1, 2.5 s lifetime | 38 m/s straight shot. At launch only, aim up to 6° toward the nearest visible target in cone. On impact, 60 damage within 4 m plus outward impulse. Cover blocks splash. |
| `blaster` / Rapid Blaster | 25% | 6, one every 9 ticks | Each bolt travels at 65 m/s for up to 1 s. First hit deals 20. Release to save shots. |
| `mine` / Mine | 15% | 1, arms in 0.8 s, expires after 15 s | Place behind on clear ground. First kart within 2.6 m triggers one 100-damage blast in that radius. Give a visible and audible armed warning. |
| `cannon` / Ricochet | 20% | 2, 0.5 s apart | Launch at 26 m/s and 18° elevation. Bounce up to three times on scenery. Deal 55 once on kart impact. Expire at 5 s. |
| `shield_boost` / Turbo Shield | 10% | 1, lasts 4 s | Block damage and boost. Ram for 50 per target on contact entry, with a 1 s per-target cooldown. No further pickups while active. |

- Resolve each tick in order. Check the time limit, expire effects, restore due spawns, move karts, arbitrate crates, process valid fire, sweep projectiles from previous to next position, then apply damage. Require a new fire press after pickup. An obstructed mine placement leaves the charge intact.
- Ignore the shooter for direct projectile collision until the projectile clears the kart. Rocket splash, armed mines and bounced cannonballs can hit the owner. Shielded targets take neither damage nor impulse. Batch same-tick hits so mutual KOs are possible. Credit the largest damage contribution that tick, breaking ties by stable event order. Count each destroyed kart once.
- Enemy elimination gives the attacker **+1 KO** and the victim **+1 death**. Self-destruction and falling out give a death only. Rank by KOs descending, then deaths ascending. Exact ties share rank. For example, 4 KOs and 1 death beats 4 KOs and 2 deaths. Two leaders with identical records share first.
- On KO, clear inventory, boost and drift. Disable collision, hide the kart and show the respawn clock for 3 s. Choose an unobstructed pad maximizing distance to the nearest live opponent. Use pad ID to break ties or when nobody is alive. Reserve simultaneous spawns in slot order. Retry blocked pads next tick. Restore full HP and zero velocity. Grant 2 s of clearly marked immunity, ending early on fire. Never respawn after time expires.

## 3. Responsive multiplayer

### Authority and migration

Run one listen server on UDP **7654** with `Net.MAX_PLAYERS = 4` including the host. Keep `create_server(PORT, MAX_PLAYERS - 1)`. Clients request actions. The host decides movement, collisions, pickups, shots, damage, clocks, score and round transitions. This model trusts the host and suits private rooms.

1. Add an explicit `driver_peer_id` and stable slot to each spawn. Keep the same paths on all peers. Let only the server invoke `MultiplayerSpawner.spawn()`. The custom factory returns an unparented kart. Limit the kart spawner to four. Use a separate parent for projectiles.
2. In one change, remove recursive client authority from `_make_player`, switch `_remove_player` to look up the driver ID, and change local input and camera checks to compare that ID with `multiplayer.get_unique_id()`. Keep world simulation on the host. A client must never steer every server-owned node.
3. Replace the prototype's transform replication with the snapshot stream below. Remove the old position and rotation tracks before enabling snapshots. Remove the synchronizer if unused. Never let two systems write the same transform. Use the same input validation code for the local host, without looping commands through RPC twice.
4. Keep network endpoints under stable paths such as `/root/Net`. On receipt, read `multiplayer.get_remote_sender_id()` immediately. Map it to the accepted roster. Validate protocol version, round, slot ownership, sequence window, finite values, legal buttons, rate, cooldown, ammunition and life state. Never trust a claimed sender, transform, victim, score or amount of damage.

### Initial packet plan

| Direction | Delivery | Contents and cadence |
| --- | --- | --- |
| Guest → host | Channel 1, unreliable ordered, 30 packets/s | Sample at 60 Hz. Include the current life ID. Pack two new tick commands plus two previous ones for loss recovery. Each has sequence, quantized steer and throttle, drift, held fire and fire-press ID. Pad to fixed size. |
| Host → guests | Channel 2, unreliable, 20 snapshots/s | Latest complete kart states with round, host tick, last processed input per driver, life ID, pose, velocity, drift, boost expiry, HP, shield, weapon, charges and respawn tick. Drop stale samples by tick. |
| Both directions | Channel 0, reliable, on change | Handshake, profile, ready, load acknowledgements, phase with start/end ticks, roster, corrections to persistent state and final results. Only host publishes outcomes. |
| Host → guests | Channel 3, reliable, on event | Numbered pickup, shot, impact, KO and respawn events. Include server tick, round and entity ID. Include shot origin and initial velocity for local visuals. |
| Both directions | Channel 0, unreliable, 2 Hz | Timestamp echo for clock offset, round-trip time (RTT) and jitter. Keep this independent of ordered inputs. |

Use application channels 0–3 on both ends and exercise each in the connection test. Bound packet sizes. Target ≤ 1,100 bytes per gameplay payload. Never send scenes, resources, names or the full scoreboard every physics tick. Derive projectile visuals from shot parameters, then correct bounces and terminate on host events. Deliver a periodic reliable state check every 2 s including crate deadlines and active entity IDs for repair. Split it into bounded records if needed. Include server tick and round ID in each record.

### Handling latency and loss

- **Input.** The host consumes at most one command per driver per tick. Keep a small jitter queue, discard duplicates and skip gaps after a bounded wait. Carry the last analog controls briefly with fire released. After 150 ms without fresh input, steer neutral and coast. A repeated press ID cannot spend two charges. Reject stale inputs after death or round change.
- **Local kart.** Apply steering next physics step. Buffer up to 120 unacknowledged ticks. On a snapshot, restore authoritative movement state, discard acknowledged commands and replay the rest with the same movement step and static collision. Never replay pickups, audio or damage. Smooth only the visible correction over about 100 ms. Snap and clear history on respawn, a buffer overrun or error above 2 m. Do not assume networked Jolt physics is deterministic.
- **Other karts.** Render about 100 ms behind estimated host time, interpolating position and shortest-path yaw. Adapt within 75–150 ms for jitter. Extrapolate at most 100 ms, then hold. Never interpolate across a teleport or different life ID.
- **Shots and results.** Show immediate local muzzle feedback. Match the returned event to the press ID and suppress duplicate VFX. Host-confirm hits and KOs. No client hit claims or rewind in the first release. Store the latest revision per entity so late events cannot revive an expired projectile or overwrite newer HP.
- **Clock.** Estimate host tick from timestamp echoes, favoring low RTT samples. Show the ceiling of remaining seconds, clamped at zero. Only the host ends the round. Ignore past-round packets regardless of delivery order.

### Performance targets to measure

These are budgets for a release build. They have yet to be measured. Log the build, CPU, GPU, resolution, player count, test duration and network conditions. Measure round-trip time separately from local response. A host across the world can still have high RTT.

| Metric | Initial pass criterion | Measurement |
| --- | --- | --- |
| Local steering response | 95th percentile ≤ 33 ms at 60 FPS | Timestamp sampled input and first rendered pose using that command. This excludes monitor latency. |
| Simulation | 60 physics ticks/s, host physics p95 ≤ 8 ms | Four karts, all weapons in use. Record spikes and missed ticks. |
| Visuals | Target 60 FPS at 1080p, p95 frame ≤ 16.7 ms and p99 ≤ 33.3 ms | Profile a full match after warm-up on the development RTX 3060 Ti. Record another machine separately. |
| Corrections | p95 ≤ 0.5 m before smoothing at 80 ms RTT, ±10 ms jitter, 1% loss | Compare predicted and authoritative state at the same acknowledged tick. Exclude deliberate teleports. Count hard snaps separately. |
| Bandwidth | Average ≤ 10 KiB/s upstream and ≤ 30 KiB/s downstream per guest | Measure bytes on the wire for an active round. Check host outbound total for three guests, including retransmits. |
| Round integrity | Zero duplicate KOs, double grants or differing final tables | Compare per-peer round ID, event IDs and final rows. Require agreement even in the degraded test. |

If corrections fail, graph acknowledgement age and input gaps first. If remote motion stutters, inspect buffer underruns. If GPU time fails, reduce shadow distance, transparent overdraw and decorative particles before reducing simulation frequency.

## 4. Switchyard

A sunlit cargo terminal with a raised sorting deck. The deck gives longer sightlines but exposes the kart from four directions. The outside route offers a sweeping drift, a boost pad and a way to break pursuit. A stationary crane beyond the north wall and a striped water tower to the south make headings recognizable from a low camera.

**Blockout.** Use meters, Y up, north along −Z and origin at the center of the floor. Build `scenes/arena_courtyard.tscn` with named marker groups. Use Switchyard as its display name.

```text
                    NORTH · CRANE
        ╭───────────────────────────────╮
        │ S     C       »       C     S │
        │         P     C     P         │
        │               ↑               │
        │ »     C   ←  [C]  →   C     » │
        │               ↓               │
        │         P     C     P         │
        │ S     C       »       C     S │
        ╰───────────────────────────────╯
                 SOUTH · WATER TOWER
   S spawn    C crate    P cover    » boost
   [C] raised deck       arrows = ramp axes
```

| Element | Placement in X/Z | Driving constraint |
| --- | --- | --- |
| Perimeter | 64 × 64 m, rounded 6 m corners, 3.5 m bumpers | Continuous collision and smooth joins. A hidden upper barrier catches launches. Count a fall below Y = −5 m as out of bounds. |
| Deck and ramps | 16 × 16 m, height 1.8 m. Four 8 m wide ramps run from radius 8 to 16 m on cardinal axes. | Flush seams and matching collision. Test entry from both directions at 22 and 31 m/s. |
| Cover | Four chamfered 4 × 4 m stacks centered at (±13, ±13), 3 m tall | Keep at least 7 m clear between each stack and the adjacent ramp lane. Block splash and camera clipping. |
| Spawns | Four corners (±24, ±24) facing inward | Equal distance to first pickup, no starting overlap or crate under a kart. |
| Crates | Center, (0, ±18), (±18, 0), and (±15, ±24) | Nine distinct IDs. Bob only the mesh. The host uses a stationary trigger. |
| Boost pads | (0, ±26), (±26, 0), tangent to the loop | 1.2 s boost on entry. Require exit before retrigger. Use markings readable from either direction. |

At 22 m/s the full width takes roughly 2.9 s to cross. Playtest the turn into cover, time to first pickup and time between encounters with two and four players. If players hit walls more often than they meet opponents, widen corners or adjust yaw before adding clutter.

## 5. Interface

**Visual language.** Use dark petrol panels (`#102337`), warm white text (`#FFF7E8`), lime primary controls (`#C5F34C` with dark text), cyan navigation (`#52D9F5`) and orange danger (`#FF7048` plus an icon). Use a wide, slightly slanted Thokocar wordmark and tabular digits for time and ammo. Repeat the same clipped corner and paired stripe on menus, fins and track signs. Keep the road center clear.

| Screen | Hierarchy and behavior |
| --- | --- |
| Garage | Show a three-quarter view of the selected kart on the left. On the right, show the name, paint, prominent **Host room**, IP field and **Join room**. Default to `127.0.0.1` for local tests. Put validation next to the field. Enter submits while editing IP. |
| Ready room | Four stable rows with slot badge, paint pattern, name, host crown, ready text and ping. Guests toggle **Ready**. Host sees **Start match** and a specific waiting reason. Always show Leave. |
| Race HUD | Top left compact standings, centered `03:00`, top right last three KO messages fading after 4 s. Bottom left HP value and bar, bottom center drift segments, bottom right pickup icon, charges and key. Reserve center for countdown, respawn and brief hit cues. |
| Options | Show controls, master/music/SFX, camera shake, reduced motion, graphics quality and Leave. Return focus to the previous control on close. Clear held fire on focus loss. Save local preferences in `user://`. |
| Results | Winner or shared winners, final rank, name, KOs and deaths. Show rematch votes, host controls, Leave and a waiting state for clients. |

Trim names to 1–16 visible characters, reject control characters and render as plain text. Supply a slot-based fallback for empty names. Distinguish duplicate names by slot. Pair coral, blue, gold and mint paint with four different shapes and numbers. Do not depend on red versus green for ready, HP or danger.

Design at 1920 × 1080 with anchored containers and 4% safe margins. At 1280 × 720 keep body text at least 16 px and buttons at least 44 px high. Test 4:3, 16:9 and 21:9, long names, keyboard-only navigation and 125% UI scale. Collapse the feed before it overlaps the timer. Use visible focus rings, a 4.5:1 body text contrast target and a non-flashing low-health warning.

## 6. Art and sound

**Direction.** Build chunky, open-wheel electric karts with visible suspension, oversized tread and two upright battery fins behind the driver. Give the nose a broad protective bumper and an asymmetrical number plate. Match each slot's paint stripe to its HUD badge. Use saturated cyan on boost lanes and gold on charge crates. Desaturate scenery behind the playfield. A player should recognize an armed mine by its silhouette even in a grayscale capture.

Use a bright sky, one directional sun, soft contact shadows and warm concrete against blue distance haze. Keep translucent effects short and away from the crosshair area. On Low, shorten shadow range, reduce particle counts and disable decorative reflections. Retain projectile trails, shield outlines, mine warnings and navigation marks on every preset.

**Production checklist.** These paths are future deliverables. Import original or licensed assets and record sources and licenses. Keep a primitive fallback for each gameplay mesh. Verify scale, pivots and −Z forward in Godot before replacing a placeholder. Share materials, instance repeated static props and keep collision shapes simple.

### 3D Models (`.glb`, Y-up, meters, floor pivot unless specified)

| File | Approx Triangles | Pivot & Hierarchy Notes |
| :--- | :--- | :--- |
| `assets/models/kart_body.glb` | `1,500 - 3,000` | Forward along `-Z`. Separate mesh nodes `Chassis`, `SteeringWheel`, `BoosterLeft`, `BoosterRight`, `WeaponMount`. |
| `assets/models/kart_wheel.glb` | `250 - 450` | Centered at axle origin so script spins `rotation.x` cleanly. Instanced 4 times (`FL`, `FR`, `RL`, `RR`). |
| `assets/models/driver_stylized.glb` | `1,200 - 2,500` | Seated rig (`Hips`, `Spine`, `Head`, `ArmL`, `ArmR`) parented inside kart cockpit. |
| `assets/models/charge_crate.glb` | `200 - 400` | Centered `1.2 m` beveled cube with a paired lightning-stripe symbol on each side. |
| `assets/models/rocket.glb` | `250 - 450` | Nose pointing `-Z`, rear nozzle anchor for flame particles. |
| `assets/models/mine.glb` | `300 - 500` | Flat disc with top emissive dome node (`BlinkLight`) for armed state. |
| `assets/models/cannonball.glb` | `200 - 320` | Smooth low-poly iron sphere (`0.45 m` radius). |
| `assets/models/arena_props.glb` | `800 - 2,000` | Modular bumper wall segment, ramp wedge, chamfered stack, tire stack, and boost pad arrow mesh. |

### Textures & Materials (`.png`)

- `assets/textures/floor_grid.png` (`1024x1024`) — Subtle light-gray asphalt/tile grid for clear speed perception.
- `assets/textures/wall_chevron.png` (`512x256`) — Yellow/dark-slate bumper stripe texture for arena borders.
- `assets/textures/boost_arrow.png` (`512x512`) — Scrolling cyan/lime chevron texture for floor boost pads.
- `assets/textures/crate_charge.png` (`512x512`) — Bright gold box face with dark lightning stripes.
- `assets/textures/particle_soft.png` (`128x128`) — Radial soft alpha circle for smoke, exhaust, sparks, and explosion puffs.

### Animations & Procedural Motion

| Target | Clip / Method | Details |
| :--- | :--- | :--- |
| Wheels (`FL`, `FR`, `RL`, `RR`) | Procedural (`kart_visuals.gd`) | Spin `rotation.x` proportional to forward velocity. Steer pivots `FL`/`FR` `rotation.y` up to `+/- 28 deg`. |
| Kart chassis tilt | Procedural spring lerp | Pitch backward slightly on boost/launch. Roll up to `8 deg` into turns for arcade feel. |
| Steering wheel & driver | Procedural + `AnimationPlayer` | Rotate `SteeringWheel` with steer input. Optional `idle_bounce`, `hit_flinch`, and `victory_wave` clips (30 FPS source). |
| Weapon crate | Procedural (`pickup_crate.gd`) | Continuous Y-axis spin (`90 deg/s`) and vertical sine bob (`0.18 m` amplitude). |
| Shield bubble | Shader / standard transparent mesh | Pulsing fresnel alpha shell around kart while `shield_boost` or spawn protection is active. |
| Explosion and impact | `GPUParticles3D` + camera shake | One-shot fiery burst (`0.45 s`), tire drift smoke puffs, brief local hit marker on confirmed KO. Never freeze physics. |

### Sound Effects & Music

| File | Format | Trigger |
| :--- | :--- | :--- |
| `assets/audio/sfx/engine_loop.wav` | Mono WAV (loop) | Interpolate `pitch_scale` from `0.75` (idle) to `1.85` (boost). |
| `assets/audio/sfx/crate_pickup.wav` | Mono WAV | Bright rising chime when collecting a charge crate. |
| `assets/audio/sfx/rocket_fire.wav` | Mono WAV | Punchy whoosh on rocket launch. |
| `assets/audio/sfx/blaster_shot.wav` | Mono WAV | Short snappy laser/pellet pop. |
| `assets/audio/sfx/mine_drop.wav` | Mono WAV | Metallic clunk when placing a mine. |
| `assets/audio/sfx/explosion.wav` | Mono WAV | Layered low boom + crackle on rocket/mine/cannon detonation. |
| `assets/audio/sfx/boost_pad.wav` | Mono WAV | Filtered synth sweep on boost pad or `shield_boost`. |
| `assets/audio/sfx/countdown_beep.wav` | Mono WAV | Short tone for `3, 2, 1` and higher pitch for `GO!`. |
| `assets/audio/sfx/ui_click.wav` | Mono WAV | Subtle click for lobby and pause buttons. |
| `assets/audio/music/arena_loop.ogg` | Stereo OGG (loop) | Upbeat arcade background loop played at `-14 dB` during `ACTIVE`. |

Add a ricochet clang, drift-charge tone, mine warning, shield break and separate start/end cues. Prioritize nearby hazards over distant motors. Cap simultaneous voices and pool repeated effects. Keep a readable fallback font, a licensed bold display font, the Thokocar application icon and five distinct weapon silhouettes on the art list. Test each icon at 32 px. Missing optional assets must leave working placeholders and silent audio.

## 7. Implementation order

**Standing instruction for all six phases** — Use Godot MCP and the Godot GDScript skill for project work. Use Blender MCP, Blender Core and the relevant specialist skills for asset work. Check for missing tools and install needed skills from reviewed sources. If a live connection fails, document the fallback and verify the result. Keep existing Blender scenes untouched unless the phase calls for asset work.

Use the existing Godot 4.8 standard project and typed GDScript. Work one phase at a time. Keep the prototype runnable at every checkpoint. Add test scenes under `tests/` with deterministic spawn positions and a controllable round clock. Keep test shortcuts out of release builds.

### Ownership and proposed paths

| File or directory | Responsibility |
| --- | --- |
| `autoload/net.gd` | Existing connection API, protocol versions, peer validation, packet routing, session teardown and statistics. |
| `autoload/game_state.gd` | Register as `GameState` after `Net`. Host owns roster, ready flags, phase, ticks, health and results. Clients display replicated data. |
| `scenes/main.tscn`, `scenes/main.gd` | Existing entry, arena lifecycle, kart spawner and UI routing. Keep scene paths identical across peers. |
| `scenes/player.tscn`, `scenes/player.gd` | Existing kart root, driver binding and camera. Delegate motion to `scripts/kart_motor.gd` and wheel/fin animation to `scripts/kart_visuals.gd`. |
| `scripts/net/` | Bounded input history, snapshot encoding, interpolation, reconciliation and clock sampling. Keep these independent of the HUD. |
| `scenes/arena_courtyard.tscn`, `scenes/pickup_crate.tscn` | Switchyard collision, markers, boost volumes and visible crate state. |
| `scripts/combat/`, `scenes/projectiles/` | Host weapon rules, damage, spawn selection and projectile lifecycle. Provide rocket, blaster bolt, mine and cannonball visuals. Shield attaches to the kart. |
| `scenes/ui/` | Garage, lobby, HUD, options, results and a shared theme. Subscribe to state changes. Never award points in UI code. |
| `autoload/audio_bus.gd`, `assets/` | Local audio routing and optional asset loading. Store models, textures, audio, fonts, UI icons and licenses separately. |

### Phase briefs for Codex

**Phase 5 checkpoint.** The garage previews paint. Tab navigates menus and expands standings during play. Settings persist master, music and effects levels, reduced motion and Low graphics. Reduced motion stops garage rotation, crate motion, drift smoke, boost jets and FOV changes. Low removes MSAA, sun shadows and drift smoke while retaining hazard cues. Switchyard has marked ramps, numbered freight panels and a procedural road surface. GameAudio loops the original 32-second Switchyard track and synthesizes motor, weapon and feedback sounds.

Run `godot tests/presentation.tscn` at 1024 × 768, 1280 × 720 and 1680 × 720. All three passed paint selection, settings navigation and layout checks with four maximum-length names. Use `godot --fixed-fps 60 tests/combat.tscn -- preview low` for the reduced-motion Low preview. Omit `low` for the normal view. Both passed combat assertions. Four local peers finished two short rounds with 67 of 5,692 datagrams dropped. Repeat on physical devices before release. Headphone balance and accessibility at custom OS scaling still need human playtesting.

**Phase 4 checkpoint.** Four local processes completed two abbreviated rounds with an attempted fifth connection during the full lobby. The typical profile dropped 67 of 5,683 datagrams. The degraded profile dropped 181 of 5,687 and checked blaster charge count and mine presence on all peers in addition to the rocket KO, protected respawn, rematch and reset. Run `python tests/links.py "PATH_TO_GODOT_CONSOLE" degraded --battle`. These tests use scripted positions and deterministic pickups. They do not measure a public internet session.

Run `godot --headless --fixed-fps 60 --quit-after 90 tests/combat.tscn` and verify all five PASS messages with no errors. These checks cover the 100 roll values, contested pickups, duplicate fire, damage, cover, mine placement and arming, cannon impacts and bounces, shield immunity, repeated contact and expiry. Cannon and turbo interactions still need live multiplayer playtesting. Keep mines at least 4 m from start pads and 1.3 m from each other.

**Phase 3 checkpoint.** Two local Godot 4.8 processes completed a real 10,800-tick match with scripted driving positions. The guest collected and fired twice, with duplicate requests for each pickup. The host recorded 40 HP after the first rocket and a KO after the refill. Both peers observed the protected respawn, one KO at results and zero after a shortened rematch. Run `godot --headless tests/rooms.tscn -- host battle full` and a second process with `guest battle full`. Omit `full` on both for a short run. Run `godot --headless tests/combat.tscn` for crate arbitration, refill timing, cover, shield and self-KO checks. Four-player combat and internet testing remain open.

**Phase 1 complete on loopback.** Two Godot 4.8 processes passed cancelled join, ready, loading, countdown, two shortened rounds, guest rematch voting and host exit back to the menu. The normal main scene also started without errors through Godot MCP. The results table shows zero KOs and deaths until Phase 3. LAN, four-player load and full-length matches remain untested.

**Phase 2 checkpoint.** Godot 4.8 debug processes ran two 5-second driving rounds per profile. Each process checked one local driver and camera, the same kart crossing the deck and reaching the far wall, then a forced respawn and rematch. The host injected a previous-life input after reset and verified an empty queue and neutral control. Client and host landing samples were within 0.06 m. The kart was built in Blender background mode and its exported wheel nodes and materials were checked through live Blender MCP.

| Local simulation | Datagrams dropped | Worst guest p95 position error at acknowledged input | Result |
| --- | ---: | ---: | --- |
| 2 players, no added delay | 0 / 848 | <0.001 m | Passed |
| 4 players, 40 ± 5 ms each way, 1% configured loss | 45 / 3813 | 0.009 m | Passed |
| 4 players, 75 ± 15 ms each way, 3% configured loss | 118 / 3809 | 0.018 m | Passed |

From the repository root run `python tests/links.py "PATH_TO_GODOT_CONSOLE" typical`. Substitute `degraded` or `local --drivers 2` for the other profiles. Python 3 relays loopback datagrams with seeded delay and loss. Run `godot --headless --fixed-fps 60 tests/driving.tscn` for the deck, boost, wall and drift-release checks. F3 displays the current visual correction after replay. The table instead compares positions at matching command numbers before replay.

These short headless tests exclude combat, device-to-device networking, real internet routes and release frame-time budgets. Repeat section 8 before release.

To repeat the smoke test, run `godot --headless --max-fps 60 --path . tests/rooms.tscn -- host` and then the same command with `guest` in a second terminal. Use the local Godot console executable if it is not on PATH. Check for PASS in both logs and inspect stderr. Only the test scene shortens the countdown and match clock.

Use each brief with sections 2–6 as the acceptance specification. At every step, report files changed, tests actually run, results and anything still unverified. Review the diff before committing each milestone.

1. **Rooms and lifecycle.** Keep the current capsules. Implement the profile handshake, ready room, host clock, scene-ready barrier, cancellations and rematch with a temporary results table. **Pass** when two local instances complete two short rounds, a join can be cancelled and both return to the menu after host exit.
2. **Driving and authority.** Implement the authority migration, input stream, snapshots, prediction and remote interpolation together. Build a primitive kart and the Switchyard blockout with working drift, ramps and pads. **Pass** when each window controls exactly one kart, both see the same landings, stale commands cannot steer after respawn and the overlay records correction size.
3. **First complete battle.** Enable only the rocket with a 100% roll for this phase. Add HP, immunity, collisions, KO feed, respawn, timer, final ranks and rematch. **Pass** when two players can finish a real three-minute match, agree on the winner and restart with no leftover entities. This is the first playable review point.
4. **All weapons and four drivers.** Restore the full weight table, add the four remaining pickups, run contention tests and tune cover, mine visibility and spawn safety. **Pass** when four players can finish, the fifth cannot enter and duplicate requests cannot grant extra hits or charges.
5. **Garage, HUD and art.** Replace placeholder art and panels, add audio, feedback and quality controls. **Pass** when navigation works with keyboard alone, long names fit, all threats remain visible on Low and camera motion can be reduced.
6. **Release candidate.** Run the matrix below on a Windows export. Profile real hardware, record failures and repeat after tuning. **Pass** only when the build and evidence identify the tested revision, no script or resource errors remain, and the desktop gates pass. Explicitly list any untested environments.

## 8. Verification and release

### Run the current prototype

1. Open `E:\WORK\GAME\godotgame1\new-game-project\project.godot` in Godot `4.8.stable.official.6b1d9928d`. The local executable is `E:\WORK\installed\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64.exe`. Other machines can open the repository's `project.godot` directly.
2. In **Debug → Customize Run Instances**, enable two instances and press **F5**. Confirm **Thokocar** in both windows.
3. Pick names and colors. Host in the first and join `127.0.0.1` in the second. Guest presses **Ready**, host presses **Start match**. After three seconds, use WASD or arrows to drive. Hold Shift or right mouse while turning above 10 m/s and release when charged. F3 toggles diagnostics. Escape opens leave confirmation. At results the guest votes before the host selects **Rematch**.
4. Collect a gold crate. Space or left click uses the displayed pickup. Hold for the blaster, tap twice at least half a second apart for Ricochet, move away after dropping a mine and drive into opponents during Turbo Shield. Stand clear of rocket splash. Crates refill in 8 s. A KO costs 3 s before respawn, then 2 s of protection unless you fire.
5. Close the host. Check the client shows its menu and a disconnect message. Loopback checks plumbing only. Use a second device for LAN tests.

### Test matrix for the planned game

| Test | Procedure | Expected result |
| --- | --- | --- |
| Rules | Advance a test clock through ticks 179/180 of countdown and 10,799/10,800 of play. Fire at the time boundary. | No early movement, no damage at or after end tick, no second results transition. |
| Authority | Send duplicate sequence and press IDs, stale round events, invalid steering and premature fire through the test harness. | No extra movement, charges, spawns or score changes. Legitimate input still works. |
| Combat | Contest one crate, shoot twice with rockets at an unshielded kart, test splash behind cover, simultaneous KOs, active and expired shields, blocked spawn pads and mine re-entry. | One award, 40 then 0 HP, cover works, one death per life, correct immunity, safe respawn after 180 ticks. |
| Room failure | Try malformed IP, busy host port, cancelled join, full room, late join, version mismatch and disconnects during loading, play and results. | Useful recovery text. Retry succeeds. No stale camera, input, room or frozen controls. |
| Local and LAN | Run two and four processes. Try a fifth. Run a complete match on two physical devices. | Correct roster, identical results, one camera per player. Log LAN separately from loopback. |
| Typical network | Apply 40 ms delay each direction for 80 ms RTT, ±10 ms RTT jitter and 1% packet loss. Drive tight turns for a full round. | Meet section 3 targets. Record correction percentiles, buffer underruns and actual RTT. |
| Degraded network | Test 150 ms RTT, ±30 ms jitter, 3% loss, then a short interruption. Restore traffic. | Warn on poor connection. No duplicate effects or scores. Recover to authoritative state or cleanly return to menu on timeout. |
| Visual stress | Four karts, drift smoke, blast overlap, active shield and moving camera. Test UI sizes and Low/High settings. | Readable hazards, no clipped labels, no wall penetration. Capture frame times after warm-up. |
| Soak | Run ten rematches. Log node count, active projectiles, signal callbacks and memory after each cleanup. | No accumulating entities, repeat callbacks or increasing idle memory trend. No errors in any instance. |

Record one row per test with build hash, scenario, hardware, peers, observed values, pass/fail and log or screenshot path. Mark skipped tests **untested**. Use accelerated clocks for rule tests and real time for performance tests.

### Distribution choices

- **Windows first.** Install matching export templates and create a Windows Desktop release preset. Export `Thokocar.exe` outside the source tree. Ship its matching PCK unless embedded. Launch on a clean machine without the editor and verify title, icon, audio, host/join and rematch.
- **Private rooms.** Start with LAN or a private virtual network. Guests use the host's reachable address. Loopback works only on the same machine. For direct internet testing, only the host needs inbound UDP 7654 reachable. Limit firewall scope to intended peers where possible. Router forwarding may fail behind carrier-grade NAT. Keep automatic port mapping disabled. Do not advertise an unauthenticated private host as a public service.
- **Browser feasibility study.** A browser build cannot use raw ENet UDP or the current Forward+ renderer. Prototype Compatibility rendering and WebRTC with signaling and relay fallback, or a compatible WebSocket server. Test actual browser latency and visuals before choosing a transport. Reuse rules and input formats. Do not assume a web client can join a native ENet room directly.
- **Future public play.** Evaluate region-based dedicated hosts, authenticated rooms, abuse controls and operating costs separately. A dedicated host takes no driver slot, so revisit the three-client limit before enabling it.

### Technical references

- [Godot high-level multiplayer](https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html) — RPC senders, paths, transfer modes, channels and lobby lifecycle.
- [ENetMultiplayerPeer](https://docs.godotengine.org/en/stable/classes/class_enetmultiplayerpeer.html) — UDP, default bind address and client capacity.
- [MultiplayerSpawner](https://docs.godotengine.org/en/stable/classes/class_multiplayerspawner.html) and [MultiplayerSynchronizer](https://docs.godotengine.org/en/stable/classes/class_multiplayersynchronizer.html) — custom spawns and authority-based property replication.
- [Godot web export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html) — rendering and platform constraints. Check the installed 4.8 class help when implementing against this build.
