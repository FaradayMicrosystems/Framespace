extends Node
## v0.53a Tool chest: the menus become a piece of furniture.
## A 2 m x 600 mm wireframe cart with six labelled drawers. Grip a handle and pull it out / push it in (0.53.1: no
## click-to-open; you open and close them by hand). Open drawers hold tiny wireframe minis: tap one to drop a full-size copy beside
## the chest (tap again to stack another on top), or grab it and pull to take it straight into your hand.
## The Tools drawer holds the held tools and the pointer modes. Grip the rails (or anywhere on the frame) to slide
## the chest around; stick left / right while sliding turns it. Y / B calls it over to you.
## It's not a room object: it never saves as one, exports, fit-checks or gets shot by the gun. Only where it stands
## is kept with the room.

const W := 2.0                  # length (across your front)
const D := 0.6                  # depth
const TOP := 1.07               # top of the chest
const DRAWER_TOP := 1.03        # top of the top drawer
const DRAWER_H := 0.13
const DRAWERS := 6
const PULL := 0.45              # a drawer slides out 45 cm
const CELL := 0.11              # mini spacing
const COLS := 17
const ROWS := 4
const MINI := 0.08              # biggest side of a mini
const HAND_REACH := 0.09        # hand within 9 cm of a mini or handle
const RAY_REACH := 0.035        # pointer within 3.5 cm of a handle line
const PULL_OUT := 0.08          # holding a mini and moving the hand 8 cm takes it into your hand
const TAP_MAX := 0.4
const C_CHEST := Color("7fd4ff")
const C_BADGE := Color("00e5ff")
const C_HOVER := Color("ffe14d")
const RESET_Z := -D / 2.0 + 0.07  # 0.53.1: RESET TOOLS bar along the back of the Tools drawer

# Which palette categories live in which drawer. Categories not listed go in the last objects drawer.
const LAYOUT := [
	{"label": "TOOLS", "kind": "tools"},
	{"label": "PALLETS · CONTAINERS · VEHICLES", "cats": ["Pallets & boxes", "Containers & trailers", "Vehicles"]},
	{"label": "STRUCTURES · WALL · CEILING", "cats": ["Structures", "Wall mount", "Ceiling mount"]},
	{"label": "WORKSHOP", "cats": ["Workshop"]},
	{"label": "POWER · KITCHEN · FURNITURE", "cats": ["Power", "Kitchen", "Furniture"]},
	{"label": "CUSTOM", "kind": "custom"},
]
# Tools drawer: held tools first, then the pointer modes (a card each).
const HELD := ["tape", "gun", "pen", "eraser", "square", "ethernet", "anderson", "m1911"]
const TOOL_NAMES := {"tape": "Tape measure", "gun": "Gun", "pen": "Pen", "eraser": "Eraser", "square": "Box draw (square)",
	"ethernet": "Cable draw (free)", "anderson": "Cable draw (power)", "m1911": "1911"}
const MODES := [["select", "Hands"], ["scale", "Scale"], ["edit", "Edit"], ["playermove", "Player move"],
	["walldraw", "Wall draw"], ["ceildraw", "Ceiling draw"], ["trace", "Trace"], ["boxmake", "Box (tip)"],
	["circle", "Circle 3-pt"], ["rect", "Rect 3-pt"], ["height", "Height"], ["angle", "Angle 3-pt"],
	["path", "Path"], ["area", "Area"], ["volume", "Volume"], ["drop", "Drop"]]
# 0.53.1: the mode squares live on a strip along the back of the top (reach over and click), not in the Tools drawer.
const STRIP_GAP := 0.118        # button spacing along the strip
const STRIP_BTN := Vector2(0.05, 0.032)   # button half-size (x, depth)
const STRIP_REACH := 0.06       # hand within 6 cm of a button

var m                           # main.gd
var root: Node3D                # the chest, child of content; origin on the floor, +Z = front
var drawers: Array = []         # [{node, ext, goal, items, page, minis: Node3D, label, sig}]
var placed := false
var stack_last := {}            # item key -> {shape, pos}: the next tap stacks on top of it
var hover := {}                 # Ctrl -> {d, i} (drawer, item index) or {}
var strip: Node3D               # 0.53.1: the mode strip on the back of the top
var strip_btns: Array = []      # MeshInstance3D per MODES entry
var strip_mode := "?"           # mode the strip was last lit for
var pair := {}                  # 0.53.1: two hands on the frame -> {a, b, mid0, ang0, p0, yaw0}


