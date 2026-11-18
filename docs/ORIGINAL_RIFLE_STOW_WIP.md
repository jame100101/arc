# WIP review checkpoint: v3 release refinement

Not accepted, not merged. The previous docs/validation/original-rifle-stow evidence belongs to commit c30d5dd (v1), not this source.

V2 fixed four-angle synchronization (91 times x 4 identical bone/weapon states; 365 file hashes verified independently) and lowered the elbow pole. Independent review confirmed reduced shoulder-neck pinching, but found mechanical elbow/wrist folding during 0.90-1.10s. V2 numerical grip <1e-6m and no reach clamp. State regressions 40/40 and18/18 passed; remaining run recorded locally.

V3 now lowers the release path outside the ribs and aligns the released palm to the solved forearm rather than an idle world-space orientation. V3 rendering/review is pending. This commit is a safety checkpoint only. No claim of fully natural motion, exhaustive collision freedom, hardware GPU/device acceptance or final user acceptance.
