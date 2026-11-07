"""Independent controls for the mesh crossing checker; no game runtime edits."""
import importlib.util
import pathlib
import unittest
import numpy as np
spec=importlib.util.spec_from_file_location('arm_clearance_analyze',pathlib.Path(__file__).resolve().parents[1]/'tools/arm_clearance_analyze.py')
qa=importlib.util.module_from_spec(spec);spec.loader.exec_module(qa)
class ArmClearanceGeometryTests(unittest.TestCase):
 def setUp(self):
  self.a=np.array([[[-1.,-1,0],[1,-1,0],[0,1,0]]])
  self.b=np.array([[[0.,0,-1],[0,0,1],[.5,.5,1]]])
 def test_positive_overlap_control(self):self.assertGreater(qa.crossings(self.a,self.b),0)
 def test_separation_control(self):self.assertEqual(qa.crossings(self.a,self.b+[0,0,4]),0)
 def test_symmetric(self):self.assertEqual(qa.crossings(self.a,self.b),qa.crossings(self.b,self.a))
 def test_rigid_transform_invariance(self):
  q=np.array([[0.,0,1],[1,0,0],[0,1,0]])
  self.assertEqual(qa.crossings(self.a,self.b),qa.crossings(self.a@q+[5,6,7],self.b@q+[5,6,7]))
 def test_aabb_overlap_not_penetration(self):
  a=np.array([[[0.,0,0],[1,0,0],[0,1,0]]]); b=np.array([[[.8,.8,-1],[.8,.8,1],[1,1,1]]])
  self.assertEqual(qa.crossings(a,b),0)
 def test_grip_clip_preserves_blade_triangle(self):
  triangle=np.array([[[0.,-1,0],[.1,1,0],[-.1,1,0]]])
  clipped=qa.clip_y(triangle,.08,True)
  self.assertTrue(len(clipped)>0)
  self.assertTrue(np.all(clipped[:,:,1]>=.08-1e-12))
  self.assertAlmostEqual(float(clipped[:,:,1].max()),1.0)
 def test_grip_clip_removes_only_inside(self):
  triangle=np.array([[[0.,-.01,0],[.1,.01,0],[-.1,.01,0]]])
  self.assertEqual(len(qa.clip_y(triangle,.08,True)),0)
 def test_large_broadphase_positive_control(self):
  a=np.repeat(self.a,150,axis=0);b=np.repeat(self.b,150,axis=0)
  self.assertEqual(qa.crossings(a,b),22500)
 def test_large_broadphase_separation_control(self):
  a=np.repeat(self.a,150,axis=0);b=np.repeat(self.b,150,axis=0)+[0,0,4]
  self.assertEqual(qa.crossings(a,b),0)
 def test_flexible_interface_is_explicit(self):
  self.assertFalse(qa.actionable_contact('shoulder_l:upperarm_l / chest',{'rigid_torso_crossings':0,'shoulder_strap_crossings':20}))
 def test_rigid_contact_never_waived(self):
  self.assertTrue(qa.actionable_contact('shoulder_l:upperarm_l / chest',{'rigid_torso_crossings':1,'shoulder_strap_crossings':20}))
 def test_distal_cloth_collision_not_waived(self):
  self.assertTrue(qa.actionable_contact('body:hand_l / chest',{'rigid_torso_crossings':0,'shoulder_strap_crossings':20}))
 def test_actual_grip_markers_define_narrow_bands(self):
  d={'weapon_markers':{'sword':{'GripRight':[0,0,0],'GripLeft':[0,-.185,0]}}}
  self.assertEqual(qa.grip_intervals(d,'sword',True),[(-.265,-.105),(-.08,.08)])
 def test_separated_grip_gap_remains_tested(self):
  d={'weapon_markers':{'sword':{'GripRight':[0,0,0],'GripLeft':[0,-.185,0]}}}
  triangle=np.array([[[0.,-.10,0],[.1,-.09,0],[-.1,-.09,0]]])
  self.assertEqual(len(qa.weapon_outside_grips(triangle,d,'sword',True)),1)
 def test_legacy_grip_band_is_preserved(self):
  self.assertEqual(qa.grip_intervals({},'sword',True),[(-.21,.08)])
 def test_empty(self):self.assertEqual(qa.crossings(np.empty((0,3,3)),self.b),0)
if __name__=='__main__':unittest.main()
