# Forest camera shake: landing spring integration fix

Reported against 8cb6d83f2b90d96935857c26aaa8e08ae4a46a61. Original delivered film and all 218 PNG frames retained. Full 218-frame sequential contact sheets examined; alternating vertical displacement remains while standing/picking up and after extraction. Initial six-frame delivery review missed this visible defect.

The existing interpolated player target and exact vertical-follow spring were retained. The separate landing-dip spring still used semi-implicit Euler at render delta. k=120, damping=2sqrt(120), dt=1/12 creates a discrete negative eigenvalue magnitude >1. Clamping dip to +/-0.2 leaves divergent velocity intact, causing sustained 0.4m alternating camera displacement. This is a real camera numerical defect triggered by large dt, not merely low-FPS display or simulated input jitter.

Actual complete original-controller forest-route headless A/B at the same fixed12 confirms: baseline final playerY=-0.2971075 and boom2.8m/no obstruction, dip alternates +/-0.2m, dipV +/-11.4772, cameraY1.965045/1.565045. Fixed same-route cameraY1.765045, dip/velocity settle to0 and mission completes. No teleport route, no collision bypass, no frame-rate increase, no video stabilization.

Fix uses exact critically damped landing response, retaining impact strength, clamp, camera follow/collision, character motion and original 65-bone system. Synthetic impulse tests at6/12/20/30/60/120/240Hz show no positive overshoot and settle; 0.5s single step equals30x1/60 within1e-10. Training actual movement/turn/jump/landing check separately recorded. These are bounded tests, not exhaustive camera acceptance.

Full new forest video including left/right camera turns is rendering at same12fps. Until finished, decoded and all frames reviewed, do not call visual acceptance complete or send old video as fixed.
