extends SceneTree

## Headless live read-only test of OpenSROSession + OpenSROHttpClient inside Godot 4.7.2.
## Verifies real TLS connection, X-OpenSRO-Protocol: 35 header, /title/build, and /title/servers.

var _session: OpenSROSession
var _done: bool = false
var _elapsed: float = 0.0


func _init() -> void:
	_session = OpenSROSession.new()
	root.add_child(_session)
	_session.state_changed.connect(_on_state)
	call_deferred("_start")


func _start() -> void:
	_session.check_server(OpenSROConstants.DEFAULT_BASE_URL)


func _on_state(phase: int, status_text: String) -> void:
	print("STATE phase=%d status=%s" % [phase, status_text])
	if phase == OpenSROSession.Phase.READY_TO_LOGIN:
		var rev := str(_session.build_info.get("revision", ""))
		var sid := str(_session.selected_server.get("id", ""))
		var turl := str(_session.selected_server.get("transportUrl", ""))
		var ws_url := OpenSROConstants.build_ws_url(_session.base_url, turl)
		print("PASS: Live Godot HTTP+TLS build_rev=%s shard=%s ws_url=%s" % [rev, sid, ws_url])
		_done = true
		quit(0)
	elif phase == OpenSROSession.Phase.ERROR:
		printerr("FAIL: %s" % status_text)
		_done = true
		quit(1)


func _process(delta: float) -> bool:
	_elapsed += delta
	if not _done and _elapsed > 20.0:
		printerr("FAIL: Timed out waiting for server response")
		quit(2)
		return true
	return false
