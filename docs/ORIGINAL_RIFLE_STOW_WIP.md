# Original rifle stow checkpoint — NOT acceptance complete

2026-11-18. Based on abdaa27caf04b39a4b60be89765a887eb4d34749.
Original authored 1.30-second motion, no newly acquired third-party animation.

Implemented draft: support-hand release, dominant-hand raised shoulder route,
back dock, return to locomotion; two-bone arm IK without bone stretching;
inventory preflight and final transfer, firing and repeated stow lockout.

Evidence so far: Godot 4.6.3 headless 79 time samples with right grip maximum
error below 0.000001 m and no dominant-arm reach clamp. Real Compatibility
renderer / Mesa llvmpipe generated 56 images across four views. This is software
rendering, not physical input or hardware performance acceptance.

OPEN: close-range wrist/shoulder and body/rifle collision review; visible back
attachment (avoid floating rifle); finger release refinement; complete inventory,
menu, pickup, interrupted motion, re-equip and traversal regression; final real
frame-by-frame review. Do not merge as a finished gameplay feature yet.
