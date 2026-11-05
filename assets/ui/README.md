# Field instruments / font provenance

The interface, geometric icons, layout and drawing code are original project work.
No ARC Raiders logo, screenshot, texture or extracted UI asset is shipped.

Bundled fonts (no system installation required):
- NotoSansSC-Bold.otf: Simplified Chinese Bold face extracted without glyph changes from NotoSansCJK-Bold.ttc, face 2. Used only for transparent field lettering, with the same SIL Open Font License 1.1 as regular.
- NotoSansSC.otf: Simplified Chinese face extracted without glyph changes from the installed NotoSansCJK-Regular.ttc, face 2, using fontTools. Noto CJK upstream: https://github.com/notofonts/noto-cjk . SIL Open Font License 1.1. Full distribution copyright and license: ../licenses/Noto-CJK.txt.
- FieldSans.ttf: unmodified DejaVuSansCondensed.ttf (local packaging filename only), https://dejavu-fonts.github.io/ . Bitstream Vera license and DejaVu changes public domain. Full distribution copyright and license: ../licenses/DejaVu-Font.txt.

Reference actually viewed at full 1600×900 resolution, not redistributed:
- Official PlayStation ARC Raiders product page: https://www.playstation.com/en-au/games/arc-raiders/
- Screenshot 01: https://gmedia.playstation.com/is/image/SIEPDC/arc-raiders-screenshot-01-en-20may25?$1600px$

Visual observations: the over-shoulder figure occupies the left foreground, leaving clear spatial information on the right; warm sandstone daylight is balanced against cold shadow. The promotional image has no HUD, so no claim is made to have copied or directly studied a HUD in this image. The original interface translates its atmosphere into warm off-white narrow labels, restrained amber attention markers, broad negative space, small corner instruments and context-only interaction progress. Large menu surfaces occur only when the world is paused, never during traversal.

HUD integration: replace the legacy CanvasLayer script with scripts/ui/field_hud.gd. Bind player_path (default ../Player), mission_path (default ..); mission group and field_controls group are automatically discovered. 1280×720 design coordinates scale uniformly with viewport size. Gameplay data is read from get_ui_state(); developer metrics are off by default. ESC/Start pauses, TAB reads inventory, H toggles controls and F1 toggles telemetry. Menus delegate pause/capture to FieldControls when available and fall back to SceneTree pause otherwise.

Pause additionally exposes a real sensitivity slider and invert-Y checkbox connected to FieldControls; no restart is necessary. Pickup and relay notifications are emitted only from the mission's interaction_committed signal, not inferred or decorative. They display for 2.8 seconds of unpaused play. The original checkbox vector artwork is generated in code. tests/test_field_hud.gd also instantiates the full field scene and verifies these widgets alter the actual camera, menu input cannot move the player, and real mission signals produce distinct notifications.

## Chinese font subset for repository transfer (2026-11-05)

The bundled Noto Regular and Bold faces are now fontTools Unicode subsets of the same extracted faces described above. Their glyph outlines, family names, API paths, and metrics were not redesigned. The subset retains every current script/scene character supported by the original fonts (334 characters, including 231 Chinese characters), every originally supported Basic CJK character (U+4E00–9FFF), CJK punctuation/kana (U+3000–30FF), and fullwidth forms (U+FF00–FFEE), with default shaping retained. Each face contains 21,554 mapped Unicode characters and 39,491 glyphs.

Regular is 11,119,628 bytes; Bold is 11,466,220 bytes. All 334 currently used, originally supported characters were checked against the original faces: zero changed outlines or horizontal metrics; units per em, ascent, descent, and line gaps also match. Unused glyphs outside the retained coverage may be absent. Both files remain ordinary OTF files, so no download or restore step is required before opening the project.

Source/candidate SHA-256 hashes, sizes, coverage, and verification results are recorded in `../licenses/Noto-subset-verification.json`. SIL OFL 1.1 and original copyright metadata are retained. The source notices declare no Reserved Font Names.