func setup(main) -> void:
	m = main
	root = Node3D.new()
	root.name = "ToolChest"
	m.content.add_child(root)
	var body := MeshInstance3D.new()
	body.name = "Frame"
	body.mesh = _frame_mesh()
	body.material_override = m._unlit(C_CHEST)
	root.add_child(body)
	_badge()
	_strip()
	for i in DRAWERS:
		var n := Node3D.new()
		n.name = "Drawer%d" % i
		root.add_child(n)
		var mi := MeshInstance3D.new()
		mi.name = "Box"
		mi.mesh = _drawer_mesh(i)
		mi.material_override = m._unlit(C_CHEST)
		n.add_child(mi)
		var lbl := Label3D.new()
		lbl.text = LAYOUT[i].label
		lbl.font_size = 48
		lbl.pixel_size = 0.0006
		lbl.outline_size = 8
		lbl.modulate = C_CHEST
		lbl.outline_modulate = Color(0, 0, 0, 0.8)
		lbl.position = Vector3(0, _y_mid(i) - 0.03, D / 2.0 + 0.003)
		n.add_child(lbl)
		var minis := Node3D.new()
		minis.name = "Minis"
		minis.visible = false
		n.add_child(minis)
		var tag := Label3D.new()      # name of the mini your hand is on
		tag.name = "Tag"
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.no_depth_test = true
		tag.font_size = 40
		tag.pixel_size = 0.0005
		tag.outline_size = 10
		tag.outline_modulate = Color(0, 0, 0, 0.9)
		tag.modulate = C_HOVER
		tag.visible = false
		n.add_child(tag)
		drawers.append({"node": n, "ext": 0.0, "goal": 0.0, "items": [], "page": 0, "minis": minis, "tag": tag, "sig": ""})
	root.visible = false


# ---------------------------------------------------------------- geometry
func _y_top(i: int) -> float:
	return DRAWER_TOP - i * DRAWER_H


func _y_mid(i: int) -> float:
	return _y_top(i) - DRAWER_H / 2.0


func _floor_y(i: int) -> float:       # drawer floor, chest-local
	return _y_top(i) - DRAWER_H + 0.012


func _box(v: PackedVector3Array, c0: Vector3, h: Vector3) -> void:
	for e in m._BOX_EDGES:
		v.append_array([c0 + h * e[0], c0 + h * e[1]])


func _frame_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var hx := W / 2.0
	var hz := D / 2.0
	var bot := _y_top(DRAWERS - 1) - DRAWER_H
	_box(v, Vector3(0, (bot + DRAWER_TOP) / 2.0, 0), Vector3(hx, (DRAWER_TOP - bot) / 2.0, hz))         # carcass
	_box(v, Vector3(0, (DRAWER_TOP + TOP) / 2.0, 0), Vector3(hx + 0.02, (TOP - DRAWER_TOP) / 2.0, hz + 0.02))   # top
	# Rails: along the top front and back on posts, and a U handle up each end.
	for z in [hz + 0.04, -hz - 0.04]:
		v.append_array([Vector3(-hx, TOP + 0.08, z), Vector3(hx, TOP + 0.08, z)])
		for x in [-hx + 0.05, 0.0, hx - 0.05]:
			v.append_array([Vector3(x, TOP, z * 0.93), Vector3(x, TOP + 0.08, z)])
	for x in [-hx - 0.05, hx + 0.05]:
		var s: float = signf(x)
		for z in [-hz + 0.08, hz - 0.08]:
			v.append_array([Vector3(x - s * 0.05, TOP - 0.15, z), Vector3(x, TOP - 0.15, z)])
		v.append_array([Vector3(x, TOP - 0.15, -hz + 0.08), Vector3(x, TOP - 0.15, hz - 0.08)])
	# Legs and castors.
	for x in [-hx + 0.08, hx - 0.08]:
		for z in [-hz + 0.08, hz - 0.08]:
			v.append_array([Vector3(x, bot, z), Vector3(x, 0.12, z)])
			m._circle_pts(v, func(a): return Vector3(x + cos(a) * 0.06, 0.06 + sin(a) * 0.06, z), 16)
			v.append_array([Vector3(x - 0.03, 0.12, z), Vector3(x + 0.03, 0.12, z)])
	return m._lines_mesh(v)


