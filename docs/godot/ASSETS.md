# Media provenance

[ASSETS.csv](ASSETS.csv) lists every tracked media path in the [TypeScript baseline](https://github.com/SundreamSoftware/PoopClicker/tree/bdfac90c1b0c4616f3f38dd66c76a6ce944e957e). The comparison target is the [native build tree](https://github.com/SundreamSoftware/PoopClicker/tree/feature/godot-migration/godot). Each row records the repository-relative source path, byte length, Git blob SHA-1 and any byte-identical media paths under `godot/`. A blank final field means no exact copy. Read identity as file provenance only. It cannot establish runtime use or feature parity.

| Format          | Source paths |           Bytes | Paths with a match | Distinct matching Godot paths |
| --------------- | -----------: | --------------: | -----------------: | ----------------------------: |
| PNG             |          135 |     105,824,533 |                 74 |                            72 |
| SVG             |          285 |       1,193,176 |                 11 |                            11 |
| WebP            |           37 |       1,690,536 |                  0 |                             0 |
| MP3             |            4 |          76,243 |                  4 |                             4 |
| Fonts and video |            0 |               0 |                  0 |                             0 |
| **Total**       |      **461** | **108,784,488** |             **89** |                        **87** |

The baseline contains 431 unique media blobs. The inventory includes duplicate Android resolutions, store art, earlier visual variants and animation frames. It excludes generated Godot imports, documentation captures, CSS, executable code and Android resource descriptors. The legacy XML resources under `android/app/src/main/res/` define launcher vectors, adaptive icons, splash composition and colors. Their raster inputs appear separately in the CSV.

## Native mapping

- The port retains the P4 environments, expressions, skin materials and thumbnails, chest and flush sequences, shower frames, Android launcher artwork and all four recorded taps. The current reward renderer uses the original procedural meshes in `godot/motion/meshes/` and the Flush shader in `godot/motion/`. The earlier sequences remain available as reference assets. Rebuild the hinged models from the repository root with `godot --path godot --script "$PWD/tools/godot/bake_chest.gd"`.
- The two original instrumental loops and four reward cues are under `godot/motion/audio/` in Ogg and WAV format. GameAudio supplies the remaining synthesized cues and adjusts the four original tap start times in playback. The historical CSV catalog covers the previous project's media. These new assets were made for the native game.
- All eleven copied SVGs match their original bytes, including the five older `nav_*.svg` files. The active navigation in `main/main.gd` uses six distinct SVGs in `assets/P1_ui/nav/` named `play`, `shop`, `daily`, `achieve`, `collection` and `settings`. Those six files and `assets/fonts/Nunito_700Bold.ttf` account for the seven new media paths among the 94 native files. The Nunito license is in `assets/fonts/OFL.txt`.

To reproduce the comparison, read both trees with `git ls-tree -rlz <revision>`, filter media by extension and join source rows to native paths on the blob ID. Verify a single row with `git rev-parse <revision>:<path>` and `git cat-file -s <blob-id>`. Keep duplicate paths so totals remain auditable.
