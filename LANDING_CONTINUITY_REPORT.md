# Vault landing continuity follow-up

2026-11-04. Retains the white mannequin, original Quaternius clips, prior stairs/climbing fixes, collision sweeps, and unmodified original 112 tests. No asset replacement or push.

## Production change

Only `scripts/player/character_animator.gd` and `scripts/player/foot_ik_modifier.gd` changed for this follow-up.

- A bounded critically damped landing impulse compresses the pelvis bone through the leg solver. Maximum added compression is 8.2 cm. It does not lower the model root or collision capsule.
- The ankle targets retain their previous blended world positions while the knees absorb the compression.
- The impulse begins at presentation time zero, compensating for the one-physics-tick interpolation delay. Applying it immediately on the collision frame was tested and rejected because it increased the measured discontinuity.
- During the first 0.5 seconds of an impact above 2 m/s, the final heel/toe ground clamp uses full collision correction, even while aesthetic foot IK fades in. This prevents the partial blend from allowing the feet below the floor.

## Actual rendering comparison

Independent baseline snapshot taken before this follow-up. Godot 4.6.3, OpenGL llvmpipe, actual post-draw skeleton samples, scripted Input actions, 30 render FPS. The same vault run is replayed with 30, 60, and 120 physics Hz. Screenshots are real framebuffer captures. Not headless pose-only data and not a hardware performance benchmark.

All peak values below are position second differences, not penetration depth or displacement per frame.

| Physics Hz | Landing pelvis before/after | Whole-window pelvis before/after | Minimum ground sole proxy before/after |
|---|---|---|---|
| 30 | 12.57 / 9.56 cm | 13.32 / 13.32 cm | -1.84 / -0.016 cm |
| 60 | 14.48 / 9.68 cm | 14.48 / 12.68 cm | -0.81 / -0.016 cm |
| 120 | 12.97 / 6.80 cm | 12.97 / 11.73 cm | -1.34 / -0.020 cm |

`artifacts/landing-review/metrics.json` contains precise values. `before` and `after` contain all final sample JSON and landing frames 37–45 at each physics rate. The prior 30-render/60-physics 14.48 cm baseline is reproduced. Pure vault motion is unchanged; its peak becomes the whole-window limit at 60 and 120 Hz. The 30 Hz whole-window peak is unchanged, rather than falsely claimed improved.

The sole check uses calibrated ankle and ball joint offsets against the flat landing floor. It is not a proof about every skinned mesh vertex or arbitrary slopes. Residual worst-case proxy error is below 0.2 mm in this take. No knee-plane inversion was observed in the inspected landing frames.

## Verification and reproduction

`python tools/analyze_landing_review.py` runs nine checks on the saved actual-render data: landing peak below 10 cm, sole proxy above -1 mm, and no whole-window regression, at all three physics rates. It does not alter the original tests.

To recapture under an available X11 display:

```
UAL_EXTRAS=0 godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 30 --resolution 640x360 -s res://tools/review_landing.gd -- --hz=60 --shots=/tmp/landing-60
```

Use `--hz=30` and `--hz=120` for the other physics rates. The probe deliberately records at 30 render FPS. It is not a generic arbitrary-render-rate probe.

Final production behavior is exercised with the original suite and all prior additional suites at each 30/60/120 physics rate. Logs are in `artifacts/landing-review/tests`. Final source hashes are in `final-source.sha256`. These isolated motion tests precede other workers' current game/UI integration; the parent should still run the integrated project smoke test.

## Remaining limits

Landing is less abrupt, not perfectly continuous. Capsule vertical velocity still stops on collision; presentation absorbs only a bounded portion. Pure-action vault peaks, upper-limb motion, and low-physics-rate horizontal stair slowdown were not changed. No human keyboard/gamepad playtest or real-GPU performance claim is made.
