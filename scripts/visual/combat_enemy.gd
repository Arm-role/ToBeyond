extends "res://scripts/visual/flat_character.gd"
## Stage-specific combat art. Keep FlatCharacter combat timing and reaction tweens.
const Layers = preload("res://scripts/visual/enemy_layers.gd")
const Layout = preload("res://scripts/visual/arena_layout.gd")
# Stage order, idle profile, scale.
const ROSTER = [
 ["forest-slime", 0, 215],
 ["crystal-beetle", 3, 273],
 ["thorn-sprout", 4, 282],
 ["crystal-guardian", 5, 315],
 ["ancient-treant", 6, 296],
 ["frozen-sentinel", 7, 289],
 ["frost-wraith", 1, 265],
 ["glacier-knight", 8, 295],
 ["ice-oracle", 9, 282],
 ["frost-sovereign", 10, 290],
 ["ash-hound", 11, 295],
 ["magma-brute", 2, 337],
 ["ember-cultist", 12, 250],
 ["infernal-knight", 13, 295],
 ["ashen-king", 14, 292],
]
var stage_id := 0
var rig: Node2D
var pieces := {}
var profile := 0
var center := Vector2.ZERO

func configure(kind: String) -> void:
 # Tweens advance after _process. Refresh layers before the same frame is drawn.
 if not pose_updated.is_connected(_on_pose_updated): pose_updated.connect(_on_pose_updated)
 side = kind
 mouse_filter = Control.MOUSE_FILTER_IGNORE

func _on_pose_updated() -> void:
 if rig: animate()

func enable_idle(enabled: bool = true) -> void:
 super.enable_idle(enabled)
 if rig: animate()

func idle_period() -> float:
 return 6.0

func select_stage(number: int) -> void:
 if stage_id == number: return
 var entry: Array = ROSTER[number-1]
 var next := Node2D.new()
 var layers := {}
 var bounds := Rect2i()
 for key in Layers.DATA[entry[0]]:
  var spec: Array = Layers.DATA[entry[0]][key]
  var img := Image.new()
  if img.load_svg_from_string(spec[2],0.5) != OK:
   next.free()
   push_error("Missing enemy layer: "+key)
   return
  var box := img.get_used_rect()
  bounds = box if layers.is_empty() else bounds.merge(box)
  var tex := img.get_region(box)
  tex.fix_alpha_edges()
  tex.generate_mipmaps()
  var sprite := Sprite2D.new()
  sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
  sprite.texture = ImageTexture.create_from_image(tex)
  sprite.centered = false
  sprite.offset = Vector2(box.position)
  sprite.scale = Vector2.ONE*2
  var holder := Node2D.new()
  next.add_child(holder)
  holder.add_child(sprite)
  layers[key] = [holder,Vector2(spec[0],spec[1])]
 if rig: rig.free()
 rig = next
 add_child(rig)
 pieces = layers
 stage_id = number
 profile = entry[1]
 center = Vector2(bounds.get_center())*2
 rig.scale = Vector2.ONE*float(entry[2])/1024
 rig.position = Layout.opponent_anchor()-Layout.ENEMY_RECT.position-Vector2(512,bounds.end.y*2)*rig.scale
 idle_time = 0
 animate()

func _process(delta: float) -> void:
 super._process(delta)
 if rig: animate()

func animate() -> void:
 var t := idle_time if idle_enabled else 0.0
 if profile < 3: trio(t)
 else: expanded(t,profile-3)
 if pose_time > 0.0: _apply_attack()

func _bell(a: float, peak: float, b: float, t: float) -> float:
 if t <= a or t >= b:
  return 0.0
 if t <= peak:
  return smoothstep(a, peak, t)
 return 1.0 - smoothstep(peak, b, t)

