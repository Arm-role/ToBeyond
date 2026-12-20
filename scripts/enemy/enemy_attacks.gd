extends RefCounted
## Stage-specific enemy attack keyframe choreography for all 15 enemies.

const Math := preload("res://scripts/enemy/enemy_pose_math.gd")


static func pose(stage_id: int, pieces: Dictionary, key: String, t: float, launch: float, duration: float, rest: Transform2D) -> Transform2D:
	var blend := smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.92, duration, t))
	var wind := smoothstep(0.0, launch * 0.71, t) * (1.0 - smoothstep(launch * 0.71, launch, t))
	var hit := smoothstep(launch * 0.71, launch, t) * (1.0 - smoothstep(0.71, 1.29, t))
	var follow := smoothstep(0.62, 0.85, t) * (1.0 - smoothstep(0.85, 1.38, t))
	var m := rest.interpolate_with(Transform2D.IDENTITY, blend)
	match stage_id:
		1: return _pose_1(pieces, key, t, wind, hit, follow, m)
		2: return _pose_2(pieces, key, wind, hit, follow, m)
		3: return _pose_3(pieces, key, wind, hit, follow, m)
		4: return _pose_4(pieces, key, t, blend, rest, m)
		5: return _pose_5(pieces, key, t, m)
		6: return _pose_6(pieces, key, t, m)
		7: return _pose_7(pieces, key, wind, hit, follow, m)
		8: return _pose_8(pieces, key, wind, hit, follow, m)
		9: return _pose_9(pieces, key, wind, hit, follow, m)
		10: return _pose_10(pieces, key, wind, hit, m)
		11: return _pose_11(pieces, key, t, wind, hit, follow, m)
		12: return _pose_12(pieces, key, t, m)
		13: return _pose_13(pieces, key, wind, hit, follow, m)
		14: return _pose_14(pieces, key, t, m)
		15: return _pose_15(pieces, key, wind, hit, follow, m)
	return m


static func _pose_1(pieces: Dictionary, key: String, t: float, wind: float, hit: float, follow: float, m: Transform2D) -> Transform2D:
	var squash := 0.32 * wind + 0.15 * follow
	var jump := sin(PI * smoothstep(0.39, 0.97, t))
	var stretch := 1.0 + squash + 0.19 * hit
	m = Math.joint(Vector2(512, 973), 0, stretch, 1.0 / stretch) * m
	m = Math.move(75 * wind - 484 * hit, -130 * jump) * m
	if key in ["gem", "leaves"]:
		m *= Math.joint(pieces[key][1], -13 * wind + 16 * hit - 7 * follow)
	return m


static func _pose_2(pieces: Dictionary, key: String, wind: float, hit: float, follow: float, m: Transform2D) -> Transform2D:
	m = Math.move(68 * wind - 298 * hit, 17 * wind - 25 * hit) * m
	if key in ["head", "mandibles", "left-horn", "right-horn"]:
		m *= Math.joint(pieces.head[1], -9 * wind + 19 * hit - 5 * follow)
	if key == "spire":
		m *= Math.joint(pieces.spire[1], 10 * wind - 12 * follow)
	return m


static func _pose_3(pieces: Dictionary, key: String, wind: float, hit: float, follow: float, m: Transform2D) -> Transform2D:
	if key != "roots":
		m = Math.joint(pieces.trunk[1], 12 * wind - 23 * hit + 4 * follow) * m
	if key in ["bloom", "mouth", "teeth"]:
		m *= Math.joint(pieces.bloom[1], -10 * wind + 16 * hit)
	if key.ends_with("vine"):
		m *= Math.joint(pieces[key][1], -19 * wind + 21 * follow)
	return m


