extends SceneTree
## Test helper: the real headset app, no headset. Puts a few objects in a room, turns sharing on (code 123456),
## and presses "Send this room" whenever the test writes user://send.
var main
var t := 0.0

func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://custom_objects.json"))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _process(dt: float) -> bool:
	t += dt
	if main.room.get("id", "") != "" and main.shapes.is_empty():
		for n in ["20ft container", "AU pallet", "IBC 1000 L"]:
			for p in main.PALETTE:
				if p.label == n:
					main.make_shape(p.type, p.dims, Vector3(main.shapes.size() * 2.5, p.dims.y / 2.0, -2.0), Quaternion.IDENTITY, p.label, p.get("outline"))
		main.create_measure("line", [Vector3(0, 0, 0), Vector3(1.5, 0, 0)], "Tape 1")
		main.save_room_now()
		main.share.code = "123456"
		main.share.set_on(true)
		print("HEADSET READY ", main.shapes.size())
	if FileAccess.file_exists("user://send"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://send"))
		main.on_button("sharesend")
		print("SENT")
	return false
