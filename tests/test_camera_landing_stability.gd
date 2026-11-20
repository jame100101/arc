extends SceneTree
func _initialize():
 var C=load('res://scripts/camera/camera_rig.gd');var failures=[];var rows=[]
 for fps in [6,12,20,30,60,120,240]:
  var rig=C.new();rig._on_landed(10.0,0);var peak:=0.0;var positive:=false
  for i in fps*3:
   rig._advance_landing_dip(1.0/fps);peak=maxf(peak,absf(rig._dip));positive=positive or rig._dip>0.0000001
  if positive or absf(rig._dip)>.000001 or absf(rig._dip_v)>.000001:failures.append(str(fps)+' unstable')
  rows.append({'fps':fps,'peak':peak,'final_dip':rig._dip,'final_velocity':rig._dip_v,'positive_overshoot':positive});rig.free()
 var a=C.new();var b=C.new();a._on_landed(7.0,0);b._on_landed(7.0,0)
 a._advance_landing_dip(.5)
 for i in 30:b._advance_landing_dip(1.0/60)
 var partition_ok=absf(a._dip-b._dip)<=1e-10 and absf(a._dip_v-b._dip_v)<=1e-10
 if not partition_ok:failures.append('dt partition mismatch')
 a.free();b.free()
 var stress=C.new();var limited_samples:=0
 for i in 120:
  stress._on_landed(10.0,0);stress._advance_landing_dip(1.0/120)
  if absf(stress._dip)>=.199999:limited_samples+=1
  if absf(stress._dip)>.200001 or not is_finite(stress._dip_v):failures.append('overlapping impulse escaped limit')
 for delta in [.5,.016,.2,.033,.4,1.0,1.0]:stress._advance_landing_dip(delta)
 if limited_samples==0 or absf(stress._dip)>.000001 or absf(stress._dip_v)>.000001:failures.append('overlap stress did not limit and settle')
 stress.free()
 print('CAMERA_LANDING ',JSON.stringify({'failures':failures,'rows':rows,'partition_equivalence':partition_ok,'limited_stress_samples':limited_samples}));quit(1 if failures.size() else 0)