# Pose time is driven by the existing charge and release tweens.
# Ease out of the current idle so the predicted release point is deterministic.
func _attack_pose(key: String, t: float, rest: Transform2D) -> Transform2D:
 var launch := release_time()
 var blend := smoothstep(0.0,0.22,t)*(1.0-smoothstep(0.92,duration(),t))
 var wind := smoothstep(0.0,launch*0.71,t)*(1.0-smoothstep(launch*0.71,launch,t))
 var hit := smoothstep(launch*0.71,launch,t)*(1.0-smoothstep(0.71,1.29,t))
 var follow := smoothstep(0.62,0.85,t)*(1.0-smoothstep(0.85,1.38,t))
 var m := rest.interpolate_with(Transform2D.IDENTITY,blend)
 match stage_id:
  1:
   # Compress against the floor, stretch forward, settle on landing.
   var squash := 0.32*wind+0.15*follow
   var jump := sin(PI*smoothstep(0.39,0.97,t))
   var stretch := 1.0+squash+0.19*hit
   m = joint(Vector2(512,973),0,stretch,1.0/stretch)*m
   m = move(75*wind-484*hit,-130*jump)*m
   if key in ["gem","leaves"]:
    m *= joint(pieces[key][1],-13*wind+16*hit-7*follow)
  7:
   m = move(52*wind-83*hit+26*follow,-42*wind+17*follow)*m
   if key in ["right-arm","right-hand"]:
    m *= joint(pieces["right-arm"][1],-28*wind+23*hit)
   if key in ["left-arm","left-hand"]:
    m *= joint(pieces["left-arm"][1],23*wind-17*hit)
   if key in ["hood","head"]: m *= joint(pieces.head[1],9*wind-8*hit)
   if key in ["scarf","tail"]: m *= joint(pieces[key][1],-9*wind+12*follow)
  12: # Heavy grounded magma brute slam: legs anchor and drive hip weight into a torso crunch that slings the molten fist forward.
   var ground_pivot := Vector2(520.0, 968.0)
   var hip_pivot := Vector2(519.0, 685.0)
   var torso_pivot: Vector2 = pieces.torso[1]
   var core_pivot: Vector2 = pieces.core[1]
   var head_pivot: Vector2 = pieces.head[1]
   var r_shoulder: Vector2 = pieces["right-arm"][1]
   var r_wrist: Vector2 = pieces["right-hand"][1]
   var l_shoulder: Vector2 = pieces["left-arm"][1]
   var l_wrist: Vector2 = pieces["left-hand"][1]
   var coil_legs := _bell(0.02, 0.35, 0.50, t)
   var lunge_legs := _bell(0.36, 0.58, 1.05, t)
   var impact_squat := _bell(0.54, 0.68, 0.92, t)
   var coil_body := _bell(0.04, 0.39, 0.52, t)
   var crunch_body := _bell(0.38, 0.60, 1.00, t)
   var coil_arm := _bell(0.06, 0.41, 0.53, t)
   var smash_arm := _bell(0.41, 0.59, 0.94, t)
   var punch_follow := _bell(0.60, 0.78, 1.15, t)
   var core_flare := _bell(0.52, 0.68, 1.08, t)
   var leg_rot := 2.5 * coil_legs - 4.5 * lunge_legs
   var leg_sx := 1.0 + 0.03 * coil_legs + 0.05 * impact_squat
   var leg_sy := 1.0 - 0.05 * coil_legs - 0.02 * lunge_legs - 0.04 * impact_squat
   var leg_lift := -8.0 * coil_legs - 12.0 * lunge_legs
   var leg_m: Transform2D = move(-42.0 * lunge_legs + 20.0 * coil_legs, leg_lift) * joint(ground_pivot, leg_rot, leg_sx, leg_sy)
   var hip_delta: Vector2 = leg_m * hip_pivot - hip_pivot
   var torso_rot := 16.0 * coil_body - 22.0 * crunch_body - 3.0 * punch_follow
   var torso_sx := 1.0 + 0.05 * impact_squat
   var torso_sy := 1.0 + 0.04 * coil_body - 0.06 * impact_squat
   var torso_m: Transform2D = move(hip_delta.x - 18.0 * crunch_body, hip_delta.y) * joint(torso_pivot, torso_rot, torso_sx, torso_sy)
   if key == "legs":
    m = leg_m * m
   else:
    m = torso_m * m
    if key == "core":
     var flare := 1.0 + 0.15 * core_flare + 0.05 * coil_body
     m *= joint(core_pivot, 8.0 * coil_arm - 10.0 * smash_arm + 12.0 * punch_follow, flare, flare)
    elif key == "head":
     m *= joint(head_pivot, 10.0 * coil_body - 12.0 * crunch_body - 4.0 * impact_squat)
    elif key in ["right-arm", "right-hand"]:
     var r_arm_rot := 70.0 * coil_arm + 44.0 * smash_arm + 6.0 * punch_follow
     m *= joint(r_shoulder, r_arm_rot)
     if key == "right-hand":
      m *= joint(r_wrist, 20.0 * coil_arm - 6.0 * smash_arm - 4.0 * punch_follow)
    elif key in ["left-arm", "left-hand"]:
     var l_arm_rot := -38.0 * coil_arm + 28.0 * smash_arm + 6.0 * punch_follow
     m *= joint(l_shoulder, l_arm_rot)
     if key == "left-hand":
      m *= joint(l_wrist, -16.0 * coil_arm + 12.0 * smash_arm)
  2: # Horn rush, then a quick upward hook.
   m = move(68*wind-298*hit,17*wind-25*hit)*m
   if key in ["head","mandibles","left-horn","right-horn"]:
    m *= joint(pieces.head[1],-9*wind+19*hit-5*follow)
   if key=="spire": m *= joint(pieces.spire[1],10*wind-12*follow)
  3: # Keep the root planted as the stem bends into the bite.
   if key!="roots":
    m = joint(pieces.trunk[1],12*wind-23*hit+4*follow)*m
   if key in ["bloom","mouth","teeth"]:
    m *= joint(pieces.bloom[1],-10*wind+16*hit)
   if key.ends_with("vine"): m *= joint(pieces[key][1],-19*wind+21*follow)
  4: # Coiled heavy boulder punch: weight shifts back onto rear leg, lunges into front knee, drives crystal fist forward at chest height while off-hand tucks behind torso.
   var coil_legs := _bell(0.02, 0.36, 0.50, t)
   var coil_body := _bell(0.04, 0.39, 0.52, t)
   var coil_arm := _bell(0.06, 0.42, 0.54, t)
   var lunge_legs := _bell(0.36, 0.54, 1.32, t)
   var lunge_body := _bell(0.38, 0.56, 1.28, t)
   var recoil_lead := smoothstep(0.36, 0.52, t) * (1.0 - smoothstep(0.86, 1.36, t))
   var punch_arm := smoothstep(0.42, 0.58, t) * (1.0 - smoothstep(0.68, 1.20, t))
   var punch_wrist := smoothstep(0.47, 0.58, t) * (1.0 - smoothstep(0.68, 1.18, t))
   var mid_lift := _bell(0.42, 0.51, 0.62, t) + 0.55 * _bell(0.74, 0.94, 1.18, t)
   var follow_arm := _bell(0.58, 0.70, 1.00, t)
   var follow_crys := _bell(0.56, 0.73, 1.10, t)
   var r_ankle: Vector2 = pieces["right-boot"][1]
   var l_ankle: Vector2 = pieces["left-boot"][1]
   if key in ["right-boot", "left-boot"]:
    m = rest.interpolate_with(Transform2D.IDENTITY, blend)
   elif key == "right-leg":
    m = joint(r_ankle, 7.0 * coil_legs - 16.0 * lunge_legs, 1.0, 1.0 - 0.04 * lunge_legs) * m
   elif key == "left-leg":
    m = joint(l_ankle, 7.0 * coil_legs - 15.0 * lunge_legs, 1.0, 1.0 - 0.05 * coil_legs) * m
   else:
    var pelvis_dx := 24.0 * coil_legs - 54.0 * lunge_legs
    var pelvis_dy := 5.0 * coil_legs + 3.0 * lunge_legs
    m = move(pelvis_dx, pelvis_dy) * joint(pieces.belt[1], 11.0 * coil_body - 10.0 * lunge_body) * m
    if key == "head":
     m *= joint(pieces.head[1], -10.0 * coil_body + 2.0 * punch_arm + 5.0 * follow_arm)
    elif key in ["left-arm", "left-hand", "crystal", "shard"]:
     m *= move(0.0, -32.0 * mid_lift) * joint(pieces["left-arm"][1], -42.0 * coil_arm + 78.0 * punch_arm + 6.0 * follow_arm)
     if key == "left-hand":
      m *= joint(pieces["left-hand"][1], -24.0 * coil_arm - 12.0 * mid_lift + 12.0 * punch_wrist + 6.0 * follow_arm)
     elif key == "crystal":
      m *= joint(pieces.crystal[1], 4.0 * follow_crys)
     elif key == "shard":
      m *= joint(pieces.shard[1], 6.0 * follow_crys)
    elif key in ["right-arm", "right-hand"]:
     m *= joint(pieces["right-arm"][1], 24.0 * coil_arm - 34.0 * recoil_lead)
     if key == "right-hand":
      m *= joint(pieces["right-hand"][1], 12.0 * coil_arm - 22.0 * recoil_lead)
  5: # Rooted overhead branch cleave: shifts weight back onto rear root, raises right branch high overhead, slams outward at release then sweeps through without knee clipping.
   var coil_legs := _bell(0.02, 0.36, 0.50, t)
   var coil_body := _bell(0.04, 0.39, 0.52, t)
   var coil_arm := _bell(0.05, 0.42, 0.54, t)
   var lunge_legs := _bell(0.36, 0.56, 1.32, t)
   var lunge_body := _bell(0.38, 0.58, 1.28, t)
   var cleave_arm := smoothstep(0.45, 0.58, t) * (1.0 - smoothstep(0.76, 1.32, t))
   var follow_sway := _bell(0.58, 0.74, 1.14, t)
   var canopy_drag := _bell(0.40, 0.56, 0.70, t)
   var canopy_whip := _bell(0.60, 0.76, 1.22, t)
   var r_root := Vector2(290.0, 968.0)
   var l_root := Vector2(700.0, 972.0)
   if key == "right-leg":
    m = joint(r_root, 5.5 * coil_legs - 10.0 * lunge_legs, 1.0, 1.0 - 0.05 * lunge_legs) * m
   elif key == "left-leg":
    m = joint(l_root, 5.5 * coil_legs - 9.0 * lunge_legs, 1.0, 1.0 - 0.03 * coil_legs) * m
   else:
    var pelvis_dx := 26.0 * coil_legs - 46.0 * lunge_legs
    var pelvis_dy := 10.0 * coil_legs + 15.0 * lunge_legs
    m = move(pelvis_dx, pelvis_dy) * joint(pieces.trunk[1], 11.0 * coil_body - 14.0 * lunge_body) * m
    if key == "canopy":
     m *= joint(pieces.canopy[1], -4.0 * coil_body + 7.0 * canopy_drag - 7.0 * canopy_whip, 1.0 + 0.03 * canopy_whip, 1.0 - 0.03 * canopy_whip)
    elif key in ["face", "antlers", "beard", "moustache"]:
     m *= joint(pieces.face[1], -6.0 * coil_body + 4.0 * lunge_body + 4.0 * follow_sway)
     if key == "beard":
      m *= joint(pieces.beard[1], -5.0 * follow_sway + 4.0 * canopy_whip)
     elif key == "moustache":
      m *= joint(pieces.moustache[1], -4.0 * follow_sway)
    elif key in ["right-arm", "right-hand"]:
     m *= joint(pieces["right-arm"][1], 92.0 * coil_arm + 32.0 * cleave_arm - 26.0 * follow_sway)
     if key == "right-hand":
      m *= joint(pieces["right-hand"][1], 24.0 * coil_arm + 4.0 * cleave_arm - 16.0 * follow_sway)
    elif key in ["left-arm", "left-hand"]:
     m *= joint(pieces["left-arm"][1], -34.0 * coil_arm + 16.0 * cleave_arm + 8.0 * follow_sway)
     if key == "left-hand":
      m *= joint(pieces["left-hand"][1], -18.0 * coil_arm + 12.0 * cleave_arm)
  6: # Heavy rune-gauntlet crush: shifts weight onto planted foot/legs (never burying foot), raises right gauntlet high while keeping shoulders locked to torso, slams forward clear of the ground.
   var coil_legs := _bell(0.02, 0.36, 0.50, t)
   var coil_body := _bell(0.04, 0.39, 0.52, t)
   var coil_arm := _bell(0.06, 0.42, 0.54, t)
   var lunge_legs := _bell(0.36, 0.56, 1.32, t)
   var lunge_body := _bell(0.38, 0.58, 1.28, t)
   var slam_arm := smoothstep(0.43, 0.58, t) * (1.0 - smoothstep(0.74, 1.32, t))
   var follow_sway := _bell(0.56, 0.72, 1.10, t)
   var ankle: Vector2 = pieces.foot[1]
   if key == "foot":
    m = joint(Vector2(447.0, 962.0), 0.0, 1.0 + 0.02 * lunge_legs, 1.0 - 0.03 * lunge_legs) * m
   elif key == "legs":
    m = joint(ankle, 7.0 * coil_legs - 12.0 * lunge_legs, 1.0, 1.0 - 0.05 * lunge_legs - 0.04 * coil_legs) * m
   else:
    var pelvis_dx := 18.0 * coil_legs - 28.0 * lunge_legs
    var pelvis_dy := 6.0 * coil_legs + 6.0 * lunge_legs
    m = move(pelvis_dx, pelvis_dy) * joint(pieces.torso[1], 10.0 * coil_body - 13.0 * lunge_body) * m
    if key == "core":
     m *= joint(pieces.core[1], 0.0, 1.0 + 0.32 * coil_arm + 0.12 * follow_sway, 1.0 + 0.32 * coil_arm + 0.12 * follow_sway)
    elif key in ["head", "cap"]:
     m *= joint(pieces.head[1], -7.0 * coil_body + 5.0 * lunge_body + 5.0 * follow_sway)
     if key == "cap":
      m *= joint(pieces.cap[1], -3.0 * coil_body + 4.0 * follow_sway)
    elif key in ["right-arm", "right-hand"]:
     m *= move(14.0 * coil_arm, 8.0 * coil_arm - 16.0 * follow_sway) * joint(pieces["right-arm"][1], 68.0 * coil_arm + 8.0 * slam_arm - 6.0 * follow_sway)
     if key == "right-hand":
      m *= joint(pieces["right-hand"][1], 14.0 * coil_arm + 22.0 * slam_arm + 6.0 * follow_sway)
    elif key in ["left-arm", "left-hand"]:
     m *= move(-10.0 * coil_arm - 6.0 * slam_arm, 4.0 * coil_arm) * joint(pieces["left-arm"][1], -20.0 * coil_arm + 16.0 * slam_arm + 4.0 * follow_sway)
     if key == "left-hand":
      m *= joint(pieces["left-hand"][1], -16.0 * coil_arm + 10.0 * slam_arm)
  8: # Cut from high guard with a counter-rotating shield.
   if key in ["sword","right-hand","right-arm"]:
    m = joint(pieces["right-arm"][1],69*wind+13*hit-4*follow)*m
   if key in ["shield","left-arm"]: m = joint(pieces["left-arm"][1],18*wind-15*hit)*m
   if key=="crest": m = joint(pieces.crest[1],8*wind-13*follow)*m
  9: # Cast from the floating focus.
   if key=="focus":
    m = move(62*wind-174*hit,-66*wind+54*hit)*joint(pieces.focus[1],-23*wind+32*hit,1+0.22*wind,1+0.22*wind)*m
   if key in ["right-arm","right-hand"]: m = joint(pieces["right-arm"][1],28*wind-9*hit)*m
   if key=="veil": m = joint(pieces.veil[1],-8*wind+12*follow)*m
  10: # Plant the staff and sweep its crown toward the target.
   if key in ["right-hand","staff"]:
    m = joint(Vector2(206,955),5*wind-12*hit)*m
   if key=="right-arm": m = move(30*wind-65*hit,0)*m
   if key in ["left-arm","left-hand"]: m = joint(pieces["left-arm"][1],-27*wind+12*hit)*m
   if key in ["face","crown"]: m *= joint(pieces.face[1],5*wind-8*hit)
  11: # Spring forward and snap the jaw shut.
   m = move(74*wind-324*hit,-76*sin(PI*smoothstep(0.38,0.94,t)))*joint(Vector2(532,965),0,1+0.09*hit,1-0.16*wind)*m
   if key=="jaw": m *= joint(pieces.jaw[1],-24*wind)
   if key=="tail": m *= joint(pieces.tail[1],-18*wind+31*follow)
   if key=="mane": m *= joint(pieces.mane[1],8*wind-13*hit)
  13: # Throw the flame from the palm while drifting back.
   m = move(35*wind+53*follow,-12*wind+23*hit)*m
   if key in ["right-arm","right-hand","flame"]:
    m *= joint(pieces["right-arm"][1],24*wind-8*hit)
   if key=="flame": m *= move(-123*hit,-38)*joint(pieces.flame[1],-18*hit,1+0.28*wind,1+0.12*wind)
   if key in ["left-arm","left-hand"]: m *= joint(pieces["left-arm"][1],-24*follow)
  14: # Both hands stay locked to the axe.
   if key=="axe" or "arm" in key or "hand" in key:
    m = move(38*wind-92*hit,-45*wind-20*hit)*joint(pieces.axe[1],40*wind-6*hit+4*follow)*m
   if key=="scarf": m *= joint(pieces.scarf[1],-16*wind+19*follow)
   if key in ["head","horns"]: m *= joint(pieces.head[1],7*wind-9*hit)
  15: # Lift the blade with both hands, then drive it into the ground.
   if key in ["hands","sword"]:
    m = move(0,-139*wind-22*follow)*joint(pieces.hands[1],-7*wind+6*hit)*m
   if key in ["head","crown"]: m *= joint(pieces.head[1],7*wind-12*hit)
   if key=="mantle": m = move(0,-37*wind+20*hit)*m
   if key=="halo": m *= joint(pieces.halo[1],0,1+0.08*hit,1)
 return m

