# User-selected Wenrexa component preview

Author: Wenrexa. Product/source page: https://wenrexa.itch.io/bigui . The author page currently labels the asset license CC BY 4.0: https://creativecommons.org/licenses/by/4.0/ . It also excludes some high-quality ability/item badges and sells them separately, so coverage of every illustration in the previews is not fully confirmed.

The user supplied the 2048×1173 original BIG UI Minimalism author preview and explicitly selected its circular map and portrait/status components. These PNGs are derivatives of that supplied preview, not an acquired paid source-art pack.

- player-stats-example.png: source rectangle (199,54)–(544,178), with an alpha silhouette around the original portrait, badge and red/blue bars. Opaque RGB pixels are preserved.
- map-terrain-example.png: circular terrain crop with static example markers/cone removed, so runtime markers can come from real world data.
- supply-red.png, console-white.png, exit-white.png: small marker silhouettes separated from the preview.

## Historical use

Versions 4 and 5 used crops for the example portrait, status and terrain. Version 5 separated the portrait as `player-portrait-reference.png` (201,54)–(319,178) and moved the status bars and map to live game data.

## Current export boundary

At source revision `6b51edaaf7af4eccdbb488e298fa3a526af02b06`, the six preview-derived PNGs in this directory and the separate `reference-atlas.jpg` are historical source references, not game art shipped by the configured desktop or Web presets. The atlas is no longer loaded by the inventory; sample icons and drag previews use original vector art. Live field markers use original geometry, and the map and status show actual game data. The desktop package check rejects the seven paths, their active remaps, and leftover imported texture payloads.

Keep the attribution and license caution for the historical images. The author's product-page label does not establish permission to separately redistribute these exact preview illustrations. This note does not grant permission, certify existing release assets, change repository visibility, or authorize publication of a new build.
