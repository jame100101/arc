extends SceneTree
func _initialize():
 var f=FileAccess.open('res://.audit/groundcover-source.bin',FileAccess.READ);var data={}
 for i in f.get_32():
  var name=f.get_pascal_string();var count=f.get_32();data[name]=f.get_buffer(count*4).to_float32_array()
 var out=FileAccess.open('res://assets/maps/pine_forest/groundcover_layout.dat',FileAccess.WRITE);out.store_var(data);out.close();print('PACKED ',data.keys());quit()