## A drawer, drawn at ext = 0 (the node slides it out): front panel, handle bar, and its box behind.
func _drawer_mesh(i: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var yt := _y_top(i) - 0.006
	var yb := _y_top(i) - DRAWER_H + 0.006
	var hx := W / 2.0 - 0.025
	var zf := D / 2.0
	_box(v, Vector3(0, (yt + yb) / 2.0, zf), Vector3(hx, (yt - yb) / 2.0, 0.0))    # front panel (flat)
	var hy := _handle_y(i)
	_box(v, Vector3(0, hy, zf + 0.03), Vector3(0.6, 0.008, 0.008))                  # handle bar
	for x in [-0.6, 0.6]:
		v.append_array([Vector3(x, hy, zf), Vector3(x, hy, zf + 0.022)])
	# Drawer box: sides and floor outline (shows when it's pulled out).
	var fy := _floor_y(i) - 0.005
	var zb := -D / 2.0 + 0.02
	for x in [-hx, hx]:
		v.append_array([Vector3(x, fy, zb), Vector3(x, fy, zf), Vector3(x, yt - 0.03, zb), Vector3(x, yt - 0.03, zf),
			Vector3(x, fy, zb), Vector3(x, yt - 0.03, zb)])
	v.append_array([Vector3(-hx, fy, zb), Vector3(hx, fy, zb), Vector3(-hx, yt - 0.03, zb), Vector3(hx, yt - 0.03, zb)])
	return m._lines_mesh(v)


func _handle_y(i: int) -> float:
	return _y_top(i) - 0.035


func _badge() -> void:
	var b := Label3D.new()
	b.name = "Badge"
	b.text = "F R A M E S P A C E     A R     W O R K S H O P"   # 0.53.1: smaller, spaced-out lettering
	b.font_size = 96
	b.pixel_size = 0.0007
	b.modulate = Color(0.0, 0.05, 0.06, 0.6)  # dark letters with a glowing cyan edge: wireframe lettering
	b.outline_modulate = C_BADGE
	b.outline_size = 8
	b.double_sided = true
	b.position = Vector3(0, TOP + 0.002, D / 2.0 - 0.12)
	b.rotation = Vector3(-PI / 2.0 + 0.35, 0, 0)  # lies on the top, tipped up a little towards the front
	root.add_child(b)
	var frame := MeshInstance3D.new()
	var v := PackedVector3Array()
	_box(v, Vector3(0, TOP + 0.001, D / 2.0 - 0.12), Vector3(0.88, 0.0, 0.06))
	frame.mesh = m._lines_mesh(v)
	frame.material_override = m._unlit(C_BADGE)
	root.add_child(frame)


## 0.53.1: a slanted strip along the back of the top holding a square per pointer mode. Reach over the chest and
## click one (or point and click); click the lit one again to go back to Hands.
func _strip() -> void:
	strip = Node3D.new()
	strip.name = "ModeStrip"
	strip.position = Vector3(0, TOP + 0.05, -D / 2.0 + 0.07)
	strip.rotation = Vector3(0.6, 0, 0)          # tipped up towards you
	root.add_child(strip)
	var back := MeshInstance3D.new()
	var v := PackedVector3Array()
	var hw := STRIP_GAP * MODES.size() / 2.0 + 0.01
	_box(v, Vector3.ZERO, Vector3(hw, 0.0, STRIP_BTN.y + 0.012))
	for x in [-hw + 0.02, hw - 0.02]:              # two little legs down to the top
		v.append_array([Vector3(x, 0, 0), Vector3(x, -0.05, -0.03)])
	back.mesh = m._lines_mesh(v)
	back.material_override = m._unlit(C_CHEST)
	strip.add_child(back)
	for k in MODES.size():
		var mi := MeshInstance3D.new()
		mi.name = "S%d" % k
		var bv := PackedVector3Array()
		_box(bv, Vector3.ZERO, Vector3(STRIP_BTN.x, 0.0, STRIP_BTN.y))
		mi.mesh = m._lines_mesh(bv)
		mi.position = Vector3(strip_x(k), 0.004, 0)
		var l := Label3D.new()
		l.text = MODES[k][1]
		l.font_size = 32
		l.pixel_size = 0.00045
		l.outline_size = 6
		l.outline_modulate = Color(0, 0, 0, 0.8)
		l.rotation = Vector3(-PI / 2.0, 0, 0)
		l.position = Vector3(0, 0.002, 0)
		mi.add_child(l)
		strip.add_child(mi)
		strip_btns.append(mi)
	_refresh_strip()


func strip_x(k: int) -> float:
	return -STRIP_GAP * (MODES.size() - 1) / 2.0 + k * STRIP_GAP


func _refresh_strip() -> void:
	if strip_mode == m.mode:
		return
	strip_mode = m.mode
	for k in strip_btns.size():
		var id: String = MODES[k][0]
		var on: bool = m.mode == id
		strip_btns[k].material_override = m._unlit(C_HOVER if on else (m.C_YELLOW if id in m.MEASURE_TOOLS else Color.WHITE))


## Index into MODES of the strip button under this hand (or its pointer), or -1.
func find_strip(c, hand_only := false) -> int:
	if strip == null:
		return -1
	var inv := (root.transform * strip.transform).affine_inverse()
	var lp: Vector3 = inv * c.o
	for k in MODES.size():
		var q := Vector3(strip_x(k), 0, 0)
		if absf(lp.x - q.x) < STRIP_GAP / 2.0 and absf(lp.z) < STRIP_BTN.y + 0.02 and absf(lp.y) < STRIP_REACH:
			return k
	if hand_only:
		return -1
	var ld: Vector3 = inv.basis * c.d
	if absf(ld.y) < 0.05:
		return -1
	var tt := -lp.y / ld.y
	if tt <= 0.0 or tt > 2.0:
		return -1
	var hit := lp + ld * tt
	if absf(hit.z) > STRIP_BTN.y + 0.01:
		return -1
	for k in MODES.size():
		if absf(hit.x - strip_x(k)) < STRIP_BTN.x + 0.004:
			return k
	return -1


func click_mode(c, id: String) -> void:
	m.unequip(c, false)
	if m.mode == id or id == "select":
		m.set_tool("select", false)
		m.set_status("Hands: grab and move. Trigger picks up, grip slides.")
	else:
		m.set_tool(id)
	m.haptic(c, 0.4, 0.03)
	_refresh_strip()


# ---------------------------------------------------------------- placement
## Stand it on the floor `dist` in front of you, its front facing you.
func place_in_front(dist := 1.2) -> void:
	var b: Transform3D = m.body_xf()
	var fwd: Vector3 = -b.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var p: Vector3 = b.origin + fwd * (dist + D / 2.0)
	p.y = m.floor_y_at(p.x, p.z)   # 0.54.2: the castors stand on the real floor (Fix floor / Player move), not content y = 0
	root.transform = Transform3D(Basis(Vector3.UP, atan2(-fwd.x, -fwd.z)), p)   # 0.53.1: +Z (drawers) faces back at you
	root.visible = true
	placed = true


func summon() -> void:
	place_in_front(0.55)
	m.set_status("Tool chest: here. Grip a handle and pull to open a drawer.")


func data() -> Dictionary:
	var p := root.position
	return {"pos": [p.x, p.y, p.z], "yaw": root.rotation.y}


func load_data(d) -> void:
	if d is Dictionary and d.has("pos"):
		root.transform = Transform3D(Basis(Vector3.UP, float(d.get("yaw", 0.0))), m._v3(d.pos))
		stick_to_floor()
		root.visible = true
		placed = true
	else:
		place_in_front()
	for dr in drawers:
		dr.ext = 0.0
		dr.goal = 0.0


func local(p: Vector3) -> Vector3:     # content-local -> chest-local
	return root.transform.affine_inverse() * p


# ---------------------------------------------------------------- what's in the drawers
func _item_key(it: Dictionary) -> String:
	return "%s:%s" % [it.kind, it.id]


func items_for(i: int) -> Array:
	var out := []
	var lay: Dictionary = LAYOUT[i]
	match lay.get("kind", ""):
		"tools":
			for t in HELD:
				out.append({"kind": "tool", "id": t, "label": TOOL_NAMES[t]})
			for k in m.PALETTE.size():
				if m.PALETTE[k].get("cat", "") == m.TOOLS_CAT and not m.PALETTE[k].get("outline", {}).get("tooltray", false):
					out.append({"kind": "obj", "id": k, "label": m.PALETTE[k].label})
		"custom":
			for k in m.custom_objs.size():
				out.append({"kind": "cus", "id": k, "label": m.custom_objs[k].label})
		_:
			var listed := []
			for l in LAYOUT:
				listed.append_array(l.get("cats", []))
			var last_obj := LAYOUT.size() - 2
			for k in m.PALETTE.size():
				var cat: String = m.PALETTE[k].get("cat", "")
				if cat == m.TOOLS_CAT:
					continue
				if cat in lay.cats or (i == last_obj and not (cat in listed)):
					out.append({"kind": "obj", "id": k, "label": m.PALETTE[k].label})
	return out


func per_page() -> int:
	return COLS * ROWS


func pages(i: int) -> int:
	return maxi(1, ceili(float(drawers[i].items.size()) / per_page()))


func _sig(i: int) -> String:
	if LAYOUT[i].get("kind", "") == "custom":
		var s := ""
		for o in m.custom_objs:
			s += String(o.label) + "|"
		return s
	return "%d" % m.PALETTE.size()


## Builds the minis of drawer i (its current page).
func rebuild(i: int) -> void:
	var dr: Dictionary = drawers[i]
	dr.items = items_for(i)
	dr.page = clampi(dr.page, 0, pages(i) - 1)
	dr.sig = _sig(i)
	for ch in dr.minis.get_children():
		ch.queue_free()
	var first: int = dr.page * per_page()
	for k in range(first, mini(first + per_page(), dr.items.size())):
		var it: Dictionary = dr.items[k]
		var mi := MeshInstance3D.new()
		mi.name = "M%d" % k
		var mesh_scale := Vector3.ONE
		match it.kind:
			"tool":
				mi.mesh = m._held_mesh("pen:" + m.pen_color if it.id == "pen" else it.id)
				mi.material_override = m._unlit(m.PEN_COLORS[m.pen_color] if it.id == "pen" else m.held_color(it.id))
				var big := 0.17 if it.id in ["ethernet", "anderson", "square"] else 0.15
				mesh_scale = Vector3.ONE * (0.10 / big)
				mi.rotation = Vector3(0, PI / 4.0, 0)
			"mode":
				var v := PackedVector3Array()
				_box(v, Vector3.ZERO, Vector3(0.045, 0.0, 0.03))
				mi.mesh = m._lines_mesh(v)
				mi.material_override = m._unlit(m.C_YELLOW if it.id in m.MEASURE_TOOLS else Color.WHITE)
				var l := Label3D.new()
				l.text = it.label
				l.font_size = 32
				l.pixel_size = 0.0004
				l.outline_size = 6
				l.outline_modulate = Color(0, 0, 0, 0.8)
				l.rotation = Vector3(-PI / 2.0, 0, 0)
				l.position = Vector3(0, 0.002, 0)
				mi.add_child(l)
			_:
				var p: Dictionary = m.PALETTE[it.id] if it.kind == "obj" else m.custom_objs[it.id]
				var ol = p.get("outline")
				var geo: bool = p.type == "box" and ol is Dictionary and not (ol.get("parts", []).is_empty() and ol.get("pts", []).is_empty() and ol.get("poly", []).is_empty() and ol.get("mesh", {}).is_empty())
				mi.mesh = m.outline_mesh(ol) if geo else m.unit_wire[p.type]
				mi.material_override = m._unlit(m.COLORS.get(p.type, C_CHEST))
				var sc: Vector3 = m.scale_of(p.type, p.dims)
				mesh_scale = sc * (MINI / maxf(maxf(sc.x, maxf(sc.y, sc.z)), 0.001))
		mi.scale = mesh_scale
		var cp := cell_pos(i, k - first)
		var lift := 0.0
		if it.kind == "obj" or it.kind == "cus":
			lift = mesh_scale.y / 2.0
		elif it.kind == "tool":
			lift = 0.02
		mi.position = cp + Vector3(0, lift, 0)
		mi.set_meta("item", k)
		dr.minis.add_child(mi)
	if LAYOUT[i].get("kind", "") == "tools":
		var rb := MeshInstance3D.new()
		rb.name = "ResetTools"
		var rv := PackedVector3Array()
		_box(rv, Vector3.ZERO, Vector3(0.25, 0.0, 0.03))
		rb.mesh = m._lines_mesh(rv)
		rb.material_override = m._unlit(Color("ff7a45"))
		rb.position = Vector3(0, _floor_y(i) + 0.01, RESET_Z)
		var rl := Label3D.new()
		rl.text = "RESET TOOLS"
		rl.font_size = 48
		rl.pixel_size = 0.0006
		rl.outline_size = 6
		rl.outline_modulate = Color(0, 0, 0, 0.8)
		rl.rotation = Vector3(-PI / 2.0 + 0.5, 0, 0)
		rl.position = Vector3(0, 0.003, 0)
		rb.add_child(rl)
		dr.minis.add_child(rb)
	_refresh_tools(i)


## Where slot n of drawer i sits, in drawer-node space (chest-local, before sliding).
func cell_pos(i: int, n: int) -> Vector3:
	var col := n % COLS
	var row := n / COLS
	return Vector3(-CELL * (COLS - 1) / 2.0 + col * CELL, _floor_y(i), D / 2.0 - 0.06 - row * CELL)


## Tools in a hand vanish from the drawer; the pen mini takes the pen's colour; the active mode card lights up.
func _refresh_tools(i: int) -> void:
	if LAYOUT[i].get("kind", "") != "tools":
		return
	var dr: Dictionary = drawers[i]
	for mi in dr.minis.get_children():
		if not mi.has_meta("item"):
			continue
		var it: Dictionary = dr.items[int(mi.get_meta("item"))]
		if it.kind == "tool":
			mi.visible = it.id == "pen" or not m.tool_out(it.id)   # 0.53.1: as many pens as you like
			if it.id == "pen":
				mi.material_override = m._unlit(m.PEN_COLORS[m.pen_color])
		elif it.kind == "mode":
			var on: bool = m.mode == it.id
			mi.material_override = m._unlit(C_HOVER if on else (m.C_YELLOW if it.id in m.MEASURE_TOOLS else Color.WHITE))


# ---------------------------------------------------------------- drawers
func open_drawer(i: int, on: bool) -> void:
	for k in DRAWERS:
		if k != i and on:
			drawers[k].goal = 0.0       # one open at a time, so the minis are never under another drawer
	drawers[i].goal = PULL if on else 0.0
	if on and (drawers[i].sig != _sig(i) or drawers[i].minis.get_child_count() == 0):
		rebuild(i)


func is_open(i: int) -> bool:
	return drawers[i].ext > PULL * 0.6


func open_index() -> int:
	for i in DRAWERS:
		if is_open(i):
			return i
	return -1


## 0.54.2: castors on the floor everyone else lands on (follows Fix floor and Player move).
func stick_to_floor() -> void:
	root.position.y = m.floor_y_at(root.position.x, root.position.z)


func update(dt: float) -> void:
	if not root.visible:
		return
	stick_to_floor()
	_refresh_strip()
	if not m.ctrls.any(func(k): return k.drag != null and k.drag.get("type", "") == "chest"):
		pair = {}
	var t := 1.0 - exp(-14.0 * dt)
	for i in DRAWERS:
		var dr: Dictionary = drawers[i]
		var dragged := false
		for c in m.ctrls:
			if c.drag != null and c.drag.get("type", "") == "drawer" and int(c.drag.i) == i:
				dragged = true
		if not dragged:
			dr.ext = lerpf(dr.ext, dr.goal, t) if absf(dr.ext - dr.goal) > 0.0005 else dr.goal
		dr.node.position = Vector3(0, 0, dr.ext)
		dr.minis.visible = dr.ext > 0.12
		if dr.minis.visible and dr.sig != _sig(i):
			rebuild(i)
		if dr.minis.visible:
			_refresh_tools(i)
	_show_hover()


# ---------------------------------------------------------------- hands
## Drawer + item index under this hand (or where it points into an open drawer), or {}.
func find_item(c) -> Dictionary:
	var i := open_index()
	if i < 0:
		return {}
	var dr: Dictionary = drawers[i]
	var lp := local(c.o) - Vector3(0, 0, dr.ext)
	var best := -1
	var best_d := HAND_REACH
	for mi in dr.minis.get_children():
		if not mi.visible or not mi.has_meta("item"):
			continue
		var d: float = lp.distance_to(mi.position)
		if d < best_d:
			best_d = d
			best = int(mi.get_meta("item"))
	if best >= 0:
		return {"d": i, "i": best, "hand": true}
	# Pointing into the drawer: where the ray crosses the minis' level.
	var lo := local(c.o)
	var ld: Vector3 = root.transform.basis.inverse() * c.d
	var y := _floor_y(i) + 0.04
	if absf(ld.y) < 0.05:
		return {}
	var tt := (y - lo.y) / ld.y
	if tt <= 0.0 or tt > 1.6:
		return {}
	var hit := lo + ld * tt - Vector3(0, 0, dr.ext)
	best_d = CELL * 0.55
	for mi in dr.minis.get_children():
		if not mi.visible or not mi.has_meta("item"):
			continue
		var d2: float = Vector2(hit.x - mi.position.x, hit.z - mi.position.z).length()
		if d2 < best_d:
			best_d = d2
			best = int(mi.get_meta("item"))
	return {"d": i, "i": best, "hand": false} if best >= 0 else {}


## Index of the drawer whose handle this hand touches or points at, or -1.
func find_handle(c, hand_only := false) -> int:
	var lo := local(c.o)
	var ld: Vector3 = (root.transform.basis.inverse() * c.d).normalized()
	var best := -1
	var best_d := INF
	for i in DRAWERS:
		var ext: float = drawers[i].ext
		var a := Vector3(-0.6, _handle_y(i), D / 2.0 + 0.03 + ext)
		var b := Vector3(0.6, _handle_y(i), D / 2.0 + 0.03 + ext)
		var dh := Geometry3D.get_closest_point_to_segment(lo, a, b).distance_to(lo)
		if dh < HAND_REACH and dh < best_d:
			best_d = dh
			best = i
	if best >= 0 or hand_only:
		return best
	for i in DRAWERS:
		var ext2: float = drawers[i].ext
		var a2 := Vector3(-0.6, _handle_y(i), D / 2.0 + 0.03 + ext2)
		var b2 := Vector3(0.6, _handle_y(i), D / 2.0 + 0.03 + ext2)
		var seg := Geometry3D.get_closest_points_between_segments(lo, lo + ld * 2.5, a2, b2)
		var dr2: float = seg[0].distance_to(seg[1])
		if dr2 < RAY_REACH and dr2 < best_d:
			best_d = dr2
			best = i
	return best


## Hand on the chest itself: inside its frame (+8 cm, rails included), or the pointer on a top rail.
func on_frame(c) -> bool:
	var lp := local(c.o)
	var inside := absf(lp.x) < W / 2.0 + 0.13 and absf(lp.z) < D / 2.0 + 0.10 and lp.y > 0.0 and lp.y < TOP + 0.16
	if inside:
		return true
	var ld: Vector3 = (root.transform.basis.inverse() * c.d).normalized()
	for z in [D / 2.0 + 0.04, -D / 2.0 - 0.04]:
		var seg := Geometry3D.get_closest_points_between_segments(lp, lp + ld * 2.5, Vector3(-W / 2.0, TOP + 0.08, z), Vector3(W / 2.0, TOP + 0.08, z))
		if seg[0].distance_to(seg[1]) < RAY_REACH:
			return true
	return false


## Hand over the open Tools drawer (to put a tool back).
func over_tools(c) -> bool:
	var i := open_index()
	if i < 0 or LAYOUT[i].get("kind", "") != "tools":
		return false
	var lp := local(c.o) - Vector3(0, 0, drawers[i].ext)
	return absf(lp.x) < W / 2.0 and lp.z > -D / 2.0 and lp.z < D / 2.0 + 0.05 and lp.y > _floor_y(i) - 0.05 and lp.y < _floor_y(i) + 0.30


## 0.53.1: picking things out of the chest is a full grip (grip + trigger together), like a real hand.
func full_grip(c) -> bool:
	return c.btn.get("grip", false) and c.btn.get("trigger", false)


## The RESET TOOLS bar at the back of the open Tools drawer, under this hand or pointer.
func over_reset(c) -> bool:
	var i := open_index()
	if i < 0 or LAYOUT[i].get("kind", "") != "tools":
		return false
	var rp := Vector3(0, _floor_y(i) + 0.01, RESET_Z + drawers[i].ext)
	var lo := local(c.o)
	if absf(lo.x) < 0.3 and absf(lo.z - rp.z) < 0.05 and absf(lo.y - rp.y) < 0.08:
		return true
	var ld: Vector3 = root.transform.basis.inverse() * c.d
	if absf(ld.y) < 0.05:
		return false
	var tt := (rp.y - lo.y) / ld.y
	if tt <= 0.0 or tt > 1.6:
		return false
	var hit := lo + ld * tt
	return absf(hit.x) < 0.28 and absf(hit.z - rp.z) < 0.035


## A tool mini taken out with a full grip: it's in your hand while you keep gripping.
func _take_tool(c, id: String) -> void:
	m.equip(c, id)
	c.set_meta("grip_held_tool", true)
	_after_equip(c)


func trigger_down(c) -> bool:
	if not root.visible:
		return false
	if c.tool == "" and over_reset(c):
		m.reset_tools()
		m.haptic(c, 0.5, 0.04)
		return true
	var sk := find_strip(c, c.tool != "")      # with a tool in hand only a hand-close click counts (the gun fires past)
	if sk >= 0:
		click_mode(c, MODES[sk][0])
		return true
	var hit := find_item(c)
	# A tool in your hand: the chest only takes hand-close actions (so the gun still fires past it).
	if c.tool != "":
		if not hit.is_empty() and hit.hand:
			var it: Dictionary = drawers[hit.d].items[hit.i]
			if it.kind == "tool" and full_grip(c) and (it.id == "pen" or not m.tool_out(it.id)):
				_take_tool(c, it.id)
				return true
		if over_tools(c):
			_put_back(c)
			return true
		return false
	if not hit.is_empty():
		var it2: Dictionary = drawers[hit.d].items[hit.i]
		match it2.kind:
			"tool":
				if not full_grip(c):
					m.set_status("Full grip (grip + trigger) to take the %s." % it2.label)
					return true
				if it2.id != "pen" and m.tool_out(it2.id):
					return true
				_take_tool(c, it2.id)
			"mode":
				click_mode(c, it2.id)
			_:
				if not full_grip(c):
					m.set_status("Full grip (grip + trigger) on a mini: tap for one beside the chest, or pull it out into your hand.")
					return true
				c.set_meta("chest_press", {"d": hit.d, "i": hit.i, "t0": Time.get_ticks_msec() / 1000.0, "p0": c.o})
				m.haptic(c, 0.25, 0.02)
		return true
	# 0.53.1: no click-to-open. Drawers only move when you grip a handle and physically pull / push them.
	if find_handle(c, true) >= 0:
		m.set_status("Grip the handle and pull to open the drawer.")
		return true
	return false


func _after_equip(c) -> void:
	m.haptic(c, 0.5, 0.04)


func _put_back(c) -> void:
	var was: String = m.held_name(c.tool)
	m.unequip(c, false)
	m.set_status("Put the %s back in the chest." % was)
	m.haptic(c, 0.4, 0.03)


func trigger_up(c) -> void:
	if not c.has_meta("chest_press"):
		return
	var pr: Dictionary = c.get_meta("chest_press")
	c.remove_meta("chest_press")
	if Time.get_ticks_msec() / 1000.0 - float(pr.t0) <= TAP_MAX and c.o.distance_to(pr.p0) < PULL_OUT:
		add_to_stack(pr.d, pr.i, c)


## Called every frame per hand: a held mini that's pulled away comes out full size in your hand.
func frame(c, _dt: float) -> void:
	if not root.visible:
		return
	if c.has_meta("chest_press"):
		var pr: Dictionary = c.get_meta("chest_press")
		if not c.btn.get("trigger", false) or not c.btn.get("grip", false):
			pass                    # let go: trigger_up() decides tap / nothing
		elif c.o.distance_to(pr.p0) >= PULL_OUT:
			c.remove_meta("chest_press")
			take_into_hand(pr.d, pr.i, c)
	# Stick left / right with a hand on an open drawer flips its page (when it has more than one).
	var i := open_index()
	if i >= 0 and pages(i) > 1 and c.drag == null and c.tool == "" and not find_item(c).is_empty():
		var sx: float = c.btn.get("sx", 0.0)
		if absf(sx) < 0.3:
			c.set_meta("chest_flick", false)
		elif not c.get_meta("chest_flick", false) and absf(sx) > 0.7:
			c.set_meta("chest_flick", true)
			drawers[i].page = posmod(int(drawers[i].page) + (1 if sx > 0 else -1), pages(i))
			rebuild(i)
			m.set_status("Page %d of %d." % [drawers[i].page + 1, pages(i)])
	hover[c] = find_item(c)


func _item_dict(d: int, i: int) -> Dictionary:
	var it: Dictionary = drawers[d].items[i]
	return m.PALETTE[it.id] if it.kind == "obj" else m.custom_objs[it.id]


## Tap: a full-size one beside the chest's right end. Tap the same mini again and the next goes on top of it.
func add_to_stack(d: int, i: int, c = null):
	var it: Dictionary = drawers[d].items[i]
	var p := _item_dict(d, i)
	var key := _item_key(it)
	var sz: Vector3 = m.scale_of(p.type, p.dims)
	var pos: Vector3
	var last = stack_last.get(key)
	if last != null and last.shape in m.shapes and last.shape.node.position.distance_to(last.pos) < 0.01:
		pos = last.shape.node.position + Vector3(0, m.half_height(last.shape) + 0.002, 0)
	else:
		pos = root.transform * Vector3(W / 2.0 + 0.25 + maxf(sz.x, sz.z) / 2.0, 0.0, 0.1)
		pos.y = m.floor_y_at(pos.x, pos.z)
	var keep = m.last_ctrl
	m.last_ctrl = null                  # land on the floor / stack, not where some pointer is
	var s = m.spawn_item(p, null, m.content.to_global(pos))
	m.last_ctrl = keep
	if s == null:
		return null
	stack_last[key] = {"shape": s, "pos": s.node.position}
	if c != null:
		m.haptic(c, 0.4, 0.03)
	m.set_status("%s beside the chest. Tap again to stack another; grab the bottom one to carry the stack." % s.name)
	return s


## Grab and pull: it pops out full size on the end of your hand.
func take_into_hand(d: int, i: int, c):
	var p := _item_dict(d, i)
	var sz: Vector3 = m.scale_of(p.type, p.dims)
	var reach := 0.15 + maxf(sz.x, sz.z) / 2.0
	var s = m.spawn_item(p, c, m.content.to_global(c.o + c.d * reach))
	return s


func grip_down(c) -> bool:
	if not root.visible:
		return false
	if c.tool != "" and over_tools(c):
		_put_back(c)
		return true
	if c.tool == "" and c.btn.get("trigger", false):
		var fh := find_item(c)
		if not fh.is_empty() and fh.hand:
			return trigger_down(c)      # trigger first, then grip: still a full grip on the mini
	var h := find_handle(c, true)
	if h >= 0:
		c.drag = {"type": "drawer", "release": "grip", "i": h, "ext0": drawers[h].ext, "z0": local(c.o).z}
		for k in DRAWERS:
			if k != h:
				drawers[k].goal = 0.0
		if drawers[h].sig != _sig(h) or drawers[h].minis.get_child_count() == 0:
			rebuild(h)
		m.haptic(c, 0.3, 0.02)
		return true
	if c.tool == "" and on_frame(c):
		c.drag = {"type": "chest", "release": "grip", "h0": c.o, "p0": root.position, "yaw": root.rotation.y}
		m.haptic(c, 0.35, 0.03)
		m.set_status("Sliding the tool chest. Grab with your other hand too to turn it (or stick left / right).")
		return true
	return false


func update_drag(c, dr: Dictionary, dt: float) -> void:
	match dr.type:
		"drawer":
			var e := clampf(float(dr.ext0) + local(c.o).z - float(dr.z0), 0.0, PULL)
			var di: int = dr.i
			drawers[di].ext = e
			drawers[di].goal = e
		"chest":
			var other = null
			for k in m.ctrls:
				if k != c and k.drag != null and k.drag.get("type", "") == "chest":
					other = k
			if other != null:
				# 0.53.1: both hands on the frame: it moves AND turns with your hands, like lifting a real bench.
				var a = c if m.ctrls.find(c) < m.ctrls.find(other) else other
				var b = other if a == c else c
				var ao: Vector3 = a.o
				var bo: Vector3 = b.o
				var av := Vector2(bo.x - ao.x, bo.z - ao.z)
				var mid: Vector3 = (ao + bo) / 2.0
				if pair.is_empty() or pair.a != a or pair.b != b:
					pair = {"a": a, "b": b, "mid0": mid, "ang0": atan2(av.x, av.y), "p0": root.position, "yaw0": root.rotation.y}
					m.set_status("Both hands on the chest: walk it round, it turns with you.")
				var dyaw := wrapf(atan2(av.x, av.y) - float(pair.ang0), -PI, PI)
				var p0v: Vector3 = pair.p0
				var m0v: Vector3 = pair.mid0
				var off: Vector3 = Basis(Vector3.UP, dyaw) * (p0v - m0v)
				var np: Vector3 = mid + off
				root.transform = Transform3D(Basis(Vector3.UP, float(pair.yaw0) + dyaw), Vector3(np.x, m.floor_y_at(np.x, np.z), np.z))
				return
			if not pair.is_empty():
				# Let go with one hand: carry on one-handed from right here, no jump.
				pair = {}
				dr.h0 = c.o
				dr.p0 = root.position
				dr.yaw = root.rotation.y
			var dv: Vector3 = c.o - dr.h0
			var sx: float = c.btn.get("sx", 0.0)
			if absf(sx) > 0.2:
				dr.yaw = float(dr.yaw) - sx * deg_to_rad(m.ROT_SPEED) * 0.5 * dt
			root.transform = Transform3D(Basis(Vector3.UP, float(dr.yaw)), Vector3(dr.p0.x + dv.x, m.floor_y_at(dr.p0.x + dv.x, dr.p0.z + dv.z), dr.p0.z + dv.z))


func _show_hover() -> void:
	var shown := {}
	for c in m.ctrls:
		var hv: Dictionary = hover.get(c, {})
		if hv.is_empty():
			continue
		var dr: Dictionary = drawers[hv.d]
		var mi = dr.minis.get_node_or_null("M%d" % hv.i)
		if mi == null:
			continue
		dr.tag.text = dr.items[hv.i].label
		dr.tag.position = mi.position + Vector3(0, 0.11, 0)
		dr.tag.visible = true
		shown[hv.d] = true
	for i in DRAWERS:
		if not shown.has(i):
			drawers[i].tag.visible = false