static func _pose_4(pieces: Dictionary, key: String, t: float, blend: float, rest: Transform2D, m: Transform2D) -> Transform2D:
	var coil_legs := Math.bell(0.02, 0.36, 0.50, t)
	var coil_body := Math.bell(0.04, 0.39, 0.52, t)
	var coil_arm := Math.bell(0.06, 0.42, 0.54, t)
	var lunge_legs := Math.bell(0.36, 0.54, 1.32, t)
	var lunge_body := Math.bell(0.38, 0.56, 1.28, t)
	var recoil_lead := smoothstep(0.36, 0.52, t) * (1.0 - smoothstep(0.86, 1.36, t))
	var punch_arm := smoothstep(0.42, 0.58, t) * (1.0 - smoothstep(0.68, 1.20, t))
	var punch_wrist := smoothstep(0.47, 0.58, t) * (1.0 - smoothstep(0.68, 1.18, t))
	var mid_lift := Math.bell(0.42, 0.51, 0.62, t) + 0.55 * Math.bell(0.74, 0.94, 1.18, t)
	var follow_arm := Math.bell(0.58, 0.70, 1.00, t)
	var follow_crys := Math.bell(0.56, 0.73, 1.10, t)
	var r_ankle: Vector2 = pieces["right-boot"][1]
	var l_ankle: Vector2 = pieces["left-boot"][1]
	if key in ["right-boot", "left-boot"]:
		return rest.interpolate_with(Transform2D.IDENTITY, blend)
	if key == "right-leg":
		return Math.joint(r_ankle, 7.0 * coil_legs - 16.0 * lunge_legs, 1.0, 1.0 - 0.04 * lunge_legs) * m
	if key == "left-leg":
		return Math.joint(l_ankle, 7.0 * coil_legs - 15.0 * lunge_legs, 1.0, 1.0 - 0.05 * coil_legs) * m
	var pelvis_dx := 24.0 * coil_legs - 54.0 * lunge_legs
	var pelvis_dy := 5.0 * coil_legs + 3.0 * lunge_legs
	m = Math.move(pelvis_dx, pelvis_dy) * Math.joint(pieces.belt[1], 11.0 * coil_body - 10.0 * lunge_body) * m
	if key == "head":
		m *= Math.joint(pieces.head[1], -10.0 * coil_body + 2.0 * punch_arm + 5.0 * follow_arm)
	elif key in ["left-arm", "left-hand", "crystal", "shard"]:
		m *= Math.move(0.0, -32.0 * mid_lift) * Math.joint(pieces["left-arm"][1], -42.0 * coil_arm + 78.0 * punch_arm + 6.0 * follow_arm)
		if key == "left-hand":
			m *= Math.joint(pieces["left-hand"][1], -24.0 * coil_arm - 12.0 * mid_lift + 12.0 * punch_wrist + 6.0 * follow_arm)
		elif key == "crystal":
			m *= Math.joint(pieces.crystal[1], 4.0 * follow_crys)
		elif key == "shard":
			m *= Math.joint(pieces.shard[1], 6.0 * follow_crys)
	elif key in ["right-arm", "right-hand"]:
		m *= Math.joint(pieces["right-arm"][1], 24.0 * coil_arm - 34.0 * recoil_lead)
		if key == "right-hand":
			m *= Math.joint(pieces["right-hand"][1], 12.0 * coil_arm - 22.0 * recoil_lead)
	return m


static func _pose_5(pieces: Dictionary, key: String, t: float, m: Transform2D) -> Transform2D:
	var coil_legs := Math.bell(0.02, 0.36, 0.50, t)
	var coil_body := Math.bell(0.04, 0.39, 0.52, t)
	var coil_arm := Math.bell(0.05, 0.42, 0.54, t)
	var lunge_legs := Math.bell(0.36, 0.56, 1.32, t)
	var lunge_body := Math.bell(0.38, 0.58, 1.28, t)
	var cleave_arm := smoothstep(0.45, 0.58, t) * (1.0 - smoothstep(0.76, 1.32, t))
	var follow_sway := Math.bell(0.58, 0.74, 1.14, t)
	var canopy_drag := Math.bell(0.40, 0.56, 0.70, t)
	var canopy_whip := Math.bell(0.60, 0.76, 1.22, t)
	var r_root := Vector2(290.0, 968.0)
	var l_root := Vector2(700.0, 972.0)
	if key == "right-leg":
		return Math.joint(r_root, 5.5 * coil_legs - 10.0 * lunge_legs, 1.0, 1.0 - 0.05 * lunge_legs) * m
	if key == "left-leg":
		return Math.joint(l_root, 5.5 * coil_legs - 9.0 * lunge_legs, 1.0, 1.0 - 0.03 * coil_legs) * m
	var pelvis_dx := 26.0 * coil_legs - 46.0 * lunge_legs
	var pelvis_dy := 10.0 * coil_legs + 15.0 * lunge_legs
	m = Math.move(pelvis_dx, pelvis_dy) * Math.joint(pieces.trunk[1], 11.0 * coil_body - 14.0 * lunge_body) * m
	if key == "canopy":
		m *= Math.joint(pieces.canopy[1], -4.0 * coil_body + 7.0 * canopy_drag - 7.0 * canopy_whip, 1.0 + 0.03 * canopy_whip, 1.0 - 0.03 * canopy_whip)
	elif key in ["face", "antlers", "beard", "moustache"]:
		m *= Math.joint(pieces.face[1], -6.0 * coil_body + 4.0 * lunge_body + 4.0 * follow_sway)
		if key == "beard":
			m *= Math.joint(pieces.beard[1], -5.0 * follow_sway + 4.0 * canopy_whip)
		elif key == "moustache":
			m *= Math.joint(pieces.moustache[1], -4.0 * follow_sway)
	elif key in ["right-arm", "right-hand"]:
		m *= Math.joint(pieces["right-arm"][1], 92.0 * coil_arm + 32.0 * cleave_arm - 26.0 * follow_sway)
		if key == "right-hand":
			m *= Math.joint(pieces["right-hand"][1], 24.0 * coil_arm + 4.0 * cleave_arm - 16.0 * follow_sway)
	elif key in ["left-arm", "left-hand"]:
		m *= Math.joint(pieces["left-arm"][1], -34.0 * coil_arm + 16.0 * cleave_arm + 8.0 * follow_sway)
		if key == "left-hand":
			m *= Math.joint(pieces["left-hand"][1], -18.0 * coil_arm + 12.0 * cleave_arm)
	return m


