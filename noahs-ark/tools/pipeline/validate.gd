extends SceneTree
# Stage 4 gate. Loads a character GLB in Godot and rejects it unless every technical rule holds.
#   godot --headless --path <project> --script validate.gd -- file.glb max_tris clip,clip,...
var fails := 0
func rule(ok: bool, what: String): print(("PASS  " if ok else "FAIL  ") + what); fails += 0 if ok else 1
func _initialize():
	await process_frame
	var a := OS.get_cmdline_user_args(); var d := GLTFDocument.new(); var st := GLTFState.new(); var err := d.append_from_file(a[0], st); rule(err == OK, "loads (error %d)" % err)
	if err != OK: quit(1); return
	var n: Node = d.generate_scene(st); root.add_child(n); var tris := 0; var surf := 0; var bad := 0; var unw := 0; var over := 0; var big := 0; var tb := 0; var box := AABB(); var first := true; var skinned := []
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			surf += 1; var ar := m.mesh.surface_get_arrays(i); var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]; tris += ar[Mesh.ARRAY_INDEX].size() / 3
			for v in V.size(): if not V[v].is_finite() or N[v].length() < .5: bad += 1
			var W: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]; var k := W.size() / maxi(1, V.size()); over = maxi(over, k)
			for v in V.size():
				var s := 0.; for j in k: s += W[v * k + j]
				if absf(s - 1.) > .02: unw += 1
			if String(m.name).begins_with("eyes"): # an eye built inside-out is culled and leaves an empty socket
				var f := 0.; for q in N: f += q.z
				rule(f / N.size() > .3, "eyes face forward (%.2f)" % (f / N.size()))
			skinned.append([m, ar]); var mt: BaseMaterial3D = m.mesh.surface_get_material(i)
			for t in [mt.albedo_texture, mt.normal_texture, mt.roughness_texture]: if t: big = maxi(big, t.get_width()); tb += t.get_width() * t.get_height()
	rule(tris <= int(a[1]), "%d triangles, limit %s" % [tris, a[1]]); rule(surf <= 5, "%d draw surfaces, limit 5" % surf); rule(bad == 0, "%d broken vertices" % bad); rule(unw == 0, "%d vertices without full skin weight" % unw); rule(over <= 4, "%d bones per vertex, limit 4" % over); rule(big <= 2048, "largest texture %d px, limit 2048" % big); print("      %.1f million texels" % (tb / 1e6)); rule(FileAccess.get_file_as_bytes(a[0]).size() < 12_000_000, "%.1f MB file, limit 12" % (FileAccess.get_file_as_bytes(a[0]).size() / 1e6))
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]; rule(sk.get_bone_count() <= 40, "%d bones, limit 40" % sk.get_bone_count()); var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
	for c in a[2].split(","):
		if not ap.has_animation(c): rule(false, "clip %s is missing" % c); continue
		# pose the skeleton through the clip, skin on the CPU, and look for sinking, floating, tearing and a bad loop
		var len := ap.get_animation(c).length; var lo := 9.; var hi := -9.; var tear := 0; var tot := 0; var jump := 0.; var moved := 0.; var A0 := []; ap.stop(); sk.reset_bone_poses(); ap.play(c); ap.advance(0)
		for f in 13:
			ap.seek(len * f / 12., true); var pose := []; for b in sk.get_bone_count(): pose.append(sk.get_bone_global_pose(b))
			if f == 0: A0 = pose.duplicate()
			if f == 12: for b in pose.size(): jump = maxf(jump, (pose[b].origin - A0[b].origin).length())
			for b in pose.size(): moved = maxf(moved, (pose[b].origin - A0[b].origin).length() + (pose[b].basis.y - A0[b].basis.y).length() * .1)
			var y0 := 9.
			for e in skinned:
				var m: MeshInstance3D = e[0]; var ar: Array = e[1]; var sn := m.skin; var M := []
				for b in sn.get_bind_count():
					var bi := sn.get_bind_bone(b) if sn.get_bind_bone(b) >= 0 else sk.find_bone(sn.get_bind_name(b))
					M.append(pose[bi] * sn.get_bind_pose(b))
				var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var B = ar[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = ar[Mesh.ARRAY_WEIGHTS]; var k := W.size() / V.size(); var P := PackedVector3Array(); P.resize(V.size())
				for v in V.size():
					var p := Vector3.ZERO
					for j in k: p += M[B[v * k + j]] * V[v] * W[v * k + j]
					P[v] = p; y0 = minf(y0, p.y)
				if f % 3 == 0:
					var I: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
					for t in range(0, I.size(), 3): tot += 1; var r := V[I[t]].distance_to(V[I[t + 1]]); var q := P[I[t]].distance_to(P[I[t + 1]]); if q > r * 3. + .02: tear += 1
			lo = minf(lo, y0); hi = maxf(hi, y0)
		rule(moved > .004, "%s: skeleton really moves (%.3f)" % [c, moved])
		if c == "fly": hi = 0.; lo = 0. # a bird on the wing is not held to the ground
		rule(lo > -.035, "%s: lowest point %.3f m (sinks no more than 3.5 cm)" % [c, lo]); if c != "run": rule(hi < .03, "%s: always touching the ground (highest %.3f m)" % [c, hi])
		rule(tear * 1000 < tot, "%s: %d of %d triangles torn" % [c, tear, tot]); rule(jump < .004, "%s: loops cleanly (%.4f m)" % [c, jump])
	print("RESULT ", "ACCEPTED" if fails == 0 else "REJECTED, %d rules failed" % fails); quit(0 if fails == 0 else 1)
