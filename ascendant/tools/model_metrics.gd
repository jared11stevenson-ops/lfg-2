extends SceneTree
## Automated model quality metrics (run headless). Every triangle, edges > 0.005 (0.5% of body length). Reports max stretch AND min compression (posed/rest).

##  1. TEAR: CPU-skin every vertex through animation frames; report max triangle-edge stretch vs rest.
##  2. PALETTE: saturation/value gamut over random genomes.
##  godot --headless --path . -s res://tools/model_metrics.gd -- out=docs/validation/model_metrics.json
func _skin_positions(an: Animal3D) -> PackedVector3Array:
	var arr := (an.info["mesh"] as ArrayMesh).surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var skel: Skeleton3D = an.skel
	var xf: Array = []
	for b in skel.get_bone_count():
		xf.append(skel.get_bone_global_pose(b) * skel.get_bone_global_rest(b).affine_inverse())
	var out := PackedVector3Array(); out.resize(v.size())
	for i in v.size():
		var p := Vector3.ZERO; var wsum := 0.0
		for k in 4:
			var wt: float = w[i * 4 + k]
			if wt > 0.0:
				p += (xf[bones[i * 4 + k]] as Transform3D) * v[i] * wt; wsum += wt
		out[i] = p / maxf(wsum, 0.0001) if wsum > 0.0 else v[i]
	return out

