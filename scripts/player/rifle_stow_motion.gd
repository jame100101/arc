extends RefCounted
## Original ARC animation. All coordinates are authored in the rest torso frame.
## No external clip, bone translation, scale change, or animation library edits.
const DURATION := 1.30
const DOCK_TIME := 0.94
const TIMES := [0.12, 0.36, 0.58, 0.78, DOCK_TIME]
const POINTS := [Vector3.ZERO, Vector3(-0.40,1.40,0.34), Vector3(-0.48,1.68,0.02), Vector3(-0.39,1.62,-0.31), Vector3(-0.23,1.28,-0.15)]
const PITCH := [0.0,-0.85,-1.48,-1.57,-1.57]
const TWIST := [0.0,0.0,-0.30,-1.10,-PI/2]
const ROLL := [0.0,0.0,-0.06,-0.10,-0.10]
static func dock() -> Transform3D:
 return Transform3D(Basis(Vector3.FORWARD,ROLL[4])*Basis(Vector3.RIGHT,PITCH[4])*Basis(Vector3.BACK,TWIST[4]),POINTS[4])
static func sample(t:float,start:Transform3D) -> Transform3D:
 if t>=DOCK_TIME:return dock()
 var i:=0
 while i<TIMES.size()-2 and t>TIMES[i+1]:i+=1
 var u:=smoothstep(TIMES[i],TIMES[i+1],t)
 var a:=start if i==0 else Transform3D(Basis(Vector3.FORWARD,ROLL[i])*Basis(Vector3.RIGHT,PITCH[i])*Basis(Vector3.BACK,TWIST[i]),POINTS[i])
 var b:=Transform3D(Basis(Vector3.FORWARD,ROLL[i+1])*Basis(Vector3.RIGHT,PITCH[i+1])*Basis(Vector3.BACK,TWIST[i+1]),POINTS[i+1])
 return a.interpolate_with(b,u)
static func right_pole(t:float) -> Vector3:
 var raise:=smoothstep(0.18,0.52,t)
 var lower:=smoothstep(0.76,DOCK_TIME,t)
 return Vector3(-0.74,lerpf(lerpf(0.98,1.68,raise),1.28,lower),lerpf(0.13,-0.17,smoothstep(0.50,0.82,t)))
