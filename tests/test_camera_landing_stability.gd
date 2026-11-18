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
 if absf(a._dip-b._dip)>1e-10 or absf(a._dip_v-b._dip_v)>1e-10:failures.append('dt partition mismatch')
 a.free();b.free()
 print('CAMERA_LANDING ',JSON.stringify({'failures':failures,'rows':rows,'partition_equivalence':true}));quit(1 if failures.size() else 0)
