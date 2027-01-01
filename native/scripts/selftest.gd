extends Node
## Headless self-test, run in CI with:  godot --headless --path native -- --selftest
## Drives the app's own functions (no headset) and exits with code 0 if every check passes.

var main
var passed := 0
var failed := 0


func check(name: String, ok: bool, info := "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("%s  %s%s" % ["PASS" if ok else "FAIL", name, ("  -- " + info) if info != "" else ""])


func half_y(s) -> float:
	return main.half_height(s)


func run(m) -> void:
	main = m
	await get_tree().process_frame
	await get_tree().process_frame

	# Fresh room on first start.
	check("A room exists on start", main.room.get("id", "") != "", str(main.room))
	check("Default grid is 1 cm", is_equal_approx(main.grid, 0.01), str(main.grid))
	main.grid = 0.05     # the older checks below were written on a 5 cm grid

	# Shapes from the menu.
	# Spawn each where a (fake) controller points, 50 cm apart on the floor.
	var pc = main.ctrls[0]
	main.last_ctrl = pc
	var types := ["box", "sphere", "cylinder", "cone"]
	for i in types.size():
		pc.target = {"point": Vector3(i * 0.5, 0, -1.0), "normal": Vector3.UP, "dist": 1.0, "kind": "surface"}
		main.on_button(types[i])
	pc.target = null
	check("Menu adds 4 shapes", main.shapes.size() == 4, str(main.shapes.size()))
	var box = main.shapes[0]
	check("New box rests on the floor", absf(box.node.position.y - 0.15) < 0.002, str(box.node.position))
	check("New box sits on the 5 cm grid", is_equal_approx(box.node.position.x, 0.0) and is_equal_approx(box.node.position.z, -1.0), str(box.node.position))
	check("Label shows volume", main.shape_lines(box.type, box.name, box.dims)[2].begins_with("Vol 27.00 L"), main.shape_lines(box.type, box.name, box.dims)[2])

	# Containers in the palette.
	var labels := []
	for p in main.PALETTE:
		labels.append(p.label)
	check("Palette has walk-in 20ft / 40ft containers (no high cube)", labels.has("20ft container") and labels.has("40ft container") and not labels.has("40ft high cube"))
	check("Basic shapes and unused objects are gone", not (labels.has("Cube") or labels.has("Sphere") or labels.has("Rack bay") or labels.has("Brick") or labels.has("Door")))
	check("Yamaha XSR900 GP replaces the old motorcycle", labels.has("Yamaha XSR900 GP") and not labels.has("Motorcycle"))
	var c20 = main.PALETTE[labels.find("20ft container")]
	check("20ft container is 6058 x 2438 x 2591 mm outside", is_equal_approx(c20.dims.x, 6.058) and is_equal_approx(c20.dims.y, 2.591), str(c20.dims))
	check("Palette loaded from objects.csv (175 objects, in 11 categories; v0.53a: tool trays gone, the chest replaces them)", main.PALETTE.size() == 175 and main.categories().size() == 11 and main.PALETTE[0].cat == "Pallets & boxes", str(main.PALETTE.size()))
	var gren_i: int = main.PALETTE.find_custom(func(pp): return pp.label == "Ineos Grenadier Station Wagon")
	var gren_ok := false
	if gren_i >= 0:
		var gp: Dictionary = main.PALETTE[gren_i]
		var gs = main.make_shape(gp.type, gp.dims, Vector3(90, 1, 90), Quaternion.IDENTITY, "gren test", gp.get("outline"))
		gren_ok = gs.color.g > 0.9 and gs.color.r < 0.3 and gs.color.b < 0.5 and gs.wire_mat.albedo_color.g > 0.9 and gp.cat == "Vehicles" and is_equal_approx(gp.dims.x, 4.855)
		if gs.node.get_parent() != null:
			gs.node.get_parent().remove_child(gs.node)
		gs.node.queue_free()
		main.shapes.erase(gs)
	check("0.53.1: Ineos Grenadier Station Wagon is in Vehicles at 4855 mm and its wireframe draws green (objects.csv color column)", gren_ok, str(gren_i))
	check("AU pallet loaded, old Person cylinder, Wheelchair turn, Office desk, Car (sedan), 42/48 RU racks and the 50 cm spacer are gone", not (labels.has("Rack 42RU 1200D") or labels.has("Rack 48RU 1200D") or labels.has("Shelf spacer 50 cm") or labels.has("AU pallet loaded") or labels.has("Person 1.75 m") or labels.has("Wheelchair turn") or labels.has("Office desk") or labels.has("Car (sedan)")))
	var ibc = main.PALETTE[labels.find("IBC 1000 L")] if labels.has("IBC 1000 L") else null
	check("IBC 1000 L is a real wireframe (cage, tank, base), not a plain box", ibc != null and ibc.outline.parts.size() > 60)
	var drm = main.PALETTE[labels.find("Drum 205 L")] if labels.has("Drum 205 L") else null
	check("205 L drum is 584 x 880 with rims and rolling hoops", drm != null and is_equal_approx(drm.dims.x, 0.584) and is_equal_approx(drm.dims.y, 0.88) and drm.outline.parts.size() > 100)
	for nm in ["Kitchen sink bench 900", "Kitchen oven bench 600", "Dishwasher 600", "Kitchen corner 900", "Folding table 1800", "Gaming chair",
			"Standing desk 117 cm", "Standing desk 80 cm", "Chery Stockman", "Farizon H9E 4.5 t", "Carport 2-car solar",
			"Workbench (rolling)", "Carton heavy S 52L", "Carton heavy M 104L", "Carton heavy L 150L"]:
		check("v0.24 object: " + nm, labels.has(nm))
	check("Removed: Crate, Pantry, Wall cabinet, Snow leopard, Island bench, Bar stool, Dual-cab ute, Pantech, old cartons", not (labels.has("Crate") or labels.has("Pantry 600") or labels.has("Wall cabinet 600") or labels.has("Snow leopard 1.75 m") or labels.has("Island bench 1800") or labels.has("Bar stool") or labels.has("Dual-cab ute") or labels.has("Pantech truck 4.5 t") or labels.has("Carton large") or labels.has("Carton small")))
	var stk = main.PALETTE[labels.find("Chery Stockman")]
	check("Chery Stockman: 5450 x 2010 x 1890 (5570 with tow bar), open tub, no tailgate", is_equal_approx(stk.dims.x, 5.57) and is_equal_approx(stk.dims.z, 2.01) and is_equal_approx(stk.dims.y, 1.89) and stk.outline.solids.size() == 7 and stk.outline.parts.size() > 80)
	check("Farizon V7E (closed van) is gone; the open-cargo V7E stays", not labels.has("Farizon V7E") and labels.has("Farizon V7E open cargo"))
	for nm3 in ["EcoFlow DELTA Pro 3", "EcoFlow DELTA Pro 3 EB", "Anker SOLIX F3800 Plus (3.84 kWh)", "Anker SOLIX BP3800 (3.84 kWh)"]:
		check("Power: " + nm3, labels.has(nm3) and main.PALETTE[labels.find(nm3)].cat == "Power")
	check("v0.32: small camping batteries are gone (RIVER 3, DELTA 3, DJI Power)", not (labels.has("EcoFlow RIVER 3") or labels.has("EcoFlow DELTA 3 Plus") or labels.has("DJI Power 2000") or labels.has("DJI Power 500")))
	var dune = main.PALETTE[labels.find("Dune 300W solar blanket")] if labels.has("Dune 300W solar blanket") else null
	check("0.55.1: the fold-out solar blanket is back in Power (2830 long, 5 panels) and the newer solar arrays are still there", dune != null and dune.cat == "Power" and is_equal_approx(dune.dims.x, 2.83) and dune.outline.parts.size() > 80 and labels.has("Solar panel 550 W on ground frame") and labels.has("Freestanding solar array 5 kW (shade)"))
	var dp = main.PALETTE[labels.find("Anker SOLIX F3800 Plus (3.84 kWh)")]
	var deb = main.PALETTE[labels.find("Anker SOLIX BP3800 (3.84 kWh)")]
	var st1 = main.make_shape("box", dp.dims, Vector3(140, dp.dims.y / 2.0, 140), Quaternion.IDENTITY, "P2000", dp.outline)
	var st2 = main.make_shape("box", deb.dims, Vector3(146, 3.0, 146), Quaternion.IDENTITY, "EB", deb.outline)
	st2.node.position = Vector3(140, 3.0, 140)
	main.settle(st2)
	check("An expansion battery stacks flat on its power station (Anker F3800 Plus)", absf(st2.node.position.y - deb.dims.y / 2.0 - dp.dims.y) < 0.003, str(st2.node.position))
	main.remove_shape(st1)
	main.remove_shape(st2)
	# 0.56.0: one-person beds, cots and sleep systems you can buy in Brisbane, in Furniture (length, width, height in mm).
	var beds56 := {
		"OZtrail Easy Fold stretcher single": [2000, 800, 420], "OZtrail Easy Fold stretcher low rise": [1880, 640, 250],
		"OZtrail Easy Fold stretcher jumbo single": [2100, 900, 420], "Coleman Instant Swagger stretcher": [1900, 600, 400],
		"Wanderer spring mattress stretcher": [1880, 660, 380], "Helinox Cot One Convertible": [1910, 665, 165],
		"Helinox Cot One Convertible (high legs)": [1910, 665, 380], "Disc-O-Bed Large single": [2080, 825, 430],
		"Darche Dusk to Dawn 1100 swag": [2150, 1100, 810], "OZtrail stretcher tent 1 person": [2000, 800, 1450],
		"Costway rollaway bed (open)": [1910, 960, 380], "Costway rollaway bed (folded)": [960, 540, 1050],
		"Giselle folding foam mattress": [1900, 900, 150], "Exped MegaMat LXW": [1970, 770, 100], "Wanderer hammock on stand": [2760, 1080, 1000]}
	for bn in beds56:
		var bp = main.PALETTE[labels.find(bn)] if labels.has(bn) else null
		var bd: Array = beds56[bn]
		check("0.56.0 bed: " + bn, bp != null and bp.cat == "Furniture" and Vector3(bp.dims.x, bp.dims.y, bp.dims.z).is_equal_approx(Vector3(bd[0], bd[2], bd[1]) / 1000.0) and bp.outline.parts.size() >= 20, str(bp.dims) if bp != null else "missing")
	var cot56 = main.PALETTE[labels.find("OZtrail Easy Fold stretcher single")]
	var case56 = main.PALETTE[labels.find("Rhino cargo case 600 (CCG600)")]
	var mat56 = main.PALETTE[labels.find("Exped MegaMat LXW")]
	var c56 = main.make_shape("box", cot56.dims, Vector3(160, cot56.dims.y / 2.0, 160), Quaternion.IDENTITY, "Cot56", cot56.outline)
	var r56 = main.make_shape("box", case56.dims, Vector3(166, case56.dims.y / 2.0, 166), Quaternion.IDENTITY, "Case56", case56.outline)
	var m56 = main.make_shape("box", mat56.dims, Vector3(172, 3.0, 172), Quaternion.IDENTITY, "Mat56", mat56.outline)
	r56.node.position = Vector3(160, case56.dims.y / 2.0, 160)
	main.settle(r56)
	check("0.56.0: a Rhino 600 case slides under the OZtrail stretcher and stays on the floor", absf(r56.node.position.y - case56.dims.y / 2.0) < 0.003, str(r56.node.position))
	m56.node.position = Vector3(160, 3.0, 160)
	main.settle(m56)
	check("0.56.0: a sleeping mat dropped on the stretcher rests on the bed at 420 mm", absf(m56.node.position.y - mat56.dims.y / 2.0 - 0.42) < 0.003, str(m56.node.position))
	for sh56 in [c56, r56, m56]:
		main.remove_shape(sh56)
	for nm2 in ["Monitor 32 in", "Stretcher cot"]:
		check("v0.29 object: " + nm2, labels.has(nm2))
	var ym = main.PALETTE[labels.find("Yamaha XSR900 GP")]
	check("XSR900 GP is a detailed wireframe", ym.outline.parts.size() > 400, str(ym.outline.parts.size()))
	var rk22 = main.PALETTE[labels.find("Rack 22RU 1200D")]
	check("Racks are detailed (doors, rails, equipment, PDU, castors)", rk22.outline.parts.size() > 150, str(rk22.outline.parts.size()))
	var sd = main.PALETTE[labels.find("Standing desk 117 cm")]
	check("Standing desk set to 1170 mm", is_equal_approx(sd.dims.y, 1.17))
	for nm in ["10ft container", "Tandem box trailer", "King bed", "Single bed", "Wardrobe 2-door", "Kitchen bench 600", "Dryer",
			"Rack 18RU 1200D", "Rack 22RU 1200D", "Rack 24RU 1200D", "Steel shelving 1800"]:
		if not labels.has(nm):
			check("New object " + nm, false)
	var rk = main.PALETTE[labels.find("Rack 22RU 1200D")]
	check("22RU rack: 600 x 1200 x 1178 mm with a detailed wireframe", is_equal_approx(rk.dims.x, 1.2) and is_equal_approx(rk.dims.z, 0.6) and is_equal_approx(rk.dims.y, 1.178) and rk.outline.parts.size() > 50, str(rk.dims))
	var gsh = main.PALETTE[labels.find("Steel shelving 1800")]
	check("Steel shelving: 5 solid decks; stands on the floor with its back to a wall", gsh.outline.solids.size() == 5 and gsh.outline.get("mount", "") == "wallfloor")
	# Stacking: dryer on the washer; shelves stack board-gap by board-gap; spacer panel holds things.
	var wsh = main.PALETTE[labels.find("Washing machine")]
	var dry = main.PALETTE[labels.find("Dryer")]
	var ws = main.make_shape(wsh.type, wsh.dims, Vector3(20, wsh.dims.y / 2.0, 20), Quaternion.IDENTITY, "W", wsh.get("outline"))
	var ds = main.make_shape(dry.type, dry.dims, Vector3(20, 3.0, 20), Quaternion.IDENTITY, "D", dry.get("outline"))
	main.settle(ds)
	check("Dryer dropped on the washer stacks on top (bottom at 850 mm)", absf(ds.node.position.y - dry.dims.y / 2.0 - 0.85) < 0.003, str(ds.node.position))
	# v0.31: wall mount, ceiling mount, walls, workshop / power / vehicle / structure objects.
	for nm in ["Floating shelf 900", "Monitor 32 in (wall)", "LED high bay 150 W (UFO)", "Elegoo OrangeStorm Giga",
			"Formlabs Fuse 1+ 30W", "Polaris Ranger 570 Mid-Size", "Bunk bed (single over single)",
			"Tesla Powerwall 3 (13.5 kWh)", "EcoFlow DELTA Pro Ultra 12.3 kWh", "Pop-up gazebo 3 x 3 m", "Split-system AC indoor unit 7 kW"]:
		check("v0.31 object: " + nm, labels.has(nm))
	check("Shelving: one floating shelf, no stacking shelves or spacers", not (labels.has("Shelf 5 cm") or labels.has("Shelf 30 cm") or labels.has("Shelf spacer 1 m") or labels.has("Shelf spacer 1.5 m") or labels.has("Garage shelving 1800")))
	var cats: Array = main.categories()
	check("Categories: Wall mount, Ceiling mount, Structures (Buildings, Portable structures, Storage, Shelving & storage gone)", cats.has("Wall mount") and cats.has("Ceiling mount") and cats.has("Structures") and not cats.has("Buildings") and not cats.has("Portable structures") and not cats.has("Storage") and not cats.has("Shelving & storage"), str(cats))
	# v0.34: placeable walls are gone (Wall draw replaces them); racks live in Workshop.
	check("v0.34: no Walls category, no Wall panel / Partition objects", not cats.has("Walls") and not labels.has("Wall panel 2 m") and not labels.has("Partition 2 m x 1.2 m"), str(cats))
	check("v0.34: the racks are in Workshop", main.PALETTE[labels.find("Rack 24RU 1200D")].cat == "Workshop")
	var nps := 0
	for pp in main.PALETTE:
		if pp.cat == "Structures":
			nps += 1
	check("v0.43: 11 structures (3 pop-up gazebos, carport, donga, storage shed, portable toilet, 2 shelters, tiny home x2)", nps == 11, str(nps))
	check("v0.43: Storage shed 3 x 4.5 m (roller door) is in Structures", labels.has("Storage shed 3 x 4.5 m (roller door)") and main.PALETTE[labels.find("Storage shed 3 x 4.5 m (roller door)")].cat == "Structures")
	# v0.46: structures have a floor. A shed standing 1 m up (on a deck): a box dropped inside lands on its floor.
	var shp = main.PALETTE[labels.find("Storage shed 3 x 4.5 m (roller door)")]
	var shed = main.make_shape(shp.type, shp.dims, Vector3(60, 1.0 + shp.dims.y / 2.0, 60), Quaternion.IDENTITY, "Shed T", shp.get("outline"))
	var inb = main.make_shape("box", {"x": 0.3, "y": 0.3, "z": 0.3}, Vector3(60.5, 2.0, 60.2))
	main.settle(inb)
	check("v0.46: a box dropped inside the storage shed lands on the shed's floor, not the real floor", absf(inb.node.position.y - (1.0 + 0.01 + 0.15)) < 0.01, str(inb.node.position.y))
	for gz in ["Pop-up gazebo 3 x 3 m", "Carport 2-car solar", "Inflatable work shelter 6 x 4 m", "Site shelter tent 6 x 3 m"]:
		var sl: Array = main.PALETTE[labels.find(gz)].outline.get("solids", [])
		var has_floor := false
		for fsd in sl:
			if fsd[1] - fsd[4] < -0.49 and fsd[3] > 0.45 and fsd[5] > 0.45:
				has_floor = true
		check("v0.46: %s has a floor" % gz, has_floor)
	# v0.46: X / A inside a structure acts on what you point at, not the structure.
	var pc46 = main.ctrls[1]
	pc46.o = Vector3(60, 2.0, 60)
	pc46.shape_hit = {"shape": inb, "point": inb.node.position, "normal": Vector3.UP, "dist": 0.6}
	check("v0.46: standing in the shed, X / A acts on the box you point at (not the shed)", main.ctx_target_for(pc46) == inb)
	main.set_pinned(shed, true)
	check("...even with the shed pinned", main.ctx_target_for(pc46) == inb)
	pc46.shape_hit = null
	check("...pointing at nothing: the shed you're in", main.ctx_target_for(pc46) == shed)
	main.set_pinned(shed, false)
	main.remove_shape(inb)
	main.remove_shape(shed)
	pc46.o = Vector3.ZERO
	# v0.33: wall / ceiling things ignore gravity; tripod lights + flags.
	for nm in ["Alaska state flag (3 x 5 ft)", "Australian flag (900 x 1800)"]:
		check("v0.33 wall-mount flag: " + nm, labels.has(nm) and main.PALETTE[labels.find(nm)].cat == "Wall mount" and main.PALETTE[labels.find(nm)].outline.get("mount", "") == "wall")
	for nm in ["Arlec single-head rechargeable tripod light", "Ryobi 18V ONE+ tripod work light", "Arlec 2 x 30W LED tripod light (1.4 m)", "Arlec 90W 10000lm LED tripod light (1.8 m)"]:
		check("v0.33 tripod light (keeps gravity): " + nm, labels.has(nm) and main.PALETTE[labels.find(nm)].outline.get("mount", "") == "")
	var g_fl = main.PALETTE[labels.find("Australian flag (900 x 1800)")]
	var g_hb = main.PALETTE[labels.find("LED high bay 150 W (UFO)")]
	var g_tl = main.PALETTE[labels.find("Ryobi 18V ONE+ tripod work light")]
	var v33_g1 = main.make_shape("box", g_fl.dims, Vector3(500, 1.6, 500), Quaternion.IDENTITY, "Flag", g_fl.outline)
	var v33_g2 = main.make_shape("box", g_hb.dims, Vector3(503, 2.1, 500), Quaternion.IDENTITY, "High bay", g_hb.outline)
	var v33_g3 = main.make_shape("box", g_tl.dims, Vector3(506, 1.5, 500), Quaternion.IDENTITY, "Tripod", g_tl.outline)
	main.settle(v33_g1)
	main.settle(v33_g2)
	main.settle(v33_g3)
	check("Wall-mount thing let go in mid-air stays there (no gravity)", is_equal_approx(v33_g1.node.position.y, 1.6) and is_equal_approx(v33_g1.node.position.x, 500.0), str(v33_g1.node.position))
	check("Ceiling-mount thing let go in mid-air stays there", is_equal_approx(v33_g2.node.position.y, 2.1), str(v33_g2.node.position))
	check("Tripod light still drops to the floor", absf(v33_g3.node.position.y - g_tl.dims.y / 2.0) < 0.01, str(v33_g3.node.position))
	for v33_g in [v33_g1, v33_g2, v33_g3]:
		main.remove_shape(v33_g)
	# v0.32: off-grid power, trailers + hitch snap, storage, workshop moves.
	for nm in ["Toyota Hilux SR dual-cab tray", "Windrose R700 prime mover", "Single-axle box trailer 6x4", "Tandem cage trailer 8x5",
			"20ft container on skel A-trailer", "40ft container on skel B-trailer", "Battery trailer (A-trailer) 2.2 MWh class",
			"Tiny home trailer expanded (The Bach)", "Ezy Storage Bunker Tough 160L",
			"Rhino site box 1175 (forklift)", "Shapeoko 5 Pro 4x4 CNC router (on a bench)", "Langmuir CrossFire PRO CNC plasma", "Formlabs Form 4",
			"Pylontech US5000 rack battery (4.8 kWh)", "Victron MultiPlus-II 48/5000", "Victron SmartSolar MPPT 250/100", "Freestanding solar array 1 kW (shade)",
			"Freestanding solar array 5 kW (shade)", "OFFGRID NOW Solar Kart trailer", "Primus AIR 40 wind turbine (400 W class)", "Aeolos-H 3 kW wind turbine"]:
		check("v0.32 object: " + nm, labels.has(nm))
	check("v0.32: Racks category gone; racks and industrial gear live in Workshop", not cats.has("Racks")
			and main.PALETTE[labels.find("Rack 24RU 1200D")].cat == "Workshop" and main.PALETTE[labels.find("Chain hoist 1 t + beam trolley")].cat == "Workshop"
			and main.PALETTE[labels.find("Welding fume extraction arm")].cat == "Workshop")
	var v32_rwb = main.PALETTE[labels.find("Workbench (rolling)")]
	check("Rolling workbench is compact: 1230 long (was 1880), no middle gap", is_equal_approx(v32_rwb.dims.x, 1.23), str(v32_rwb.dims))
	check("Moved wall-mount gear still mounts (fume arm = wall, chain hoist = ceiling)", main.PALETTE[labels.find("Welding fume extraction arm")].outline.get("mount", "") == "wall" and main.PALETTE[labels.find("Chain hoist 1 t + beam trolley")].outline.get("mount", "") == "ceiling")
	# Hitch snap: drop a box trailer near the Hilux's tow bar and it snaps on, lines up, then rides with the ute.
	var v32_hxp = main.PALETTE[labels.find("Toyota Hilux SR dual-cab tray")]
	var v32_btp = main.PALETTE[labels.find("Single-axle box trailer 6x4")]
	var v32_c40p = main.PALETTE[labels.find("40ft container on skel B-trailer")]
	var v32_prm = main.PALETTE[labels.find("Windrose R700 prime mover")]
	check("Hilux has a tow point; box trailer a ball coupling; skel B-trailer a kingpin; Windrose a fifth wheel",
			v32_hxp.outline.hitch[0][0] == "tow" and v32_btp.outline.hitch[0][0] == "ball" and v32_c40p.outline.hitch[0][0] == "pin" and v32_prm.outline.hitch[0][0] == "fifth")
	var v32_hx = main.make_shape("box", v32_hxp.dims, Vector3(300, v32_hxp.dims.y / 2.0, 300), Quaternion(Vector3.UP, 0.3), "Hilux", v32_hxp.outline)
	var v32_bt = main.make_shape("box", v32_btp.dims, Vector3(296, v32_btp.dims.y / 2.0 + 0.4, 299.2), Quaternion.IDENTITY, "Trailer", v32_btp.outline)
	var v32_tp0: Vector3 = main.hitch_pts(v32_hx, ["tow"])[0]
	v32_bt.node.position += Vector3(v32_tp0.x - main.hitch_pts(v32_bt, ["ball"])[0].x - 0.3, 0, v32_tp0.z - main.hitch_pts(v32_bt, ["ball"])[0].z + 0.25)
	var v32_got = main.try_hitch(v32_bt)
	var v32_bp0: Vector3 = main.hitch_pts(v32_bt, ["ball"])[0]
	check("Box trailer dropped 40 cm from the Hilux tow bar snaps onto it", v32_got == v32_hx and Vector2(v32_bp0.x - v32_tp0.x, v32_bp0.z - v32_tp0.z).length() < 0.005, str(v32_bp0 - v32_tp0))
	check("...lined up behind the ute, wheels on the same ground", absf(main.yaw_of_quat(v32_bt.node.quaternion) - main.yaw_of_quat(v32_hx.node.quaternion)) < 0.001 and absf((v32_bt.node.position.y - v32_bt.dims.y / 2.0) - (v32_hx.node.position.y - v32_hx.dims.y / 2.0)) < 0.002)
	check("...and moves with the ute (rides along)", main.riders_of(v32_hx).has(v32_bt))
	var v32_dr0 := {}
	main.attach_riders(v32_dr0, v32_hx)
	v32_hx.node.position += Vector3(2, 0, 1)
	main.carry_riders(v32_hx, v32_dr0.riders)
	var v32_bp1: Vector3 = main.hitch_pts(v32_bt, ["ball"])[0]
	var v32_tp1: Vector3 = main.hitch_pts(v32_hx, ["tow"])[0]
	check("...still on the tow bar after the ute moves 2 m", Vector2(v32_bp1.x - v32_tp1.x, v32_bp1.z - v32_tp1.z).length() < 0.005)
	var v32_kp = main.make_shape("box", v32_c40p.dims, v32_tp1 + Vector3(-7, v32_c40p.dims.y / 2.0, 0), Quaternion.IDENTITY, "B-trailer", v32_c40p.outline)
	v32_kp.node.position += Vector3(v32_tp1.x - main.hitch_pts(v32_kp, ["pin"])[0].x, 0, v32_tp1.z - main.hitch_pts(v32_kp, ["pin"])[0].z)
	check("A kingpin doesn't hitch onto a tow ball", main.try_hitch(v32_kp) == null)
	var v32_pm = main.make_shape("box", v32_prm.dims, Vector3(330, v32_prm.dims.y / 2.0, 330), Quaternion.IDENTITY, "Windrose", v32_prm.outline)
	var v32_fw: Vector3 = main.hitch_pts(v32_pm, ["fifth"])[0]
	v32_kp.node.position += Vector3(v32_fw.x - main.hitch_pts(v32_kp, ["pin"])[0].x - 0.5, 0, v32_fw.z - main.hitch_pts(v32_kp, ["pin"])[0].z)
	check("Container B-trailer kingpin snaps onto the Windrose fifth wheel", main.try_hitch(v32_kp) == v32_pm and main.riders_of(v32_pm).has(v32_kp))
	for v32_sx in [v32_hx, v32_bt, v32_kp, v32_pm]:
		main.remove_shape(v32_sx)
	# Cable run: device to device, with the length and both ends named.
	var v32_pyl = main.PALETTE[labels.find("Pylontech US5000 rack battery (4.8 kWh)")]
	var v32_vic = main.PALETTE[labels.find("Victron MultiPlus-II 48/5000")]
	var v32_cb1 = main.make_shape("box", v32_pyl.dims, Vector3(400, v32_pyl.dims.y / 2.0, 400), Quaternion.IDENTITY, "Battery", v32_pyl.outline)
	var v32_cb2 = main.make_shape("box", v32_vic.dims, Vector3(403, 1.0, 400), Quaternion.IDENTITY, "Inverter", v32_vic.outline)
	var v32_oldmode: String = main.mode
	main.mode = "cable"
	var v32_nm0: int = main.measures.size()
	for q in [Vector3(400, v32_pyl.dims.y, 400), Vector3(401.5, 0.5, 400), Vector3(402.9, 1.0, 400), Vector3(402.9, 1.0, 400)]:
		main.add_pending_point(q)
	var cbm = main.measures[-1] if main.measures.size() > v32_nm0 else null
	check("Cable run: 3 points + tap again = a cable measurement", cbm != null and cbm.type == "cable" and cbm.name.begins_with("Cable"))
	var v41_cores := 0
	var v41_plugs := 0
	if cbm != null:
		for ch in cbm.node.get_children():
			if String(ch.name).contains("CableCore"):
				v41_cores += 1
			elif String(ch.name).contains("AndersonPlug"):
				v41_plugs += 1
	check("v0.41: the cable run leaves a red + black twin cable with an Anderson plug at each end", v41_cores == 2 and v41_plugs == 2, "%d cores, %d plugs" % [v41_cores, v41_plugs])
	var v32_cl: Array = main.measure_lines(cbm) if cbm != null else []
	check("...labelled with its length, Battery → Inverter, and +10% to order", v32_cl.size() == 3 and v32_cl[1] == "Battery → Inverter" and v32_cl[2].contains("10%"), str(v32_cl))
	check("...and exported with from / to", cbm != null and main.room_data().measurements[-1].get("from", "") == "Battery")
	main.mode = v32_oldmode
	if cbm != null:
		main.remove_measure(cbm)
	main.remove_shape(v32_cb1)
	main.remove_shape(v32_cb2)
	var vo31 = main.PALETTE[labels.find("Farizon V7E open cargo")]
	check("V7E open cargo cleaned up (no roof ribs / floor slats)", vo31.outline.parts.size() < 60, str(vo31.outline.parts.size()))
	# Wall mount: a floating shelf held near a drawn (flat) wall sticks to it at that height.
	var wps = main.make_wall(Vector3(59, 0, 60), Vector3(61, 0, 60))
	check("v0.34: a drawn wall is a flat face (5 mm), 2 m high by default", is_equal_approx(wps.dims.z, 0.005) and is_equal_approx(wps.dims.y, 2.0), str(wps.dims))
	var fsp = main.PALETTE[labels.find("Floating shelf 900")]
	var fs = main.make_shape("box", fsp.dims, Vector3(60.2, 1.5, 60.15), Quaternion.IDENTITY, "FS", fsp.outline)
	await get_tree().physics_frame
	await get_tree().physics_frame
	main.settle(fs)
	check("Floating shelf held near a wall sticks flat to it at that height", absf(fs.node.position.z - 60.1295) < 0.004 and absf(fs.node.position.y - 1.5) < 0.006, str(fs.node.position))
	check("...facing out from the wall", absf((fs.node.quaternion * Vector3(0, 0, 1)).z - 1.0) < 0.01, str(fs.node.quaternion))
	check("...drill guide label: height above the floor", main.mount_text(fs).begins_with("Centre"), main.mount_text(fs))
	await get_tree().physics_frame
	var ct31 = main.make_shape("box", {"x": 0.3, "y": 0.2, "z": 0.2}, Vector3(64, 3.0, 64))
	ct31.node.position = Vector3(60.2, 2.5, 60.2)
	main.settle(ct31)
	check("A carton dropped on the mounted shelf sits on it", absf(ct31.node.position.y - 1.6125) < 0.004, str(ct31.node.position))
	var wrs: Array = main.riders_of(wps)
	check("Move the wall and the shelf (and the carton on it) go with it", wrs.has(fs) and wrs.has(ct31), str(wrs.size()))
	# Carrying: hold it near the wall and it snaps flat; pull it 40 cm away and it lets go.
	var hc31 = main.ctrls[0]
	var fs3 = main.make_shape("box", fsp.dims, Vector3(59.5, 1.2, 61.0), Quaternion.IDENTITY, "FS3", fsp.outline)
	await get_tree().physics_frame
	hc31.o = Vector3(59.5, 1.2, 62.0)
	hc31.d = Vector3(0, 0, -1)
	main.start_free(hc31, fs3, false)
	hc31.o = Vector3(59.5, 1.2, 61.24)
	main.update_free(hc31, hc31.drag)
	check("Carried shelf near the wall snaps flat against it", absf(fs3.node.position.z - 60.1295) < 0.004 and hc31.drag.get("mounted", false), str(fs3.node.position))
	hc31.o = Vector3(59.5, 1.2, 61.6)
	main.update_free(hc31, hc31.drag)
	check("...pulled away it comes off the wall", fs3.node.position.z > 60.4 and not hc31.drag.has("mounted"), str(fs3.node.position))
	hc31.o = Vector3(59.5, 1.2, 61.24)
	main.update_free(hc31, hc31.drag)
	main.on_drag_release(hc31)
	check("...let go against the wall and it stays there", absf(fs3.node.position.z - 60.1295) < 0.004 and absf(fs3.node.position.y - 1.2) < 0.006, str(fs3.node.position))
	main.remove_shape(fs3)
	fs3.node.queue_free()
	var side_ids := []
	for it in main.side_items():
		side_ids.append(it.id)
	var fd_ids := []
	for it in main.free_draw_items():
		fd_ids.append(it.id)
	check("v0.44: objects menu sidebar starts with Tools then Custom (Free draw + Trace moved into Tools)", side_ids[0] == "cat:Tools" and side_ids[1] == "side:custom" and not side_ids.has("cat:Free draw") and not side_ids.has("cat:Trace") and side_ids.count("cat:Tools") == 1 and fd_ids == ["side:box", "side:wall", "side:ceil"], str(side_ids) + str(fd_ids))
	check("...and the draw tools are no longer loose at the top of the sidebar", not side_ids.has("side:wall") and not side_ids.has("side:box"))
	main.tray_cat = main.FREE_CAT
	check("...picking Free draw shows the tools as tiles", main.tray_items().size() == 3 and main.tray_count() == 3)
	main.tray_cat = main.TRACE_CAT
	check("...picking Trace shows just the Trace tile", main.tray_items().size() == 1 and main.tray_items()[0].id == "side:trace")
	main.tray_cat = ""
	var fs2 = main.make_shape("box", fsp.dims, Vector3(66, 1.5, 66), Quaternion.IDENTITY, "FS2", fsp.outline)
	await get_tree().physics_frame
	main.settle(fs2)
	check("Away from any wall a wall-mount thing stays where you let go (v0.33: no gravity)", is_equal_approx(fs2.node.position.y, 1.5), str(fs2.node.position))
	# Ceiling mount: a high bay lifted near a container roof flips up flush under it and rides with the container.
	var c20p = main.PALETTE[labels.find("20ft container")]
	var c20s = main.make_shape("box", c20p.dims, Vector3(70, c20p.dims.y / 2.0, 70), Quaternion.IDENTITY, "C20", c20p.outline)
	var hbp = main.PALETTE[labels.find("LED high bay 150 W (UFO)")]
	var hb = main.make_shape("box", hbp.dims, Vector3(70, 2.3, 70), Quaternion.IDENTITY, "HB", hbp.outline)
	await get_tree().physics_frame
	await get_tree().physics_frame
	main.settle(hb)
	check("High bay lifted near the container roof sticks flush under it", absf(hb.node.position.y + hbp.dims.y / 2.0 - 2.541) < 0.004, str(hb.node.position))
	check("...and moves with the container", main.riders_of(c20s).has(hb))
	check("...clearance label", main.mount_text(hb).begins_with("Clearance"), main.mount_text(hb))
	# Wall draw: click 4 corners and back to the first: a closed room of 4 walls.
	var nw0 := 0
	for sx in main.shapes:
		if sx.outline.get("wall", false):
			nw0 += 1
	main.set_tool("walldraw")
	var wc = main.ctrls[1]
	wc.d = Vector3.DOWN
	for wp2 in [Vector3(80, 0.5, 80), Vector3(83, 0.5, 80), Vector3(83, 0.5, 84), Vector3(80, 0.5, 84), Vector3(80, 0.5, 80.02)]:
		wc.o = wp2
		main.wall_draw_trigger(wc)
	var walls := []
	for sx in main.shapes:
		if sx.outline.get("wall", false) and sx != wps:
			walls.append(sx)
	check("Wall draw: 4 clicks + the first again = 4 walls, room closed", walls.size() == nw0 + 3 and main.draft.is_empty(), "%d %s" % [walls.size(), str(main.draft)])
	var w1 = walls[-4] if walls.size() >= 4 else null
	check("...2 m high, flat (5 mm), 3 m long, standing on the floor", w1 != null and is_equal_approx(w1.dims.y, 2.0) and is_equal_approx(w1.dims.z, 0.005) and absf(w1.dims.x - 3.0) < 0.002 and absf(w1.node.position.y - 1.0) < 0.002, str(w1.dims) if w1 else "")
	wc.o = Vector3(90, 0.5, 90)
	main.wall_draw_trigger(wc)
	wc.o = Vector3(92, 0.5, 90)
	main.wall_draw_trigger(wc)
	var n_before: int = main.shapes.size()
	main.wall_undo_point()
	check("...grip removes the last wall", main.shapes.size() == n_before - 1)
	main.draft = {}
	# v0.35 Wall draw: pinned to the floor (pointing level at head height), straight (45° snap), snaps onto wall ends.
	var gsave: float = main.grid
	main.grid = 0.01
	wc.d = Vector3(0, 0, -1)
	wc.o = Vector3(140, 1.6, 141)
	main.wall_draw_trigger(wc)
	check("v0.35 Wall draw: pointing level at 1.6 m, the corner is 1 m out ON the floor", main.draft.get("kind", "") == "wall" and absf(main.draft.pts[0].y) < 0.001 and absf(main.draft.pts[0].z - 140.0) < 0.002, str(main.draft.get("pts", [])))
	wc.o = Vector3(143, 1.3, 141.17)
	main.wall_draw_trigger(wc)
	var ws1 = main.shapes[-1]
	check("...a slightly crooked second click still makes a straight (axis) wall", absf(main.yaw_of_quat(ws1.node.quaternion)) < 0.001 and absf(ws1.node.position.y - 1.0) < 0.002, "%s %s" % [main.yaw_of_quat(ws1.node.quaternion), str(ws1.node.position)])
	main.draft = {}
	wc.o = Vector3(143.08, 1.5, 141.09)
	main.wall_draw_trigger(wc)
	check("...a new wall starts exactly on an existing wall end (snaps within 15 cm)", main.draft.pts[0].distance_to(Vector3(143.0, 0, 140.0)) < 0.002, str(main.draft.pts[0]))
	main.draft = {}
	main.remove_shape(ws1)
	main.grid = gsave
	# v0.35 Snap angle setting (Tools menu, next to Grid): 15 -> 5 -> 1 -> off -> 15.
	main.snap_angle = 15.0
	var sas := []
	for k in 4:
		main.on_button("snapangle")
		sas.append(roundi(main.snap_angle))
	check("v0.35 Tools > Snap angle cycles 5 / 1 / off / 15", sas == [5, 1, 0, 15], str(sas))
	main.snap_angle = 5.0
	check("...5°: 37° rounds to 35°", absf(rad_to_deg(main.snap_yaw(deg_to_rad(37.0))) - 35.0) < 0.01)
	main.snap_angle = 0.0
	check("...off: 37° stays 37°", absf(rad_to_deg(main.snap_yaw(deg_to_rad(37.0))) - 37.0) < 0.01)
	main.snap_angle = 15.0
	# v0.35 copies keep the name: Shelf -> Shelf 02 -> Shelf 03.
	var cn1 = main.make_shape("box", {"x": 0.5, "y": 0.5, "z": 0.5}, Vector3(150, 0.25, 150), Quaternion.IDENTITY, "Shelf")
	main.paste_at(Vector3(151, 0, 150), main.clip_item(cn1))
	var cn2 = main.shapes[-1]
	main.paste_at(Vector3(152, 0, 150), main.clip_item(cn1))
	var cn3 = main.shapes[-1]
	main.paste_at(Vector3(153, 0, 150), main.clip_item(cn3))
	var cn4 = main.shapes[-1]
	check("v0.35 copies keep the name: Shelf -> Shelf 02, 03, 04", cn2.name == "Shelf 02" and cn3.name == "Shelf 03" and cn4.name == "Shelf 04", "%s %s %s" % [cn2.name, cn3.name, cn4.name])
	check("...Zork 1 -> Zork 02", main.copy_name("Zork 1") == "Zork 02", main.copy_name("Zork 1"))
	# v0.35 Redo.
	var nrd: int = main.shapes.size()
	main.undo()
	check("Undo removes the last paste", main.shapes.size() == nrd - 1 and not main.shapes.has(cn4))
	main.redo()
	check("v0.35 Redo puts it back (same object)", main.shapes.size() == nrd and main.shapes.has(cn4))
	main.undo()
	check("...and Undo after Redo still works", main.shapes.size() == nrd - 1)
	cn3.node.position = Vector3(160, 0.25, 160)
	main.push_history(func(): pass)
	check("...a new change clears Redo", main.redo_stack.is_empty())
	# v0.35 X / A > Save object -> Custom, under its real name.
	main.custom_objs.clear()
	main.ctx.target = cn2
	main.run_tool("saveobj")
	check("v0.35 X / A > Save object saves it into Custom as 'Shelf 02'", main.custom_objs.size() == 1 and main.custom_objs[0].label == "Shelf 02", str(main.custom_objs))
	main.custom_objs.clear()
	main.save_custom_file()
	for sx in [cn1, cn2, cn3]:
		main.remove_shape(sx)
	# v0.35 objects.
	var lab35 := []
	for pp in main.PALETTE:
		lab35.append(pp.label)
	check("v0.35: first aid cabinet and eye wash are gone", not lab35.has("First aid cabinet (workplace)") and not lab35.has("Eye wash station (bottles)"))
	var ceil35 := ["Lifting point + hook (ceiling)", "Electric wire-rope hoist 2 t (monorail)", "Ceiling electric winch 500 kg"]
	check("v0.35/v0.40: 3 industrial ceiling items, all ceiling mount", ceil35.all(func(n): return lab35.has(n) and main.PALETTE[lab35.find(n)].outline.get("mount", "") == "ceiling" and main.PALETTE[lab35.find(n)].cat == "Ceiling mount"))
	var shop35 := ["Hydraulic press brake 40 t x 1600", "Geared-head floor drill press", "TIG welder AC/DC on cart (water-cooled)", "2x72 belt grinder on stand", "Magnetic base drill"]
	check("v0.35: 5 new Workshop machines with real wireframes", shop35.all(func(n): return lab35.has(n) and main.PALETTE[lab35.find(n)].cat == "Workshop" and main.PALETTE[lab35.find(n)].outline.get("parts", []).size() > 10))
	var gone40 := ["Frame marquee 6 x 6 m", "Container dome shelter 6 m span", "Hoop tunnel shelter 6 x 12 m", "Fabric warehouse 10 x 20 m", "Steel shed 3 x 3 m", "Guard hut 2.4 x 2.4 m", "Hard-top gazebo 3.6 x 3 m", "Overhead crane 2 t single girder (6 m span)", "Tool spring balancer 3-5 kg", "Industrial ceiling fan 1.4 m", "Generator 7.5 kVA", "Garage 1-car", "Garage 2-car", "Machinery barn 12 x 18 m", "Carton light M 72L"]
	check("v0.40: removed objects are gone", gone40.all(func(n): return not lab35.has(n)))
	var box40 := ["Rhino cargo case 600 (CCG600)", "Rhino cargo case 900 (CCG900)", "Rhino cargo case 1200 (CCG1200)", "Ezy Storage Bunker Tough 120L", "Carton heavy L 150L"]
	check("v0.40: boxes live in Pallets & boxes", box40.all(func(n): return lab35.has(n) and main.PALETTE[lab35.find(n)].cat == "Pallets & boxes"))
	var rc12 = main.PALETTE[lab35.find("Rhino cargo case 1200 (CCG1200)")]
	check("v0.36: Rhino 1200 cargo case is 1200 x 550 x 395", is_equal_approx(rc12.dims.x, 1.2) and is_equal_approx(rc12.dims.z, 0.55) and is_equal_approx(rc12.dims.y, 0.395))
	check("v0.40: platform + hand trolleys in Containers & trailers", ["Platform trolley 300 kg (folding)", "Hand trolley 100 kg (folding)"].all(func(n): return lab35.has(n) and main.PALETTE[lab35.find(n)].cat == "Containers & trailers"))
	check("v0.40: Carport sits in Structures", main.PALETTE[lab35.find("Carport 2-car solar")].cat == "Structures")
	var gone41 := ["Shade structure 9 x 6 m (6-post)", "Toilet block 3.6 x 2.4 m", "Crib room 12 x 3 m", "Heat detector", "Inabox Heavy Duty 65L", "Keter Marvel Plus 270L", "Keter Rockwood 570L"]
	check("v0.41: removed objects are gone", gone41.all(func(n): return not lab35.has(n)))
	var cct = main.PALETTE[lab35.find("CCTV dome camera")]
	var cc_s = main.make_shape("box", cct.dims, Vector3(520, 1.0, 520), Quaternion.IDENTITY, "CC", cct.outline)
	check("v0.41: a line-only object (CCTV dome) gets no occluder box hiding its own lines", cc_s.occ.mesh == null)
	main.remove_shape(cc_s)
	for vn in ["Toyota Hilux SR dual-cab tray", "Polaris Ranger 570 Mid-Size", "Windrose R700 prime mover"]:
		var vp = main.PALETTE[lab35.find(vn)]
		check("v0.41: %s rebuilt (wheel arches, windows, wheels; no profile slab)" % vn, vp.outline.get("pts", []).is_empty() and vp.outline.get("parts", []).size() > (150 if vn.begins_with("Windrose") else 300), str(vp.outline.get("parts", []).size()))
	var v7 = main.PALETTE[lab35.find("Farizon V7E open cargo")]
	check("v0.41: V7E load box has solid wheel wells inside", v7.outline.solids.size() >= 12)
	var ws42 := []
	for pp in main.PALETTE:
		if pp.cat == "Workshop":
			ws42.append(pp.label)
	check("v0.42: the 3 server racks are first in Workshop", ws42.slice(0, 3) == ["Rack 18RU 1200D", "Rack 22RU 1200D", "Rack 24RU 1200D"], str(ws42.slice(0, 3)))
	check("v0.35: CCTV dome and Australian flag rebuilt (detailed)", main.PALETTE[lab35.find("CCTV dome camera")].outline.get("parts", []).size() > 80 and main.PALETTE[lab35.find("Australian flag (900 x 1800)")].outline.get("parts", []).size() > 80)
	# v0.34 Ceiling draw: two corners on the floor = a flat panel; lift it, it stays; a high bay sticks under it.
	main.set_tool("ceildraw")
	wc.o = Vector3(100, 0.5, 100)
	main.ceil_draw_trigger(wc)
	wc.o = Vector3(103, 0.5, 102)
	main.ceil_draw_trigger(wc)
	var cl = main.shapes[-1]
	check("Ceiling draw: 2 corners = a flat 3 x 2 m panel on the floor", cl.name.begins_with("Ceiling") and absf(cl.dims.x - 3.0) < 0.002 and absf(cl.dims.z - 2.0) < 0.002 and is_equal_approx(cl.dims.y, 0.005) and cl.node.position.y < 0.01, "%s %s" % [str(cl.dims), str(cl.node.position)])
	check("...then straight into Rotate/Move with it selected (ready to grab)", main.mode == "select" and main.selected == cl, main.mode)
	var hcc = main.ctrls[0]
	hcc.o = Vector3(101.5, 1.0, 104)
	hcc.d = Vector3(0, 0, -1)
	var cl_p0: Vector3 = cl.node.position
	main.start_free(hcc, cl, true)
	hcc.o = Vector3(101.63, 3.2, 104.31)
	main.update_free(hcc, hcc.drag)
	main.on_drag_release(hcc)
	var cl_want: Vector3 = cl_p0 + Vector3(0.13, 2.2, 0.31)
	check("...lifted and let go it stays exactly there (no gravity, no grid snap)", cl.node.position.distance_to(cl_want) < 0.01, "%s want %s" % [str(cl.node.position), str(cl_want)])
	main.settle(cl)
	check("...settle doesn't drop it either", cl.node.position.distance_to(cl_want) < 0.01, str(cl.node.position))
	cl.node.position = Vector3(101.5, 2.7, 101)
	main.refresh_shape(cl)
	var hb2 = main.make_shape("box", hbp.dims, Vector3(101.5, 2.7 - 0.0025 - hbp.dims.y / 2.0 - 0.06, 101), Quaternion.IDENTITY, "HB2", hbp.outline)
	await get_tree().physics_frame
	await get_tree().physics_frame
	main.settle(hb2)
	check("...a ceiling-mount high bay lifted near it sticks flush underneath", absf(hb2.node.position.y + hbp.dims.y / 2.0 - 2.6975) < 0.005, str(hb2.node.position))
	check("...and moves with the drawn ceiling", main.riders_of(cl).has(hb2))
	# v0.34 Hide: invisible but still solid.
	var hbase = main.make_shape("box", {"x": 1.0, "y": 0.5, "z": 1.0}, Vector3(110, 0.25, 110))
	main.set_hidden(hbase, true)
	check("Hide: hidden object is invisible", hbase.hidden and not hbase.node.visible)
	await get_tree().physics_frame
	var hct = main.make_shape("box", {"x": 0.3, "y": 0.2, "z": 0.2}, Vector3(110, 2.0, 110))
	main.settle(hct)
	check("...but still solid: a carton dropped on it sits on top", absf(hct.node.position.y - 0.6) < 0.004, str(hct.node.position))
	var hids := []
	main.ctx.target = hbase
	for it in main.clip_menu_items(hbase):
		hids.append(it.label)
	check("...X / A menu shows Unhide on a hidden object", hids.has("Unhide"), str(hids))
	main.on_button("showhidden")
	check("Show hidden on: hidden objects drawn faint", main.show_hidden and hbase.node.visible and hbase.wire_mat.albedo_color.a < 0.5)
	check("...Tools menu has the toggle", main.MENU_TOOLS.has("showhidden") and main.button_text("showhidden").begins_with("Show hidden: on"), main.button_text("showhidden"))
	main.on_button("showhidden")
	check("Show hidden off again: invisible", not main.show_hidden and not hbase.node.visible)
	var hrd: Array = main.room_data().shapes
	var hsaved := false
	for e in hrd:
		if e.name == hbase.name:
			hsaved = e.get("hidden", false)
	check("...hidden is saved with the room", hsaved)
	main.ctx.target = hbase
	main.run_tool("hide")
	check("...X / A > Unhide makes it visible again", not hbase.hidden and hbase.node.visible)
	# v0.34: old thick walls (drawn or Wall panel objects) load as flat faces.
	var fx: Array = main.flat_wall_fix("box", {"x": 2.0, "y": 2.4, "z": 0.11}, {"wall": true, "parts": [1]}, {})
	check("Old 110 mm walls load as flat 5 mm faces", is_equal_approx(fx[0].z, 0.005) and fx[1] == {"wall": true}, str(fx))
	for sx in [cl, hb2, hbase, hct]:
		main.remove_shape(sx)
		sx.node.queue_free()
	main.set_tool("select", false)
	for sx in [wps, fs, ct31, fs2, c20s, hb] + walls.slice(walls.size() - 4):
		main.remove_shape(sx)
		sx.node.queue_free()
	for sx in [ws, ds]:
		main.remove_shape(sx)
		sx.node.queue_free()
	var pt = main.PALETTE[labels.find("Farizon H9E 4.5 t")]
	var pts = main.make_shape("box", pt.dims, Vector3(30, pt.dims.y / 2.0, 30), Quaternion.IDENTITY, "Pt", pt.outline)
	var pal_in = main.make_shape("box", {"x": 1.165, "y": 0.15, "z": 1.165}, Vector3(31.0, 2.5, 30))
	main.settle(pal_in)
	check("A pallet dropped into the H9E lands on its 1050 mm box floor", absf(pal_in.node.position.y - 1.125) < 0.003, str(pal_in.node.position))
	# Stacks ride along: move the truck and the pallet inside goes with it; slide a pallet and its cartons go too.
	var rc = main.ctrls[1]
	rc.drag = null
	rc.ui = null
	rc.o = Vector3(30, 1.5, 33)
	rc.d = (pts.node.position - rc.o).normalized()
	main.start_free(rc, pts, true)
	check("Picking up the truck takes what's inside it", rc.drag.riders.size() == 1 and rc.drag.riders[0][0] == pal_in)
	var rel0: Vector3 = pal_in.node.position - pts.node.position
	rc.o += Vector3(2.0, 0.0, 0.0)
	main.update_free(rc, rc.drag)
	check("...the pallet moves with the truck", (pal_in.node.position - pts.node.position).distance_to(rel0) < 0.001, str(pal_in.node.position - pts.node.position))
	main.on_drag_release(rc)
	check("...and is still on its floor after it's put down", absf(pal_in.node.position.y - (pts.node.position.y - pt.dims.y / 2.0 + 1.125)) < 0.005, str(pal_in.node.position))
	main.undo()
	check("Undo puts both back", absf(pal_in.node.position.x - 31.0) < 0.01, str(pal_in.node.position))
	var bp = main.make_shape("box", {"x": 1.2, "y": 0.15, "z": 1.0}, Vector3(36, 0.075, 36))
	var c1 = main.make_shape("box", {"x": 0.4, "y": 0.3, "z": 0.4}, Vector3(35.7, 0.3, 36))
	var c2 = main.make_shape("box", {"x": 0.4, "y": 0.3, "z": 0.4}, Vector3(35.7, 0.6, 36))
	var cfar = main.make_shape("box", {"x": 0.4, "y": 0.3, "z": 0.4}, Vector3(38, 0.15, 36))
	check("Riders: two stacked cartons on the pallet, not the one on the floor beside it", main.riders_of(bp).size() == 2 and not (cfar in main.riders_of(bp)))
	rc.o = Vector3(36, 1.0, 34)
	rc.d = (bp.node.position - rc.o).normalized()
	main.start_move(rc, bp)
	rc.o += Vector3(1.0, 0.0, 0.5)
	main.update_move(rc, rc.drag)
	main.on_drag_release(rc)
	check("Sliding the pallet slides the whole stack", absf(c2.node.position.x - bp.node.position.x + 0.3) < 0.06 and absf(c2.node.position.y - 0.6) < 0.005, "%s %s" % [bp.node.position, c2.node.position])
	main.set_pinned(c1, true)
	check("A pinned carton doesn't ride (it's locked)", not (c1 in main.riders_of(bp)))
	main.set_pinned(c1, false)
	for sx in [bp, c1, c2, cfar]:
		main.remove_shape(sx)
	for sx in [pts, pal_in]:
		main.remove_shape(sx)
		sx.node.queue_free()
	var fl = main.PALETTE[labels.find("Forklift 2.5 t")]
	check("Forklift has a detailed wireframe", fl.has("outline") and fl.outline.parts.size() > 15, str(fl.get("outline", {}).get("parts", []).size()))
	# Walk-in container: things land on its floor, not its roof; sliding in steps up onto the floor; stacking on the roof works.
	var ct = main.make_shape("box", c20.dims, Vector3(10, c20.dims.y / 2.0, 10), Quaternion.IDENTITY, "Container test", c20.outline)
	check("Container is hollow (solid floor, walls, roof)", ct.cols.size() == 6 and not ct.fill.visible, str(ct.cols.size()))
	var inside = main.make_shape("box", {"x": 0.3, "y": 0.3, "z": 0.3}, Vector3(10, 1.2, 10))
	main.settle(inside)
	check("A box dropped inside lands on the container floor", absf(inside.node.position.y - 0.30) < 0.003, str(inside.node.position))
	var cm = main.ctrls[1]
	var o_save: Vector3 = cm.o
	var d_save: Vector3 = cm.d
	inside.node.position = Vector3(10, 0.15, 12.5)
	cm.d = Vector3.FORWARD
	cm.drag = {"type": "move", "shape": inside, "c0": Vector3(10, 1.2, 13), "yaw0": 0.0, "p0": inside.node.position, "base_y": 0.15}
	cm.o = Vector3(10, 1.2, 10.5)
	main.update_move(cm, cm.drag)
	check("Sliding a box into the container steps it up onto the floor", absf(inside.node.position.y - 0.30) < 0.003 and absf(inside.node.position.z - 10.0) < 0.03, str(inside.node.position))
	cm.drag = null
	cm.o = o_save
	cm.d = d_save
	inside.node.position = Vector3(10, 4.0, 10)
	main.settle(inside)
	check("A box dropped from above lands on the roof", absf(inside.node.position.y - (2.591 + 0.15)) < 0.003, str(inside.node.position))
	main.remove_shape(ct)
	ct.node.queue_free()
	var tr = main.PALETTE[labels.find("Farizon F3E tray")] if labels.has("Farizon F3E tray") else null
	check("F3E trayback is in the palette", tr != null and tr.outline.solids.size() == 7)
	if tr != null:
		ct = main.make_shape("box", tr.dims, Vector3(10, tr.dims.y / 2.0, 10), Quaternion.IDENTITY, "Tray test", tr.outline)
		inside.node.position = Vector3(10 - 1.0, 3.0, 10)
		main.settle(inside)
		check("A box dropped on the tray lands on the deck", absf(inside.node.position.y - (0.95 + 0.15)) < 0.003, str(inside.node.position))
	main.remove_shape(inside)
	inside.node.queue_free()
	main.remove_shape(ct)
	ct.node.queue_free()
	var pallet = main.PALETTE[labels.find("AU pallet")] if labels.has("AU pallet") else null
	var van = main.PALETTE[labels.find("Farizon V7E open cargo")] if labels.has("Farizon V7E open cargo") else null
	check("V7E open cargo: whole van with load box and wheels", van != null and van.has("outline") and van.outline.inner.size() == 1 and van.outline.wheels.size() == 2, str(van))
	if van != null:
		var vs = main.make_shape(van.type, van.dims, Vector3(3, 0, 3), Quaternion.IDENTITY, "Van test", van.outline)
		check("V7E spawns with its van wireframe", vs.wire.mesh != main.unit_wire["box"] and vs.wire.mesh.get_surface_count() == 1)
		main.remove_shape(vs)
		vs.node.queue_free()
	check("AU pallet is 1165 x 1165 mm", pallet != null and is_equal_approx(pallet.dims.x, 1.165) and is_equal_approx(pallet.dims.z, 1.165), str(pallet))

	# Bigger / Smaller 5% (Y / B menu) on a shape standing on the floor.
	var c = main.ctrls[1]
	main.select(box)
	main.scale_shape(box, main.SCALE_STEP)
	check("Bigger 5% scales +5%", absf(box.dims.x - 0.315) < 0.0005, str(box.dims))
	check("Scaled box stays on the floor", absf(box.node.position.y - box.dims.y / 2.0) < 0.002, str(box.node.position))
	main.scale_shape(box, 1.0 / main.SCALE_STEP)
	check("Smaller 5% undoes it exactly (-5%)", absf(box.dims.x - 0.3) < 0.0005, str(box.dims))
	c.drag = null

	# Grip slides on the grid (never resizes); trigger picks it up, wrist twist turns it, surfaces snap.
	var dims_before: Dictionary = box.dims.duplicate()
	c.shape_hit = {"shape": box, "point": box.node.position, "normal": Vector3.UP, "dist": 1.0}
	main.on_grip_down(c, {"grip": true})
	check("Grip alone grabs to slide (not scale)", c.drag != null and c.drag.type == "move" and c.drag.release == "grip", str(c.drag))
	c.o += Vector3(0, 0, -0.4)
	main.update_move(c, c.drag)
	check("Sliding doesn't change size or height", box.dims == dims_before and absf(box.node.position.y - box.dims.y / 2.0) < 0.002, str(box.dims))
	main.on_drag_release(c)
	box.node.position = Vector3(0, half_y(box), -1.0)
	box.node.quaternion = Quaternion.IDENTITY
	main.refresh_shape(box)

	# Trigger carry: aim from above, so the ray points down at the box.
	c.node.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 1.5, -1.0))
	c.o = Vector3(0, 1.5, -1.0)
	c.d = Vector3.DOWN
	c.shape_hit = {"shape": box, "point": Vector3(0, box.dims.y, -1.0), "normal": Vector3.UP, "dist": 1.0}
	var hist0: int = main.history.size()
	main.on_trigger_down(c, {"trigger": true})
	check("Trigger on an object picks it up", c.drag != null and c.drag.type == "free" and c.drag.release == "trigger")
	main.on_drag_release(c)
	check("A quick trigger tap only selects (no move, no undo step)", box.node.position.is_equal_approx(Vector3(0, half_y(box), -1.0)) and main.history.size() == hist0 and main.selected == box)
	main.on_trigger_down(c, {"trigger": true})
	c.drag.t0 -= 1.0
	c.o = Vector3(-0.52, 1.8, -1.0)         # lift the hand 30 cm and move it 52 cm left (clear floor)
	main.update_free(c, c.drag)
	check("Lifted clear of the floor: carried freely, not snapped", not c.drag.snapped and box.node.position.y > 0.3, str(box.node.position))
	c.node.rotate_object_local(Vector3.BACK, deg_to_rad(40))   # twist the wrist 40°
	main.update_free(c, c.drag)
	check("Twisting the wrist turns it (free: follows the hand)", absf(rad_to_deg(main.yaw_of_quat(box.node.quaternion)) - 40.0) < 1.0, str(rad_to_deg(main.yaw_of_quat(box.node.quaternion))))
	check("Carrying keeps it upright and the same size", absf(box.node.quaternion.get_euler().x) < 0.001 and box.dims == dims_before)
	c.o = Vector3(-0.52, 1.51, -1.0)        # lower it to the floor
	main.update_free(c, c.drag)
	check("Touching the floor snaps it to the grid on top of it", c.drag.snapped and absf(box.node.position.y - half_y(box)) < 0.002 and is_equal_approx(box.node.position.x, -0.5), str(box.node.position))
	check("...and squares the turn to 15° steps", absf(rad_to_deg(main.yaw_of_quat(box.node.quaternion)) - 45.0) < 0.01, str(rad_to_deg(main.yaw_of_quat(box.node.quaternion))))
	main.on_drag_release(c)
	check("Releasing keeps it where it snapped", box.node.position.is_equal_approx(Vector3(-0.5, half_y(box), -1.0)))
	main.undo()
	check("Undo puts a carried object back", box.node.position.is_equal_approx(Vector3(0, half_y(box), -1.0)), str(box.node.position))
	c.node.transform = Transform3D.IDENTITY
	c.shape_hit = null
	box.node.quaternion = Quaternion(Vector3.UP, -PI / 4)

	# Reset size (Y / B menu).
	main.select(box)
	main.scale_shape(box, main.SCALE_STEP)
	main.scale_shape(box, main.SCALE_STEP)
	c.shape_hit = {"shape": box, "point": box.node.position, "normal": Vector3.UP, "dist": 1.0}
	main.open_tools(c)
	check("Y / B menu on a shape offers Reset size", main.ctx.item("reset") != null)
	main.run_tool("reset")
	check("Reset size puts it back to its original size, still on the floor", box.dims == box.orig_dims and absf(box.dims.x - 0.3) < 0.0005 and absf(box.node.position.y - 0.15) < 0.002, str(box.dims))
	c.shape_hit = null

	# Stick while holding: right = turn clockwise smoothly, forward = push away.
	c.drag = null
	c.node.transform = Transform3D.IDENTITY
	c.o = Vector3(0, 1.2, 0)
	c.d = (Vector3(0, 0.6, -1.0) - c.o).normalized()
	var yaw_s: float = main.yaw_of_quat(box.node.quaternion)
	main.start_free(c, box, true, box.node.position)
	var d0: float = c.drag.dist
	main.stick_held(c, 1.0, 0.0, 0.25)
	check("Stick right while holding turns it clockwise, smoothly (30° in ¼ s)", absf(c.drag.yaw0 - (yaw_s - deg_to_rad(30))) < 0.001, str(rad_to_deg(c.drag.yaw0 - yaw_s)))
	main.stick_held(c, 0.0, 1.0, 0.2)
	check("Stick forward pushes it away (30 cm in 0.2 s)", absf(c.drag.dist - (d0 + 0.3)) < 0.001, str(c.drag.dist - d0))
	main.stick_held(c, 0.0, -0.3, 0.5)
	check("Light pull back is slow, for fine control", c.drag.dist < d0 + 0.3 and c.drag.dist > d0 + 0.28, str(c.drag.dist - d0))
	main.on_drag_release(c)
	main.undo()
	box.node.quaternion = Quaternion(Vector3.UP, -PI / 4)

	# Clipboard (Y / B menu).
	main.select(box)
	main.copy_selected(false)
	main.paste_at(Vector3(1.0, 0, 1.0))
	check("Copy + paste makes a 5th shape", main.shapes.size() == 5)
	var cq = main.ctrls[1]
	cq.shape_hit = {"shape": main.shapes[4], "point": main.shapes[4].node.position, "normal": Vector3.UP, "dist": 1.0}
	main.open_tools(cq)
	check("X / A on a shape: 12 buttons incl. Cut, Pin, Hide, Rename, Save object, Undo, Redo (no Bigger / Smaller)", main.ctx.is_open and main.ctx.items.size() == 12 and main.ctx.item("saveobj") != null and main.ctx.item("redo") != null and main.ctx.item("hide") != null and main.ctx.item("cut") != null and main.ctx.item("pin") != null and main.ctx.item("rename") != null and main.ctx.item("bigger") == null and main.ctx.item("undo") != null, str(main.ctx.items.size()))
	check("...20 cm in front of that controller", main.ctx_attach == cq and absf(main.ctx.global_position.distance_to(cq.node.global_position) - 0.2) < 0.01, str(main.ctx.global_position))
	main.run_tool("delete")
	check("Delete removes it; the palette stays open (tap mode)", main.shapes.size() == 4 and main.ctx.is_open)
	cq.shape_hit = null
	main.open_tools(cq)
	check("X / A on empty space: Paste, Next clip, Undo, Redo", main.ctx.items.size() == 4 and main.ctx.item("paste") != null and main.ctx.item("redo") != null)
	main.run_tool("undo")
	check("Undo brings it back", main.shapes.size() == 5)
	var victim = main.shapes[4]
	cq.shape_hit = {"shape": victim, "point": victim.node.position, "normal": Vector3.UP, "dist": 1.0}
	main.open_tools(cq)
	main.run_tool("cut")
	check("Cut removes it and puts it on the clipboard", main.shapes.size() == 4 and main.clipboard[0].name == victim.name)
	cq.shape_hit = null
	cq.target = {"point": Vector3(2, 0, 2), "normal": Vector3.UP, "dist": 1.0, "kind": "surface"}
	main.open_tools(cq)
	main.run_tool("paste")
	check("Paste puts it where you pointed", main.shapes.size() == 5 and Vector2(main.shapes[4].node.position.x, main.shapes[4].node.position.z).is_equal_approx(Vector2(2, 2)))
	cq.target = null
	cq.shape_hit = {"shape": main.shapes[4], "point": main.shapes[4].node.position, "normal": Vector3.UP, "dist": 1.0}
	main.open_tools(cq)
	main.run_tool("duplicate")
	check("Duplicate makes a copy", main.shapes.size() == 6)
	main.undo()
	cq.shape_hit = null

	# v0.53a: no pop-up menus on the buttons. X / A = Undo (hold = Redo), Y / B = call the tool chest, stick click = bare hands.
	main.close_tools()
	var cu = main.ctrls[0]
	cu.drag = null
	cu.shape_hit = null
	cu.ui = null
	var nu0: int = main.shapes.size()
	main.on_button("box")
	main.face_button(cu, "low", true, false, 10.0)
	main.face_button(cu, "low", false, true, 10.1)
	check("v0.53a: tap X = Undo (no clipboard menu)", main.shapes.size() == nu0 and not main.ctx.is_open)
	var cr54 = main.ctrls[1] if main.ctrls[1].hand == "right" else main.ctrls[0]
	cr54.drag = null
	cr54.shape_hit = null
	cr54.ui = null
	main.face_button(cr54, "low", true, false, 11.0)
	main.face_button(cr54, "low", false, true, 11.05)
	check("0.54.1: A (right hand) = Redo", main.shapes.size() == nu0 + 1 and not main.ctx.is_open, str(main.shapes.size() - nu0))
	main.face_button(cu, "low", true, false, 11.1)
	main.face_button(cu, "low", false, true, 11.9)
	check("0.54.1: holding X is still Undo, not Redo", main.shapes.size() == nu0, str(main.shapes.size() - nu0))
	main.redo()
	main.undo()
	main.chest.root.position = Vector3(50, 0, 50)
	main.face_button(cu, "high", true, false, 12.0)
	main.face_button(cu, "high", false, true, 12.1)
	var hd0: Vector3 = main.content.to_local(main.camera.global_position)
	var cd0: float = Vector2(main.chest.root.position.x - hd0.x, main.chest.root.position.z - hd0.z).length()
	check("v0.53a: Y calls the tool chest over (in front of you, on the floor); no objects menu", not main.tray.is_open and main.chest.root.visible and cd0 < 1.2 and is_zero_approx(main.chest.root.position.y), str(main.chest.root.position))
	var to_me: Vector3 = hd0 - main.chest.root.position
	to_me.y = 0.0
	var cfront: Vector3 = main.chest.root.transform.basis.z
	cfront.y = 0.0
	check("0.53.1: the chest's drawers (its +Z front) face you when it's called over, not away", to_me.length() > 0.01 and cfront.normalized().dot(to_me.normalized()) > 0.95, str(cfront.normalized().dot(to_me.normalized())))
	# 0.54.2: after Fix floor shifts the floor, the chest's castors stand on the same floor objects land on.
	var fo0: float = main.floor_offset
	main.floor_offset = fo0 + 0.2
	main.origin.position.y = main.floor_offset
	main.chest.summon()
	var c542: Vector3 = main.chest.root.position
	var fy_c: float = main.floor_y_at(c542.x, c542.z)
	main.chest.root.position.y = 0.0
	main.chest.update(0.016)
	var fy_u: float = main.chest.root.position.y
	check("0.54.2: Fix floor moved the floor 20 cm: the chest's castors stand on that floor (called over and every frame), not content y = 0", absf(c542.y - fy_c) < 0.001 and absf(fy_c) > 0.15 and absf(fy_u - fy_c) < 0.001, "%.3f %.3f %.3f" % [c542.y, fy_c, fy_u])
	main.floor_offset = fo0
	main.origin.position.y = fo0
	main.chest.stick_to_floor()
	var nb := {"high": false, "low": false, "trigger": false, "grip": false, "stick": false, "menu": false, "sx": 0.0, "sy": 0.0}
	var press := func(k: String) -> void:
		var b2: Dictionary = nb.duplicate()
		b2[k] = true
		main.process_input(cu, b2)
		main.process_input(cu, nb.duplicate())
	cu.btn = nb.duplicate()
	main.set_tool("circle")
	press.call("stick")
	check("v0.53a: stick click opens no menu; it ends a pointer mode (back to bare hands)", not main.menu.is_open and main.mode == "select")
	press.call("menu")
	check("Left ≡: settings menu (24 buttons: Jack in, Undo, Redo, Grid, Snap angle, Reset position, Show hidden + the old 17)", main.menu.is_open and main.menu_kind == "settings" and main.menu.items.size() == 24 and main.menu.item("jackin") != null and main.menu.item("redo") != null and main.menu.item("fixfloor") != null and main.menu.item("grid") != null and main.menu.item("occlude") == null and main.menu.item("copy") == null, str(main.menu.items.size()))
	check("...the toggle reads Jack in", main.button_text("jackin") == "Jack in")
	main.steam_frame = true      # 0.57: what the Steam Frame build does differently
	var fr_ids: Array = main.menu_items().map(func(i): return i.id)
	check("0.57 Steam Frame: settings leave out Scan room and Room lines (no room scan there), nothing else", fr_ids.size() == 22 and not ("scan" in fr_ids) and not ("roomvis" in fr_ids) and "jackin" in fr_ids, str(fr_ids))
	check("...and it tells the phone it's a Steam Frame", main.share.handle("GET", "/fs/hello", {}, {}, "")[1].name == "Steam Frame")
	main.steam_frame = false
	check("...while the Quest build still says Quest headset", main.share.handle("GET", "/fs/hello", {}, {}, "")[1].name == "Quest headset")
	main.on_button("jackin")
	check("v0.53a Jack in: black background behind the wireframes, button reads To the real", main.jacked and main.world_env.background_color == Color(0, 0, 0, 1) and main.button_text("jackin") == "To the real")
	main.on_button("jackin")
	check("...To the real: passthrough background back (clear)", not main.jacked and main.world_env.background_color.a == 0.0 and main.button_text("jackin") == "Jack in")
	press.call("menu")
	check("≡ again closes it", not main.menu.is_open)
	cu.btn = {}

	# Pin (Y / B menu); a pinned shape can't be grabbed, resized or dropped.
	var cp = main.ctrls[1]
	cp.o = Vector3(0, 1.2, 0)
	cp.d = (box.node.position - cp.o).normalized()
	cp.shape_hit = {"shape": box, "point": box.node.position, "normal": Vector3.UP, "dist": 1.0}
	main.open_tools(cp)
	check("Y / B menu offers Pin", main.ctx.item("pin") != null and main.ctx.item("pin").label == "Pin")
	main.run_tool("pin")
	main.select(box)
	check("Pin pins it (no resize cubes)", box.pinned and box.handles.size() == 0)
	var pos_pinned: Vector3 = box.node.position
	main.on_grip_down(cp, {"grip": true})
	check("A pinned shape can't be slid", cp.drag == null and box.node.position == pos_pinned, main.status)
	main.on_trigger_down(cp, {"trigger": true})
	check("...or picked up", cp.drag == null)
	check("Pinned flag is saved", main.room_data().shapes[0].pinned == true)
	var nsh: int = main.shapes.size()
	main.open_tools(cp)
	check("Pinned: Cut, Copy, Delete and Duplicate are greyed out", not main.ctx.item("cut").enabled and not main.ctx.item("copy").enabled and not main.ctx.item("delete").enabled and not main.ctx.item("duplicate").enabled)
	var nclip: int = main.clipboard.size()
	for tid in ["delete", "cut", "copy", "duplicate"]:
		main.ctx.target = box
		main.run_tool(tid)
	check("...and refuse anyway: not deleted, cut, copied or duplicated", box in main.shapes and main.shapes.size() == nsh and main.clipboard.size() == nclip)
	main.close_tools()
	main.select(box)
	main.copy_selected(true)
	check("...cut via the selection refuses too", box in main.shapes and main.clipboard.size() == nclip)
	main.on_button("clear")
	check("Clear all leaves pinned objects", box in main.shapes)
	main.undo()
	main.open_tools(cp)
	check("...and the menu now says Unpin", main.ctx.item("pin").label == "Unpin")
	main.run_tool("pin")
	main.on_grip_down(cp, {"grip": true})
	check("Unpin makes it grabbable again", not box.pinned and cp.drag != null and cp.drag.type == "move")
	main.on_trigger_down(cp, {"grip": true, "trigger": true})
	check("Grip + trigger lifts it", cp.drag != null and cp.drag.type == "free", str(cp.drag.type if cp.drag else null))
	main.on_drag_release(cp)
	box.node.position = pos_pinned
	box.node.quaternion = Quaternion(Vector3.UP, -PI / 4)
	main.refresh_shape(box)

	# Resize cubes live in the Scale tool only, and never fire while grabbing (the accidental-scaling bug).
	main.select(box)
	check("Rotate/Move shows no resize cubes (scaling lives in the Scale tool)", box.handles.size() == 0)
	main.set_tool("scale")
	main.select(box)
	check("Scale tool shows the resize cubes", box.handles.size() > 0)
	var dims0: Dictionary = box.dims.duplicate()
	cp.handle_hit = box.handles[0]
	main.on_trigger_down(cp, {"trigger": true, "grip": true})
	check("Trigger on a resize cube while gripping doesn't start a resize", cp.drag == null or cp.drag.type != "handle")
	cp.drag = null
	main.on_trigger_down(cp, {"trigger": true})
	check("Trigger alone on a resize cube resizes (Scale tool)", cp.drag != null and cp.drag.type == "handle")
	main.on_grip_down(cp, {"grip": true, "trigger": true})
	check("Grip during a resize switches to sliding, size unchanged", cp.drag != null and cp.drag.type == "move" and box.dims == dims0, str(box.dims))
	main.on_drag_release(cp)
	cp.handle_hit = null
	cp.shape_hit = null
	box.node.position = pos_pinned
	main.set_tool("select")

	# Stacking: drop a box on top of another.
	main.select(box)
	var top = main.make_shape("box", {"x": 0.1, "y": 0.1, "z": 0.1}, box.node.position + Vector3(0, 1.0, 0))
	main.settle(top)
	check("Dropped shape lands on the shape below", absf(top.node.position.y - (box.dims.y + 0.05)) < 0.003, str(top.node.position))

	# Tape + circle.
	main.on_button("tape")
	main.add_pending_point(Vector3(0, 0, 0))
	main.add_pending_point(Vector3(3, 4, 0))
	check("Tape measures 5 m", main.measures.size() == 1 and main.measure_lines(main.measures[0])[0].ends_with("5.000 m"), str(main.measure_lines(main.measures[0])))
	main.on_button("circle")
	main.add_pending_point(Vector3(1, 1, 0))
	main.add_pending_point(Vector3(-1, 1, 0))
	main.add_pending_point(Vector3(0, 1, 1))
	check("Circle 3-pt radius 1 m", main.measures.size() == 2 and absf(main.measures[1].r - 1.0) < 0.001)
	main.on_button("rect")
	for q in [Vector3(0, 0, 0), Vector3(2, 0, 0), Vector3(1.5, 0, 1)]:
		main.add_pending_point(q)
	check("Rect 3-pt: 2 m × 1 m = 2 m²", main.measures.size() == 3 and absf(main.measures[2].w - 2.0) < 0.001 and absf(main.measures[2].dp - 1.0) < 0.001, str(main.measure_lines(main.measures[-1])))
	main.on_button("height")
	main.add_pending_point(Vector3(0.3, 1.5, 0.2))
	check("Height: 1.5 m above the floor", main.measures.size() == 4 and main.measure_lines(main.measures[3])[0].ends_with("1.500 m"), str(main.measure_lines(main.measures[-1])))
	main.on_button("angle")
	for q in [Vector3(1, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 1)]:
		main.add_pending_point(q)
	check("Angle 3-pt: 90°", main.measures.size() == 5 and main.measure_lines(main.measures[4])[0].ends_with("90.0°"), str(main.measure_lines(main.measures[-1])))
	main.on_button("path")
	for q in [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1)]:
		main.add_pending_point(q)
	check("Path keeps going until you tap the last point again", main.measures.size() == 5 and main.pending.size() == 3)
	main.add_pending_point(Vector3(1, 0, 1))
	check("Path: 2 m over 2 segments", main.measures.size() == 6 and absf(main.path_len(main.measures[5].points) - 2.0) < 0.001)
	main.on_button("area")
	for q in [Vector3(0, 0, 0), Vector3(2, 0, 0), Vector3(2, 0, 1.5), Vector3(0, 0, 1.5)]:
		main.add_pending_point(q)
	main.add_pending_point(Vector3(0.005, 0, 0))     # tap the first point again
	check("Area: closing the outline gives 3 m²", main.measures.size() == 7 and absf(main.poly_area(main.measures[6].points) - 3.0) < 0.001, str(main.measures.size()))
	main.set_tool("select")
	main.on_button("units")
	check("Units toggle to inches", main.L(1.0) == "3 ft 3.4 in", main.L(1.0))
	main.on_button("units")

	# Menu builds (main page + rooms page).
	main.open_menu(main.ctrls[0], true)
	main.close_menu()
	main.open_menu(main.ctrls[0], true)
	main.on_button("rooms")
	main.rebuild_menu()
	check("Rooms page lists the current room", main.menu.item("room:" + main.room.id) != null)
	main.on_button("back")
	main.close_menu()

	# Accuracy test (menu > Accuracy test...).
	main.acc_trials.clear()
	main.open_menu(main.ctrls[0], true)
	main.on_button("accuracy")
	main.rebuild_menu()
	check("Accuracy test page opens from the menu", main.menu_page == "accuracy" and main.menu.item("acc:a4l") != null and main.menu.item("accu:+10") != null)
	main.on_button("acc:a4l")
	check("Picking A4 starts the test and closes the menu", main.mode == "acctest" and not main.menu.is_open and is_equal_approx(main.acc_ref.mm, 297.0))
	var tnm0: int = main.measures.size()
	main.add_pending_point(Vector3(10, 0.8, 10))
	main.add_pending_point(Vector3(10.299, 0.8, 10))
	check("Trial 1: A4 measured 299 mm = +2.0 mm", main.acc_trials.size() == 1 and is_equal_approx(main.acc_trials[0].error_mm, 2.0), str(main.acc_trials))
	check("...is not saved as a room measurement", main.measures.size() == tnm0)
	main.start_accuracy("a4s")
	main.add_pending_point(Vector3(10, 0.8, 11))
	main.add_pending_point(Vector3(10, 0.8, 11.207))
	var st: Dictionary = main.accuracy_stats()
	check("Stats: 2 trials, avg ±2.5 mm, worst 3.0, bias -0.5", st.n == 2 and is_equal_approx(st.mean_abs_mm, 2.5) and is_equal_approx(st.worst_mm, 3.0) and is_equal_approx(st.bias_mm, -0.5), str(st))
	main.on_button("acc:custom")
	main.on_button("accu:+100")
	main.on_button("accu:-1")
	check("Custom length steps: 1000 +100 -1 = 1099 mm", is_equal_approx(main.acc_ref.mm, 1099.0) and main.mode == "acctest", str(main.acc_ref))
	main.acc_custom_mm = 1000.0
	var ap: String = main.export_accuracy()
	var acsv := FileAccess.get_file_as_string(ap) if ap != "" else ""
	check("Accuracy CSV export: header, 2 trials, summary", acsv.begins_with("time,reference,true_mm") and acsv.contains("A4 sheet, long side") and acsv.contains("\ntrials,mean_abs_error_mm"), ap)
	main.load_accuracy()
	check("Trials survive a restart (accuracy.json)", main.acc_trials.size() == 2)
	main.undo()
	check("Undo removes the last trial", main.acc_trials.size() == 1)
	main.on_button("accclear")
	check("Clear results empties the list", main.acc_trials.is_empty())
	main.set_tool("select")

	# Room info + Fit check against fake Space Setup surfaces.
	var fake := []
	var mk := func(lab: String, pos: Vector3, basis: Basis, size: Vector2, collide: bool):
		var n = main.SceneAnchorScene.instantiate()
		n.label_name = lab
		n.size_2d = size
		n.transform = Transform3D(basis, pos)
		if collide:
			var body := StaticBody3D.new()
			body.collision_layer = main.LAYER_ROOM
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(size.x, size.y, 0.02)
			cs.shape = bs
			body.add_child(cs)
			n.add_child(body)
			if lab == "floor":
				main.ignore_for_fit.call_deferred(body.get_rid())
		main.origin.add_child(n)
		main.register_surface(n)
		fake.append(n)
		return n
	var flo = mk.call("floor", Vector3(20, 0, 0), Basis(Vector3.RIGHT, -PI / 2), Vector2(4, 3), true)
	flo.boundary = PackedVector2Array([Vector2(-2, -1.5), Vector2(2, -1.5), Vector2(2, 1.5), Vector2(-2, 1.5)])
	mk.call("ceiling", Vector3(20, 2.4, 0), Basis(Vector3.RIGHT, PI / 2), Vector2(4, 3), false)
	mk.call("wall face", Vector3(20, 1.2, -1.5), Basis.IDENTITY, Vector2(4, 2.4), true)
	mk.call("wall face", Vector3(20, 1.2, 1.5), Basis(Vector3.UP, PI), Vector2(4, 2.4), false)
	mk.call("wall face", Vector3(18, 1.2, 0), Basis(Vector3.UP, PI / 2), Vector2(3, 2.4), false)
	mk.call("wall face", Vector3(22, 1.2, 0), Basis(Vector3.UP, -PI / 2), Vector2(3, 2.4), false)
	mk.call("door frame", Vector3(18, 1.0, 0), Basis(Vector3.UP, PI / 2), Vector2(0.82, 2.04), false)
	mk.call("table", Vector3(21, 0.75, 0.5), Basis(Vector3.RIGHT, -PI / 2), Vector2(1.2, 0.8), false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var rs: Dictionary = main.room_summary()
	check("Room info: floor 4 × 3 m = 12 m²", is_equal_approx(rs.floor_area_m2, 12.0) and is_equal_approx(rs.floor_w_m, 4.0), str(rs))
	check("Room info: ceiling 2.4 m, volume 28.8 m³", is_equal_approx(rs.ceiling_m, 2.4) and is_equal_approx(rs.volume_m3, 28.8), str(rs))
	check("Room info: 4 walls, perimeter 14 m, 1 door, 1 furniture", rs.walls == 4 and is_equal_approx(rs.perimeter_m, 14.0) and rs.doors == 1 and rs.furniture == 1, str(rs))
	main.open_menu(main.ctrls[0], true)
	main.on_button("roominfo")
	main.rebuild_menu()
	check("Room info page opens from the menu with the floor size", main.menu_page == "roominfo" and main.room_info_lines()[0].begins_with("Floor 4.000 m × 3.000 m"), str(main.room_info_lines()))
	main.on_button("back")
	main.close_menu()
	var at := func(p: Vector3) -> Vector3: return main.content.to_local(p)
	var fa = main.make_shape("box", {"x": 0.5, "y": 0.5, "z": 0.5}, at.call(Vector3(20, 0.25, -1.4)), main.content.quaternion.inverse(), "Fit A")
	var fb = main.make_shape("box", {"x": 0.5, "y": 0.5, "z": 0.5}, at.call(Vector3(20.5, 0.25, -0.5)), main.content.quaternion.inverse(), "Fit B")
	var fc = main.make_shape("box", {"x": 0.5, "y": 0.5, "z": 0.5}, at.call(Vector3(20.8, 0.25, -0.5)), main.content.quaternion.inverse(), "Fit C")
	await get_tree().physics_frame
	await get_tree().physics_frame
	main.set_fit_check(true)
	main.update_fit(0.0, true)
	check("Fit check: box through the wall is flagged", fa.fit_hits == ["wall face"], str(fa.fit_hits))
	check("...turns red and says why on its label", fa.wire_mat.albedo_color == main.C_RED and (fa.label.get_child(3) as Label3D).text.contains("wall face"))
	check("...sitting on the floor doesn't count", not fb.fit_hits.has("floor") and not fa.fit_hits.has("floor"))
	check("Two overlapping boxes flag each other", fb.fit_hits == ["Fit C"] and fc.fit_hits == ["Fit B"], "%s / %s" % [fb.fit_hits, fc.fit_hits])
	fc.node.position = at.call(Vector3(21.0, 0.25, -0.5))
	fa.node.position = at.call(Vector3(20, 0.25, -1.25))
	await get_tree().physics_frame
	main.update_fit(0.0, true)
	check("Boxes touching side by side, and flush against the wall, fit", fb.fit_hits.is_empty() and fc.fit_hits.is_empty() and fa.fit_hits.is_empty(), "%s %s %s" % [fa.fit_hits, fb.fit_hits, fc.fit_hits])
	check("...and go back to their own colour", fa.wire_mat.albedo_color == fa.color)
	fa.node.position = at.call(Vector3(20, 0.25, -1.4))
	await get_tree().physics_frame
	main.update_fit(0.0, true)
	main.on_button("fitcheck")
	check("Fit check off clears the warning", not main.fit_check and fa.fit_hits.is_empty() and fa.wire_mat.albedo_color == fa.color)
	main.on_button("fitcheck")
	var ex2: Dictionary = main.export_all()
	var js = JSON.parse_string(FileAccess.get_file_as_string(ex2.base + ".json"))
	check("JSON export includes the room scan summary", js is Dictionary and js.has("room_scan") and is_equal_approx(js.room_scan.floor_area_m2, 12.0))
	for s in [fa, fb, fc]:
		main.remove_shape(s)
		s.node.queue_free()
	for n in fake:
		n.queue_free()
	main.surfaces.clear()
	main.fit_ignore.clear()

	# Save, new room, reload.
	var first_id: String = main.room.id
	var n_shapes: int = main.shapes.size()
	main.set_pinned(box, true)
	main.save_room_now()
	main.new_room()
	check("New room starts empty", main.shapes.size() == 0 and main.room.id != first_id)
	main.on_button("box")
	main.save_room_now()
	main.load_room(first_id)
	check("Loading the first room brings its shapes back", main.shapes.size() == n_shapes, "%d vs %d" % [main.shapes.size(), n_shapes])
	check("...and its measurements (all 7 kinds)", main.measures.size() == 7, str(main.measures.size()))
	check("...and pinned shapes stay pinned", main.shapes[0].pinned)
	check("Rooms list has 2 rooms", main.list_rooms().size() == 2)

	# Placement: rooms drop where you stand, facing the way you look; recentering re-places them.
	var cam0: Transform3D = main.camera.transform
	main.camera.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(2, 1.6, -1))
	var sf: Transform3D = main.stand_frame()
	check("Stand frame is on the floor under your head", sf.origin.is_equal_approx(Vector3(2, 0, -1)), str(sf.origin))
	check("Stand frame faces the way you look", absf(main.yaw_of_quat(sf.basis.get_rotation_quaternion()) - PI / 2) < 0.001)
	main.camera.transform = Transform3D(Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, -PI / 2 + 0.01), Vector3(2, 1.6, -1))
	check("Looking straight down still keeps your heading", absf(main.yaw_of_quat(main.stand_frame().basis.get_rotation_quaternion()) - PI / 2) < 0.01)
	main.camera.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(2, 1.6, -1))
	var s0 = main.shapes[0]
	var local0: Vector3 = s0.node.position
	main.place_here()
	check("Place here moves the room to where you stand", s0.node.global_position.is_equal_approx(sf * local0), "%s vs %s" % [s0.node.global_position, sf * local0])
	check("...without changing its saved layout", s0.node.position.is_equal_approx(local0))
	main.camera.transform = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-3, 1.6, 4))
	main.save_room_now()
	main.load_room(main.room.id)
	check("Loading a room drops it where you stand", main.content.transform.origin.is_equal_approx(Vector3(-3, 0, 4)) and absf(main.yaw_of_quat(main.content.quaternion) + PI / 2) < 0.001, str(main.content.transform))
	main.camera.transform = cam0
	main.place_here()
	check("Back at the spot you started, facing the same way, it lines up exactly", main.shapes[0].node.global_position.is_equal_approx(local0), str(main.shapes[0].node.global_position))
	# Turn room: fine heading fix after a recenter, around where you stand.
	main.camera.transform = Transform3D(Basis.IDENTITY, Vector3(1, 1.6, 0))
	var before: Vector3 = main.shapes[0].node.global_position
	main.on_button("turnl5")
	main.on_button("turnr1")
	check("Turn room 5° left then 1° right = 4° left", absf(main.yaw_of_quat(main.content.quaternion) - deg_to_rad(4)) < 0.0001, str(rad_to_deg(main.yaw_of_quat(main.content.quaternion))))
	var pivot := Vector3(1, 0, 0)
	var expect: Vector3 = pivot + (before - pivot).rotated(Vector3.UP, deg_to_rad(4))
	check("...turned around where you stand", main.shapes[0].node.global_position.is_equal_approx(expect), "%s vs %s" % [main.shapes[0].node.global_position, expect])
	check("...without changing the saved layout", main.shapes[0].node.position.is_equal_approx(local0))
	main.camera.transform = cam0
	main.place_here()
	main.open_menu(main.ctrls[0], true)
	main.on_button("rooms")
	main.rebuild_menu()
	check("Rooms page has Place room here", main.menu.item("placehere") != null)
	main.on_button("back")
	main.close_menu()

	# v0.49: line snapping follows Tools > Snap angle (was always 45°).
	var sa0: float = main.snap_angle
	main.snap_angle = 15.0
	var sn15: Vector3 = main.snap45(Vector3.ZERO, Vector3(1.0, 0.0, 0.3), true)
	check("v0.49: Snap angle 15°: a line at 16.7° snaps to 15° (not 0° / 45°)", absf(rad_to_deg(atan2(sn15.z, sn15.x)) - 15.0) < 0.01, str(rad_to_deg(atan2(sn15.z, sn15.x))))
	main.snap_angle = 0.0
	var sn0: Vector3 = main.snap45(Vector3.ZERO, Vector3(1.0, 0.0, 0.3), true)
	check("v0.49: Snap angle off: lines keep any angle", sn0.is_equal_approx(Vector3(1.0, 0.0, 0.3)))
	main.snap_angle = sa0
	# Player move (v0.46 swap): left stick forward/back + turn; right stick up/down + sideways. Reset position.
	main.set_tool("playermove")
	var home: Transform3D = main.content.transform
	var pl = main.ctrls[0]
	pl.drag = null
	main.player_move(pl, {"sx": 0.0, "sy": 1.0}, 0.5)
	var moved: Vector3 = main.content.transform.origin - home.origin
	check("Player move: left stick forward walks you (75 cm in ½ s at full tilt)", absf(moved.length() - 0.75) < 0.01 and absf(moved.y) < 0.001, str(moved))
	var yaw0: float = main.yaw_of_quat(main.content.quaternion)
	main.player_move(pl, {"sx": 1.0, "sy": 0.0}, 0.25)
	check("Left stick left/right turns you smoothly (15° in ¼ s at full tilt, no snap)", absf(absf(rad_to_deg(main.yaw_of_quat(main.content.quaternion) - yaw0)) - 15.0) < 0.01, str(rad_to_deg(main.yaw_of_quat(main.content.quaternion))))
	var pr = main.ctrls[1]
	pr.drag = null
	var o0: Vector3 = main.content.transform.origin
	var q0: Quaternion = main.content.quaternion
	main.player_move(pr, {"sx": 1.0, "sy": 0.0}, 0.5)
	var side: Vector3 = main.content.transform.origin - o0
	check("Right stick left/right slides you sideways (75 cm, no turn, no lift)", absf(side.length() - 0.75) < 0.01 and absf(side.y) < 0.001 and main.content.quaternion.is_equal_approx(q0), str(side))
	main.player_move(pr, {"sx": 0.0, "sy": 0.5}, 0.1)
	var y1: float = main.content.transform.origin.y
	check("Right stick up raises you smoothly (the room goes down a little)", y1 < home.origin.y and y1 > home.origin.y - 0.1, str(y1))
	# v0.46: the floor goes with the room. Lifted 1 m: a box dropped in the room lands on the room's floor, not the real one.
	main.player_move(pr, {"sx": 0.0, "sy": 1.0}, 1.0 / main.PLAYER_LIFT_SPEED)
	var fl46 = main.make_shape("box", {"x": 0.3, "y": 0.3, "z": 0.3}, Vector3(37.3, 1.0, 41.3))
	main.settle(fl46)
	check("Player move lifted: the floor moves with the room (dropped box lands on y = 0 of the room)", absf(fl46.node.position.y - 0.15) < 0.005, str(fl46.node.position.y))
	main.remove_shape(fl46)
	main.player_move(pr, {"sx": 0.0, "sy": -1.0}, 1.0 / main.PLAYER_LIFT_SPEED)
	main.player_move(pr, {"sx": 0.0, "sy": -1.0}, 1.0)
	check("Right stick down lowers you", main.content.transform.origin.y > y1 + 0.5, str(main.content.transform.origin.y))
	main.on_button("resetpos")
	check("Reset position puts the room back where it really is", main.content.transform.is_equal_approx(home))
	main.set_tool("select")

	# Edit: point at a face, trigger, pull it along its axis.
	main.set_tool("edit")
	var eb = main.make_shape("box", {"x": 0.4, "y": 0.3, "z": 0.2}, Vector3(5, 0.15, 5))
	var ce = main.ctrls[1]
	ce.ui = null
	ce.drag = null
	ce.handle_hit = null
	ce.o = Vector3(5.6, 0.15, 5.0)
	ce.d = Vector3.LEFT
	ce.shape_hit = {"shape": eb, "point": Vector3(5.2, 0.15, 5.0), "normal": Vector3.RIGHT, "dist": 0.4}
	main.on_trigger_down(ce, {"trigger": true})
	check("Edit: trigger on a face grabs that face", ce.drag != null and ce.drag.type == "edit" and ce.drag.key == "x", str(ce.drag))
	ce.o = Vector3(5.3, 1.0, 5.0)
	ce.d = Vector3.DOWN
	main.update_edit(ce, ce.drag)
	check("...and outlines it in yellow", main.edit_hl.visible)
	check("Pulling the +X face 10 cm: 50 cm long, the -X face stays put", absf(eb.dims.x - 0.5) < 0.001 and absf(eb.node.position.x - 0.25 - 4.8) < 0.001, "%s %s" % [eb.dims, eb.node.position])
	check("...other sides unchanged", is_equal_approx(eb.dims.y, 0.3) and is_equal_approx(eb.dims.z, 0.2))
	main.on_drag_release(ce)
	ce.shape_hit = null
	main.undo()
	check("Undo puts the face back", absf(eb.dims.x - 0.4) < 0.001)
	main.remove_shape(eb)
	eb.node.queue_free()

	# Box: tip on one corner, pull to the opposite corner.
	main.set_tool("boxmake")
	var cb = main.ctrls[1]
	cb.ui = null
	cb.shape_hit = null
	cb.drag = null
	var nb0: int = main.shapes.size()
	cb.o = Vector3(6, 0, 6)
	main.on_trigger_down(cb, {"trigger": true})
	cb.o = Vector3(6.6, 0.4, 6.3)
	main.tip_up(cb)
	var bx = main.shapes[-1]
	check("Box: corner to corner makes a 60 × 40 × 30 cm box on the floor", main.shapes.size() == nb0 + 1 and is_equal_approx(bx.dims.x, 0.6) and is_equal_approx(bx.dims.y, 0.4) and is_equal_approx(bx.dims.z, 0.3) and absf(bx.node.position.y - 0.2) < 0.001, str(bx.dims))
	cb.o = Vector3(7, 0, 7)
	main.on_trigger_down(cb, {"trigger": true})
	main.tip_up(cb)
	check("A quick click starts click-move-click", main.draft.get("click", false))
	cb.o = Vector3(7.5, 0.5, 7.5)
	main.on_trigger_down(cb, {"trigger": true})
	check("...the second click finishes it", main.shapes.size() == nb0 + 2 and main.draft.is_empty())

	# Trace: an L-shaped outline, then the height.
	main.set_tool("trace")
	var ntr: int = main.shapes.size()
	cb.d = Vector3.DOWN          # v0.35: the trace point is 1 m out along the controller, pinned to the floor
	for q in [Vector3(8, 1.2, 8), Vector3(9, 1.5, 8), Vector3(9, 0.3, 8.5), Vector3(8.5, 1.0, 8.5), Vector3(8.5, 1.1, 9), Vector3(8, 1.3, 9)]:
		cb.o = q
		main.on_trigger_down(cb, {"trigger": true})
		main.tip_up(cb)
	check("v0.35 Trace: corners are pinned to the floor wherever the hand is", main.draft.pts.all(func(q): return absf(q.y) < 0.001), str(main.draft.pts))
	cb.o = Vector3(8.08, 1.4, 8.06)
	main.on_trigger_down(cb, {"trigger": true})
	check("Trace: clicking near the first corner closes the outline", main.draft.get("phase", "") == "height")
	cb.o = Vector3(8.5, 2.5, 10.0)
	cb.d = Vector3(0, 0, -1)
	check("Trace height follows the lifted controller (v0.22 style)", absf(main.trace_top_y(cb) - 2.5) < 0.001, str(main.trace_top_y(cb)))
	cb.o = Vector3(8.5, 0.8, 10.0)
	main.on_trigger_down(cb, {"trigger": true})
	var trc = main.shapes[-1]
	check("...a click sets the height: L-shaped trace 1 × 0.8 × 1 m", main.shapes.size() == ntr + 1 and is_equal_approx(trc.dims.x, 1.0) and is_equal_approx(trc.dims.y, 0.8) and is_equal_approx(trc.dims.z, 1.0), str(trc.dims))
	check("Its volume is the L (0.6 m³), not its box (0.8 m³)", absf(main.shape_volume(trc) - 0.6) < 0.001, str(main.shape_volume(trc)))
	check("...and the pointer hits its real shape", trc.col.shape is ConvexPolygonShape3D)
	check("v0.41: Trace turns itself off after one shape (back to Rotate/Move)", main.mode == "select", main.mode)
	main.set_tool("trace")
	cb.d = Vector3.DOWN
	cb.o = Vector3(12, 1, 12)
	main.on_trigger_down(cb, {"trigger": true})
	cb.stroke_t0 -= 1.0
	for i in 10:
		cb.o = Vector3(12 + 0.04 * i, 1, 12)
		main.tip_hold(cb)
	check("Holding trigger draws freehand (a point every 3 cm)", main.draft.pts.size() >= 9, str(main.draft.pts.size()))
	main.tip_grip(cb)
	check("Grip undoes the last point", main.draft.pts.size() >= 8)
	main.set_tool("select")
	cb.d = Vector3(0, 0, -1)

	# Trace / Box toggle in the objects menu > Free draw tiles: tap again to turn it off.
	main.set_tool("select")
	main.tray_cat = main.TRACE_CAT
	main.open_tray(main.ctrls[0])
	main.grab_from_tray(main.ctrls[0], "side:trace", "trigger")
	check("Free draw > Trace tile turns Trace on", main.mode == "trace")
	main.open_tray(main.ctrls[0])
	check("...its tile says Trace: ON", main.tray.item("side:trace").label == "Trace: ON")
	main.run_side(main.ctrls[0], "side:trace")
	check("...tap it again: Trace off, back to Rotate/Move", main.mode == "select" and main.tray.item("side:trace").label == "Trace")
	main.tray_cat = main.FREE_CAT
	main.run_side(main.ctrls[0], "side:box")
	main.open_tray(main.ctrls[0])
	main.run_side(main.ctrls[0], "side:box")
	check("Box toggles off the same way", main.mode == "select")
	main.close_tray()
	main.tray_cat = ""

	# Two-hand resize: carry with one hand, grab it with the other (trigger), pull apart: it stretches along that axis.
	main.set_tool("select")
	var th = main.make_shape("box", {"x": 1.0, "y": 0.5, "z": 0.5}, Vector3(40, 0.25, 40))
	var h1 = main.ctrls[0]
	var h2 = main.ctrls[1]
	for hc in [h1, h2]:
		hc.drag = null
		hc.ui = null
		hc.shape_hit = null
	h1.o = Vector3(39.6, 0.3, 40)
	h1.d = Vector3.RIGHT
	main.start_free(h1, th, true)
	h2.o = Vector3(40.4, 0.3, 40)
	h2.d = Vector3.LEFT
	main.on_trigger_down(h2, {"trigger": true})
	check("Second hand on the carried object starts a two-hand resize", h2.drag != null and h2.drag.type == "two" and h2.drag.key == "x")
	h2.o = Vector3(40.6, 0.3, 40)
	main.update_two_hand(h2, h2.drag)
	check("...pulling apart scales the whole thing evenly, proportions locked (0.8 -> 1.0 m apart: x1.25)", absf(th.dims.x - 1.25) < 0.001 and absf(th.dims.z - 0.625) < 0.001 and absf(th.dims.y - 0.625) < 0.001, str(th.dims))
	main.on_drag_release(h2)
	check("...let go: the size locks in", h2.drag == null and absf(th.dims.x - 1.25) < 0.001)
	main.on_drag_release(h1)
	main.undo()
	check("...one undo puts the size back", absf(th.dims.x - 1.0) < 0.001, str(th.dims))
	# X / A with your hand inside an object picks that object, not what the ray points at.
	var far = main.make_shape("box", {"x": 0.5, "y": 0.5, "z": 0.5}, Vector3(45, 0.25, 40))
	h1.o = Vector3(40.1, 0.3, 40)
	h1.shape_hit = {"shape": far, "point": far.node.position, "normal": Vector3.UP, "dist": 5.0}
	main.open_tools(h1)
	check("X / A with your hand inside an object targets that object", main.ctx.target == th)
	main.close_tools()
	h1.shape_hit = null
	for sx in [th, far]:
		main.remove_shape(sx)

	# Occlusion: every object has an invisible depth body slightly inside its lines; wires draw after it.
	var ob = main.make_shape("box", {"x": 1.0, "y": 0.5, "z": 0.5}, Vector3(50, 0.25, 50))
	check("Occlusion: a plain box gets a depth-only body 4 mm inside its lines", ob.occ != null and ob.occ.mesh != null and ob.occ.visible and absf(ob.occ.mesh.get_aabb().size.x - 0.992) < 0.0005, str(ob.occ.mesh.get_aabb().size if ob.occ.mesh else null))
	check("...drawn before the wireframes (they're hidden behind it)", ob.occ.material_override.render_priority < ob.wire_mat.render_priority and ob.wire_mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
	var labels2: Array = main.PALETTE.map(func(p): return p.label)
	var cpi = main.PALETTE[labels2.find("20ft container")]
	var occ_c = main.make_shape("box", cpi.dims, Vector3(60, cpi.dims.y / 2.0, 60), Quaternion.IDENTITY, "C", cpi.outline)
	check("...a walk-in container's body is its walls (you still see inside through the open doors)", occ_c.occ.mesh != null and occ_c.occ.mesh.get_faces().size() >= 6 * 36)
	var vpi = main.PALETTE[labels2.find("Farizon F3E tray")]
	var occ_v = main.make_shape("box", vpi.dims, Vector3(70, vpi.dims.y / 2.0, 70), Quaternion.IDENTITY, "V", vpi.outline)
	check("...a trayback's body is its cab and tray", occ_v.occ.mesh != null and occ_v.occ.mesh.get_aabb().size.y > 1.7)
	check("v0.41: occlusion is always on", main.occlusion and ob.occ.visible)
	var v41_y0: float = main.origin.position.y
	main.fix_floor()
	check("v0.41: Fix floor runs without a crash (no tracked controller in the test = nothing moves)", is_equal_approx(main.origin.position.y, v41_y0) or main.ctrls.any(func(cc): return cc.node.get_is_active()))
	for sx in [ob, occ_c, occ_v]:
		main.remove_shape(sx)

	# Line of sight: the pointer stops at the first thing you can see. V7E open cargo: open rear and side-door openings.
	var vo = main.PALETTE[labels2.find("Farizon V7E open cargo")]
	var P := Vector3(90, vo.dims.y / 2.0, 90)
	var vv = main.make_shape("box", vo.dims, P, Quaternion.IDENTITY, "VO", vo.outline)
	var cin = main.make_shape("box", {"x": 0.3, "y": 0.3, "z": 0.3}, Vector3(P.x - 1.2, 0.66, P.z), Quaternion.IDENTITY, "In rear")
	var cdoor = main.make_shape("box", {"x": 0.3, "y": 0.3, "z": 0.3}, Vector3(P.x - 0.28, 0.66, P.z), Quaternion.IDENTITY, "In door")
	var Q := Vector3(90, 1.0, 100)
	var vcl = main.make_shape("box", {"x": 5.0, "y": 2.0, "z": 1.8}, Q, Quaternion.IDENTITY, "VC")
	var cbeh = main.make_shape("box", {"x": 0.3, "y": 0.3, "z": 0.3}, Vector3(Q.x - 1.2, 0.66, Q.z), Quaternion.IDENTITY, "In closed")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var los := func(a: Vector3, b: Vector3):
		var h: Dictionary = main._ray(space, main.content.to_global(a), main.content.to_global(b), main.LAYER_SHAPE | main.LAYER_SIGHT)
		return h.collider.get_meta("shape") if not h.is_empty() else null
	check("V7E open cargo: you can point in through the open rear", los.call(Vector3(P.x - 6, 0.66, P.z), Vector3(P.x + 6, 0.66, P.z)) == cin)
	check("...and through the sliding-door opening", los.call(Vector3(P.x - 0.28, 0.66, P.z - 4), Vector3(P.x - 0.28, 0.66, P.z + 4)) == cdoor)
	check("...but not through its solid side behind the door", los.call(Vector3(P.x - 1.8, 0.66, P.z - 4), Vector3(P.x - 1.8, 0.66, P.z + 4)) == vv)
	check("A closed van blocks the pointer: you can't pick what's inside through it", los.call(Vector3(Q.x - 6, 0.66, Q.z), Vector3(Q.x + 6, 0.66, Q.z)) == vcl)
	main.set_pinned(vcl, true)
	check("...even when the van is pinned", los.call(Vector3(Q.x - 6, 0.66, Q.z), Vector3(Q.x + 6, 0.66, Q.z)) == vcl)
	for sx in [vv, cin, cdoor, vcl, cbeh]:
		main.remove_shape(sx)

	# Measuring with the dot 10 cm off the tip (Tape free in 3D; snaps to 45° unless grip is held).
	var mt = main.ctrls[1]
	for hc2 in main.ctrls:
		hc2.drag = null
		hc2.ui = null
		hc2.shape_hit = null
	main.set_tool("tape")
	var ntape0: int = main.measures.size()
	mt.o = Vector3(100, 1.2, 100)
	mt.d = Vector3(0, 0, -1)
	main.on_trigger_down(mt, {"trigger": true})
	check("Tape: the first end is 10 cm off the tip, in mid-air", main.pending.size() == 1 and (main.pending[0] as Vector3).is_equal_approx(Vector3(100, 1.2, 99.9)), str(main.pending))
	mt.o = Vector3(101.02, 1.25, 98.98)
	var sn: Vector3 = main.cursor_point(mt)
	var dv: Vector3 = sn - Vector3(100, 1.2, 99.9)
	check("...the line snaps to the nearest 45°", absf(absf(dv.x) - absf(dv.z)) < 0.001 and absf(dv.y) < 0.001, str(dv))
	var fr: Vector3 = main.cursor_point(mt, true)
	check("...holding grip leaves it free", fr.is_equal_approx(mt.o + mt.d * 0.1))
	main.on_trigger_down(mt, {"trigger": true})
	check("...second trigger makes the tape measurement", main.measures.size() == ntape0 + 1)
	mt.o = Vector3(100, 1.2, 100)
	mt.stroke = false
	main.process_input(mt, {"trigger": true})
	mt.stroke_t0 -= 1.0
	mt.o = Vector3(100, 1.2, 98.0)
	main.process_input(mt, {"trigger": false})
	check("Hold trigger, drag, let go: a tape measurement end to end", main.measures.size() == ntape0 + 2 and absf(main.measures[-1].points[0].distance_to(main.measures[-1].points[1]) - 2.0) < 0.001, str(main.measures[-1].points))
	mt.btn = {}
	# Volume: Area-style outline (snaps to the floor), then trigger at the height.
	main.set_tool("volume")
	var nvs: int = main.shapes.size()
	for q in [Vector3(110, 0.05, 110), Vector3(111, 0.05, 110), Vector3(111, 0.05, 111), Vector3(110, 0.05, 111), Vector3(110, 0.05, 110)]:
		mt.o = q + Vector3(0, 0, 0.1)
		mt.d = Vector3(0, 0, -1)
		main.on_trigger_down(mt, {"trigger": true, "grip": true})
	check("Volume: closing the floor outline goes to the height", main.draft.get("vol", false) and main.draft.phase == "height", str(main.draft))
	mt.o = Vector3(110.5, 1.2, 110.6)
	main.on_trigger_down(mt, {"trigger": true})
	var vsh = main.shapes[-1]
	check("...trigger at 1.2 m: a 1 x 1 x 1.2 m solid (1.2 m³) dropped in the world", main.shapes.size() == nvs + 1 and absf(main.shape_volume(vsh) - 1.2) < 0.01, "%s %s" % [vsh.dims, main.shape_volume(vsh)])
	main.remove_shape(vsh)
	# Box draw: dot 1 m off the tip (v0.35), snaps to the floor; trigger, move, grip for height, let go, trigger.
	main.set_tool("boxdraw")
	var nbd: int = main.shapes.size()
	mt.o = Vector3(120, 0.04, 121.0)
	mt.d = Vector3(0, 0, -1)
	main.on_trigger_down(mt, {"trigger": true})
	check("Box draw: the first corner snaps to the floor", main.draft.get("kind", "") == "bd" and absf(main.draft.a.y) < 0.001 and is_equal_approx(main.draft.a.z, 120.0), str(main.draft))
	mt.o = Vector3(121.0, 0.03, 121.8)
	main.box_draw_frame(mt, {})
	mt.o = Vector3(121.0, 0.4, 121.8)
	main.box_draw_frame(mt, {"grip": true})
	mt.o = Vector3(121.0, 1.0, 121.8)
	main.box_draw_frame(mt, {"grip": true})
	check("...grip: the height follows your hand", absf(main.draft.h - 0.6) < 0.01 and main.draft.phase == "height", str(main.draft.h))
	main.box_draw_frame(mt, {})
	mt.o = Vector3(121.0, 1.6, 121.8)
	main.box_draw_frame(mt, {})
	check("...let go of grip: the height locks", main.draft.phase == "locked" and absf(main.draft.h - 0.6) < 0.01)
	main.on_trigger_down(mt, {"trigger": true})
	var bdx = main.shapes[-1]
	check("...trigger drops a 1 x 0.6 x 0.8 m box", main.shapes.size() == nbd + 1 and is_equal_approx(bdx.dims.x, 1.0) and is_equal_approx(bdx.dims.z, 0.8) and absf(bdx.dims.y - 0.6) < 0.01, str(bdx.dims))
	main.remove_shape(bdx)
	main.set_tool("select")
	# Grid in the Tools menu: 10 -> 5 -> 1 -> 10 cm.
	main.grid = 0.10
	var gs := []
	for k in 3:
		main.on_button("grid")
		gs.append(roundi(main.grid * 100))
	check("Tools > Grid steps 10 -> 5 -> 1 -> 10 cm (no off)", gs == [5, 1, 10], str(gs))

	# Custom objects: Save selected, pick it again, remove it.
	main.select(trc)
	main.custom_objs.clear()
	main.open_tray(main.ctrls[0])
	main.run_side(main.ctrls[0], "side:save")
	check("Save selected adds it to Custom objects, under its real name (v0.35)", main.custom_objs.size() == 1 and main.custom_objs[0].label == trc.name, main.custom_objs[0].label if main.custom_objs.size() else "")
	main.run_side(main.ctrls[0], "side:custom")
	check("Custom... shows your saved objects", main.tray_page == "custom" and main.tray.item("cus:0") != null)
	main.load_custom()
	check("Custom objects are saved on the headset", main.custom_objs.size() == 1 and main.custom_objs[0].outline.has("poly"))
	var cg3 = main.ctrls[1]
	cg3.drag = null
	cg3.ui = {"panel": main.tray, "id": "cus:0", "dist": 0.5, "point": main.tray.global_position}
	var nc: int = main.shapes.size()
	main.on_trigger_down(cg3, {"trigger": true})
	check("Picking a custom object places a copy, same size and shape", main.shapes.size() == nc + 1 and main.shapes[-1].dims == trc.dims and not main.shapes[-1].outline.get("poly", []).is_empty())
	cg3.ui = null
	main.on_drag_release(cg3)
	# Rename with the on-screen keyboard (v0.35: Rename / Delete toggles at the top of the Custom page).
	check("v0.35: Custom page starts with Delete and Rename toggles", main.tray.item("cus:delete") != null and main.tray.item("cus:rename") != null and main.tray_side.item("side:remove") == null)
	main.grab_from_tray(cg3, "cus:rename", "trigger")
	check("...Rename toggles on", main.custom_rename and not main.custom_remove)
	cg3.ui = {"panel": main.tray, "id": "cus:0", "dist": 0.5, "point": main.tray.global_position}
	main.on_trigger_down(cg3, {"trigger": true})
	check("Rename: on + pick one opens the keyboard", main.kbd.is_open and main.kbd_text == trc.name, main.kbd_text)
	for kid in ["k:clear", "k:S", "k:H", "k:E", "k:D", "k:space", "k:1", "k:back", "k:2"]:
		cg3.ui = {"panel": main.kbd, "id": kid, "dist": 0.5, "point": main.kbd.global_position}
		main.on_trigger_down(cg3, {"trigger": true})
	check("...typing on it (Clear, letters, Space, ⌫)", main.kbd_text == "SHED 2", main.kbd_text)
	cg3.ui = {"panel": main.kbd, "id": "k:ok", "dist": 0.5, "point": main.kbd.global_position}
	main.on_trigger_down(cg3, {"trigger": true})
	main.load_custom()
	check("...OK renames it (and it's saved)", not main.kbd.is_open and main.custom_objs[0].label == "SHED 2", main.custom_objs[0].label)
	main.grab_from_tray(cg3, "cus:rename", "trigger")
	# X / A > Rename an object in the room.
	var rn = main.make_shape("box", {"x": 0.4, "y": 0.4, "z": 0.4}, Vector3(130, 0.2, 130), Quaternion.IDENTITY, "Box 77")
	main.ctx.target = rn
	main.run_tool("rename")
	check("X / A > Rename opens the keyboard with its name", main.kbd.is_open and main.kbd_text == "Box 77")
	for kid in ["k:clear", "k:D", "k:E", "k:S", "k:K"]:
		main.keyboard_key(kid)
	main.keyboard_key("k:ok")
	check("...OK renames the object", rn.name == "DESK" and not main.kbd.is_open, rn.name)
	main.undo()
	check("...Undo puts the old name back", rn.name == "Box 77")
	main.remove_shape(rn)
	main.grab_from_tray(cg3, "cus:delete", "trigger")
	check("Delete toggles on (Rename off)", main.custom_remove and not main.custom_rename)
	cg3.ui = {"panel": main.tray, "id": "cus:0", "dist": 0.5, "point": main.tray.global_position}
	main.on_trigger_down(cg3, {"trigger": true})
	check("Delete: on + tap deletes a custom object", main.custom_objs.is_empty())
	cg3.ui = null
	main.tray_page = "all"
	main.custom_remove = false
	main.close_tray()
	main.select(null)

	# ---------------------------------------------------------------- v0.44 held tools
	var hc = main.ctrls[1]
	main.set_tool("select", false)
	main.tray_page = "all"
	main.tray_cat = main.TOOLS_CAT
	main.tray_scroll = 0
	var tt_ids := []
	for it in main.tools_tab_items():
		tt_ids.append(it.id)
	var wbi := -1
	for i in main.PALETTE.size():
		if main.PALETTE[i].label.begins_with("Whiteboard 1800"):
			wbi = i
	check("Tools tab (old menu, unused since v0.53a): whiteboards, pointer modes, draw tools, grid", not tt_ids.any(func(x): return String(x).begins_with("tool:")) and tt_ids.size() == 15 and main.PEN_ORDER == ["green", "red", "darkblue", "black", "grey", "yellow"] and not tt_ids.has("tool:pen:white") and not tt_ids.has("tool:pen:lightblue") and main.PEN_COLORS.grey.v < 0.45 and tt_ids.has("obj:%d" % wbi) and tt_ids.has("mode:select") and not tt_ids.has("mode:tape") and not tt_ids.has("mode:area") and not tt_ids.has("mode:volume") and tt_ids.has("side:box") and tt_ids.has("side:trace") and tt_ids.has("mode:grid"), str(tt_ids))
	main.scroll_tray(2)
	check("v0.48: Tools tab shows everything, 4 wide, no scrolling", main.tray_items().size() == tt_ids.size() and main.tray_count() == tt_ids.size() and main.tray_scroll == 0 and main.TRAY_COLS == 4, str(main.tray_items().size()))
	main.tray_page = "custom"
	check("v0.44 Custom tab: Save selected, Delete, Rename, then saved objects", main.custom_items()[0].id == "side:save" and main.custom_items()[1].id == "cus:delete" and main.custom_items()[2].id == "cus:rename")
	main.tray_page = "all"
	main.tray_cat = ""
	main.open_tray(hc)
	main.grab_from_tray(hc, "tool:pen", "trigger")
	check("Picking the green pen puts it in that hand and closes the menu", hc.tool == "pen:green" and hc.tool_mesh != null and hc.tool_mesh.get_parent() == hc.node and not main.tray.is_open)
	# Draw in the air: trigger held while the hand moves 20 cm.
	var ns0: int = main.strokes.size()
	hc.d = Vector3(0, 0, -1)
	hc.o = Vector3(40, 1.2, 40)
	main.held_trigger_down(hc)
	for k in 50:
		hc.o = Vector3(40 + k * 0.004, 1.2 + sin(k * 0.2) * 0.02, 40)
		main.pen_hold(hc)
	main.held_trigger_up(hc)
	check("Pen: holding trigger leaves a stroke in the air", main.strokes.size() == ns0 + 1 and main.strokes[-1].pts.size() >= 40 and main.strokes[-1].board == null and main.strokes[-1].node.get_parent() == main.content, str(main.strokes.size()))
	check("...as a thin tube (2 mm, v0.50.1), green", main.strokes[-1].node.mesh.get_surface_count() == 1 and is_equal_approx(main.strokes[-1].w, 0.002) and main.strokes[-1].color == "green")
	main.undo()
	check("...Undo takes the stroke away", main.strokes.size() == ns0)
	hc.btn = {"sx": 1.0}
	hc.tool_state["lx"] = false
	main.held_frame(hc)
	check("v0.52 pen: stick right = thicker (3 mm)", is_equal_approx(main.pen_w, 0.003), str(main.pen_w))
	hc.btn = {"sx": -1.0}
	hc.tool_state["lx"] = false
	main.held_frame(hc)
	check("...stick left = thinner, colour unchanged", is_equal_approx(main.pen_w, 0.002) and hc.tool == "pen:green")
	hc.btn = {}
	# Whiteboard: strokes within 60 cm of the face snap flat onto it (v0.47).
	var wb = main.make_shape("box", main.PALETTE[wbi].dims, Vector3(50, 0.95, 50), Quaternion.IDENTITY, "Whiteboard 01", main.PALETTE[wbi].outline)
	check("Whiteboard: a white board face, flagged as a board", wb.outline.get("board", false) and wb.node.get_node_or_null("BoardFace") != null)
	var bx0: Transform3D = wb.node.transform
	hc.o = bx0 * Vector3(0.07, 0.3, -0.3) - hc.d * 0.1
	main.pen_down(hc)
	for k in 40:
		hc.o = bx0 * Vector3(0.07 - k * 0.001, 0.3 + k * 0.005, -0.3 + k * 0.01) - hc.d * 0.1
		main.pen_hold(hc)
	main.pen_up(hc)
	var bst: Dictionary = main.strokes[-1]
	var flat := true
	for q in bst.pts:
		if absf(q.x - (main.BOARD_T * 0.6 + 0.0015)) > 1e-4:
			flat = false
	check("Pen within 60 cm of the board: the stroke lies flat on its face", bst.board == wb and flat and bst.node.get_parent() == wb.node and bst.pts.size() >= 30, str(bst.pts[0]))
	wb.node.position += Vector3(1, 0, 0)
	check("...and moves with the board", bst.node.global_position.distance_to(wb.node.global_position) < 1e-4)
	wb.node.position -= Vector3(1, 0, 0)
	hc.o = bx0 * Vector3(0.75, 0.3, 0.0) - hc.d * 0.1
	main.pen_down(hc)
	hc.o += Vector3(0.05, 0.05, 0)
	main.pen_hold(hc)
	main.pen_up(hc)
	check("Pen 75 cm from the board: stays in the air", main.strokes[-1].board == null)
	main.update_pen_dot(hc)
	check("v0.50.1: no tip dot when the pen is 75 cm from the board", hc.pen_dot == null or not hc.pen_dot.visible)
	main.undo()
	hc.o = bx0 * Vector3(0.5, 0.3, 0.0) - hc.d * 0.1
	main.pen_down(hc)
	hc.o += Vector3(0.0, 0.05, 0.02)
	main.pen_hold(hc)
	main.pen_up(hc)
	check("v0.47: pen 50 cm from the board still snaps onto it", main.strokes[-1].board == wb)
	hc.o = bx0 * Vector3(0.3, 0.2, -0.1) - hc.d * 0.1
	main.update_pen_dot(hc)
	var want: Vector3 = bx0 * Vector3(main.BOARD_T * 0.6 + 0.0015, 0.2, -0.1)
	check("v0.50.1: pen near the board shows a tip dot on the board face where it would draw", hc.pen_dot != null and hc.pen_dot.visible and hc.pen_dot.position.distance_to(want) < 0.002, str(hc.pen_dot.position if hc.pen_dot else null))
	check("...in the pen's ink colour", hc.pen_dot.material_override.albedo_color == main.PEN_COLORS["green"])
	var a1i: int = -1
	for k in main.PALETTE.size():
		if main.PALETTE[k].label == "Whiteboard A1 (floating)":
			a1i = k
	check("v0.50.1: A1 whiteboard in the palette (594 x 841 mm, 20 mm thick), flagged as a board", a1i >= 0 and is_equal_approx(main.PALETTE[a1i].dims.z, 0.594) and is_equal_approx(main.PALETTE[a1i].dims.y, 0.841) and main.PALETTE[a1i].outline.get("board", false))
	var a1 = main.make_shape("box", main.PALETTE[a1i].dims, Vector3(55, 1.2, 55), Quaternion.IDENTITY, "Whiteboard A1 01", main.PALETTE[a1i].outline)
	var ax: Transform3D = a1.node.transform
	hc.o = ax * Vector3(0.05, 0.0, -0.1) - hc.d * 0.1
	main.pen_down(hc)
	for k in 20:
		hc.o = ax * Vector3(0.05, k * 0.01, -0.1 + k * 0.008) - hc.d * 0.1
		main.pen_hold(hc)
	main.pen_up(hc)
	var ast: Dictionary = main.strokes[-1]
	check("...pen strokes snap flat onto the A1 board face", ast.board == a1 and absf(ast.pts[0].x - 0.0065) < 1e-4 and ast.pts.size() >= 15, str(ast.pts[0]))
	hc.o = ax * Vector3(0.05, 0.415, 0.0) - hc.d * 0.1
	var bh = main.board_at(hc.o + hc.d * 0.1)
	check("...the writing area stops at the A1 frame (top edge 826 mm)", bh != null and absf(bh.local.y - (0.826 - 0.4205)) < 1e-3, str(bh.local if bh else null))
	a1.node.position += Vector3(0.5, 0.3, 0)
	check("...and the notes move with the board when you carry it", ast.node.global_position.distance_to(a1.node.global_position) < 1e-4)
	var a1p: Vector3 = a1.node.position
	main.settle(a1)
	check("v0.51: the A1 board floats: let go in mid-air it stays exactly there (no gravity)", a1.node.position.distance_to(a1p) < 1e-4 and main.mount_of(a1) == "free", str(a1.node.position))
	main.undo()
	main.undo()
	# Air stroke for the eraser.
	hc.o = Vector3(60, 1.2, 60)
	main.pen_down(hc)
	for k in 50:
		hc.o = Vector3(60 + k * 0.004, 1.2, 60)
		main.pen_hold(hc)
	main.pen_up(hc)
	var ns1: int = main.strokes.size()
	# Saved with the room, reloaded.
	main.save_room_now()
	var rd: Dictionary = main.room_data()
	check("Drawings save with the room (air + whiteboard)", rd.drawings.size() == ns1 and rd.drawings.any(func(x): return x.board == "Whiteboard 01"), str(rd.drawings.size()))
	main.load_room(main.room.id)
	var wb2 = null
	for s5 in main.shapes:
		if s5.name == "Whiteboard 01":
			wb2 = s5
	check("...and load back, the board writing on the board", main.strokes.size() == ns1 and wb2 != null and main.strokes.any(func(x): return x.board == wb2), str(main.strokes.size()))
	# Eraser: rub through the middle of the air stroke: it splits in two. Undo puts it back.
	main.grab_from_tray(hc, "tool:eraser", "trigger")
	check("Eraser in hand (pen put down)", hc.tool == "eraser")
	hc.o = Vector3(60.1, 1.2, 60)
	main.held_trigger_down(hc)
	main.held_trigger_up(hc)
	check("v0.49 Eraser: touching a line erases the whole line", main.strokes.size() == ns1 - 1, str(main.strokes.size()))
	main.undo()
	check("...Undo brings it back whole", main.strokes.size() == ns1)
	# A letter "A" in the air: 3 strokes that touch. Touch one, the whole letter goes. A separate stroke stays.
	var ns2: int = main.strokes.size()
	var letter := [[Vector3(80, 1.0, 80), Vector3(80.1, 1.3, 80)], [Vector3(80.1, 1.3, 80), Vector3(80.2, 1.0, 80)], [Vector3(80.05, 1.15, 80), Vector3(80.15, 1.15, 80)]]
	for ln in letter:
		var lpts := []
		for k in 21:
			lpts.append(ln[0].lerp(ln[1], k / 20.0))
		main.new_stroke("white", 0.008, lpts, null)
	main.new_stroke("white", 0.008, [Vector3(80.4, 1.0, 80), Vector3(80.4, 1.3, 80)], null)
	check("Letter A + a separate line drawn (4 strokes)", main.strokes.size() == ns2 + 4)
	hc.o = Vector3(80.1, 1.15, 80) - hc.d * main.HELD_TIP
	main.held_trigger_down(hc)
	main.held_trigger_up(hc)
	check("v0.49 Eraser: touching the A's crossbar erases the whole letter (3 strokes), not the separate line", main.strokes.size() == ns2 + 1, str(main.strokes.size() - ns2))
	main.undo()
	check("...Undo brings the letter back", main.strokes.size() == ns2 + 4)
	for k in 4:
		main.remove_stroke(main.strokes[-1])
	# Tape measure: hook, pull out 1 m, trigger pins it (saved like any measurement).
	main.grab_from_tray(hc, "tool:tape", "trigger")
	hc.target = null
	var tape_m0: int = main.measures.size()
	hc.o = Vector3(70, 1.0, 70)
	main.held_trigger_down(hc)
	check("Tape: trigger hooks the end", hc.tool_state.has("hook"))
	hc.o = Vector3(71, 1.0, 70)
	main.held_frame(hc)
	check("...pulling it out shows the length live", hc.tool_lbl != null and hc.tool_lbl.visible and hc.tool_lbl.get_child(0).text == main.L(1.0), hc.tool_lbl.get_child(0).text if hc.tool_lbl else "")
	main.held_trigger_down(hc)
	check("...trigger again pins a 1 m measurement", main.measures.size() == tape_m0 + 1 and absf(main.measures[-1].points[0].distance_to(main.measures[-1].points[1]) - 1.0) < 1e-4 and not hc.tool_state.has("hook"))
	var tb = main.make_shape("box", {"x": 0.4, "y": 0.4, "z": 0.4}, Vector3(72, 0.2, 72), Quaternion.IDENTITY, "TapeBox")
	hc.o = Vector3(72.21, 0.41, 72.21) + Vector3(0, 0, 0.1)
	check("Tape: the hook snaps onto a corner within 3 cm", main.tape_tip(hc).kind == "snap" and main.tape_tip(hc).p.distance_to(Vector3(72.2, 0.4, 72.2)) < 1e-4, str(main.tape_tip(hc)))
	main.held_trigger_down(hc)
	main.held_grip_down(hc)
	check("Tape: grip retracts it", not hc.tool_state.has("hook") and main.measures.size() == tape_m0 + 1)
	# v0.51: one gun, cut is the default mode.
	main.grab_from_tray(hc, "tool:gun", "trigger")
	check("v0.51: one gun, starts in CUT mode (orange)", hc.tool == "gun" and main.gun_mode(hc) == "cut" and hc.tool_mesh.material_override.albedo_color == main.GUN_COLORS.cut)
	# Cut gun: shoot the box into the gun, shoot it out somewhere else (same name).
	main.grab_from_tray(hc, "tool:cutgun", "trigger")
	var ns_c: int = main.shapes.size()
	hc.shape_hit = {"shape": tb, "point": Vector3(72, 0.4, 72), "normal": Vector3.UP, "dist": 1.0}
	main.held_trigger_down(hc)
	check("Cut gun: the object goes into the gun", not (tb in main.shapes) and hc.load != null and hc.load_mesh != null)
	hc.shape_hit = null
	hc.target = {"point": Vector3(75, 0, 75), "normal": Vector3.UP, "dist": 2.0, "kind": "surface"}
	main.held_trigger_down(hc)
	var gun_moved = main.shapes[-1]
	check("...trigger again: it lands where you aim, same name, gun empty", main.shapes.size() == ns_c and gun_moved.name == "TapeBox" and absf(gun_moved.node.position.x - 75) < 0.05 and hc.load == null, gun_moved.name)
	hc.shape_hit = {"shape": gun_moved, "point": gun_moved.node.position, "normal": Vector3.UP, "dist": 1.0}
	main.held_trigger_down(hc)
	main.held_grip_down(hc)
	check("Cut gun: grip puts it back where it was", gun_moved in main.shapes and hc.load == null)
	# Copy gun: load once, fire two copies.
	main.grab_from_tray(hc, "tool:copygun", "trigger")
	main.held_trigger_down(hc)
	hc.shape_hit = null
	main.held_trigger_down(hc)
	main.held_trigger_down(hc)
	check("Copy gun: load once, every trigger fires a copy (original stays)", main.shapes.size() == ns_c + 2 and gun_moved in main.shapes and hc.load != null)
	main.held_grip_down(hc)
	check("...grip empties it", hc.load == null)
	# v0.51: stick down steps cut -> copy -> delete -> pin; up goes back.
	main.grab_from_tray(hc, "tool:gun", "trigger")
	var stepg := func(y: float) -> void:
		hc.btn = {"sy": 0.0}
		hc.latch_y = false
		main.held_frame(hc)
		hc.btn = {"sy": y}
		main.held_frame(hc)
	stepg.call(-1.0)
	check("v0.51 gun: stick down = COPY (cyan)", main.gun_mode(hc) == "copy" and hc.tool_mesh.material_override.albedo_color == main.GUN_COLORS.copy)
	stepg.call(-1.0)
	check("...again = DELETE (red)", main.gun_mode(hc) == "delete")
	var gvic = main.make_shape("box", {"x": 0.3, "y": 0.3, "z": 0.3}, Vector3(77, 0.15, 77), Quaternion.IDENTITY, "GunVictim")
	check("v0.52: the mode is written on the gun (DELETE, in red)", hc.tool_mesh.get_node("ModeLabel").text == "DELETE" and hc.tool_mesh.get_node("ModeLabel").modulate == main.GUN_COLORS.delete)
	hc.shape_hit = {"shape": gvic, "point": Vector3(77, 0.3, 77), "normal": Vector3.UP, "dist": 1.0}
	var full_pull := func() -> void:
		main.held_trigger_down(hc)
		hc.btn = {"tv": 1.0}
		main.held_frame(hc)
		hc.tool_state["full_t"] = Time.get_ticks_msec() / 1000.0 - 0.15
		main.held_frame(hc)
		hc.btn = {}
		main.held_trigger_up(hc)
	main.held_trigger_down(hc)
	hc.btn = {"tv": 0.7}
	main.held_frame(hc)
	main.held_frame(hc)
	main.held_trigger_up(hc)
	check("v0.52 DELETE: a normal (not full) trigger pull does nothing", gvic in main.shapes)
	main.held_trigger_down(hc)
	hc.btn = {"tv": 1.0}
	main.held_frame(hc)
	main.held_frame(hc)
	main.held_trigger_up(hc)
	check("...a full pull let go straight away (under 90 ms) does nothing", gvic in main.shapes)
	hc.btn = {}
	full_pull.call()
	check("0.54.1: ...a full pull held 90 ms deletes it (was 100)", is_equal_approx(main.DELETE_HOLD, 0.09) and not (gvic in main.shapes))
	main.undo()
	check("...Undo brings it back", gvic in main.shapes)
	stepg.call(-1.0)
	check("...again = PIN (purple), and the label says PIN", main.gun_mode(hc) == "pin" and hc.tool_mesh.get_node("ModeLabel").text == "PIN")
	main.held_trigger_down(hc)
	check("...PIN: shooting pins it", gvic.pinned)
	main.held_trigger_down(hc)
	check("...shooting again unpins it", not gvic.pinned)
	main.set_pinned(gvic, true)
	stepg.call(1.0)
	stepg.call(1.0)
	check("...stick up steps back to COPY", main.gun_mode(hc) == "copy")
	stepg.call(-1.0)
	full_pull.call()
	check("...DELETE refuses a pinned object", gvic in main.shapes)
	hc.shape_hit = null
	stepg.call(-1.0)
	stepg.call(-1.0)
	check("v0.53a gun: after PIN comes RENAME (green, written on the gun)", main.gun_mode(hc) == "rename" and hc.tool_mesh.get_node("ModeLabel").text == "RENAME" and hc.tool_mesh.material_override.albedo_color == main.GUN_COLORS.rename)
	stepg.call(-1.0)
	check("...then SAVE", main.gun_mode(hc) == "save")
	stepg.call(-1.0)
	check("...then HIDE", main.gun_mode(hc) == "hide")
	stepg.call(-1.0)
	check("...and wraps round to CUT", main.gun_mode(hc) == "cut")
	hc.btn = {}
	# v0.52 one pen: stick up / down changes colour.
	main.grab_from_tray(hc, "tool:pen", "trigger")
	var pc0: String = hc.tool
	hc.btn = {"sy": 0.0}
	main.held_frame(hc)
	hc.btn = {"sy": 1.0}
	main.held_frame(hc)
	var pc1: String = hc.tool
	hc.btn = {"sy": 0.0}
	main.held_frame(hc)
	hc.btn = {"sy": 1.0}
	main.held_frame(hc)
	check("v0.52 pen: stick up steps to the next colour each push", pc0 == "pen:green" and pc1 == "pen:red" and hc.tool == "pen:darkblue" and hc.tool_mesh.material_override.albedo_color == main.PEN_COLORS.darkblue, "%s %s %s" % [pc0, pc1, hc.tool])
	hc.btn = {"sy": 0.0}
	main.held_frame(hc)
	hc.btn = {"sy": -1.0}
	main.held_frame(hc)
	check("...down steps back", hc.tool == "pen:red")
	hc.btn = {}
	main.unequip(hc, false)
	main.grab_from_tray(hc, "tool:pen", "trigger")
	check("...picking the pen again keeps the last colour", hc.tool == "pen:red")
	main.unequip(hc, false)
	# v0.53a tool chest: drawers instead of menus.
	var q53_ch = main.chest
	q53_ch.root.transform = Transform3D(Basis.IDENTITY, Vector3(80, 0, 80))
	q53_ch.root.visible = true
	for dd in q53_ch.drawers:
		dd.ext = 0.0
		dd.goal = 0.0
	var q53_settle_ch := func() -> void:
		for _k in 40:
			q53_ch.update(0.05)
	check("v0.53a: the tool chest stands in the room: 2 m x 600 mm, 6 drawers, AR Workshop badge on top", q53_ch.root.visible and q53_ch.drawers.size() == 6 and is_equal_approx(q53_ch.W, 2.0) and is_equal_approx(q53_ch.D, 0.6) and q53_ch.root.get_node("Badge").text.replace(" ", "") == "FRAMESPACEARWORKSHOP")
	var q53_n_objs := 0
	for di in 6:
		for it in q53_ch.items_for(di):
			if it.kind == "obj":
				q53_n_objs += 1
	check("...every object in objects.csv is in a drawer (175)", q53_n_objs == main.PALETTE.size(), str(q53_n_objs))
	check("...no tool trays anywhere (the chest replaces them)", not main.PALETTE.any(func(pp): return pp.get("outline", {}).get("tooltray", false)))
	var q53_tools_items: Array = q53_ch.items_for(0)
	check("...Tools drawer: 8 held tools (0.55.0: + the 1911) and the 2 whiteboards (0.53.1: the mode squares moved to the back strip)", q53_tools_items.size() == 10 and q53_tools_items.filter(func(it): return it.kind == "tool").size() == 8 and q53_tools_items.filter(func(it): return it.kind == "mode").is_empty(), str(q53_tools_items.size()))
	check("0.53.1: a strip along the back of the top holds 16 mode squares (Hands ... Drop)", q53_ch.strip_btns.size() == 16 and q53_ch.MODES[0][0] == "select" and q53_ch.MODES[-1][0] == "drop" and q53_ch.strip.position.z < 0.0)
	var q531_badge: Label3D = q53_ch.root.get_node("Badge")
	check("0.53.1: badge lettering smaller and spaced out", q531_badge.pixel_size < 0.0011 and q531_badge.text.contains("F R A M E"))
	var q53_hk = main.ctrls[1]
	q53_hk.drag = null
	q53_hk.ui = null
	q53_hk.shape_hit = null
	q53_hk.target = null
	q53_hk.btn = {}
	q53_hk.d = Vector3.UP
	q53_hk.o = q53_ch.root.transform * Vector3(0.3, q53_ch._handle_y(0), q53_ch.D / 2.0 + 0.03)
	check("0.53.1: a click on a drawer handle does NOT open it (you open drawers by hand)", q53_ch.trigger_down(q53_hk) and q53_ch.drawers[0].goal < 0.01)
	var q531_pull := func(di: int, dz: float) -> void:
		q53_hk.o = q53_ch.root.transform * Vector3(0.3, q53_ch._handle_y(di), q53_ch.D / 2.0 + 0.03 + q53_ch.drawers[di].ext)
		q53_ch.grip_down(q53_hk)
		q53_hk.o += q53_ch.root.transform.basis * Vector3(0, 0, dz)
		q53_ch.update_drag(q53_hk, q53_hk.drag, 0.016)
		q53_hk.drag = null
	q531_pull.call(0, 0.5)
	check("...grip the handle and pull: it opens", q53_ch.drawers[0].goal > 0.4)
	q53_settle_ch.call()
	check("...it slides out 45 cm and shows its minis", absf(q53_ch.drawers[0].ext - 0.45) < 0.002 and q53_ch.drawers[0].minis.visible and q53_ch.drawers[0].minis.get_child_count() == 11 and q53_ch.drawers[0].minis.get_node("ResetTools") != null)
	var q53_mini_at := func(di: int, idx: int) -> Vector3:
		var mi = q53_ch.drawers[di].minis.get_node("M%d" % idx)
		return q53_ch.root.transform * (mi.position + Vector3(0, 0, q53_ch.drawers[di].ext))
	q53_hk.o = q53_mini_at.call(0, 1) + Vector3(0, 0.02, 0)
	q53_hk.btn = {"trigger": true}
	check("0.53.1: trigger alone on the gun mini does NOT pick it up", q53_ch.trigger_down(q53_hk) and q53_hk.tool == "")
	q53_hk.btn = {"trigger": true, "grip": true}
	check("...a full grip (grip + trigger) picks the gun up", q53_ch.trigger_down(q53_hk) and q53_hk.tool == "gun")
	q53_ch.update(0.05)
	check("...and it's gone from the drawer while in your hand", not q53_ch.drawers[0].minis.get_node("M1").visible and q53_ch.drawers[0].minis.get_node("M0").visible)
	check("...grip over the open Tools drawer puts it back", q53_ch.grip_down(q53_hk) and q53_hk.tool == "")
	q53_ch.update(0.05)
	check("...and it's back in the drawer", q53_ch.drawers[0].minis.get_node("M1").visible)
	# 0.53.1: let go of a tool in mid-air: it stays there. Pens: as many as you like.
	q53_hk.btn = {"trigger": true, "grip": true}
	q53_hk.o = q53_mini_at.call(0, 2) + Vector3(0, 0.02, 0)
	main.pen_color = "green"
	q53_ch.trigger_down(q53_hk)
	var q531_pen1: String = q53_hk.tool
	check("0.53.1: full grip on the pen mini: a pen in your hand", q531_pen1.begins_with("pen:"))
	q53_hk.o += Vector3(0, 0.5, 0.6)
	main.release_tool(q53_hk)
	check("...let go in the air: the pen stays floating there", q53_hk.tool == "" and main.parked.size() == 1 and main.parked[0].node.is_inside_tree())
	q53_ch.update(0.05)
	check("...the pen mini is still in the drawer (take another)", q53_ch.drawers[0].minis.get_node("M2").visible)
	main.pen_color = "red"
	q53_hk.o = q53_mini_at.call(0, 2) + Vector3(0, 0.02, 0)
	q53_ch.trigger_down(q53_hk)
	check("...a second pen, in another colour", q53_hk.tool == "pen:red" and q531_pen1 != "pen:red", q53_hk.tool + " " + q531_pen1)
	q53_hk.o += Vector3(0.3, 0.5, 0.6)
	main.release_tool(q53_hk)
	check("...both pens float side by side", main.parked.size() == 2)
	q53_hk.o = main.content.to_local(main.parked[0].node.global_position)
	check("...full grip on a floating pen picks that pen back up, colour and all", main.grab_parked(q53_hk) and q53_hk.tool == q531_pen1 and main.parked.size() == 1)
	q53_hk.btn = {}
	check("...pointer on RESET TOOLS at the back of the Tools drawer, click", true)
	q53_hk.o = q53_ch.root.transform * Vector3(0, q53_ch._floor_y(0) + 0.3, q53_ch.RESET_Z + q53_ch.drawers[0].ext + 0.3)
	q53_hk.d = (q53_ch.root.transform.basis * Vector3(0, -0.3, -0.3)).normalized()
	main.unequip(q53_hk, false)
	check("...RESET TOOLS: every tool back in the chest, nothing floating", q53_ch.over_reset(q53_hk) and q53_ch.trigger_down(q53_hk) and main.parked.is_empty() and q53_hk.tool == "" and not main.tool_out("pen"))
	q53_hk.d = Vector3.UP
	# Open the Pallets drawer by its handle: the Tools drawer closes (one at a time).
	q531_pull.call(1, 0.5)
	q53_settle_ch.call()
	check("...opening another drawer closes the first", q53_ch.is_open(1) and not q53_ch.is_open(0) and q53_ch.drawers[0].ext < 0.01)
	var q53_pal_items: Array = q53_ch.drawers[1].items
	check("...Pallets · Containers · Vehicles drawer holds those 41 objects", q53_pal_items.size() == 41 and main.PALETTE[q53_pal_items[0].id].cat == "Pallets & boxes", str(q53_pal_items.size()))
	var q53_ns0: int = main.shapes.size()
	q53_hk.btn = {"trigger": true, "grip": true}
	q53_hk.o = q53_mini_at.call(1, 0)
	q53_ch.trigger_down(q53_hk)
	q53_ch.trigger_up(q53_hk)
	check("...tap a mini: a full-size one appears beside the chest", main.shapes.size() == q53_ns0 + 1 and main.shapes[-1].name.begins_with(main.PALETTE[q53_pal_items[0].id].label))
	var q53_st1 = main.shapes[-1]
	var q53_lp1: Vector3 = q53_ch.local(q53_st1.node.position)
	check("...on the floor, past the chest's right end", q53_lp1.x > q53_ch.W / 2.0 and absf(q53_st1.node.position.y - main.half_height(q53_st1)) < 0.01, str(q53_lp1))
	q53_ch.trigger_down(q53_hk)
	q53_ch.trigger_up(q53_hk)
	var q53_st2 = main.shapes[-1]
	check("...tap again: the next one stacks on top", main.shapes.size() == q53_ns0 + 2 and Vector2(q53_st2.node.position.x, q53_st2.node.position.z).distance_to(Vector2(q53_st1.node.position.x, q53_st1.node.position.z)) < 0.01 and q53_st2.node.position.y > q53_st1.node.position.y + 0.05, "%s %s" % [q53_st1.node.position, q53_st2.node.position])
	check("...the stack rides on the bottom one (grab it, carry them all)", main.riders_of(q53_st1).has(q53_st2))
	q53_hk.btn = {"trigger": true, "grip": true}
	q53_hk.d = Vector3(0, 0, 1)
	q53_ch.trigger_down(q53_hk)
	q53_hk.o += Vector3(0, 0.05, 0.12)
	q53_ch.frame(q53_hk, 0.016)
	check("...grab a mini and pull: it comes out full size in your hand", main.shapes.size() == q53_ns0 + 3 and q53_hk.drag != null and q53_hk.drag.type == "free" and q53_hk.drag.shape == main.shapes[-1])
	main.on_drag_release(q53_hk)
	q53_hk.btn = {}
	for _u in 3:
		main.undo()
	# Grip the handle and pull: the drawer follows your hand.
	q53_hk.o = q53_ch.root.transform * Vector3(0, q53_ch._handle_y(1), q53_ch.D / 2.0 + 0.03 + q53_ch.drawers[1].ext)
	check("...grip on a handle grabs the drawer", q53_ch.grip_down(q53_hk) and q53_hk.drag != null and q53_hk.drag.type == "drawer")
	q53_hk.o += Vector3(0, 0, -0.25)
	q53_ch.update_drag(q53_hk, q53_hk.drag, 0.016)
	check("...push it in 25 cm and it follows", absf(q53_ch.drawers[1].ext - 0.20) < 0.005, str(q53_ch.drawers[1].ext))
	q53_hk.drag = null
	# Grip the rails: slide the chest.
	q53_hk.o = q53_ch.root.transform * Vector3(0.9, q53_ch.TOP + 0.08, -q53_ch.D / 2.0 - 0.04)
	check("...grip on the rails grabs the chest", q53_ch.grip_down(q53_hk) and q53_hk.drag != null and q53_hk.drag.type == "chest")
	q53_hk.o += Vector3(1.0, 0.3, -0.5)
	q53_ch.update_drag(q53_hk, q53_hk.drag, 0.016)
	check("...it slides with your hand, staying on the floor", q53_ch.root.position.distance_to(Vector3(81, 0, 79.5)) < 0.001, str(q53_ch.root.position))
	# 0.53.1: second hand on the other end: the chest turns with your hands.
	var q531_h2 = main.ctrls[0]
	q531_h2.drag = null
	q531_h2.ui = null
	q531_h2.tool = ""
	q531_h2.btn = {}
	q531_h2.d = Vector3.DOWN
	q531_h2.o = q53_ch.root.transform * Vector3(-0.9, q53_ch.TOP + 0.08, -q53_ch.D / 2.0 - 0.04)
	check("0.53.1: grip the rails with the other hand too: both hands hold the chest", q53_ch.grip_down(q531_h2) and q531_h2.drag != null and q531_h2.drag.type == "chest")
	var q531_yaw0: float = q53_ch.root.rotation.y
	q53_ch.update_drag(q53_hk, q53_hk.drag, 0.016)
	q53_ch.update_drag(q531_h2, q531_h2.drag, 0.016)
	var q531_mid: Vector3 = (q53_hk.o + q531_h2.o) / 2.0
	var q531_rel: Vector3 = q53_ch.local(q53_hk.o)
	var q531_turn := Basis(Vector3.UP, deg_to_rad(30.0))
	q53_hk.o = q531_mid + q531_turn * (q53_hk.o - q531_mid)
	q531_h2.o = q531_mid + q531_turn * (q531_h2.o - q531_mid)
	q53_ch.update_drag(q53_hk, q53_hk.drag, 0.016)
	q53_ch.update_drag(q531_h2, q531_h2.drag, 0.016)
	check("...swing both hands 30 degrees round and the chest turns 30 degrees with them", absf(wrapf(q53_ch.root.rotation.y - q531_yaw0 - deg_to_rad(30.0), -PI, PI)) < 0.01, str(rad_to_deg(q53_ch.root.rotation.y - q531_yaw0)))
	check("...your hand stays on the same spot of the rail (no slipping)", q53_ch.local(q53_hk.o).distance_to(q531_rel) < 0.01 and is_zero_approx(q53_ch.root.position.y), str(q53_ch.local(q53_hk.o)))
	q531_h2.drag = null
	var q531_p1: Vector3 = q53_ch.root.position
	q53_ch.update_drag(q53_hk, q53_hk.drag, 0.016)
	check("...let go with one hand: no jump, it carries on one-handed", q53_ch.root.position.distance_to(q531_p1) < 0.001)
	q53_hk.drag = null
	q53_ch.update(0.016)
	# 0.53.1: click a mode square on the back strip.
	main.set_tool("select", false)
	q53_hk.tool = ""
	q53_hk.d = Vector3.DOWN
	q53_hk.o = q53_ch.root.transform * (q53_ch.strip.transform * Vector3(q53_ch.strip_x(6), 0.01, 0))
	check("0.53.1: reach to the back strip and click Trace: Trace on", q53_ch.find_strip(q53_hk) == 6 and q53_ch.trigger_down(q53_hk) and main.mode == "trace", main.mode)
	check("...its square lights up", q53_ch.strip_btns[6].material_override.albedo_color.is_equal_approx(q53_ch.C_HOVER))
	q53_ch.trigger_down(q53_hk)
	check("...click it again: back to Hands", main.mode == "select")
	q53_hk.o = q53_ch.root.transform * Vector3(0, q53_ch.TOP + 0.9, 1.2)
	q53_hk.d = ((q53_ch.root.transform * (q53_ch.strip.transform * Vector3(q53_ch.strip_x(15), 0, 0))) - q53_hk.o).normalized()
	check("...or point at Drop from in front and click", q53_ch.find_strip(q53_hk) == 15 and q53_ch.trigger_down(q53_hk) and main.mode == "drop", main.mode)
	main.set_tool("select", false)
	q53_hk.d = Vector3.UP
	check("...where it stands is saved with the room", main.room_data().has("chest") and absf(main.room_data().chest.pos[0] - main.chest.root.position.x) < 0.001)
	for dd in q53_ch.drawers:
		dd.goal = 0.0
	q53_settle_ch.call()
	# 0.55.0: wireframe 1911 in the Tools drawer.
	check("0.55.0: the 1911 is in the Tools drawer", "m1911" in q53_ch.HELD and q53_ch.TOOL_NAMES.has("m1911"))
	main.equip(q53_hk, "m1911")
	var g11 = q53_hk.tool_mesh
	var g11_lb = g11.get_node_or_null("Slide/Engraving")
	check("...in your hand: frame, moving slide and magazine", q53_hk.tool == "m1911" and g11.get_node_or_null("Slide") != null and g11.get_node_or_null("Mag") != null)
	check("...cursive 'Customer Service Representative' engraved on the slide's side", g11_lb != null and g11_lb.text == "Customer Service Representative" and g11_lb.font != null and g11_lb.font.resource_path.ends_with("GreatVibes-Regular.ttf"))
	check("...starts loaded: 7 in the mag + 1 in the chamber", main.m1911_left(q53_hk) == 8)
	q53_hk.target = null
	for _k in 8:
		main.held_trigger_down(q53_hk)
	check("...eight shots empty it and the slide locks back", main.m1911_left(q53_hk) == 0 and is_equal_approx(g11.get_node("Slide").position.z, main.M1911_SLIDE_BACK))
	main.held_trigger_down(q53_hk)
	check("...a ninth pull just clicks", main.m1911_left(q53_hk) == 0)
	main.held_grip_down(q53_hk)
	check("...stick click reloads from locked: fresh mag, slide drops, 7 ready", main.m1911_left(q53_hk) == 7 and is_zero_approx(g11.get_node("Slide").position.z))
	main.held_trigger_down(q53_hk)
	main.held_grip_down(q53_hk)
	check("...a tactical reload (not empty) gives 7 + 1", main.m1911_left(q53_hk) == 8)
	main.park_tool(q53_hk)
	check("...let go: it floats, whole pistol drawn", main.tool_out("m1911") and q53_hk.tool == "")
	main.reset_tools()
	# 0.55.0: a saved Fix floor offset is not reloaded (a stale one lifted everything 30-50 cm).
	var ff0: float = main.floor_offset
	main.floor_offset = 0.4
	main.save_settings()
	main.load_settings()
	check("0.55.0: a stale saved Fix floor is ignored at start: the headset's own floor is used", is_zero_approx(main.floor_offset) and is_zero_approx(main.origin.position.y), str(main.floor_offset))
	main.floor_offset = ff0
	main.origin.position.y = ff0
	main.save_settings()
	# Carpenter's square: box draw, aimed at the floor.
	main.equip(q53_hk, "square")
	check("v0.53a carpenter's square: in your hand it draws outlines on the floor (corners, close, lift for height)", q53_hk.tool == "square" and main.mode == "trace")
	q53_hk.o = Vector3(70, 1.2, 70)
	q53_hk.d = Vector3(0, -1, -1).normalized()
	var q53_fp: Vector3 = main.floor_point(q53_hk)
	check("...the point lands on the floor where you aim, like a gun", q53_fp.distance_to(Vector3(70, 0, 68.8)) < 0.02, str(q53_fp))
	main.unequip(q53_hk, false)
	check("...put it away: back to bare hands", main.mode == "select")
	# Ethernet: the plug tip draws free in the air, in blue.
	main.equip(q53_hk, "ethernet")
	q53_hk.d = Vector3.FORWARD
	q53_hk.o = Vector3(70, 1.0, 70)
	check("v0.53a Cable draw (free): the tip is 2 cm past the controller", main.cable_point(q53_hk).distance_to(Vector3(70, 1.0, 69.98)) < 1e-4)
	main.held_trigger_down(q53_hk)
	main.held_trigger_up(q53_hk)
	q53_hk.o = Vector3(71, 1.5, 70)
	main.held_trigger_down(q53_hk)
	main.held_trigger_up(q53_hk)
	var q53_nm1: int = main.measures.size()
	main.held_grip_down(q53_hk)
	var q53_em1 = main.measures[-1]
	check("...grip finishes the run: an Ethernet measurement in blue", main.measures.size() == q53_nm1 + 1 and q53_em1.type == "ethernet" and q53_em1.name.begins_with("Ethernet") and absf(main.path_len(q53_em1.points) - Vector2(1.0, 0.5).length()) < 0.001 and main.mat_ethernet.albedo_color == main.C_ETHERNET)
	check("...it saves with the room as an Ethernet run", main.room_data().measurements.any(func(x): return x.type == "ethernet"))
	main.unequip(q53_hk, false)
	# Anderson: point and shoot, it locks to the floor.
	main.equip(q53_hk, "anderson")
	q53_hk.o = Vector3(70, 1.2, 70)
	q53_hk.d = Vector3(0, -1, -1).normalized()
	main.held_trigger_down(q53_hk)
	q53_hk.d = Vector3(1, -1, -1).normalized()
	main.held_trigger_down(q53_hk)
	main.held_trigger_down(q53_hk)       # the last point again: finished
	var q53_am = main.measures[-1]
	check("v0.53a Cable draw (power): shoots points onto the floor, red / black twin cable", q53_am.type == "cable" and q53_am.points.size() == 2 and q53_am.points.all(func(q): return absf(q.y) < 0.01) and q53_am.node.get_node_or_null("CableCore0") != null)
	main.unequip(q53_hk, false)
	main.undo()
	main.undo()
	# Gun RENAME: one shot, one rename window, back to bare hands.
	var q53_rv = main.make_shape("box", {"x": 0.3, "y": 0.3, "z": 0.3}, Vector3(72, 0.15, 72), Quaternion.IDENTITY, "RenameMe")
	main.equip(q53_hk, "gun")
	main.gun_set_mode(q53_hk, "rename")
	q53_hk.shape_hit = {"shape": q53_rv, "point": q53_rv.node.position, "normal": Vector3.UP, "dist": 1.0}
	main.held_trigger_down(q53_hk)
	check("v0.53a gun RENAME: shooting opens one rename keyboard and drops you back to bare hands", main.kbd.is_open and main.kbd_shape == q53_rv and q53_hk.tool == "" and main.mode == "select")
	main.keyboard_key("k:cancel")
	q53_hk.shape_hit = null
	main.remove_shape(q53_rv)
	q53_hk.btn = {}

	# v0.52 eraser also rubs out measurements.
	var em = main.create_measure("line", [Vector3(88, 1.0, 88), Vector3(89, 1.0, 88)])
	main.grab_from_tray(hc, "tool:eraser", "trigger")
	var emp: Vector3 = (em.points[0] + em.points[1]) / 2.0 if em != null else Vector3.ZERO
	hc.d = Vector3(0, 0, -1)
	hc.o = emp + Vector3(0, 0.01, 0) - hc.d * main.HELD_TIP
	var nm0: int = main.measures.size()
	main.held_trigger_down(hc)
	main.held_trigger_up(hc)
	check("v0.52 eraser: rubbing through a tape / measurement line removes the whole measurement", em != null and not (em in main.measures) and main.measures.size() == nm0 - 1)
	main.undo()
	check("...Undo brings it back", em in main.measures)
	main.unequip(hc, false)
	main.grab_from_tray(hc, "tool:gun", "trigger")
	# Stick click puts the tool away.
	var nb4 := {"high": false, "low": false, "trigger": false, "grip": false, "stick": false, "menu": false, "sx": 0.0, "sy": 0.0}
	hc.btn = nb4.duplicate()
	var sp4: Dictionary = nb4.duplicate()
	sp4.stick = true
	main.process_input(hc, sp4)
	main.process_input(hc, nb4.duplicate())
	check("0.54.0: stick click with a tool is its extra action, not 'put away' (you let go of the grip for that); no menu", hc.tool == "gun" and not main.menu.is_open)
	main.unequip(hc, false)
	hc.btn = {}
	hc.target = null
	# Clear all takes the air drawings too; Undo brings them back.
	var nsx: int = main.strokes.size()
	main.on_button("clear")
	check("Clear all removes drawings", main.strokes.size() < nsx)
	main.undo()
	check("...Undo brings them back", main.strokes.size() == nsx, str(main.strokes.size()))

	# v0.45: Share to phone (the real HTTP path is tested with Showcase in showcase/test/share.test.cjs).
	var sh = main.share
	check("Share: off until turned on, 6-digit code", not sh.on and sh.code.length() == 6 and sh.code.is_valid_int(), sh.code)
	main.on_button("share")
	check("Share page has Send this room and the code", main.menu_items().any(func(i): return i.id == "sharesend") and String(main.menu_header()[1][0]).contains(sh.code.substr(0, 3)))
	main.on_button("sharesend")
	check("Send this room turns sharing on and marks the room", sh.on and sh.drop.seq > 0 and sh.drop.id == main.room.id)
	var code_h := {"x-framespace-code": sh.code}
	check("Hello needs no code", sh.handle("GET", "/fs/hello", {}, {}, "")[0] == 200)
	check("Rooms need the code", sh.handle("GET", "/fs/rooms", {}, {}, "")[0] == 401 and sh.handle("GET", "/fs/rooms", {}, code_h, "")[0] == 200)
	check("A made-up room id can't reach other files", sh.handle("GET", "/fs/room", {"id": "../custom_objects"}, code_h, "")[0] == 404)
	var sent = sh.handle("GET", "/fs/room", {"id": main.room.id}, code_h, "")[1]
	var rooms_n: int = main.list_rooms().size()
	var back = sh.handle("POST", "/fs/room", {}, code_h, JSON.stringify(sent))
	check("A room from the phone is saved as a new copy", back[0] == 200 and main.list_rooms().size() == rooms_n + 1 and String(back[1].name).ends_with("(phone)"), str(back))
	var home_id: String = main.room.id
	var n_home: int = main.shapes.size()
	var copy_id: String = main.list_rooms().filter(func(x): return x.name == back[1].name)[0].id
	main.load_room(copy_id)
	check("...and opens with every object", main.shapes.size() == n_home, "%d / %d" % [main.shapes.size(), n_home])
	main.delete_current_room()
	main.load_room(home_id)
	check("Broken rooms are refused", sh.handle("POST", "/fs/room", {}, code_h, '{"shapes":[{"type":"box","dims":{"x":-1}}]}')[0] == 400 and sh.handle("POST", "/fs/room", {}, code_h, "junk")[0] == 400)
	var cus := [{"uid": "t-1", "label": "Phone box", "type": "box", "dims": {"x": 0.6, "y": 0.4, "z": 0.3}, "outline": {"poly": [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]]}}, {"type": "blob"}]
	var cr = sh.handle("POST", "/fs/custom", {}, code_h, JSON.stringify(cus))[1]
	check("Custom objects from the phone are added, bad ones skipped", cr.added == 1 and cr.bad == 1 and main.custom_objs[-1].label == "Phone box", str(cr))
	check("Sending the same object twice adds it once", sh.handle("POST", "/fs/custom", {}, code_h, JSON.stringify(cus))[1].added == 0)
	main.load_custom()
	check("...still true after a restart", sh.handle("POST", "/fs/custom", {}, code_h, JSON.stringify(cus))[1].skipped == 1)
	for i in 5:
		sh.handle("GET", "/fs/rooms", {}, {"x-framespace-code": "nope"}, "")
	check("Five wrong codes lock it for 30 s", sh.handle("GET", "/fs/rooms", {}, code_h, "")[0] == 429)
	sh.locked_until = 0
	main.custom_objs.pop_back()
	main.save_custom_file()
	sh.set_on(false)

	# Export.
	var res: Dictionary = main.export_all()
	check("CSV export written", FileAccess.file_exists(res.base + ".csv"), res.base)
	check("JSON export written", FileAccess.file_exists(res.base + ".json"))
	check("GLB export written", res.glb and FileAccess.file_exists(res.base + ".glb"))
	var csv := FileAccess.get_file_as_string(res.base + ".csv")
	check("CSV has header + rows", csv.begins_with("kind,name,type") and csv.split("\n").size() >= 8, str(csv.split("\n").size()))

	# Delete room.
	main.delete_current_room()
	check("Delete room leaves 1 room", main.list_rooms().size() == 1)

	print("\n%d/%d checks passed" % [passed, passed + failed])
	get_tree().quit(0 if failed == 0 else 1)
