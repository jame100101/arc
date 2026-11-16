extends SceneTree
const D = preload("res://scripts/game/rifle_dynamics.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String):
 if ok:passed+=1
 else:failed+=1
 print(("PASS|" if ok else "FAIL|")+label)
func _initialize():
 var hip=D.new();var ads=D.new()
 for i in 60:ads.advance(1.0/60.0,true,0.0)
 check(is_equal_approx(hip.spread_degrees(0,false),2.0),"Stationary hip 2 degree half-angle")
 check(is_equal_approx(ads.spread_degrees(0,false),0.22),"Settled ADS 0.22 degree half-angle")
 check(ads.spread_degrees(3.6,false)>ads.spread_degrees(0,false),"Movement increases aimed dispersion")
 check(hip.spread_degrees(0,true)<hip.spread_degrees(0,false),"Crouch changes dispersion")
 var transition=D.new();transition.advance(0.12,true,0.0)
 check(transition.spread_degrees(0,false)>ads.spread_degrees(0,false) and transition.spread_degrees(0,false)<2.0,"Aim transition does not grant instant precision")
 ads.advance(0.1,true,4.0)
 check(ads.turn_load>0 and ads.spread_degrees(0,false)>0.22,"Fast turn broadens aim cone")
 var rng:=RandomNumberGenerator.new();rng.seed=71810
 var sum:=Vector2.ZERO;var sum_square:=0.0;var max_angle:=0.0;var min_angle:=1.0
 for i in 12000:
  var ray:Vector3=D.sample_cone(Vector3.FORWARD,deg_to_rad(2.0),rng)
  var angle:=ray.angle_to(Vector3.FORWARD)
  max_angle=maxf(max_angle,angle);min_angle=minf(min_angle,angle)
  sum+=Vector2(ray.x,ray.y);sum_square+=pow(angle/deg_to_rad(2.0),2.0)
 check(max_angle<=deg_to_rad(2.0)+0.00001,"12000 rays stay inside cone")
 check(min_angle<deg_to_rad(0.10) and max_angle>deg_to_rad(1.95),"Cone samples center and edge, not ring")
 check((sum/12000.0).length()<0.0008,"Dispersion has no directional bias")
 check(absf(sum_square/12000.0-0.5)<0.02,"Radial variance matches uniform cone")
 check(D.sample_cone(Vector3.UP,deg_to_rad(2),rng).is_finite(),"Vertical axis avoids degenerate basis")
 hip.fire();ads.fire()
 check(hip.gun.x==0 and ads.gun.x==0,"Shot impulse preserves positional continuity")
 hip.advance(0.025,false,0);ads.advance(0.025,true,0)
 check(hip.gun.x>ads.gun.x,"Unsupported hip shot has more weapon motion")
 var before:float=hip.gun.x;hip.fire()
 check(hip.gun.x==before and hip.gun.y>0,"Repeated shot adds velocity without resetting pose")
 var max_gun:=0.0
 for i in 180:
  if i%9==0:hip.fire()
  hip.advance(1.0/60.0,false,0)
  max_gun=maxf(max_gun,hip.gun.x)
 check(hip.bloom<=D.MAX_BLOOM and max_gun<1.8,"Sustained burst stays bounded")
 for i in 240:hip.advance(1.0/60.0,false,0)
 check(hip.gun==Vector2.ZERO and hip.chest==Vector2.ZERO and hip.hips==Vector2.ZERO and hip.bloom==0,"Recovery fully settles without drift")
 var sustained_ads=D.new();var sustained_hip=D.new();sustained_ads.focus=1.0
 for shot in 12:
  sustained_ads.fire();sustained_hip.fire()
  for i in 9:
   sustained_ads.advance(1.0/60.0,true,0);sustained_hip.advance(1.0/60.0,false,0)
 check(sustained_ads.bloom>0.4,"Sustained ADS retains bloom between shots")
 check(sustained_ads.spread_degrees(0,false)<sustained_hip.spread_degrees(0,false),"ADS burst still tighter than equivalent hip burst")
 var a:=Vector2(0.3,52.0);var b:=a;var c:=a
 for i in 30:a=D.spring(a,23,1.0/30)
 for i in 60:b=D.spring(b,23,1.0/60)
 for i in 120:c=D.spring(c,23,1.0/120)
 check(a.distance_to(b)<0.0001 and b.distance_to(c)<0.0001,"Spring consistent at 30/60/120 Hz")
 ads.clear();check(ads.focus==0 and ads.bloom==0 and ads.gun==Vector2.ZERO,"Cancel clears aim/bloom/recoil")
 print("METRICS|cone_max_deg=",rad_to_deg(max_angle),"|variance=",sum_square/12000.0,"|max_burst_motion=",max_gun)
 print("RESULT|",passed,"|",failed);quit(1 if failed else 0)
