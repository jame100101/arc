class_name MeleeAttackTiming
extends RefCounted
## Phase-local chain timing shared by body and rigid weapon. Coordinates:
## +Y up, +Z towards the target, +X the actor's left. No controller/root motion.
## Cuts load feet/hips before the chest and edge. A thrust sends the point
## first, then the body, and only then the supporting step. These are authored
## timing curves informed by technique, not motion capture or extracted frames.
## Spear source: https://www.academieduello.com/blog/attacks-of-the-spear/
## Descending cut reference: https://www.youtube.com/watch?v=McCd9lP5ZzI

static func attack_progress(kind: String, p: float, part: String = "weapon") -> float:
 p = clampf(p, 0.0, 1.0)
 if kind == "spear":
  match part:
   "weapon": return lerpf(p, smoothstep(0.0, 0.72, p), 0.82)
   "hips", "pelvis": return smoothstep(0.13, 0.90, p)
   "chest", "torso": return smoothstep(0.10, 0.88, p)
   "knees": return smoothstep(0.17, 0.92, p)
   "foot": return smoothstep(0.38, 1.0, p)
 else:
  match part:
   "hips", "pelvis", "knees": return smoothstep(0.0, 0.74, p)
   "chest", "torso": return smoothstep(0.035, 0.86, p)
   "foot": return smoothstep(0.15, 0.95, p)
   "weapon": return lerpf(p, smoothstep(0.06, 0.94, p), 0.82)
 return smoothstep(0.0, 1.0, p)

static func phase_envelope(phase: String, p: float) -> float:
 if phase == "windup": return smoothstep(0.0, 1.0, p)
 if phase == "attack": return 1.0
 if phase == "recovery": return 1.0 - smoothstep(0.10, 1.0, p)
 return 0.0

static func chain_value(kind: String, phase: String, p: float, part: String, loaded: float, released: float) -> float:
 if phase == "windup": return loaded * smoothstep(0.0, 1.0, p)
 if phase == "attack": return lerpf(loaded, released, attack_progress(kind, p, part))
 if phase == "recovery": return released * (1.0 - smoothstep(0.10, 1.0, p))
 return 0.0