static func _pose_6(pieces: Dictionary, key: String, t: float, m: Transform2D) -> Transform2D:
	var coil_legs := Math.bell(0.02, 0.36, 0.50, t)
	var coil_body := Math.bell(0.04, 0.39, 0.52, t)
	var coil_arm := Math.bell(0.06, 0.42, 0.54, t)
	var lunge_legs := Math.bell(0.36, 0.56, 1.32, t)
	var lunge_body := Math.bell(0.38, 0.58, 1.28, t)
	var slam_arm := smoothstep(0.43, 0.58, t) * (1.0 - smoothstep(0.74, 1.32, t))
	var follow_sway := Math.bell(0.56, 0.72, 1.10, t)
	var ankle: Vector2 = pieces.foot[1]
	if key == "foot":
		return Math.joint(Vector2(447.0, 962.0), 0.0, 1.0 + 0.02 * lunge_legs, 1.0 - 0.03 * lunge_legs) * m
	if key == "legs":
		return Math.joint(ankle, 7.0 * coil_legs - 12.0 * lunge_legs, 1.0, 1.0 - 0.05 * lunge_legs - 0.04 * coil_legs) * m
	var pelvis_dx := 18.0 * coil_legs - 28.0 * lunge_legs
	var pelvis_dy := 6.0 * coil_legs + 6.0 * lunge_legs
	m = Math.move(pelvis_dx, pelvis_dy) * Math.joint(pieces.torso[1], 10.0 * coil_body - 13.0 * lunge_body) * m
	if key == "core":
		m *= Math.joint(pieces.core[1], 0.0, 1.0 + 0.32 * coil_arm + 0.12 * follow_sway, 1.0 + 0.32 * coil_arm + 0.12 * follow_sway)
	elif key in ["head", "cap"]:
		m *= Math.joint(pieces.head[1], -7.0 * coil_body + 5.0 * lunge_body + 5.0 * follow_sway)
		if key == "cap":
			m *= Math.joint(pieces.cap[1], -3.0 * coil_body + 4.0 * follow_sway)
	elif key in ["right-arm", "right-hand"]:
		m *= Math.move(14.0 * coil_arm, 8.0 * coil_arm - 16.0 * follow_sway) * Math.joint(pieces["right-arm"][1], 68.0 * coil_arm + 8.0 * slam_arm - 6.0 * follow_sway)
		if key == "right-hand":
			m *= Math.joint(pieces["right-hand"][1], 14.0 * coil_arm + 22.0 * slam_arm + 6.0 * follow_sway)
	elif key in ["left-arm", "left-hand"]:
		m *= Math.move(-10.0 * coil_arm - 6.0 * slam_arm, 4.0 * coil_arm) * Math.joint(pieces["left-arm"][1], -20.0 * coil_arm + 16.0 * slam_arm + 4.0 * follow_sway)
		if key == "left-hand":
			m *= Math.joint(pieces["left-hand"][1], -16.0 * coil_arm + 10.0 * slam_arm)
	return m


