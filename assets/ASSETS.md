# Thokocar Asset Provenance

## Original Assets (Project-Authored)

| File | Source / Tool | Details | License |
| --- | --- | --- | --- |
| `assets/models/barrier.glb` | Built in Blender 5.2 via live MCP (`Thokocar_Barrier` collection) | 9 beveled parts, box-projected `UVMap`, Y-up metric scale (`2.4 × 2.2 × 4.0 m`), `35,700` bytes. Passed `blender-asset-qa` (`pass: True`, 0 errors, 0 z-fighting). Paired with separate smooth `BoxShape3D` collider in `scenes/switchyard.gd`. | Project original |
| `assets/models/kart.glb` | `tools/build_kart.py` (Blender) | Paintable kart with 4 wheel nodes (`FrontL`, `FrontR`, `RearL`, `RearR`) and `Paint` material. | Project original |
| `assets/models/freight.obj`, `freight.mtl` | Project model | Freight container rib/panel overlay for Switchyard cover stacks. | Project original |
| `assets/models/rocket.obj`, `mine.obj`, `cannon.obj`, `ordnance.mtl` | Project models | Weapon projectile meshes. | Project original |
| `assets/audio/switchyard.ogg` | Project audio | 32-second looping Switchyard background track. | Project original |

## Pending External Packs (CC0 Shortlist — Manual Download Required)

Kenney's direct ZIP downloads are behind a client-side modal, so none have been auto-scraped or bundled yet. If adopted, download directly from the official pages, inspect `License.txt`, normalize in Blender, and record full SHA-256 hashes here:

- [Kenney · City Kit Industrial](https://kenney.nl/assets/city-kit-industrial) (CC0)
- [Kenney · Racing Kit](https://kenney.nl/assets/racing-kit) (CC0)
- [Kenney · UI Pack](https://kenney.nl/assets/ui-pack) (CC0)
- [Kenney · Input Prompts](https://kenney.nl/assets/input-prompts) (CC0)
- [Kenney · Particle Pack](https://kenney.nl/assets/particle-pack) (CC0)
