extends RefCounted
## Session-level selection. Future outfits register by id; no inventory authority here.
const ROBOT='endoskeleton'
const HUMAN='human'
static var selected_id:String=HUMAN
static func choose(id:String)->bool:
 if id not in [ROBOT,HUMAN]:return false
 selected_id=id;return true
static func active_id()->String:
 # Existing test/debug appearance overrides remain supported.
 if OS.get_environment('ARC_HUMAN_APPEARANCE')=='1':return HUMAN
 if OS.get_environment('ARC_BOX_ROBOT_APPEARANCE')=='1':return 'box_robot'
 return selected_id
static func mechanical()->bool:return active_id()==ROBOT