static func _pose_7(pieces: Dictionary, key: String, wind: float, hit: float, follow: float, m: Transform2D) -> Transform2D:
	m = Math.move(52 * wind - 83 * hit + 26 * follow, -42 * wind + 17 * follow) * m
	if key in ["right-arm", "right-hand"]:
		m *= Math.joint(pieces["right-arm"][1], -28 * wind + 23 * hit)
	if key in ["left-arm", "left-hand"]:
		m *= Math.joint(pieces["left-arm"][1], 23 * wind - 17 * hit)
	if key in ["hood", "head"]:
		m *= Math.joint(pieces.head[1], 9 * wind - 8 * hit)
	if key in ["scarf", "tail"]:
		m *= Math.joint(pieces[key][1], -9 * wind + 12 * follow)
	return m


static func _pose_8(pieces: Dictionary, key: String, wind: float, hit: float, follow: float, m: Transform2D) -> Transform2D:
	if key in ["sword", "right-hand", "right-arm"]:
		m = Math.joint(pieces["right-arm"][1], 69 * wind + 13 * hit - 4 * follow) * m
	if key in ["shield", "left-arm"]:
		m = Math.joint(pieces["left-arm"][1], 18 * wind - 15 * hit) * m
	if key == "crest":
		m = Math.joint(pieces.crest[1], 8 * wind - 13 * follow) * m
	return m


static func _pose_9(pieces: Dictionary, key: String, wind: float, hit: float, follow: float, m: Transform2D) -> Transform2D:
	if key == "focus":
		m = Math.move(62 * wind - 174 * hit, -66 * wind + 54 * hit) * Math.joint(pieces.focus[1], -23 * wind + 32 * hit, 1 + 0.22 * wind, 1 + 0.22 * wind) * m
	if key in ["right-arm", "right-hand"]:
		m = Math.joint(pieces["right-arm"][1], 28 * wind - 9 * hit) * m
	if key == "veil":
		m = Math.joint(pieces.veil[1], -8 * wind + 12 * follow) * m
	return m


static func _pose_10(pieces: Dictionary, key: String, wind: float, hit: float, m: Transform2D) -> Transform2D:
	if key in ["right-hand", "staff"]:
		m = Math.joint(Vector2(206, 955), 5 * wind - 12 * hit) * m
	if key == "right-arm":
		m = Math.move(30 * wind - 65 * hit, 0) * m
	if key in ["left-arm", "left-hand"]:
		m = Math.joint(pieces["left-arm"][1], -27 * wind + 12 * hit) * m
	if key in ["face", "crown"]:
		m *= Math.joint(pieces.face[1], 5 * wind - 8 * hit)
	return m


static func _pose_11(pieces: Dictionary, key: String, t: float, wind: float, hit: float, follow: float, m: Transform2D) -> Transform2D:
	m = Math.move(74 * wind - 324 * hit, -76 * sin(PI * smoothstep(0.38, 0.94, t))) * Math.joint(Vector2(532, 965), 0, 1 + 0.09 * hit, 1 - 0.16 * wind) * m
	if key == "jaw":
		m *= Math.joint(pieces.jaw[1], -24 * wind)
	if key == "tail":
		m *= Math.joint(pieces.tail[1], -18 * wind + 31 * follow)
	if key == "mane":
		m *= Math.joint(pieces.mane[1], 8 * wind - 13 * hit)
	return m


