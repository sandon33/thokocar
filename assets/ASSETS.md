# Thokocar Asset Provenance

## Original Assets (Project-Authored)

| File | Source / Tool | Details | License |
| --- | --- | --- | --- |
| `assets/models/barrier.glb` | Built in Blender 5.2 via live MCP (`Thokocar_Barrier` collection) | 9 beveled parts, box-projected `UVMap`, Y-up metric scale (`2.4 × 2.2 × 4.0 m`), `35,700` bytes. Passed `blender-asset-qa` (`pass: True`, 0 errors, 0 z-fighting). Paired with separate smooth `BoxShape3D` collider in `scenes/switchyard.gd`. | Project original |
| `assets/models/cannon.glb` | Built in Blender 5.2 via live MCP (`V2_Cannon`) | Heavy `0.44 m` iron cannonball with steel collar & emissive amber hazard band, `39,488` bytes. `qa_pass=True`, 0 errors, 0 z-fighting. | Project original |
| `assets/models/rocket.glb` | Built in Blender 5.2 via live MCP (`V2_Rocket`) | Cream/coral rocket with 4 fins, steel nozzle & amber band, `31,128` bytes. `qa_pass=True`, 0 errors, 0 z-fighting. | Project original |
| `assets/models/mine.glb` | Built in Blender 5.2 via live MCP (`V2_Mine`) | Octagonal armored proximity mine with amber collar & emissive `BlinkLight` dome, `24,992` bytes. `qa_pass=True`, 0 errors, 0 z-fighting. | Project original |
| `assets/models/blaster_bolt.glb` | Built in Blender 5.2 via live MCP (`V2_Bolt`) | Tapered emissive cyan energy slug with bright tail, `6,476` bytes. `qa_pass=True`, 0 errors, 0 z-fighting. | Project original |
| `assets/models/charge_crate.glb` | Built in Blender 5.2 via live MCP (`V2_Crate`) | Beveled gold cargo crate with dark steel rims & cross-straps, `20,116` bytes. `qa_pass=True`, 0 errors, 0 z-fighting. | Project original |
| `assets/models/kart.glb` | `tools/build_kart.py` (Blender) | Paintable kart with 4 wheel nodes (`FrontL`, `FrontR`, `RearL`, `RearR`) and `Paint` material. | Project original |
| `assets/models/freight.obj`, `freight.mtl` | Project model | Freight container rib/panel overlay for Switchyard cover stacks. | Project original |
| `assets/models/rocket.obj`, `mine.obj`, `cannon.obj`, `ordnance.mtl` | Project models | Weapon projectile meshes. | Project original |
| `assets/audio/switchyard.ogg` | Project audio | 32-second looping Switchyard background track. | Project original |

## V3 runtime assets

| File | Origin | Use | License |
| --- | --- | --- | --- |
| `audio/engine.ogg` | Kenney Starter Kit Racing | Local engine loop | CC0 |
| `audio/impact.ogg` | Kenney Starter Kit Racing | Local bumper contact | CC0 |
| `audio/skid.ogg` | Landeplage, included in Kenney Starter Kit Racing | Tire slip and brakes | CC0 |
| `assets/qwantani_sunset_puresky_2k.hdr` | [Poly Haven](https://polyhaven.com/a/qwantani_sunset_puresky) | Dock Six sky and reflections | CC0 |

The [included racing kit README](../README.md) documents the audio credits. The current game uses the two loops and one impact directly. The racing controller, example vehicles, other sound libraries, optional plugins and demo projects are outside the V3 runtime selection.

## Pending External Packs (CC0 Shortlist — Manual Download Required)

Kenney's direct ZIP downloads are behind a client-side modal, so none have been auto-scraped or bundled yet. If adopted, download directly from the official pages, inspect `License.txt`, normalize in Blender, and record full SHA-256 hashes here:

- [Kenney · City Kit Industrial](https://kenney.nl/assets/city-kit-industrial) (CC0)
- [Kenney · Racing Kit](https://kenney.nl/assets/racing-kit) (CC0)
- [Kenney · UI Pack](https://kenney.nl/assets/ui-pack) (CC0)
- [Kenney · Input Prompts](https://kenney.nl/assets/input-prompts) (CC0)
- [Kenney · Particle Pack](https://kenney.nl/assets/particle-pack) (CC0)
