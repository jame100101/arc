# Sword impact verification

`REGRESSION_SUMMARY.json` is the original strict 33-job result, preserved verbatim. All 1,340 assertions and the separate 20 removal assertions passed; strict `all_checks_pass` is false because the 120 Hz controller job emitted a Jolt job-system warning under concurrent load. Its exact isolated retry passed 112/112 with no warning: see `ISOLATED_120HZ_RETRY.json` and `retry/run_tests_120.log`.

The summary's log filenames are under `regressions/`. The three verbose per-frame `traverse_jitter_probe` logs are omitted from the repository; their original SHA256 values and four passing assertions per rate remain in the summary, and the retained runner reproduces them. Other aggregate logs are included.

`extra/` preserves the new target-response test (67/67) and the optional presentation-rate combo runs. The old combo fixture is not clean at 30 presentation FPS on either baseline or candidate: both fail the same six per-sample displacement assertions. No thresholds were relaxed, and the candidate's sword displacement increase is reported in `SWORD_IMPACT_REPORT.md`.

`RUNTIME_MANIFEST.json` pins 81 runtime source/resource files, excluding UID and import sidecars. They did not change during the complete aggregate or isolated retry. The capture manifest separately hashes 124 files including UID sidecars. Neither a numerical pass nor a scripted video is a claim of human play, zero mesh intersection, or real-time GPU performance.
