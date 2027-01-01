extends Node
## Phone sharing (v0.45). A small HTTP server on your own Wi-Fi that Framespace Showcase (the Android app) talks to.
## Off until you turn it on. Every request except "hello" needs the 6-digit code shown in Settings > Share to phone.
## The phone can read rooms, add a COPY of a room, and add custom objects. It can't change or delete anything here.
##
##   GET  /fs/hello           {app, version, proto, name}                     (no code)
##   GET  /fs/rooms           {rooms: [...], current, drop: {seq, id}}        drop = "Send this room to phone"
##   GET  /fs/room?id=...     one room, same JSON as a saved room
##   POST /fs/room            a room -> saved as a new room, "<name> (phone)"
##   POST /fs/custom          [{uid, label, type, dims, outline}] -> added to Custom (same uid = skipped)

const PORT := 47810
const PROTO := 1
const PATH := "user://share.json"
const MAX_BODY := 8 * 1024 * 1024
const MAX_HEAD := 16 * 1024
const MAX_CLIENTS := 8
const TIMEOUT_MS := 15000
const MAX_WRONG := 5            # wrong codes in a row...
const LOCK_MS := 30000          # ...then every code is refused for 30 s

var main
var on := false
var code := ""
var drop := {"seq": 0, "id": ""}
var last_seen := -1             # ticks_msec of the phone's last good request
var server := TCPServer.new()
var clients: Array = []         # [{peer, inb, out, sent, t0}]
var wrong := 0
var locked_until := 0
var _rooms := {}


func setup(m) -> void:
	main = m
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			code = String(d.get("code", ""))
			if d.get("on", false):
				set_on(true)
	if not code.is_valid_int() or code.length() != 6:
		new_code()


func _save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"on": on, "code": code}))


func new_code() -> void:
	var b := Crypto.new().generate_random_bytes(4)
	code = "%06d" % (b.decode_u32(0) % 1000000)
	_save()


func set_on(v: bool) -> bool:
	if v and not server.is_listening():
		if server.listen(PORT) != OK:
			on = false
			return false
	elif not v:
		server.stop()
		for c in clients:
			c.peer.disconnect_from_host()
		clients = []
	on = v
	_save()
	return true


## The headset's address on your Wi-Fi ("" = not connected).
func address() -> String:
	var best := ""
	for a in IP.get_local_addresses():
		if a.begins_with("192.168."):
			return a
		if a.begins_with("10.") or (a.begins_with("172.") and int(a.split(".")[1]) in range(16, 32)):
			best = a
	return best


## Rooms on the headset. The phone asks every 3 s, so files are only read again when they changed (no stutter).
func rooms() -> Array:
	var out := []
	var keep := {}
	var cur: String = main.room.get("id", "")
	for fn in DirAccess.get_files_at(main.rooms_dir()):
		if not fn.ends_with(".json") or fn.get_basename() == cur:
			continue
		var p: String = main.rooms_dir() + "/" + fn
		var t := FileAccess.get_modified_time(p)
		if _rooms.has(fn) and _rooms[fn].t == t:
			keep[fn] = _rooms[fn]
		else:
			var d = JSON.parse_string(FileAccess.get_file_as_string(p))
			if not (d is Dictionary):
				continue
			keep[fn] = {"t": t, "r": {"id": fn.get_basename(), "name": d.get("name", fn.get_basename()), "count": d.get("shapes", []).size(), "updated": String(d.get("updated", "")).left(16).replace("T", " ")}}
		out.append(keep[fn].r)
	_rooms = keep
	out.sort_custom(func(a, b): return a.updated > b.updated)
	if cur != "":
		out.push_front({"id": cur, "name": main.room.get("name", "Room"), "count": main.shapes.size(), "updated": "open now"})
	return out


func phone_here() -> bool:
	return last_seen >= 0 and Time.get_ticks_msec() - last_seen < 10000


func send_room() -> bool:
	if not on and not set_on(true):
		return false
	main.save_room_now()
	drop = {"seq": maxi(int(Time.get_unix_time_from_system()), int(drop.seq) + 1),   # the clock, so it keeps rising after a restart
		 "id": main.room.get("id", "")}
	return true