static func _pose_12(pieces: Dictionary, key: String, t: float, m: Transform2D) -> Transform2D:
	var ground_pivot := Vector2(520.0, 968.0)
	var hip_pivot := Vector2(519.0, 685.0)
	var torso_pivot: Vector2 = pieces.torso[1]
	var core_pivot: Vector2 = pieces.core[1]
	var head_pivot: Vector2 = pieces.head[1]
	var r_shoulder: Vector2 = pieces["right-arm"][1]
	var r_wrist: Vector2 = pieces["right-hand"][1]
	var l_shoulder: Vector2 = pieces["left-arm"][1]
	var l_wrist: Vector2 = pieces["left-hand"][1]
	var coil_legs := Math.bell(0.02, 0.35, 0.50, t)
	var lunge_legs := Math.bell(0.36, 0.58, 1.05, t)
	var impact_squat := Math.bell(0.54, 0.68, 0.92, t)
	var coil_body := Math.bell(0.04, 0.39, 0.52, t)
	var crunch_body := Math.bell(0.38, 0.60, 1.00, t)
	var coil_arm := Math.bell(0.06, 0.41, 0.53, t)
	var smash_arm := Math.bell(0.41, 0.59, 0.94, t)
	var punch_follow := Math.bell(0.60, 0.78, 1.15, t)
	var core_flare := Math.bell(0.52, 0.68, 1.08, t)
	var leg_rot := 2.5 * coil_legs - 4.5 * lunge_legs
	var leg_sx := 1.0 + 0.03 * coil_legs + 0.05 * impact_squat
	var leg_sy := 1.0 - 0.05 * coil_legs - 0.02 * lunge_legs - 0.04 * impact_squat
	var leg_lift := -8.0 * coil_legs - 12.0 * lunge_legs
	var leg_m: Transform2D = Math.move(-42.0 * lunge_legs + 20.0 * coil_legs, leg_lift) * Math.joint(ground_pivot, leg_rot, leg_sx, leg_sy)
	if key == "legs":
		return leg_m * m
	var hip_delta: Vector2 = leg_m * hip_pivot - hip_pivot
	var torso_rot := 16.0 * coil_body - 22.0 * crunch_body - 3.0 * punch_follow
	var torso_sx := 1.0 + 0.05 * impact_squat
	var torso_sy := 1.0 + 0.04 * coil_body - 0.06 * impact_squat
	var torso_m: Transform2D = Math.move(hip_delta.x - 18.0 * crunch_body, hip_delta.y) * Math.joint(torso_pivot, torso_rot, torso_sx, torso_sy)
	m = torso_m * m
	if key == "core":
		var flare := 1.0 + 0.15 * core_flare + 0.05 * coil_body
		m *= Math.joint(core_pivot, 8.0 * coil_arm - 10.0 * smash_arm + 12.0 * punch_follow, flare, flare)
	elif key == "head":
		m *= Math.joint(head_pivot, 10.0 * coil_body - 12.0 * crunch_body - 4.0 * impact_squat)
	elif key in ["right-arm", "right-hand"]:
		var r_arm_rot := 70.0 * coil_arm + 44.0 * smash_arm + 6.0 * punch_follow
		m *= Math.joint(r_shoulder, r_arm_rot)
		if key == "right-hand":
			m *= Math.joint(r_wrist, 20.0 * coil_arm - 6.0 * smash_arm - 4.0 * punch_follow)
	elif key in ["left-arm", "left-hand"]:
		var l_arm_rot := -38.0 * coil_arm + 28.0 * smash_arm + 6.0 * punch_follow
		m *= Math.joint(l_shoulder, l_arm_rot)
		if key == "left-hand":
			m *= Math.joint(l_wrist, -16.0 * coil_arm + 12.0 * smash_arm)
	return m


static func _pose_13(pieces: Dictionary, key: String, wind: float, hit: float, follow: float, m: Transform2D) -> Transform2D:
	m = Math.move(35 * wind + 53 * follow, -12 * wind + 23 * hit) * m
	if key in ["right-arm", "right-hand", "flame"]:
		m *= Math.joint(pieces["right-arm"][1], 24 * wind - 8 * hit)
	if key == "flame":
		m *= Math.move(-123 * hit, -38) * Math.joint(pieces.flame[1], -18 * hit, 1 + 0.28 * wind, 1 + 0.12 * wind)
	if key in ["left-arm", "left-hand"]:
		m *= Math.joint(pieces["left-arm"][1], -24 * follow)
	return m


