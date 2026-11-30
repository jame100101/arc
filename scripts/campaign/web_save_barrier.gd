extends RefCounted
## Reads the committed browser database, not Godot's in-memory user:// mount.
## The Web template mounts /userfs using Godot 4.6.3's IDBFS schema. If that
## schema or storage is unavailable, this fails closed instead of claiming save.
const INSTALL := """
window.arcReadSavedProfile = function (path, expected, done) {
	const deadline = performance.now() + 6000;
	let finished = false;
	const finish = (ok) => {
		if (finished) return;
		finished = true;
		clearTimeout(watchdog);
		done(ok);
	};
	const watchdog = setTimeout(() => finish(false), 6100);
	const read = (db) => {
		if (finished) { db.close(); return; }
		let same = false;
		try {
			const tx = db.transaction('FILE_DATA', 'readonly');
			const query = tx.objectStore('FILE_DATA').get(path);
			query.onsuccess = () => {
				try {
					const bytes = query.result?.contents;
					same = !!bytes && new TextDecoder('utf-8', {fatal: true}).decode(bytes) === expected;
				} catch (_) { same = false; }
			};
			tx.onabort = () => { db.close(); finish(false); };
			tx.oncomplete = () => {
				if (same) { db.close(); finish(true); }
				else if (performance.now() >= deadline) { db.close(); finish(false); }
				else setTimeout(() => read(db), 100);
			};
		} catch (_) { db.close(); finish(false); }
	};
	try {
		const request = indexedDB.open('/userfs');
		request.onupgradeneeded = () => request.transaction.abort();
		request.onerror = () => finish(false);
		request.onblocked = () => finish(false);
		request.onsuccess = () => read(request.result);
	} catch (_) { finish(false); }
};
"""

var _callback: JavaScriptObject
var _result := Callable()

func start(path: String, expected: String, on_result: Callable) -> bool:
	if not OS.has_feature("web") or not OS.is_userfs_persistent() or expected.is_empty():
		return false
	JavaScriptBridge.eval(INSTALL, true)
	var window := JavaScriptBridge.get_interface("window")
	if window == null or window.arcReadSavedProfile == null:
		return false
	_result = on_result
	_callback = JavaScriptBridge.create_callback(_finished)
	JavaScriptBridge.force_fs_sync()
	window.arcReadSavedProfile(ProjectSettings.globalize_path(path), expected, _callback)
	return true

func _finished(args: Array) -> void:
	if _result.is_valid():
		_result.call_deferred(args.size() == 1 and args[0] == true)
