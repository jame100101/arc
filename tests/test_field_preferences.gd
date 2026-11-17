extends SceneTree
const Preferences=preload('res://scripts/game/field_preferences.gd')
var checks:=0
var failures:=0
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1
 print(('PASS|' if ok else 'FAIL|')+label)
func _initialize():
 var directory='user://preference-test-'+str(OS.get_process_id())+'-'+str(Time.get_ticks_usec())
 DirAccess.make_dir_recursive_absolute(directory)
 var path=directory+'/camera.cfg'
 check(Preferences.read_values(path).is_empty(),'missing file leaves defaults')
 check(Preferences.write_values(0.0037,true,path)==OK,'new preference save succeeds')
 var saved=Preferences.read_values(path)
 check(is_equal_approx(saved.mouse_sensitivity,0.0037) and saved.invert_y,'typed preference round trip')
 var config=ConfigFile.new();config.load(path);config.set_value('unrelated','sentinel','retain');config.save(path)
 check(Preferences.write_values(0.9,false,path)==OK,'upper bound clamped on save')
 config.load(path)
 check(config.get_value('unrelated','sentinel')=='retain','unknown sections preserved')
 check(is_equal_approx(Preferences.read_values(path).mouse_sensitivity,0.005),'upper clamp applied')
 config.set_value('camera','mouse_sensitivity',-1.0);config.set_value('camera','invert_y','true');config.save(path)
 saved=Preferences.read_values(path)
 check(is_equal_approx(saved.mouse_sensitivity,0.0005) and not saved.has('invert_y'),'lower clamp and invalid boolean ignored')
 config.set_value('camera','mouse_sensitivity','fast');config.save(path)
 check(not Preferences.read_values(path).has('mouse_sensitivity'),'invalid numeric type ignored')
 var before=FileAccess.get_file_as_bytes(path)
 check(Preferences.write_values(NAN,true,path)==ERR_INVALID_PARAMETER and FileAccess.get_file_as_bytes(path)==before,'NaN does not alter file')
 var broken=FileAccess.open(path,FileAccess.WRITE);broken.store_string('[broken');broken.close()
 before=FileAccess.get_file_as_bytes(path)
 check(Preferences.read_values(path).is_empty(),'corrupt preferences use defaults')
 check(Preferences.write_values(0.002,true,path)!=OK and FileAccess.get_file_as_bytes(path)==before,'corrupt file preserved byte for byte')
 check(Preferences.write_values(0.002,true,directory+'/absent/camera.cfg')!=OK,'unwritable destination returns failure')
 print('PREFERENCES|checks=',checks,'|failures=',failures);quit(1 if failures else 0)