func _apply_attack() -> void:
 for key in pieces:
  var node: Node2D = pieces[key][0]
  node.transform = _attack_pose(key,pose_time,node.transform)


# Attack origins follow the same transforms as the visible layers.
const EMITTERS = [
 ["body",143,724], ["left-horn",100,520], ["mouth",291,353],
 ["left-hand",813,806], ["right-hand",189,679], ["right-hand",230,862],
 ["right-hand",194,441], ["sword",77,932], ["focus",232,266],
 ["staff",139,210], ["head",97,680], ["right-hand",186,896],
 ["flame",232,245], ["axe",130,802], ["sword",460,959]
]
const BODY_KEYS = ["body","shell","trunk","torso","trunk","torso","torso","torso","torso","torso","torso","torso","torso","torso","torso"]

func weapon_position_at(t: float) -> Vector2:
 var spec: Array = EMITTERS[stage_id-1]
 var key: String = spec[0]
 var pose: Transform2D = pieces[key][0].transform
 if not is_equal_approx(t,pose_time) or is_equal_approx(t,release_time()):
  pose = _attack_pose(key,t,Transform2D.IDENTITY)
 return rig.global_transform * (pose * Vector2(spec[1],spec[2]))

func weapon_position() -> Vector2:
 return weapon_position_at(pose_time)