func _process(_dt: float) -> void:
	if not on:
		return
	while server.is_connection_available():
		var p := server.take_connection()
		if clients.size() >= MAX_CLIENTS:
			p.disconnect_from_host()
			continue
		p.set_no_delay(true)
		clients.append({"peer": p, "inb": PackedByteArray(), "out": PackedByteArray(), "sent": 0, "t0": Time.get_ticks_msec(), "head": -1, "need": 0})
	for c in clients.duplicate():
		if not _step(c):
			c.peer.disconnect_from_host()
			clients.erase(c)


## One slice of work for one connection. False = finished (or broken): close it.
func _step(c: Dictionary) -> bool:
	var p: StreamPeerTCP = c.peer
	p.poll()
	if p.get_status() != StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec() - c.t0 > TIMEOUT_MS:
		return false
	if c.out.size():
		var r := p.put_partial_data(c.out.slice(c.sent, mini(c.sent + 262144, c.out.size())))
		if r[0] != OK:
			return false
		c.sent += r[1]
		return c.sent < c.out.size()
	var n := p.get_available_bytes()
	if n > 0:
		var g := p.get_partial_data(n)
		if g[0] != OK:
			return false
		c.inb.append_array(g[1])
	if c.head < 0:
		c.head = _find_head_end(c.inb)
		if c.head < 0:
			return c.inb.size() <= MAX_HEAD
		c.req = _parse_head(c.inb.slice(0, c.head).get_string_from_utf8())
		c.need = c.head + 4 + int(c.req.headers.get("content-length", "0"))
		if c.need < c.head + 4 or c.need - c.head - 4 > MAX_BODY:
			_reply(c, 413, {"error": "too big"})
			return true
	if c.inb.size() >= c.need:
		var body: String = c.inb.slice(c.head + 4, c.need).get_string_from_utf8()
		var a := handle(c.req.method, c.req.path, c.req.query, c.req.headers, body)
		_reply(c, a[0], a[1])
	return true


func _find_head_end(b: PackedByteArray) -> int:
	var i := b.find(13)
	while i >= 0 and i + 3 < b.size():
		if b[i + 1] == 10 and b[i + 2] == 13 and b[i + 3] == 10:
			return i
		i = b.find(13, i + 1)
	return -1


func _parse_head(t: String) -> Dictionary:
	var lines := t.split("\r\n")
	var first := lines[0].split(" ")
	var url := (first[1] if first.size() > 1 else "/").split("?")
	var q := {}
	if url.size() > 1:
		for kv in url[1].split("&"):
			var i := kv.find("=")
			if i > 0:
				q[kv.substr(0, i)] = kv.substr(i + 1).uri_decode()
	var h := {}
	for l in lines.slice(1):
		var i := l.find(":")
		if i > 0:
			h[l.substr(0, i).strip_edges().to_lower()] = l.substr(i + 1).strip_edges()
	return {"method": first[0], "path": url[0], "query": q, "headers": h}


