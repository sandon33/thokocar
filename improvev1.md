# Thokocar · Improvement V1

**Design proposal only · Phase 6 on hold · Baseline [3b6b2e1](https://github.com/sandon33/thokocar/commit/3b6b2e11cee116aa6d51867b31f38502f4a94b62)**

The next playtest should let **one host and five guests** finish a three-minute battle, identify each of the six drivers by their slot markings, and understand what hit them even when several weapons go off at once. Keep free-for-all rules, the existing five pickups, Windows desktop, Godot 4.8, typed GDScript and ENet UDP 7654. No release build or Phase 6 work is scheduled here.

**Priority order** — First make six drivers work on a plain test surface. Then test the new routes. Add the final art, animation and effects once the sightlines and spawn distances feel fair. Keep the current four-player build available for comparisons.

## 1. Six-player conversion

The current build accepts three guests. The lobby, spawn list and tests also assume four players. Changing only the network limit would let drivers enter a room that cannot display or spawn them correctly.

| Area | Existing dependency | Planned change and check |
| --- | --- | --- |
| Connection | `autoload/net.gd` uses `MAX_PLAYERS - 1` | Set the shared total to six and retain the subtraction. Five remote peers plus the host fill the room. Reject the seventh. Keep two as the minimum. |
| Registration | `autoload/game_state.gd` starts the slot search at zero and clamps paint to 0–3 | Reserve the first free slot atomically. Refuse if none is free. Never fall back to an occupied slot. Validate paint against the palette length. Increment protocol 5 to 6 and reject incompatible rooms before spawning. |
| Spawning | `scenes/main.tscn` limits the spawner to four. `main.gd` indexes spawn positions directly. | Set the kart limit from the shared capacity. Check six unique transforms before Ready can advance. Associate each slot with a spawn ID and heading. Reuse a vacated slot only in the lobby. |
| Map | `scenes/switchyard.gd` creates four starts inside a four-direction geometry loop | Generate starts separately from walls. Keep four sides, four wheels and the four-command loss recovery batch. Use the active map for initial spawn, rescue, mine exclusion and respawn. |
| Screens | `main.gd`, `garage.gd`, `instruments.gd` contain fixed labels, rows and offsets | Derive counts from capacity, including the garage banner, ready list, results, Tab standings and rematch votes. Preserve slot number when ranks change. |
| Combat | `scenes/combat.gd` selects a safe pad and tracks per-target ram timers | Reserve simultaneous respawns in slot order. Ignore left players. Clear old life and contact state. Preserve 3 s respawn, 2 s immunity, early shield exit on firing and 4 m mine exclusion. |
| Tests | `tests/links.py` accepts 2 or 4, `rooms.gd` rejects the fifth, `presentation.gd` creates four rows | Exercise 2–6 drivers. The fifth and sixth must join. Probe a seventh in a full lobby. Keep the existing 2- and 4-driver regressions. |

### Network budget

The current host broadcasts one snapshot per kart every three physics ticks. At 60 Hz, four karts × three guests × 20 updates gives **240 recipient deliveries/s**. Six × five × 20 gives **600/s**, a 2.5× increase. These are logical deliveries, not measured UDP packets.

- Profile first. Record actual bytes per guest, total host outbound traffic, physics time, acknowledgement age, prediction error and hard snaps. Keep the 60 Hz simulation, 30 input batches/s and 20 snapshot updates/s for the first comparison.
- If overhead is high, combine six compact kart records into one snapshot per recipient per update. Target 100 recipient deliveries/s, with a measured payload below 1,100 bytes. Retain round, tick, driver ID, life, acknowledgement, pose, velocity and motor timers. Split records if needed. Never drop life or round validation.
- Send gameplay decisions once. Generate wheel motion, smoke, floating text, debris, lights and audio locally. Key one-shot effects by round and event ID so prediction and replay cannot duplicate them.
- Keep direct private rooms. If a guest leaves during play, remove their hazards, retain a Left row and continue with at least two players. Host exit returns everyone to the garage.

## 2. Switchyard expansion · Dock Six

**Proposed layout** — Extend the bright industrial yard into an 80 × 72 m freight terminal with three choices on each lap. Take the exposed center bridge for a quick shot, cut through a covered loading lane to break pursuit, or drift around the perimeter for speed. The current 64 × 64 m floor gives 1,024 m² per driver at four players. The new floor gives 960 m² at six, before obstacles. This keeps encounter density close to the original.

Keep the same map for two to six drivers at first. If two-player matches become quiet, test a shorter inner loop before making a second map.

| Landmark | Driving purpose | Visual cue |
| --- | --- | --- |
| North crane | Long straight with two exits to cover | Amber crane, suspended cargo outside play, bay numbers 01–02 |
| Central loading bridge | 16 × 16 m deck at +1.8 m, four 8 m wide ramps at least 8 m long | Warm ramp stripes, white edges and a visible center crate |
| East and west freight lanes | Staggered container islands around X ±20, Z ±10. Leave at least 8 m of clear road. | Cyan east doors, coral west doors, repeated E/W signs |
| South tank yard | Sweeping turn and a safe route back to the center | Striped water tank, low rails and a clear view of the next exit |
| Outer loop | Overtaking and recovery. Four tangential boost strips away from spawn lines. | Cyan ground arrows and continuous edge markings |

### First blockout coordinates

Meters in X/Z, origin at deck center, north along −Z. Floor Y is zero. Coordinates are starting points for testing. The diagram is schematic.

| Slot | Start | Face the first crate | Local identity |
| --- | --- | --- | --- |
| 1 | (−30, −24) | (−20, −24) | Coral · circle |
| 2 | (+30, +24) | (+20, +24) | Blue · diamond |
| 3 | (0, −28) | (0, −18) | Gold · triangle |
| 4 | (0, +28) | (0, +18) | Mint · square |
| 5 | (+30, −24) | (+20, −24) | Violet · star |
| 6 | (−30, +24) | (−20, +24) | Pink · cross |

```text
                       NORTH CRANE
     1 → C                 3                 C ← 5
                           ↓
             ▓             C             ▓
     BOOST                 ↑                  BOOST
               C     ←   [ C ]   →     C
     BOOST                 ↓                  BOOST
             ▓             C             ▓
                           ↑
     6 → C                 4                 C ← 2
                       SOUTH TANK
    C = crate       ▓ = cover       [ ] = raised deck
```

- Use opposite pairs for two and four drivers. For three, start with a triangle such as 1, 5, 4. For five, rotate the empty pad between rematches. Keep assignments on the host and send them with the roster. The diagram shows the six-player arrangement.
- Start with nine crates. Six sit 10 m from their assigned starts, two at (±18, 0) and one on the deck. Keep the current 8 s cooldown. If six drivers spend too long empty, test two extra pads at (±30, 0) before changing cooldowns. Compare one variable at a time.
- Block direct corner-to-corner opening fire with short dividers at (−7, −24) and (+7, +24). Keep the center route open. Use low cover beside the ramps so the camera can retract without hiding the next turn.
- Place the four boosts near (±32, ±10). Test both directions at 22 and 31 m/s. Keep pads, crates and mines out of overlapping triggers. Preserve clear floor behind each mine placement. Use rounded perimeter collision, no snagging decorative rail colliders and a hidden upper barrier.
- For respawn, reject occupied or mined pads first, prefer pads out of enemy sight, then maximize nearest-enemy distance. Break ties by pad ID. Reserve each chosen pad before processing the next KO. If every pad is unsafe, retry and record the delay.

## 3. Interface and player identity

Keep the petrol background, lime primary button and paintable 3D garage. The new interface should answer three questions at a glance. Who am I? What can I fire? Who is winning?

| Screen | Proposed interaction | Pass condition |
| --- | --- | --- |
| Garage | Live kart left, name and six swatches right in two rows of three. Show the selected name, check mark and matching preview. Keep Host, Join by IP and Settings visible. | Complete a join with keyboard only. Editing the IP never steers or fires. |
| Ready room | Show 6 compact rows, numbered shape, name, host mark, Ready / Waiting and latency if measured. Show occupancy separately from ready count. | All six 16-character names fit. Start stays disabled until all guests are ready. Explain exactly who is missing. |
| Driving | Keep road center empty. Timer top center, top three plus local rank on the left, three fading events on the right. Bottom strip shows HP, speed, drift state, weapon icon, charges and current input glyph. | A driver in sixth still sees their rank. A shield timer cannot hide HP. No duplicated local row. |
| Hold Tab | Center a six-row table with rank, slot, name, KOs and deaths. Let names shrink or ellipsize before numeric columns. | Exact ties share rank. Preserve full names in the detailed view when space allows. |
| KO and respawn | Show who scored, weapon silhouette, return countdown and shield expiry. Select a safe camera angle before control resumes. | No camera jump through scenery, accidental shot or old-life steering. |
| Results | Winner or shared winners above a six-row table. Show Left separately and votes as a count. Keep Rematch, Lobby and Leave visible. | With six long names and 125% UI scale, the list scrolls independently and actions stay reachable. |

**Accessibility** — Keep text and symbols alongside color. Slot identity stays fixed even if two people choose the same paint. Test 1024 × 768, 1280 × 720, 1920 × 1080 and 2560 × 1080 at 100% and 125%. Retain visible focus, readable disabled reasons, 44 px primary targets, high-contrast mine cues and independent audio controls. Reduce camera shake, FOV pulses and ambient motion together.

## 4. Free asset shortlist

The five Kenney ZIPs below were downloaded into memory and inspected for filenames and formats. Each included a License.txt. The publisher pages list [CC0](https://creativecommons.org/publicdomain/zero/1.0/). No archives, models, images or scripts were installed in this documentation pass. The short SHA-256 prefixes identify the reviewed archives. Recheck the terms if a pack changes.

| Publisher and download page | Verified archive contents | Proposed use | SHA-256 prefix |
| --- | --- | --- | --- |
| [Kenney · City Kit Industrial](https://kenney.nl/assets/city-kit-industrial) | 37 GLBs, including shipping-container-a.glb, -b and -c | First choice for freight lanes. Repaint selected containers and use a few buildings beyond the wall. | 5b381164e576 |
| [Kenney · Racing Kit](https://kenney.nl/assets/racing-kit) | 112 GLBs, barrierRed and barrierWall previews | Evaluate barriers and track dressing against the existing kart. Keep the current smooth road collision. | 8a71ea162193 |
| [Kenney · UI Pack](https://kenney.nl/assets/ui-pack) | 434 SVGs, 870 PNGs, two TTFs and six OGGs | Select arrow, check and navigation shapes. Recolor to the existing theme. Compare small text at 720p before replacing any font. | a8a14a234911 |
| [Kenney · Input Prompts](https://kenney.nl/assets/input-prompts) | 1,504 SVGs and 3,056 PNGs | Select only keyboard and mouse prompts for driving, drift, fire, Tab and Escape. Keep plain text fallback. | ac2fcf599080 |
| [Kenney · Particle Pack](https://kenney.nl/assets/particle-pack) | 193 PNGs including transparent flame_01.png through flame_06.png | Try flame sprites for exhaust and choose soft textures for sparks and smoke. Skip the Unity package. | b631d4b07f70 |

**Optional animation reference** — [Quaternius · Universal Animation Library](https://quaternius.com/packs/universalanimationlibrary.html) lists CC0 and free and paid editions. Only the publisher page was reviewed. Check the free edition's clips, skeleton, export format and terms before selecting a file. The current kart uses separate parts. Create seated steering, lean and recoil specifically for its cockpit. Evaluate an external humanoid rig only for a podium driver if it improves the result.

### Asset intake for a future implementation pass

1. Start with one container, one barrier, one key prompt and one flame. Inspect at actual chase-camera distance on High and Low. Reject assets that hide a kart, resemble a pickup, or introduce excessive materials.
2. Use Blender MCP and the relevant modeling, optimization, export and QA skills in an isolated working scene. Keep the existing unsaved scene intact. Normalize metric scale, pivots, face normals and transforms. Export GLB with Y up and kart forward −Z. Preserve the four wheel names and the Paint material binding.
3. Use Godot MCP and typed GDScript conventions. Keep the road and gameplay colliders separate from visual meshes. Batch repeated static props, share materials, use distance detail and disable collision on skyline scenery. Avoid importing duplicate formats and demo projects.
4. Record title, creator, source link, archive version or full hash, download date, original license and edits with each adopted pack. Retain licenses and only the used assets. Keep the existing models and UI as fallbacks until the replacements pass visual and performance checks.

## 5. Animation and VFX direction

Every cue should communicate something a player can act on. Animate visual children locally. Host decisions still determine pickups, hits, damage, respawns and score.

| Moment | Animation and timing targets | VFX and sound |
| --- | --- | --- |
| Garage and paint | Wheel turn on selection, helmet glance, 160 ms paint blend. Ease to a fixed three-quarter view. | Single confirm click. Show swatch selection instantly, even with motion disabled. |
| Join and Ready | Slot slides in over 160 ms. Ready check settles in 120 ms. | One soft tick per confirmed change. Preserve focus when the roster refreshes. |
| Countdown | Compress suspension slightly, then release on GO. | Keep numeral changes on host ticks and use a distinct final tone. |
| Driving | Match wheel spin to traveled distance. Steer fronts up to 28°, lean driver into turns and pitch chassis on throttle or braking. | Brake lights, tire slip marks and speed-linked motor pitch. Keep collision upright. |
| Drift and boost | Three fin segments fill during 0.75 s charge. Release with a short rear squat and jet extension. | Smoke follows rear contact points. A rising tone and steady READY symbol announce full charge. Keep the gauge on Low. |
| Ramp and landing | Ease into slope, lift wheels in flight, compress for 100 ms and settle in 180 ms on contact. | Dust only once per landing, scaled by vertical speed. No replayed landing bursts after corrections. |
| Crate | Rotate and bob only the mesh. On collection, fold inward for 120 ms. Restore to full size after the host timer. | Gold shards and a single pickup tone. Display the awarded icon immediately after confirmation. |
| Rocket | Recoil and exhaust cone, then directed trail. | Hot core, expanding ring and fading smoke. Keep the 4 m blast boundary readable. |
| Blaster | Brief alternating emitter kick per confirmed bolt. | Cyan bolt, compact hit spark and capped audio voices. Never flash the whole screen at the firing rate. |
| Mine | Lower onto the ground, deploy ring and arm over 0.8 s. | Red beacon, striped ring, warning chirp and a stable danger symbol in reduced motion. Show the 2.6 m trigger radius when nearby. |
| Ricochet | Spin the striped ball along its trajectory. | One spark fan and metallic ping per server bounce. No extra hit on visual correction. |
| Turbo Shield | Shell expands around the kart and contracts at expiry. | Cyan edge, four-second timer, ram contact ripple. Distinguish two-second spawn immunity with a different symbol. |
| Damage and KO | Helmet flinch, short chassis kick, then a non-colliding visual breakup. | Directional hit mark, low-health icon, compact burst, three-second return countdown. Never stop multiplayer time. |
| Respawn and results | Reassemble at the new pad. At results, stagger winner wave, wheel turn and runner-up poses. | Clear previous trails and camera offsets. A shared win gets equal framing. Confetti stays behind the results text. |
| Background | Slow crane hook, tank beacon, flags and distant freight motion. | Keep moving scenery beyond the playable boundary. Freeze decorative loops on Low or reduced motion. |

### Readability and performance budgets

- Draw danger zones, armed mines, projectile silhouettes, HP, charge counts and immunity before decorative particles. Reduce smoke density first. Cap simultaneous large bursts at four on High and two on Low, while retaining a simple impact ring for every explosion.
- Start with 24 pooled impact emitters, 12 reusable positional effect voices and 6 engine loops. Favor local feedback and nearby threats. Measure peak load before increasing any pool. No per-frame creation of textures, meshes or audio samples.
- Clear effects, audio loops, timers and camera history on despawn, rematch and host loss. Key bounce cues by shot ID **and** bounce index. Never reuse a previous round's effect ID.
- Aim for 60 FPS at 1080p, p95 frame time ≤16.7 ms, host physics ≤8 ms p95 and p95 correction ≤0.5 m in the typical profile. These are six-player test targets. Existing four-player results do not establish them.

## 6. Playtest sequence and sign-off

| Order | Review build | Pass condition |
| --- | --- | --- |
| 1 | Six-slot room and plain arena | Join 2, 3, 4, 5 and 6. Reject a seventh without displacing anyone. Test simultaneous joins, cancel, release and rejoin, and mismatched builds. Exactly one local camera and input owner per window. |
| 2 | Dock Six blockout | Each opening pickup is within 0.5 s of the others on equal input. Run 20 starts per slot. Inspect all ramps at normal and boost speeds. No starting crash, trapped camera, blocked respawn or mine inside a protected pad. |
| 3 | Six-player combat | Six players contest one crate. One grant, one cooldown. Trigger simultaneous KOs, mines, ricochets and overlapping shields. Compare HP, weapon charges, KOs, deaths and the final table on every peer. |
| 4 | Network stress | Compare loopback, 80 ms RTT with ±10 ms jitter and 1% loss, then 150 ms RTT with ±30 ms jitter and 3% loss. Exercise all weapons, late packets and a brief interruption. Record actual RTT, bandwidth, p95 corrections, hard snaps and recovery. |
| 5 | Art and accessibility | Capture the garage, six long names, last-place HUD, busy bridge, Low hazards and tied results at every target aspect ratio. Test keyboard-only, muted sound, reduced motion and duplicate paints. |
| 6 | Endurance | Run a real 180 s round with six drivers, then ten rematches. Track frame time, memory, object counts and sound voices after cleanup. Check a host exit and one physical LAN session separately. |

For each run, save the build hash, hardware, driver count, profile, observations and pass/fail evidence. Mark unrun cases explicitly. **No six-player implementation, asset import or six-player test has occurred in this planning pass. Phase 6 remains paused.**