static func _pose_14(pieces: Dictionary, key: String, t: float, m: Transform2D) -> Transform2D:
	var coil_legs := Math.bell(0.02, 0.36, 0.50, t)
	var coil_body := Math.bell(0.04, 0.39, 0.52, t)
	var coil_arm := Math.bell(0.05, 0.42, 0.54, t)
	var lunge_legs := Math.bell(0.36, 0.56, 1.32, t)
	var lunge_body := Math.bell(0.38, 0.58, 1.28, t)
	var cleave_arm := smoothstep(0.43, 0.58, t) * (1.0 - smoothstep(0.76, 1.32, t))
	var bite_follow := Math.bell(0.56, 0.72, 1.12, t)
	var scarf_whip := Math.bell(0.44, 0.68, 1.24, t)
	var r_ankle: Vector2 = pieces["right-boot"][1]
	var l_ankle: Vector2 = pieces["left-boot"][1]
	var r_hip: Vector2 = pieces["right-leg"][1]
	var l_hip: Vector2 = pieces["left-leg"][1]
	var hip_mid := (r_hip + l_hip) * 0.5
	var boot_m: Transform2D = Math.joint(Vector2(580.0, 966.0), 0.0, 1.0 + 0.03 * lunge_legs, 1.0 - 0.04 * coil_legs - 0.03 * lunge_legs)
	var leg_rot := 8.0 * coil_legs - 13.0 * lunge_legs
	var r_leg_m: Transform2D = boot_m * Math.joint(r_ankle, leg_rot, 1.0, 1.0 - 0.04 * coil_legs)
	var l_leg_m: Transform2D = boot_m * Math.joint(l_ankle, leg_rot * 0.85, 1.0, 1.0 - 0.03 * coil_legs)
	var hip_cur: Vector2 = ((r_leg_m * r_hip) + (l_leg_m * l_hip)) * 0.5
	var hip_delta: Vector2 = hip_cur - hip_mid
	var torso_m: Transform2D = Math.move(hip_delta.x + 12.0 * coil_body - 24.0 * lunge_body, hip_delta.y + 8.0 * coil_body + 10.0 * lunge_legs) * Math.joint(pieces.torso[1], 16.0 * coil_body - 20.0 * lunge_body - 4.0 * bite_follow)
	var grip_mid := (Vector2(pieces["right-hand"][1]) + Vector2(pieces["left-hand"][1])) * 0.5
	var axe_rot := 54.0 * coil_arm - 12.0 * cleave_arm - 6.0 * bite_follow
	var axe_dx: float = hip_delta.x + 38.0 * coil_arm - 84.0 * cleave_arm - 10.0 * bite_follow
	var axe_dy: float = hip_delta.y - 134.0 * coil_arm - 34.0 * cleave_arm - 26.0 * bite_follow
	var axe_m: Transform2D = Math.move(axe_dx, axe_dy) * Math.joint(grip_mid, axe_rot)
	if key == "right-boot":
		return boot_m * Math.joint(r_ankle, -3.5 * lunge_legs) * m
	if key == "left-boot":
		return boot_m * Math.joint(l_ankle, 4.5 * coil_legs - 2.0 * lunge_legs) * m
	if key == "right-leg":
		return r_leg_m * m
	if key == "left-leg":
		return l_leg_m * m
	if key in ["axe", "right-hand", "left-hand"]:
		return axe_m * m
	if key == "right-arm":
		return Math.span_arm(pieces["right-arm"][1] as Vector2, pieces["right-hand"][1] as Vector2, torso_m * (pieces["right-arm"][1] as Vector2), axe_m * (pieces["right-hand"][1] as Vector2)) * m
	if key == "left-arm":
		return Math.span_arm(pieces["left-arm"][1] as Vector2, pieces["left-hand"][1] as Vector2, torso_m * (pieces["left-arm"][1] as Vector2), axe_m * (pieces["left-hand"][1] as Vector2)) * m
	m = torso_m * m
	if key in ["head", "horns"]:
		m *= Math.joint(pieces.head[1], -8.0 * coil_body + 9.0 * lunge_body + 4.0 * bite_follow)
	elif key == "scarf":
		m *= Math.joint(pieces.scarf[1], -18.0 * coil_arm + 26.0 * scarf_whip)
	return m


static func _pose_15(pieces: Dictionary, key: String, wind: float, hit: float, follow: float, m: Transform2D) -> Transform2D:
	if key in ["hands", "sword"]:
		m = Math.move(0, -139 * wind - 22 * follow) * Math.joint(pieces.hands[1], -7 * wind + 6 * hit) * m
	if key in ["head", "crown"]:
		m *= Math.joint(pieces.head[1], 7 * wind - 12 * hit)
	if key == "mantle":
		m = Math.move(0, -37 * wind + 20 * hit) * m
	if key == "halo":
		m *= Math.joint(pieces.halo[1], 0, 1 + 0.08 * hit, 1)
	return m