func _max_stretch(an: Animal3D, frames: Array) -> Dictionary:
	var arr := (an.info["mesh"] as ArrayMesh).surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var rest := {}
	var worst := 1.0; var worst_info := ""; var mn := 1.0; var max_abs := 0.0; var abs_info := ""
	var edges: Array = []
	for f in range(0, idx.size(), 3):
		for e in 3:
			var a := idx[f + e]; var b := idx[f + (e + 1) % 3]
			var l := v[a].distance_to(v[b])
			if l > 0.005: edges.append([a, b, l])
	for fr in frames:
		an.animate(fr[0], fr[1], fr[2])
		if fr.size() > 3 and fr[3]: an.call(fr[3])
		var sp := _skin_positions(an)
		for e in edges:
			var r: float = sp[e[0]].distance_to(sp[e[1]]) / e[2]
			mn = minf(mn, r)
			var da := absf(sp[e[0]].distance_to(sp[e[1]]) - e[2])
			if da > max_abs:
				max_abs = da
				abs_info = "spd=%.1f rest=(%.2f,%.2f,%.2f)" % [fr[1], v[e[0]].x, v[e[0]].y, v[e[0]].z]
			if r > worst:
				worst = r
				var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
				var names: Array = an.info["names"]
				var bn := []
				for q in [e[0], e[1]]:
					for k in 4:
						if (arr[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array)[q * 4 + k] > 0.05: bn.append(names[bi[q * 4 + k]])
				worst_info = "spd=%.1f rest_pos=(%.2f,%.2f,%.2f) bones=%s" % [fr[1], v[e[0]].x, v[e[0]].y, v[e[0]].z, str(bn)]
	return {"max_stretch": worst, "min_compress": mn, "max_abs": max_abs, "abs_at": abs_info, "at": worst_info, "edges": edges.size()}

func _initialize():
	var out_path := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("out="): out_path = a.substr(4)
	var rng := RandomNumberGenerator.new(); rng.seed = 31
	var report := {"tear": {}, "palette": {}}
	var warm: Array = []
	for i in 30: warm.append([0.05, 0.7, 0.0])
	var gait: Array = []
	for i in 40: gait.append([0.05, 0.9, 0.0])
	var slow: Array = []
	for i in 40: slow.append([0.05, 0.3, 0.0])
	var turn: Array = []
	for i in 20: turn.append([0.05, 0.6, 1.0 if i < 10 else -1.0])
	var idle: Array = []
	for i in 60: idle.append([0.1, 0.0, 0.0])
	var atk: Array = []
	for i in 30: atk.append([0.05, 0.3, 0.0, "attack" if i == 2 else ""])
	var seqs := {"warm": warm, "run": gait, "walk": slow, "turn": turn, "idle": idle}
	var plans := [["quad", "hare", 0], ["quad", "stoat", 0], ["quad", "mole", 0], ["avian", "rook", 4], ["fish", "pike", 6], ["frog", "frog", 1], ["spider", "weaver", 2], ["insect", "ant", 3], ["medusa", "moonjelly", 7], ["mollusc", "mossnail", 8], ["crab", "abysscrab", 9], ["bat", "nightbat", 10], ["worm", "glowworm", 11], ["seahorse", "seahorse", 12], ["turtle", "snapper", 13], ["quad", "porcupine", 0], ["fish", "oarfish", 6]]
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="): only = a.substr(5)
	if only != "":
		plans = plans.filter(func(pl): return only.split(",").has(pl[1]))
	print("%-8s %-8s %8s  %s" % ["plan", "species", "stretch", "worst at"])
	var NG := 8
	for pl in plans:
		var arch := Archetypes.by_id(pl[1])
		var worst_s := 1.0; var worst_c := 1.0; var worst_at := ""; var worst_a := 0.0; var worst_aat := ""
		for gi in NG:
			var an := Animal3D.new().setup(Archetypes.make_genome(arch, rng, 0.0 if gi == 0 else 0.06), arch["bp"], 5 + gi)
			root.add_child(an)
			await process_frame
			var all_frames: Array = []
			for k in seqs: all_frames.append_array(seqs[k])
			if pl[0] == "frog": all_frames.append_array([[0.05, 0.0, 0.0, "hop"]] + (func(): var a2 := []; for i in 40: a2.append([0.03, 0.0, 0.0]); return a2).call())
			if pl[0] == "avian": for i in 40: all_frames.append([0.05, 1.0, 0.0])
			if pl[0] == "quad" or pl[0] == "crab" or pl[0] == "mollusc": all_frames.append_array([[0.05, 0.3, 0.0, "attack"]] + (func(): var a3 := []; for i in 20: a3.append([0.05, 0.3, 0.0]); return a3).call())
			var r := _max_stretch(an, all_frames)
			if r["max_stretch"] > worst_s: worst_s = r["max_stretch"]; worst_at = r["at"]
			worst_c = minf(worst_c, r["min_compress"])
			if r["max_abs"] > worst_a: worst_a = r["max_abs"]; worst_aat = r["abs_at"]
			an.queue_free()
		report["tear"][pl[1]] = {"max_stretch": worst_s, "min_compress": worst_c, "max_abs_edge_change": worst_a, "abs_at": worst_aat, "genomes": NG, "at": worst_at}
		print("%-8s %-8s abs %.3f  ratio-stretch %5.2f  compress %4.2f  (%d genomes) abs at %s" % [pl[0], pl[1], worst_a, worst_s, worst_c, NG, worst_aat])
	# palette gamut across many genomes
	var smax := 0.0; var vmin := 1.0; var vmax := 0.0; var bad := 0
	for i in 400:
		var g := Genome.random_for(i % 7, rng)
		var pal: Dictionary = Phenotype.build(g, i % 7)["pal"]
		for k in ["base", "accent", "belly", "dark"]:
			var c: Color = pal[k]
			smax = maxf(smax, c.s); vmin = minf(vmin, c.v); vmax = maxf(vmax, c.v)
			if c.s > 0.62: bad += 1
	report["palette"] = {"max_saturation": snappedf(smax, 0.01), "min_value": snappedf(vmin, 0.01), "max_value": snappedf(vmax, 0.01), "over_limit_0.62": bad, "samples": 400}
	print("palette: ", report["palette"])
	if out_path != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_path.get_base_dir()))
		FileAccess.open("res://" + out_path, FileAccess.WRITE).store_string(JSON.stringify(report, "  "))
	quit()
