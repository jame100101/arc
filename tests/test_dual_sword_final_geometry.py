import pathlib,sys,unittest,json,collections
import numpy as np
P=pathlib.Path(__file__).resolve().parents[1];sys.path.insert(0,str(P/'tools'))
import dual_sword_clearance_analyze as d
class AdditionalControls(unittest.TestCase):
 def test_stowed_grip_has_no_exemption(self):
  objects={k:d.EMPTY for k in ['weapon_r','weapon_r:own_grip','weapon_r:outside_grip','body:hand_r']}
  checks=list(d.checks(objects,{'debug':{'carry_mode':'stowed'}}))
  self.assertIn(('weapon_r','body:hand_r','remote_or_rigid_crossing'),checks)
  self.assertNotIn(('weapon_r:own_grip','body:hand_r','intended_own_hand_grip'),checks)
 def test_cuffs_remain_strict(self):
  objects={k:d.EMPTY for k in ['glove_l:lowerarm_l','body:hand_l','glove_r:lowerarm_r','body:hand_r']}
  checks=list(d.checks(objects,{}))
  for side in 'lr':self.assertIn(('glove_'+side+':lowerarm_'+side,'body:hand_'+side,'adjacent_wrist_armor_review'),checks)
 def test_pommel_and_blade_are_never_grip(self):
  tri=np.array([[[0.,-.01,0],[.1,.01,0],[-.1,.01,0]]])
  for name in ['Pommel','ForgedBlade','BladeSpine','SweptGuard']:
   fixture={'weapons':{'r':{'markers':{'GripRight':[0,0,0]},'own_hand_grip_marker':'GripRight','parts':[{'mesh_name':name,'part_child_index':0,'vertices':tri.reshape(-1,3).tolist()}]}}}
   a,b=d.hand_grip_parts(fixture,'r');self.assertEqual(len(a),0);self.assertEqual(len(b),1)
 def test_grip_surface_outside_band_kept(self):
  tri=np.array([[[0.,-.2,0],[.1,.2,0],[-.1,.2,0]]])
  fixture={'weapons':{'r':{'markers':{'GripRight':[0,0,0]},'own_hand_grip_marker':'GripRight','parts':[{'mesh_name':'TexturedGrip','part_child_index':0,'vertices':tri.reshape(-1,3).tolist()}]}}}
  a,b=d.hand_grip_parts(fixture,'r');self.assertGreater(len(a),0);self.assertGreater(len(b),0)
  self.assertLessEqual(a[:,:,1].max(),.08000001);self.assertGreaterEqual(a[:,:,1].min(),-.08000001)
 def test_added_own_forearm_pair_is_strict(self):
  import dual_sword_final_mesh_analyze as full
  checks=list(full.expanded_checks({},{}))
  for side in 'rl':self.assertIn(('glove_'+side+':lowerarm_'+side,'body:lowerarm_'+side,'rigid_body_armor_crossing'),checks)
if __name__=='__main__':unittest.main()