func body_position() -> Vector2:
 var node: Node2D = pieces[BODY_KEYS[stage_id-1]][0]
 return node.global_transform * center

func move(x,y):
 return Transform2D(0,Vector2(x,y))

func joint(p,angle,sx=1.0,sy=1.0):
 return Transform2D(deg_to_rad(angle),Vector2(sx,sy),0,p)*move(-p.x,-p.y)

func trio(t):
 var u = TAU*fmod(t,6.0)/6.0
 if profile == 0:
  var bounce = sin(3*u)-0.22*sin(6*u)
  var squash = joint(Vector2(512,973),0,1-0.049*bounce,1+0.076*bounce)
  var blink = 1.0-0.92*pow(maxf(0,cos(2*u-2.1)),100)
  for k in pieces:
   var a = pieces[k]
   var m = squash
   if k.ends_with("eye"): m *= joint(a[1],0,1,blink)
   if k=="gem": m *= joint(a[1],6*sin(3*u-0.85))
   if k=="leaves": m *= joint(a[1],-5*sin(3*u-0.5))
   a[0].transform = m
 if profile == 1:
  var w = 2*u
  for k in pieces:
   var a = pieces[k]
   var m = move(15*sin(w-1),48*sin(w))
   if k=="tail": m *= joint(a[1],9*sin(w-1.3))
   if k=="scarf": m *= joint(a[1],6*sin(w-0.85))
   if k in ["hood","head"]: m *= joint(pieces.head[1],4*sin(w-0.45))
   if k.ends_with("arm") or k.ends_with("hand"):
    var side = k.split("-")[0]
    var sign_x = 1 if side=="left" else -1
    m *= joint(pieces[side+"-arm"][1],sign_x*7*sin(w-0.7))
    if k.ends_with("hand"): m *= joint(a[1],sign_x*5*sin(w-1.25))
   a[0].transform = m
 if profile == 2:
  var w = 2*u
  var breath = sin(w+1.5)+0.18*sin(2*w+3)
  for k in pieces:
   var a = pieces[k]
   var m = move(0,-23*breath)
   if k=="legs": m = Transform2D.IDENTITY
   if k=="head": m *= joint(a[1],3.5*sin(w+0.9))
   if k.ends_with("arm") or k.ends_with("hand"):
    var side = k.split("-")[0]
    var sign_x = 1 if side=="left" else -1
    m *= joint(pieces[side+"-arm"][1],sign_x*4*sin(w+0.6))
    if k.ends_with("hand"): m *= joint(a[1],sign_x*3*sin(w))
   a[0].transform = m
