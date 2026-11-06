class_name ArmorCatalog
extends RefCounted
## Matches the nine armor slots already present in the inventory reference.
## Jewelry and weapon slots are deliberately not included.
const SLOTS: Array[String] = ["helmet","shoulder_l","shoulder_r","chest","glove_l","glove_r","belt","legs","boots"]
const DATA := {
	"helmet":{"name":"野战头盔","max_durability":90,"absorption":0.05,"ui_name":"Helmet"},
	"shoulder_l":{"name":"左肩甲","max_durability":60,"absorption":0.025,"ui_name":"Shoulder L"},
	"shoulder_r":{"name":"右肩甲","max_durability":60,"absorption":0.025,"ui_name":"Shoulder R"},
	"chest":{"name":"野战胸甲","max_durability":180,"absorption":0.4,"ui_name":"Chest"},
	"glove_l":{"name":"左护手","max_durability":40,"absorption":0.015,"ui_name":"Glove L"},
	"glove_r":{"name":"右护手","max_durability":40,"absorption":0.015,"ui_name":"Glove R"},
	"belt":{"name":"装甲腰带","max_durability":60,"absorption":0.02,"ui_name":"Belt"},
	"legs":{"name":"双腿护甲","max_durability":140,"absorption":0.1,"ui_name":"Trousers"},
	"boots":{"name":"装甲战靴","max_durability":80,"absorption":0.05,"ui_name":"Boots"}}

static func entry(slot: String) -> Dictionary:
	return DATA.get(slot,{})
