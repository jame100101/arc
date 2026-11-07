# Native presentation capture

Use Godot 4.6.3, Python 3 + Pillow, ffmpeg/ffprobe and a configured Linux
Xorg/xauth/xrandr/OpenGL environment. Every output directory must be new.
No tool uploads or publishes anything. Rendering is offline software capture,
not a claim about real-time hardware performance.

## Separate presentation and assertion sources

The presentation recorder and observer are named `*_capture.gd`. The unsuffixed
files remain the exact dependencies of the current pending-roll assertion and
must not be replaced. See [capture_transport_provenance.json](capture_transport_provenance.json)
for original and packaged hashes. Only literal QA path references differ in the
two GDScript files; the observer fingerprints the actual renamed files.

A fresh headless check reproduced all 953 preflight poses, geometry/support/
material metadata and 442 input events exactly. Process-local weapon instance
IDs and separately verified self-source hashes are the only excluded fields.
This proves transport equivalence, not final native-movie acceptance or that the
renamed files rendered an already-existing movie. Native counts/timestamps must
come from the specific completed native export.

## Actual-input film: a disposable capture copy

First make a new disposable copy of the clean source project. In that copy only,
verify that `override.cfg` is absent, then copy `tools/capture_display_720.cfg`
to `override.cfg`. Never overwrite a pre-existing override or your working
project. The template contains only the four captured display-size settings.
It is inactive in normal project runs. The capture shell refuses a missing or
differing override and never installs it itself.

From this disposable project root, supply absolute new output paths:

```sh
BUNDLE=/absolute/new/capture-output
FREEZE="$(pwd)/verification"
export HOME=/tmp/godot-dual-capture
export XDG_CONFIG_HOME="$HOME" XDG_DATA_HOME="$HOME" XDG_CACHE_HOME="$HOME"
export UAL_EXTRAS=0
mkdir -p "$HOME"
sha256sum -c "$FREEZE/frozen-runtime-sha256.txt"
godot --headless --fixed-fps 60 --path . \
  -s res://tools/record_dual_sword_inputs_capture.gd -- \
  --out="$BUNDLE/preflight" --compact --no-stills \
  --geometry-out="$BUNDLE/preflight/protected-final-poses.json"
ARM_CAPTURE_DISPLAY=166 bash tools/record_dual_sword_inputs_capture.sh \
  --out "$BUNDLE/actual_input" --freeze "$FREEZE" \
  --build 'TWO SWORDS | FROZEN SOURCE REVIEW'
python tools/review_dual_sword_keyframes.py "$BUNDLE/actual_input"
```

The recorder instantiates the original field scene and routes physical keyboard/
mouse events through its ordinary controller. It is scripted input, not human
play. Disclosed fixtures are initial teleports, review cameras, armor setup and
training-target reset. No direct attack calls, animation seeking, readiness
writes, damage/phase injection or stamina refills replace ordinary action input.

The simulation/capture is 60 Hz. The silent H.264 delivery is normal-speed
1280×720 at 30 fps. The native observer exports every protected final 65-bone
pose, both actual sword transforms, visibility and material alpha through
readiness. Onscreen pose IDs allow exact 60 Hz residual frames to be located
when the 30 fps movie omits one. Raw capture and logs remain in the output.
Headless and native scheduling can differ; never transfer their counts blindly.

Inventory-to-hand display is an explicit equipment convention, not continuous
physical sheathing or a back draw. Every positive-alpha frame remains geometry.
Pending/fading equipment must not authorize combat. A 240-update real-readiness
bound precedes ordinary combat and guard; a timeout fails rather than skipping
acquisition. Dedicated assertion fixtures are separate from presentation review.

## Multiview and exact residuals: a separate clean replay copy

Use another fresh source project copy **without any root override.cfg**. Do not
reuse the 720p display override for full-frame residuals. This preserves the
native 2400×1500 witness canvas. Set `FREEZE` to that copy's `verification`
directory and `BUNDLE` to the same absolute output bundle above.

The multiview tool is a native pose fixture, not input gameplay. The residual
witness replays exact final bones, weapons, visibility and material alpha from
the completed native input export. X/Z is centered against a disclosed floor;
world height/orientation remain unchanged. Source row/pose ID/time is shown.
Select rows from the **current native** geometry review, never an old candidate.

```sh
FREEZE="$(pwd)/verification"
ARM_CAPTURE_DISPLAY=167 bash tools/record_dual_sword_multiview.sh \
  --out "$BUNDLE/multiview" --freeze "$FREEZE"
ROWS=verified,current,native,row,indices
ARM_CAPTURE_DISPLAY=168 bash tools/record_dual_sword_residuals.sh \
  --out "$BUNDLE/exact_residuals" --freeze "$FREEZE" \
  --input "$BUNDLE/actual_input/protected-final-poses.json" --rows "$ROWS" \
  --build 'EXACT NATIVE POSES | DOCUMENTED RESIDUALS'
python tools/encode_exact_witness_stills.py "$BUNDLE/exact_residuals"
```

The residual runner produces full-frame native PNGs, not a MovieMaker crop.
The encoder holds each selected PNG for exactly one second, preserves aspect
ratio with pillarboxes and adds no audio or invented intermediate motion. It is
an explicitly held inspection replay, not continuous gameplay. It verifies full
decode and frame count; inspect the decoded frames before calling it accepted.

Output names:
- actual_input/dual-sword-inputs-720p30.mp4
- multiview/dual-sword-multiview.mp4
- exact_residuals/dual-sword-exact-grip-residual-review.mp4

All freeze checks, logs and measured provenance remain with each new output.
Small grip error or selected pictures do not prove natural anatomy, positive
clearance or universal zero clipping. Preserve the documented covered slide
rim, source roll, mantle/head and fast/anatomically extreme residuals. Final
counts and acceptance belong to the current delivery report, not this recipe.

The delivered 20-second inspection supplement preserves the original 16-second
exact-input replay, then appends four explicitly labeled prior-9515 normal
fixture PNGs whose recorded current-92 outputs are equivalent. The recipe above
creates the native exact-input replay, not those archived PNGs or the already
encoded append. See verification/MEDIA_VERIFICATION.json and the delivery report
for the distinct media identity/provenance; do not call the append gameplay.
