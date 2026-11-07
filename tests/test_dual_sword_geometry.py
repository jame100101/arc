import pathlib,sys,unittest
import numpy as np
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]/'tools'))
import dual_sword_clearance_analyze as d
class DualSwordGeometryTests(unittest.TestCase):
 def test_controls_include_left_only_crossing(self):d.geometry_controls()
 def test_guard_not_exempt_even_inside_grip_y_band(self):
  tri=np.array([[[0.,-.01,0],[.1,.01,0],[-.1,.01,0]]])
  fixture={'weapons':{'l':{'markers':{'GripRight':[0,0,0]},'own_hand_grip_marker':'GripRight','parts':[{'mesh_name':'Quillon','part_child_index':1,'vertices':tri.reshape(-1,3).tolist()}]}}}
  intended,other=d.hand_grip_parts(fixture,'l');self.assertEqual(len(intended),0);self.assertEqual(len(other),1)
 def test_grip_band_does_not_protect_opposite_hand(self):
  o={k:d.EMPTY for k in ['weapon_l','weapon_l:own_grip','weapon_l:outside_grip','body:hand_l','body:hand_r']}
  checks=list(d.checks(o,{}));self.assertIn(('weapon_l','body:hand_r','remote_or_rigid_crossing'),checks);self.assertIn(('weapon_l:outside_grip','body:hand_l','remote_or_rigid_crossing'),checks)
 def test_both_forearms_use_entire_weapon(self):
  o={k:d.EMPTY for k in ['weapon_l','body:lowerarm_l','body:lowerarm_r']}
  checks=list(d.checks(o,{}))
  for side in ['l','r']:self.assertIn(('weapon_l','body:lowerarm_'+side,'remote_or_rigid_crossing'),checks)
if __name__=='__main__':unittest.main()
