class_name SaveTransfer
extends RefCounted
## Moves saves in and out of the browser as files.

static var _callback: JavaScriptObject
static var _slot := -1
static var _done: Callable


static func download(slot: int) -> void:
	var bytes := Saves.export_bytes(slot)
	if bytes.is_empty():
		Events.toast.emit("Nothing to export.", &"bad")
	elif OS.has_feature("web"):
		JavaScriptBridge.download_buffer(bytes, "knellwake_slot_%d.knell" % (slot + 1), "application/octet-stream")
	else:
		var path := "user://knellwake_slot_%d.knell" % (slot + 1)
		FileAccess.open(path, FileAccess.WRITE).store_buffer(bytes)
		Events.toast.emit("Exported to " + ProjectSettings.globalize_path(path), &"good")


static func pick(slot: int, done: Callable) -> void:
	if not OS.has_feature("web"):
		return
	_slot = slot
	_done = done
	_callback = JavaScriptBridge.create_callback(_received)
	JavaScriptBridge.get_interface("window").knellImport = _callback
	JavaScriptBridge.eval("""(() => { const i = document.createElement('input'); i.type = 'file'; i.accept = '.knell';
		i.onchange = async () => { const f = i.files[0]; if (!f || f.size > 33554432) { return; }
		const b = new Uint8Array(await f.arrayBuffer()); let s = ''; for (let k = 0; k < b.length; k += 8192) { s += String.fromCharCode(...b.subarray(k, k + 8192)); }
		window.knellImport(btoa(s)); }; i.click(); })()""", true)


static func _received(args: Array) -> void:
	var ok := Saves.import_bytes(_slot, Marshalls.base64_to_raw(String(args[0])))
	Events.toast.emit("World imported." if ok else "That file is not a Knellwake save.", &"good" if ok else &"bad")
	if _done.is_valid():
		_done.call()
