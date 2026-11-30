# User-selected Wenrexa component preview

Author: Wenrexa. Product/source page: https://wenrexa.itch.io/bigui . The author page currently labels the asset license CC BY 4.0: https://creativecommons.org/licenses/by/4.0/ . It also excludes some high-quality ability/item badges and sells them separately, so coverage of every illustration in the previews is not fully confirmed.

The user supplied the 2048×1173 original BIG UI Minimalism author preview and explicitly selected its circular map and portrait/status components. These PNGs are derivatives of that supplied preview, not an acquired paid source-art pack.

- player-stats-example.png: source rectangle (199,54)–(544,178), with an alpha silhouette around the original portrait, badge and red/blue bars. Opaque RGB pixels are preserved.
- map-terrain-example.png: circular terrain crop with static example markers/cone removed, so runtime markers can come from real world data.
- supply-red.png, console-white.png, exit-white.png: small marker silhouettes separated from the preview.

Runtime labels explicitly mark the portrait, HP/MP/level and terrain as examples. Live movement/cargo and map markers use actual game data. This is a private reference-based prototype. Do not treat it as an official Wenrexa pack or proof that all preview imagery may be publicly redistributed. Retain attribution and obtain permission covering the exact images, or replace them, before public/commercial distribution. No paid PSD/source pack was downloaded.

V5: player-portrait-reference.png is the portrait-only crop (201,54)–(319,178) from the same supplied preview. Red/blue bars and the configured level badge are now drawn natively from actual FieldVitals values. The circular map now renders the real scene; map-terrain-example.png and player-stats-example.png remain historical references and are not runtime terrain/bar sources. Portrait and symbol attribution/scope cautions above remain applicable.

The three symbol crops are retained for historical reference only. Runtime uses original geometric symbols, and all desktop export presets exclude these three preview-derived PNGs. The separate inventory atlas is also source-only: the three desktop presets exclude it, and sample grid icons and drag previews use the original vectors in scripts/ui/sample_inventory_art.gd. Historic references remain subject to their original provenance limits.

The inventory's four sample currency rows now use original engine-drawn coin stacks, with no sampling from this or the inventory preview. The inventory still directly loads the separate reference-atlas.jpg for seeded sample icons (including the drag preview); the Ruby/Aqua decorative ring slots now use original engine-drawn gem rings. Retain this warning until those uses and all export remaps are actually removed.
