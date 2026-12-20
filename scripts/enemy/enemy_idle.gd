extends RefCounted
## Idle animation profiles for all 15 stage enemies (trio legacy profiles 0..2 and expanded 0..11).

const Math := preload("res://scripts/enemy/enemy_pose_math.gd")


static func apply(pieces: Dictionary, profile: int, t: float) -> void:
	if profile < 3:
		_trio(pieces, profile, t)
	else:
		_expanded(pieces, t, profile - 3)


static func _trio(pieces: Dictionary, profile: int, t: float) -> void:
	var u: float = TAU * fmod(t, 6.0) / 6.0
	if profile == 0:
		var bounce: float = sin(3.0 * u) - 0.22 * sin(6.0 * u)
		var squash := Math.joint(Vector2(512, 973), 0, 1.0 - 0.049 * bounce, 1.0 + 0.076 * bounce)
		var blink := 1.0 - 0.92 * pow(maxf(0.0, cos(2.0 * u - 2.1)), 100.0)
		for k in pieces:
			var a: Array = pieces[k]
			var m := squash
			if k.ends_with("eye"):
				m *= Math.joint(a[1], 0, 1, blink)
			if k == "gem":
				m *= Math.joint(a[1], 6.0 * sin(3.0 * u - 0.85))
			if k == "leaves":
				m *= Math.joint(a[1], -5.0 * sin(3.0 * u - 0.5))
			a[0].transform = m
	elif profile == 1:
		var w: float = 2.0 * u
		for k in pieces:
			var a: Array = pieces[k]
			var m := Math.move(15.0 * sin(w - 1.0), 48.0 * sin(w))
			if k == "tail":
				m *= Math.joint(a[1], 9.0 * sin(w - 1.3))
			if k == "scarf":
				m *= Math.joint(a[1], 6.0 * sin(w - 0.85))
			if k in ["hood", "head"]:
				m *= Math.joint(pieces.head[1], 4.0 * sin(w - 0.45))
			if k.ends_with("arm") or k.ends_with("hand"):
				var side: String = k.split("-")[0]
				var sign_x := 1.0 if side == "left" else -1.0
				m *= Math.joint(pieces[side + "-arm"][1], sign_x * 7.0 * sin(w - 0.7))
				if k.ends_with("hand"):
					m *= Math.joint(a[1], sign_x * 5.0 * sin(w - 1.25))
			a[0].transform = m
	elif profile == 2:
		var w: float = 2.0 * u
		var breath: float = sin(w + 1.5) + 0.18 * sin(2.0 * w + 3.0)
		for k in pieces:
			var a: Array = pieces[k]
			var m := Math.move(0, -23.0 * breath)
			if k == "legs":
				m = Transform2D.IDENTITY
			if k == "head":
				m *= Math.joint(a[1], 3.5 * sin(w + 0.9))
			if k.ends_with("arm") or k.ends_with("hand"):
				var side: String = k.split("-")[0]
				var sign_x := 1.0 if side == "left" else -1.0
				m *= Math.joint(pieces[side + "-arm"][1], sign_x * 4.0 * sin(w + 0.6))
				if k.ends_with("hand"):
					m *= Math.joint(a[1], sign_x * 3.0 * sin(w))
			a[0].transform = m


