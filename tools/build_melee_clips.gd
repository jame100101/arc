extends SceneTree
## Rebuild from the official CC0 Standard UAL2 GLB, never the paid/extras library.
func _initialize(): run.call_deferred()
func run():
 var path:=OS.get_cmdline_user_args()[0]
 var doc:=GLTFDocument.new();var st:=GLTFState.new();assert(doc.append_from_file(path,st)==OK)
 var scene:=doc.generate_scene(st);root.add_child(scene)
 var source:Skeleton3D=scene.find_child('Skeleton3D',true,false)
 var ap:AnimationPlayer=scene.find_child('AnimationPlayer',true,false)
 var char_scene:Node=load('res://assets/characters/ubc_male/ubc_male.scn').instantiate();root.add_child(char_scene)
 var target:Skeleton3D=char_scene.find_child('Skeleton3D',true,false)
 var library:=AnimationLibrary.new()
 var selected:=['Sword_Regular_A','Sword_Regular_A_Rec','Sword_Regular_B','Sword_Regular_B_Rec','Sword_Regular_C','Sword_Heavy_Combo','Sword_Block','Idle_Shield_Loop','Shield_OneShot','TreeChopping_Loop']
 for name in selected:
  var original:=ap.get_animation(name);var anim:=Animation.new();anim.length=original.length
  for b in target.get_bone_count():
   var bn:=target.get_bone_name(b);var s:=source.find_bone(bn);assert(s>=0)
   if bn=='root':continue
   var src_track:=-1
   for t in original.get_track_count():
    if original.track_get_type(t)==Animation.TYPE_ROTATION_3D and str(original.track_get_path(t)).get_slice(':',1)==bn:src_track=t;break
   var t:=anim.add_track(Animation.TYPE_ROTATION_3D);anim.track_set_path(t,NodePath('Armature/Skeleton3D:'+bn))
   var source_rest:=source.get_bone_rest(s).basis.get_rotation_quaternion()
   var target_rest:=target.get_bone_rest(b).basis.get_rotation_quaternion()
   var err:=source_rest.angle_to(target_rest)
   for f in int(ceil(anim.length*60.0))+1:
    var time:=minf(f/60.0,anim.length)
    var rotation:=original.rotation_track_interpolate(src_track,time) if src_track>=0 else source_rest
    rotation=(target_rest*source_rest.inverse()*rotation).normalized()
    anim.rotation_track_insert_key(t,time,rotation)
  library.add_animation(name,anim)
  print('RETARGET|',name,'|',anim.length,'|',anim.get_track_count())
 var d1:=GLTFDocument.new();var s1:=GLTFState.new();assert(d1.append_from_file(OS.get_cmdline_user_args()[1],s1)==OK)
 var sc1:=d1.generate_scene(s1);root.add_child(sc1)
 var a1:AnimationPlayer=sc1.find_child('AnimationPlayer',true,false)
 for n in ['Sword_Idle','Sword_Attack']:
  var a:Animation=null
  for nm in a1.get_animation_list():
   if nm.trim_suffix('_Loop')==n:a=a1.get_animation(nm)
  assert(a!=null)
  var outanim:=Animation.new();outanim.length=a.length
  for b in target.get_bone_count():
   var bn:=target.get_bone_name(b)
   if bn=='root':continue
   var idx:=-1
   for t in a.get_track_count():
    if a.track_get_type(t)==Animation.TYPE_ROTATION_3D and str(a.track_get_path(t)).get_slice(':',1)==bn:idx=t;break
   var nt:=outanim.add_track(Animation.TYPE_ROTATION_3D);outanim.track_set_path(nt,NodePath('Armature/Skeleton3D:'+bn))
   for f in int(ceil(a.length*60.0))+1:
    var tm:=minf(f/60.0,a.length);var q:=a.rotation_track_interpolate(idx,tm) if idx>=0 else source.get_bone_rest(source.find_bone(bn)).basis.get_rotation_quaternion()
    outanim.rotation_track_insert_key(nt,tm,q)
  library.add_animation(n,outanim)
 var out:='res://assets/animations/melee_cc0.res'
 assert(ResourceSaver.save(library,out,ResourceSaver.FLAG_COMPRESS)==OK)
 print('SAVED|',out);quit()
