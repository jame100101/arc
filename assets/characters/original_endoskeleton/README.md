# Original ARC humanoid mechanical shell

Original project-authored exposed mechanical geometry, generated in Blender, not a downloaded film model or a T-800 replica. Existing UBC/UAL CC0 rig and motion remain under their original attribution. No third-party robot mesh was used.

`source/build.py` creates the editable Blender study and inspection views from the original 65-bone rest contract. Run with Blender in background. Then run `source/export.py` with the saved study opened; it converts and batches rigid pieces by existing bone, exporting `source/original-endoskeleton.glb`. The committed runtime GLB in this directory is that export. 50 rigid bone groups, no replacement skeleton or animation.

Runtime uses `endoskeleton_shell.gd`; original skinned meshes are hidden but retained for the pre-existing grip/clearance calculations. `ARC_HUMAN_APPEARANCE=1` restores human skin; `ARC_BOX_ROBOT_APPEARANCE=1` restores the earlier box-shell prototype instead. The box-shell design was rejected by the user and is retained only as a technical rollback, not the current art target.