func expanded(t,i):
 var u = TAU*fmod(t,6.0)/6.0
 var p = pieces
 var w = [3,3,2,1,2,2,2,1,4,2,3,1][i]*u+i*0.84
 var b = sin(w)+0.16*sin(2*w)
 var lag = sin(w-0.68)
 var lift = [10,16,14,13,16,12,10,9,10,38,13,8][i]
 var tilt = [5,6,3,3,3,4,3,3,4,5,4,3][i]
 for k in p:
  var a = p[k]
  var m = move(0,-lift*b)
  var side = k.split("-")[0]
  var direction = 1 if side=="left" else -1
  if "leg" in k or "boot" in k or k in ["foot","roots","gown","cape","halo","sword","paw","robe","staff"]:
   m = Transform2D.IDENTITY
  if k in ["head","face","cap","crest","horns","crown","beard","moustache","jaw","left-horn","right-horn","mandibles"]:
   var anchor = "face" if p.has("face") else "head"
   m *= joint(p[anchor][1],tilt*lag)
  if k.ends_with("-hand") or k.ends_with("-arm"):
   m *= joint(p[side+"-arm"][1],direction*3.5*lag)
  match i:
   0:
    if k=="mandibles": m *= joint(a[1],6*sin(6*u))
    if k=="spire": m *= joint(a[1],3*lag)
   1:
    if k in ["bloom","mouth","teeth"]: m *= joint(p.bloom[1],6*lag)
    if "vine" in k: m *= joint(a[1],direction*7*sin(w-1))
    if k=="foliage": m *= joint(a[1],-5*lag)
   2:
    if "hand" in k or "arm" in k or k in ["shard","crystal"]: m = joint(Vector2(512,965),0,1,1+0.035*b)
   3:
    if k in ["canopy","antlers"]: m *= joint(p.canopy[1],2.6*sin(w-1))
    if k=="beard": m *= joint(a[1],3*sin(w-1.6))
   4:
    if k in ["right-hand","left-hand","right-arm","left-arm"]: m = joint(Vector2(512,965),0,1,1+0.03*b)
    if k=="core": m *= joint(a[1],0,1+0.07*lag,1+0.07*lag)
   5:
    if k in ["sword","right-hand","right-arm"]: m = move(0,-12*b)*joint(p["right-arm"][1],-3*lag)
    if k=="shield": m *= joint(p["left-arm"][1],3.5*lag)
    if k=="crest": m *= joint(a[1],5*sin(w-1.3))
   6:
    if k=="focus": m = move(0,-25-15*sin(w-0.9))*joint(a[1],6*b)
    if k=="veil": m *= joint(a[1],4*sin(w-1.4))
    if k in ["staff","left-hand"]: m = Transform2D.IDENTITY
   7:
    if k in ["staff","right-hand","skirt"]: m = Transform2D.IDENTITY
    if k=="mantle": m *= joint(a[1],1.6*lag)
   8:
    if k=="tail": m *= joint(a[1],9*sin(3*u))
    if k=="mane": m *= joint(a[1],3*sin(5*u))
    if k=="jaw": m *= joint(a[1],-4*(1+lag))
   9:
    m = move(12*sin(w-0.8),-38*b)
    if k=="head": m *= joint(a[1],3*lag)
    if k=="left-arm" or k=="left-hand": m *= joint(p["left-arm"][1],4*lag)
    if k=="flame": m *= move(0,-25+8*sin(5*u))*joint(a[1],5*sin(4*u),1,0.94+0.05*sin(6*u))
   10:
    if "arm" in k or "hand" in k or k=="axe": m = move(0,-17*b)*joint(p.axe[1],2.5*lag)
    if k=="scarf": m *= joint(a[1],5*sin(2*u))
   11:
    if k=="hands": m = move(0,-3*b)
    if k=="mantle": m *= joint(a[1],1.2*lag)
  a[0].transform = m
