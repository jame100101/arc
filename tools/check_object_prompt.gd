extends SceneTree
var errors:Array=[]
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 print(('PASS|' if ok else 'FAIL|')+label)
 if not ok:errors.append(label)
func run():
 var m=load('res://scenes/field_run.tscn').instantiate();root.add_child(m)
 for i in 3:await process_frame
 var h=m.get_node('HUD')
 var short:Vector2=h._active_prompt_size('搜集物资','松开取消',true)
 var long:Vector2=h._active_prompt_size('拾取步枪','腾出右手后才能拾取',false)
 check(short.y==53 and long.y==44,'hold track receives local vertical space')
 check(short.x<184 and long.x>short.x,'underlay fits actual text rather than fixed broad panel')
 for candidate in [Vector2(1100,160),Vector2(1120,610),Vector2(40,110)]:
  var pos:Vector2=h._safe_prompt_position(candidate,long,Vector2(8,-20))
  var rect=Rect2(pos+Vector2(8,-20),long)
  check(not rect.intersects(h._instruments.MAP_PANEL.grow(6)),'avoid minimap '+str(candidate))
  check(not rect.intersects(h._instruments.STATUS_PANEL.grow(6)),'avoid status '+str(candidate))
  check(rect.position.x>=0 and rect.end.x<=1280,'horizontal viewport safety '+str(candidate))
 print('OBJECT_PROMPT errors=',errors)
 quit(0 if errors.is_empty() else 1)