static func _expanded(pieces: Dictionary, t: float, i: int) -> void:
	var u: float = TAU * fmod(t, 6.0) / 6.0
	var p := pieces
	var w: float = [3, 3, 2, 1, 2, 2, 2, 1, 4, 2, 3, 1][i] * u + i * 0.84
	var b: float = sin(w) + 0.16 * sin(2.0 * w)
	var lag: float = sin(w - 0.68)
	var lift: float = [10, 16, 14, 13, 16, 12, 10, 9, 10, 38, 13, 8][i]
	var tilt: float = [5, 6, 3, 3, 3, 4, 3, 3, 4, 5, 4, 3][i]
	for k in p:
		var a: Array = p[k]
		var m := Math.move(0, -lift * b)
		var side: String = k.split("-")[0]
		var direction := 1.0 if side == "left" else -1.0
		if "leg" in k or "boot" in k or k in ["foot", "roots", "gown", "cape", "halo", "sword", "paw", "robe", "staff"]:
			m = Transform2D.IDENTITY
		if k in ["head", "face", "cap", "crest", "horns", "crown", "beard", "moustache", "jaw", "left-horn", "right-horn", "mandibles"]:
			var anchor := "face" if p.has("face") else "head"
			m *= Math.joint(p[anchor][1], tilt * lag)
		if k.ends_with("-hand") or k.ends_with("-arm"):
			m *= Math.joint(p[side + "-arm"][1], direction * 3.5 * lag)
		match i:
			0:
				if k == "mandibles": m *= Math.joint(a[1], 6.0 * sin(6.0 * u))
				if k == "spire": m *= Math.joint(a[1], 3.0 * lag)
			1:
				if k in ["bloom", "mouth", "teeth"]: m *= Math.joint(p.bloom[1], 6.0 * lag)
				if "vine" in k: m *= Math.joint(a[1], direction * 7.0 * sin(w - 1.0))
				if k == "foliage": m *= Math.joint(a[1], -5.0 * lag)
			2:
				if "hand" in k or "arm" in k or k in ["shard", "crystal"]:
					m = Math.joint(Vector2(512, 965), 0, 1.0, 1.0 + 0.035 * b)
			3:
				if k in ["canopy", "antlers"]: m *= Math.joint(p.canopy[1], 2.6 * sin(w - 1.0))
				if k == "beard": m *= Math.joint(a[1], 3.0 * sin(w - 1.6))
			4:
				if k in ["right-hand", "left-hand", "right-arm", "left-arm"]:
					m = Math.joint(Vector2(512, 965), 0, 1.0, 1.0 + 0.03 * b)
				if k == "core": m *= Math.joint(a[1], 0, 1.0 + 0.07 * lag, 1.0 + 0.07 * lag)
			5:
				if k in ["sword", "right-hand", "right-arm"]:
					m = Math.move(0, -12.0 * b) * Math.joint(p["right-arm"][1], -3.0 * lag)
				if k == "shield": m *= Math.joint(p["left-arm"][1], 3.5 * lag)
				if k == "crest": m *= Math.joint(a[1], 5.0 * sin(w - 1.3))
			6:
				if k == "focus": m = Math.move(0, -25.0 - 15.0 * sin(w - 0.9)) * Math.joint(a[1], 6.0 * b)
				if k == "veil": m *= Math.joint(a[1], 4.0 * sin(w - 1.4))
				if k in ["staff", "left-hand"]: m = Transform2D.IDENTITY
			7:
				if k in ["staff", "right-hand", "skirt"]: m = Transform2D.IDENTITY
				if k == "mantle": m *= Math.joint(a[1], 1.6 * lag)
			8:
				if k == "tail": m *= Math.joint(a[1], 9.0 * sin(3.0 * u))
				if k == "mane": m *= Math.joint(a[1], 3.0 * sin(5.0 * u))
				if k == "jaw": m *= Math.joint(a[1], -4.0 * (1.0 + lag))
			9:
				m = Math.move(12.0 * sin(w - 0.8), -38.0 * b)
				if k == "head": m *= Math.joint(a[1], 3.0 * lag)
				if k == "left-arm" or k == "left-hand": m *= Math.joint(p["left-arm"][1], 4.0 * lag)
				if k == "flame": m *= Math.move(0, -25.0 + 8.0 * sin(5.0 * u)) * Math.joint(a[1], 5.0 * sin(4.0 * u), 1.0, 0.94 + 0.05 * sin(6.0 * u))
			10:
				if "arm" in k or "hand" in k or k == "axe": m = Math.move(0, -17.0 * b) * Math.joint(p.axe[1], 2.5 * lag)
				if k == "scarf": m *= Math.joint(a[1], 5.0 * sin(2.0 * u))
			11:
				if k == "hands": m = Math.move(0, -3.0 * b)
				if k == "mantle": m *= Math.joint(a[1], 1.2 * lag)
		a[0].transform = m
