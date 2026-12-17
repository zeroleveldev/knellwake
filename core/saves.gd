extends Node
## Save slots, autosave, and portable export/import. Format: magic, version, sha256, gzip(var_to_bytes(Dictionary)).

signal saved(slot: int)
const SLOTS := 6
const VERSION := 1
const MAGIC := "KNLW"
const MAX_BYTES := 32 * 1024 * 1024
const AUTOSAVE_SECONDS := 60.0

var dir := "user://saves"
var _accum := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(dir)


func path(slot: int) -> String:
	return "%s/slot_%d.knell" % [dir, slot]


func _process(delta: float) -> void:
	if Game.state != Game.State.PLAYING:
		return
	_accum += delta
	if _accum >= AUTOSAVE_SECONDS:
		save_current()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_node_ready():
		if Game.state == Game.State.PLAYING:
			save_current()


func save_current() -> bool:
	_accum = 0.0
	return Game.slot >= 0 and write(Game.slot, Game.snapshot())


static func encode(data: Dictionary) -> PackedByteArray:
	var raw := var_to_bytes(data)
	var head := StreamPeerBuffer.new()
	head.put_data(MAGIC.to_ascii_buffer())
	head.put_u32(VERSION)
	head.put_u32(raw.size())
	head.put_data(_sha(raw))
	head.put_data(raw.compress(FileAccess.COMPRESSION_GZIP))
	return head.data_array


## Returns {} for anything damaged, foreign or too new.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 45 or bytes.slice(0, 4).get_string_from_ascii() != MAGIC:
		return {}
	var size := bytes.decode_u32(8)
	if bytes.decode_u32(4) > VERSION or size <= 0 or size > MAX_BYTES:
		return {}
	var raw := bytes.slice(44).decompress(size, FileAccess.COMPRESSION_GZIP)
	if raw.size() != size or _sha(raw) != bytes.slice(12, 44):
		return {}
	var v: Variant = bytes_to_var(raw) # objects are refused by this call
	return v if v is Dictionary and v.get("character") is Dictionary and v.get("world") is Dictionary else {}


static func _sha(raw: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(raw)
	return h.finish()


func write(slot: int, data: Dictionary) -> bool:
	return _write_bytes(slot, encode(data))


func _write_bytes(slot: int, bytes: PackedByteArray) -> bool:
	var p := path(slot)
	var f := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if f == null or not f.store_buffer(bytes):
		push_error("Save failed: %s" % error_string(FileAccess.get_open_error()))
		Events.toast.emit("Saving failed. Export your save to keep it.", &"bad")
		return false
	f.close()
	if FileAccess.file_exists(p):
		DirAccess.copy_absolute(p, p + ".bak")
	if DirAccess.rename_absolute(p + ".tmp", p) != OK:
		return false
	saved.emit(slot)
	return true


func read(slot: int) -> Dictionary:
	for p: String in [path(slot), path(slot) + ".bak"]:
		if FileAccess.file_exists(p):
			var d := decode(FileAccess.get_file_as_bytes(p))
			if not d.is_empty():
				return d
	return {}


func has_slot(slot: int) -> bool:
	return FileAccess.file_exists(path(slot)) or FileAccess.file_exists(path(slot) + ".bak")


func delete(slot: int) -> void:
	for ext: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path(slot) + ext):
			DirAccess.remove_absolute(path(slot) + ext)


func first_free() -> int:
	for i in SLOTS:
		if not has_slot(i):
			return i
	return -1


func import_bytes(slot: int, bytes: PackedByteArray) -> bool:
	return not decode(bytes).is_empty() and _write_bytes(slot, bytes)


func export_bytes(slot: int) -> PackedByteArray:
	var d := read(slot)
	return PackedByteArray() if d.is_empty() else encode(d)