func _reply(c: Dictionary, status: int, data) -> void:
	var body := JSON.stringify(data).to_utf8_buffer()
	var names := {200: "OK", 400: "Bad Request", 401: "Unauthorized", 404: "Not Found", 413: "Too Large", 429: "Too Many Requests"}
	c.out = ("HTTP/1.1 %d %s\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [status, names.get(status, ""), body.size()]).to_utf8_buffer()
	c.out.append_array(body)


## The API itself: [status, data].
func handle(method: String, path: String, query: Dictionary, headers: Dictionary, body: String) -> Array:
	if path == "/fs/hello":
		return [200, {"app": "Framespace", "version": main.BUILD, "proto": PROTO, "name": main.headset_name()}]
	var now := Time.get_ticks_msec()
	if now < locked_until:
		return [429, {"error": "Too many wrong codes. Wait 30 seconds."}]
	if String(headers.get("x-framespace-code", "")) != code:
		wrong += 1
		if wrong >= MAX_WRONG:
			wrong = 0
			locked_until = now + LOCK_MS
		return [401, {"error": "Wrong code."}]
	wrong = 0
	last_seen = now
	match [method, path]:
		["GET", "/fs/rooms"]:
			return [200, {"rooms": rooms(), "current": main.room.get("id", ""), "drop": drop}]
		["GET", "/fs/room"]:
			var id := String(query.get("id", ""))
			if id == main.room.get("id", ""):
				return [200, main.room_data()]
			# Only ids we listed ourselves are ever opened, so a made-up id can't reach other files.
			if not rooms().any(func(r): return r.id == id):
				return [404, {"error": "That room isn't on the headset any more."}]
			var d = JSON.parse_string(FileAccess.get_file_as_string(main.room_path(id)))
			return [200, d] if d is Dictionary else [404, {"error": "That room file is damaged."}]
		["POST", "/fs/room"]:
			var r = clean_room(JSON.parse_string(body))
			if r == null:
				return [400, {"error": "That isn't a Framespace room."}]
			return [200, {"ok": true, "name": add_room(r)}]
		["POST", "/fs/custom"]:
			var arr = JSON.parse_string(body)
			if not (arr is Array):
				return [400, {"error": "That isn't a list of objects."}]
			return [200, add_custom(arr)]
	return [404, {"error": "Not found."}]


# ---------------------------------------------------------------- checks on what comes in
static func _num(v) -> bool:
	return (v is float or v is int) and is_finite(v)


static func _nums(a, n: int) -> bool:
	return a is Array and a.size() == n and a.all(func(v): return _num(v) and absf(v) < 1.0e5)


func clean_dims(type, d):
	var keys: Array = {"box": ["x", "y", "z"], "sphere": ["r"], "cylinder": ["r", "h"], "cone": ["r", "h"]}.get(type, [])
	if keys.is_empty() or not (d is Dictionary):
		return null
	var out := {}
	for k in keys:
		if not _num(d.get(k)) or d[k] <= 0.0 or d[k] > 1000.0:
			return null
		out[k] = float(d[k])
	return out


## Wireframes: keep only the parts we know, each one the right shape.
func clean_outline(o) -> Dictionary:
	var out := {}
	if not (o is Dictionary):
		return out
	for k in {"pts": 2, "wheels": 3, "inner": 5, "solids": 6, "poly": 2, "hull": 3}.keys():
		var n: int = {"pts": 2, "wheels": 3, "inner": 5, "solids": 6, "poly": 2, "hull": 3}[k]
		if o.get(k) is Array and o[k].size() <= 5000 and o[k].all(func(e): return _nums(e, n)):
			out[k] = o[k]
	if o.get("parts") is Array and o.parts.size() <= 20000 and o.parts.all(func(e): return e is Array and e.size() == 7 and e[0] in ["b", "l", "w"] and _nums(e.slice(1), 6)):
		out["parts"] = o.parts
	if o.get("hitch") is Array and o.hitch.all(func(e): return e is Array and e.size() == 3 and e[0] is String and _nums(e.slice(1), 2)):
		out["hitch"] = o.hitch
	var mm = o.get("mesh")
	if mm is Dictionary and mm.get("v") is Array and mm.get("f") is Array and mm.v.all(func(e): return _nums(e, 3)):
		var nv: int = mm.v.size()
		if mm.f.all(func(f): return f is Array and f.size() >= 3 and f.all(func(i): return _num(i) and i >= 0 and i < nv)):
			out["mesh"] = mm
	if _num(o.get("vfrac")):
		out["vfrac"] = float(o.vfrac)
	for k in ["wall", "board"]:
		if o.get(k) is bool:
			out[k] = o[k]
	if o.get("mount") in ["wall", "ceiling", "wallfloor", "free"]:
		out["mount"] = o.mount
	return out


static func clean_name(v, fallback: String) -> String:
	var s := String(v).strip_edges().replace("\n", " ").left(60) if v is String else ""
	return s if s != "" else fallback


func clean_room(d):
	if not (d is Dictionary) or not (d.get("shapes") is Array) or d.shapes.size() > 5000:
		return null
	var ss := []
	for s in d.shapes:
		if not (s is Dictionary):
			return null
		var dims = clean_dims(s.get("type"), s.get("dims"))
		if dims == null or not _nums(s.get("position"), 3) or not _nums(s.get("quaternion"), 4):
			return null
		if Vector4(s.quaternion[0], s.quaternion[1], s.quaternion[2], s.quaternion[3]).length() < 0.5:
			return null
		var od = clean_dims(s.type, s.get("orig_dims"))
		ss.append({"name": clean_name(s.get("name"), "Object"), "type": s.type, "dims": dims, "volume_m3": main.volume_of(s.type, dims),
			"position": s.position, "quaternion": s.quaternion, "outline": clean_outline(s.get("outline")), "pinned": s.get("pinned", false) == true,
			"hidden": s.get("hidden", false) == true, "orig_dims": od if od != null else dims})
	var need := {"line": 2, "circle": 3, "rect": 3, "height": 1, "angle": 3, "path": 2, "cable": 2, "ethernet": 2, "area": 3}
	var ms := []
	for m in (d.measurements if d.get("measurements") is Array else []):
		if m is Dictionary and need.has(m.get("type")) and m.get("points") is Array and m.points.size() >= need[m.type] and m.points.all(func(p): return _nums(p, 3)):
			ms.append({"name": clean_name(m.get("name"), "Measurement"), "type": m.type, "points": m.points})
	var ds := []
	for st in (d.drawings if d.get("drawings") is Array else []):
		if st is Dictionary and main.PEN_COLORS.has(st.get("color")) and _num(st.get("width")) and st.get("points") is Array and st.points.all(func(p): return _nums(p, 3)):
			ds.append({"color": st.color, "width": clampf(st.width, 0.001, 0.1), "points": st.points, "board": st.get("board") if st.get("board") is String else ""})
	var cn := {}
	if d.get("counters") is Dictionary:
		for k in main.counters.keys():
			if _num(d.counters.get(k)):
				cn[k] = int(d.counters[k])
	return {"name": clean_name(d.get("name"), "Room"), "shapes": ss, "measurements": ms, "drawings": ds, "counters": cn,
		"units": "imperial" if d.get("units") == "imperial" else "metric"}


## Always a new room. Nothing on the headset is overwritten.
func add_room(r: Dictionary) -> String:
	var names: Array = main.list_rooms().map(func(x): return x.name)
	var base: String = r.name if r.name.ends_with("(phone)") else r.name + " (phone)"
	var nm := base
	var n := 2
	while nm in names:
		nm = "%s %d" % [base, n]
		n += 1
	r.merge({"app": "Framespace", "build": main.BUILD, "id": "room-%d-%d" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec() % 1000000000],
		"name": nm, "created": main._now_iso(), "updated": main._now_iso(), "clipboard": [], "room": []}, true)
	var f := FileAccess.open(main.room_path(r.id), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(r, "  "))
		f.close()
	main.set_status("From your phone: %s. Open it in Settings > Rooms." % nm)
	main.menu_dirty = true
	return nm


func add_custom(arr: Array) -> Dictionary:
	var added := 0
	var skipped := 0
	var bad := 0
	for it in arr.slice(0, 500):
		var dims = clean_dims(it.get("type"), it.get("dims")) if it is Dictionary else null
		if dims == null:
			bad += 1
			continue
		var uid := String(it.uid).left(64) if it.get("uid") is String else ""
		if uid != "" and main.custom_objs.any(func(o): return o.get("uid", "") == uid):
			skipped += 1
			continue
		var base := clean_name(it.get("label"), "Phone object")
		var label := base
		var n := 2
		while main.custom_objs.any(func(o): return o.label == label):
			label = "%s (%d)" % [base, n]
			n += 1
		main.custom_objs.append({"label": label, "type": it.type, "dims": dims, "outline": clean_outline(it.get("outline")), "uid": uid})
		added += 1
	if added:
		main.save_custom_file()
		main.refresh_tray()
		main.set_status("From your phone: %d new custom object%s. Y / B > Custom." % [added, "" if added == 1 else "s"])
	return {"ok": true, "added": added, "skipped": skipped, "bad": bad}
