extends Node




var _dts: PackedFloat32Array = PackedFloat32Array()
var _win_start: = 0.0
var _label: Label
var _last: = {}
var tag: = ""

var prof: = {}
var prof_on: = true
func padd(key: String, us: int) -> void :
	prof[key] = int(prof.get(key, 0)) + us










func _confirm_vulkan_start() -> void :
	if OS.get_name() != "Android":
		return
	if OS.has_feature("cloud"):
		print("JOBSRO renderer now (cloud): %s / %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()])
		return
	p41_phones_vulkan()
	var auto: = "user://render_auto_compat.txt"
	if FileAccess.file_exists(auto) and FileAccess.get_file_as_string(auto).contains("drew nothing"):
		DirAccess.remove_absolute(auto)
		print("JOBSRO renderer: time-based fallback marker cleared - the next start tries Vulkan")
	if not RenderingServer.get_current_rendering_driver_name().begins_with("vulkan"):
		return
	if FileAccess.file_exists("user://render_boot.txt"):
		DirAccess.remove_absolute("user://render_boot.txt")
		print("JOBSRO renderer: packs mounted - Vulkan start confirmed (Bench)")




const SETTINGS: = "user://settings.cfg"
var show_perf: = false
var _box: PanelContainer
var _ft: Array = []
var _next_ui: = 0.0
var _rtts: Array = []
var _last_rtt: = -1.0

func _ready() -> void :
	load("res://scripts/boot/cache_repair.gd").boot_fixup()
	p_pso_chunk()


	ProjectSettings.set_setting("animation/warnings/check_invalid_track_paths", false)
	_confirm_vulkan_start()
	_bb_line("CRUMB START")

	get_tree().auto_accept_quit = false
	var layer: = CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_box = PanelContainer.new()
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.55)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10;sb.content_margin_right = 10
	sb.content_margin_top = 3;sb.content_margin_bottom = 3
	_box.add_theme_stylebox_override("panel", sb)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_color_override("font_color", Color(0.93, 0.93, 0.94))
	_box.add_child(_label)
	layer.add_child(_box)


	_box.visible = show_perf
	_win_start = Time.get_ticks_msec() / 1000.0
	p_wd_start()

func set_show_perf(on: bool) -> void :
	show_perf = on
	_box.visible = on

static func _pct(a: Array, q: float) -> float:
	if a.is_empty():
		return 0.0
	var b: = a.duplicate()
	b.sort()
	return b[mini(b.size() - 1, int(b.size() * q))]

func _process(delta: float) -> void :
	p_wd_beat = Time.get_ticks_msec()
	p_wd_phase = 1
	p_diag_tick(delta)
	p_pc_tick(delta)
	p_orphan_tick()
	if p67_beat_until > 0:
		p67_beat()
	_dts.append(delta * 1000.0)
	_bb_tick(delta)
	var now: = Time.get_ticks_msec() / 1000.0
	if now - _win_start >= 5.0:
		_flush(now - _win_start)
		_win_start = now
	var tms: = Time.get_ticks_msec()
	_ft.append([tms, delta * 1000.0])
	while not _ft.is_empty() and _ft[0][0] < tms - 2000:
		_ft.pop_front()
	var net = get_node_or_null("/root/Net")
	if net and float(net.rtt_ms) != _last_rtt and float(net.rtt_ms) > 0.0:
		_last_rtt = float(net.rtt_ms)
		_rtts.append(_last_rtt)
		if _rtts.size() > 30:
			_rtts.pop_front()
	if not show_perf or tms < _next_ui:
		return
	_next_ui = tms + 500.0
	var frames: = 0
	var dts: Array = []
	for f in _ft:
		dts.append(f[1])
		if f[0] >= tms - 1000:
			frames += 1
	var vp: = get_viewport()
	var ws: = DisplayServer.window_get_size()
	var sc: = vp.scaling_3d_scale
	_label.text = "%d FPS · p50 %.1f / p95 %.1f ms\nRTT %s · %d×%d · %d draws" % [frames, _pct(dts, 0.5), _pct(dts, 0.95), 
		("%d (p50 %d / p95 %d)" % [int(_last_rtt), int(_pct(_rtts, 0.5)), int(_pct(_rtts, 0.95))]) if _last_rtt > 0.0 else "-", 
		int(ws.x * sc), int(ws.y * sc), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))]

	var vs: = vp.get_visible_rect().size
	var fs: = int(clampf(vs.y * 0.028, 11.0, 30.0))
	_label.add_theme_font_size_override("font_size", fs)
	_box.reset_size()
	_box.position = Vector2(vs.x * 0.605 - _box.size.x * 0.5, vs.y * 0.033)

func _flush(span: float) -> void :
	if _dts.is_empty():
		return
	var a: = _dts.duplicate()
	a.sort()
	var n: = a.size()
	_last = {
		"tag": tag, 
		"renderer": RenderingServer.get_current_rendering_method(), 
		"fps": snappedf(n / span, 0.1), 
		"p50": snappedf(a[int(n * 0.5)], 0.01), 
		"p95": snappedf(a[min(n - 1, int(n * 0.95))], 0.01), 
		"max": snappedf(a[n - 1], 0.01), 
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), 
		"prims": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), 
		"objs": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), 
		"cpuProcMs": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01), 
		"staticMemMB": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1), 
		"vidMemMB": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1), 
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), 
	}
	if p21q_gpu:
		var vr: = get_viewport().get_viewport_rid()
		_last["gpuMs"] = snappedf(RenderingServer.viewport_get_measured_render_time_gpu(vr), 0.01)
		_last["rcpuMs"] = snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vr), 0.01)
	if p_verbose:
		print("JOBSRO_BENCH ", JSON.stringify(_last))
	if not prof.is_empty():
		var per: = {}
		for kk in prof:
			per[kk] = snappedf(float(prof[kk]) / 1000.0 / maxf(1.0, float(n)), 0.01)
		if p_verbose:
			print("JOBSRO_PROF ", JSON.stringify(per))
		p_pb_prof = per
		prof.clear()
	_dts.clear()








var _bb: FileAccess = null
var _bb_next: = 0
var _bb_frames: = 0
var _bb_open_tried: = false

func _bb_tick(delta: float) -> void :
	_bb_frames += 1
	if p_beat2_s != null:
		p_beat2_s.tick(delta)
	var ms: = int(delta * 1000.0)
	var now: = Time.get_ticks_msec()
	if ms >= 750:
		_bb_line("HITCH %d ms" % ms)
	p133_spike(ms)
	if now >= _bb_next:
		_bb_next = now + 10000
		_bb_line("beat")
		p_beat2()
		_bb_frames = 0
		p21d_mem_tick(now)
		p90_tick(now)

func _bb_line(tag: String) -> void :
	if _bb == null:
		if _bb_open_tried:
			return
		_bb_open_tried = true
		var p: = "user://blackbox.log"
		if FileAccess.file_exists(p) and not p_bb_stub(p):
			DirAccess.rename_absolute(p, "user://blackbox_prev.log")
		_bb = FileAccess.open(p, FileAccess.WRITE)
		if _bb == null:
			return
	var fx_act: = FxPlayer.active.size()
	var fx_pool: = FxPlayer.pooled_count()
	p_wd_last = tag
	p_bb_ring.append(tag.left(160))
	if p_bb_ring.size() > 8:
		p_bb_ring.pop_front()
	_bb.store_line("%s t=%d %s frames=%d nodes=%d orphans=%d objs=%d fx=%d pooled=%d prof=%s" % [
		Time.get_datetime_string_from_system(), Time.get_ticks_msec(), tag, _bb_frames, 
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), 
		int(Performance.get_monitor(Performance.OBJECT_COUNT)), fx_act, fx_pool, JSON.stringify(prof)])
	_bb.flush()


func p20j_event(text: String) -> void :
	if not is_inside_tree(): return
	var net = get_node_or_null("/root/Net")
	if net == null or not net.has_method("is_dev") or not net.is_dev():
		return
	_bb_line("EVENT " + text)

func _notification(what: int) -> void :
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			p20zf_crumb("EXIT close")
			p20j_event("window close request (X / Alt+F4 / the OS)")
			if OS.get_name() == "Windows":
				p20k_exit(false)
			else:
				p_quit()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			p20j_event("go-back request")
		NOTIFICATION_PREDELETE:
			p20zf_crumb("EXIT engine")
			p20j_event("Bench freed - the engine is shutting down")
		NOTIFICATION_CRASH:
			p20zf_crumb("ENGINE CRASH")
			p20j_event("engine crash notification")
		NOTIFICATION_APPLICATION_PAUSED:
			p_wd_paused = true
			p20zf_crumb("PAUSED")
			p20j_event("application paused")
		NOTIFICATION_APPLICATION_RESUMED:
			p20zf_crumb("RESUMED")
			p67_beat_until = Time.get_ticks_msec() + 15000
		NOTIFICATION_APPLICATION_PAUSED:
			p_pso_save("background")
		NOTIFICATION_OS_MEMORY_WARNING:
			p20zf_crumb("OS MEMORY WARNING")
			_p21d_low_until = Time.get_ticks_msec() + 120000
			p_mem_purge("os warning")






var _p20k_exiting: = false

func p20k_exit(restart: bool) -> void :
	p20zf_crumb("EXIT pc %s" % ("restart" if restart else "close"))
	if _p20k_exiting:
		return
	_p20k_exiting = true
	p20j_event("exit: the process ends itself%s (no engine teardown)" % (" after starting the new one" if restart else ""))
	if restart:
		var pid: = OS.create_process(OS.get_executable_path(), OS.get_cmdline_args())
		p20j_event("restart: new process %d" % pid)
	_p20k_kill.call_deferred()

func _p20k_kill() -> void :
	if _bb != null:
		_bb.flush()
	OS.kill(OS.get_process_id())


func p20zf_crumb(text: String) -> void :
	_bb_line("CRUMB " + text)






var _p21d_next_mem: = 0
var _p21d_low_until: = 0
var _p21d_low_crumb_at: = -1000000
var p21d_last_mem: = {}

func p21d_low() -> bool:
	return Time.get_ticks_msec() < _p21d_low_until

static func _p21d_kb(text: String, key: String) -> float:
	var at: = text.find(key + ":")
	if at < 0:
		return -1.0
	var rest: = text.substr(at + key.length() + 1).strip_edges()
	return float(rest.get_slice(" ", 0))

static func _p21d_read(path: String) -> String:
	var f: = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""

	var buf: = f.get_buffer(65536)
	if buf.size() > 0:
		return buf.get_string_from_utf8()
	f.seek(0)
	var out: = ""
	var guard: = 0
	while not f.eof_reached() and guard < 200:
		out += f.get_line() + "\n"
		guard += 1
	return out

func p21d_mem() -> Dictionary:
	var m: = {"totalMb": -1, "availMb": -1, "rssMb": -1, "peakMb": -1}
	if OS.get_name() == "Android" or OS.get_name() == "Linux":
		var mi: = _p21d_read("/proc/meminfo")
		if mi != "":
			m.totalMb = int(_p21d_kb(mi, "MemTotal") / 1024.0)
			m.availMb = int(_p21d_kb(mi, "MemAvailable") / 1024.0)
		var st: = _p21d_read("/proc/self/status")
		if st != "":
			m.rssMb = int(_p21d_kb(st, "VmRSS") / 1024.0)
			m.peakMb = int(_p21d_kb(st, "VmHWM") / 1024.0)
	if int(m.rssMb) <= 0 and (OS.get_name() == "Android" or OS.get_name() == "Linux"):
		var sm: = _p21d_read("/proc/self/statm")
		var parts: = sm.split(" ", false)
		if parts.size() > 1 and parts[1].is_valid_int():
			m.rssMb = int(float(parts[1]) * 4096.0 / 1048576.0)
	if OS.get_name() == "Android":
		p80_fill(m)
	if int(m.totalMb) <= 0 or int(m.availMb) <= 0:
		var oi: Dictionary = p_mem_info()
		if float(oi.get("physical", -1)) > 0.0:
			m.totalMb = int(float(oi.physical) / 1048576.0)
		if float(oi.get("available", -1)) > 0.0:
			m.availMb = int(float(oi.available) / 1048576.0)
	m.staticMb = int(OS.get_static_memory_usage() / 1048576.0)
	m.vidMb = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	p_tex_fill(m)
	m.bufMb = int(Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0)
	m.objs = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	m.res = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	m.nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	return m

func p21d_mem_tick(now: int) -> void :
	if now < _p21d_next_mem:
		return
	if OS.get_name() == "Android" and not p80_fresh(now) and p91b_may_exec():
		p80_read_async()
		_p21d_next_mem = now + 1500
		return
	_p21d_next_mem = now + 60000
	var m: = p21d_mem()
	p21d_last_mem = m
	_bb_line("MEM " + JSON.stringify(m))
	var tot: = int(m.totalMb)
	var av: = int(m.availMb)
	var p_over: = p_rss_over(int(m.rssMb), tot)
	if (av >= 0 and tot > 0 and av < maxi(300, int(tot * 0.08))) or p_over:
		_p21d_low_until = now + 120000
		if now - _p21d_low_crumb_at >= 60000:
			_p21d_low_crumb_at = now
			p20zf_crumb("LOW MEMORY avail %d of %d MB rss %d%s" % [av, tot, int(m.rssMb), " (over the game's budget %d)" % p_rss_budget(tot) if p_over else ""])
			p_mem_purge("low memory")


var p21q_gpu: = false

func p21q_set_gpu(on: bool) -> void :
	p21q_gpu = on
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), on)







func p41_phones_vulkan() -> void :
	if OS.has_feature("cloud"):


		print("JOBSRO renderer now (cloud): %s / %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()])
		return
	var cfg: = "user://renderer.cfg"
	var cf: = ConfigFile.new()
	if cf.load(cfg) == OK and str(cf.get_value("render", "mode", "auto")) == "compatibility":
		cf.set_value("render", "mode", "auto")
		cf.save(cfg)
		print("JOBSRO renderer: saved Compatibility choice reset to auto - the next start uses Vulkan")
	if FileAccess.file_exists("user://render_auto_compat.txt"):
		DirAccess.remove_absolute("user://render_auto_compat.txt")
		print("JOBSRO renderer: fallback marker removed - the next start uses Vulkan")
	print("JOBSRO renderer now: %s / %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name()])


var p67_beat_until: = 0
var _p67_next: = 0

func p67_beat() -> void :
	var now: = Time.get_ticks_msec()
	if now > p67_beat_until:
		p67_beat_until = 0
		return
	if now < _p67_next:
		return
	_p67_next = now + 1000
	var f: = FileAccess.open("user://p67_beat.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(str(now))









var _p80_cache: = {}
var _p80_at: = 0
var _p80_busy: = false
var _p80_logged: = false
var _p80_pss_at: = -1000000

func p80_fresh(now: int) -> bool:
	return not _p80_busy and _p80_at > 0 and now - _p80_at < 50000

func p80_read_async() -> void :
	if _p80_busy:
		return
	_p80_busy = true
	var pid: = OS.get_process_id()
	WorkerThreadPool.add_task( func() -> void :
		var r: = _p80_exec(pid)
		_p80_done.call_deferred(r))

func p80_read_now() -> void :
	if OS.get_name() != "Android" or _p80_busy:
		return
	_p80_done(_p80_exec(OS.get_process_id()))

static func _p80_exec(pid: int) -> Dictionary:
	var r: = {}
	var out: = []
	var code: = OS.execute("/system/bin/cat", ["/proc/meminfo", "/proc/%d/status" % pid], out, true)
	var t: = str(out[0]) if not out.is_empty() else ""
	if t.contains("MemTotal"):
		r.totalMb = int(_p21d_kb(t, "MemTotal") / 1024.0)
		r.availMb = int(_p21d_kb(t, "MemAvailable") / 1024.0)
	if t.contains("VmRSS"):
		r.rssMb = int(_p21d_kb(t, "VmRSS") / 1024.0)
		r.peakMb = int(_p21d_kb(t, "VmHWM") / 1024.0)
	r.src = "shell" if not r.is_empty() else "none(exec %d)" % code
	return r

func _p80_done(r: Dictionary) -> void :
	_p80_busy = false
	_p80_at = Time.get_ticks_msec()
	if int(r.get("rssMb", -1)) <= 0 and _p80_at - _p80_pss_at >= 300000 and p91b_may_exec():
		_p80_pss_at = _p80_at
		var pss: = _p80_java_pss()
		if pss > 0:
			r.pssMb = pss
			r.rssMb = pss
			r.src = str(r.get("src", "")) + "+java_pss"
	_p80_cache = r
	if not _p80_logged:
		_p80_logged = true
		print("JOBSRO p80 android mem %s" % JSON.stringify(r))

static func _p80_java_pss() -> int:
	if OS.get_name() != "Android" or not Engine.has_singleton("JavaClassWrapper"):
		return -1
	var dbg = JavaClassWrapper.wrap("android.os.Debug")
	if dbg == null:
		return -1
	var kb = dbg.getPss()
	return int(float(kb) / 1024.0) if kb != null and float(kb) > 0.0 else -1

func p80_fill(m: Dictionary) -> void :
	for k in ["totalMb", "availMb", "rssMb", "peakMb"]:
		if int(m.get(k, -1)) <= 0 and int(_p80_cache.get(k, -1)) > 0:
			m[k] = int(_p80_cache[k])
	if _p80_cache.has("pssMb"):
		m.pssMb = int(_p80_cache.pssMb)
	m.memSrc = str(_p80_cache.get("src", "none"))






var _p90_next: = 0
var _p90_dev_next: = 0
var _p90_ev_at: = {}

func p90_tick(now: int) -> void :
	if now < _p90_next:
		return
	_p90_next = now + 10000
	if OS.get_name() == "Android" and now >= _p90_dev_next and not _p80_busy and p91b_may_exec():
		_p90_dev_next = now + 30000
		p80_read_async()
	elif OS.get_name() == "Android" and now >= _p90_dev_next and not p91b_may_exec():
		_p90_dev_next = now + 30000
		var p_jt: = Time.get_ticks_usec()
		p_java_meminfo()
		p_jm_note(Time.get_ticks_usec() - p_jt)
	_bb_line("MEMS " + JSON.stringify(p90_sample("tick")))

func p90_event(tag: String) -> void :
	var now: = Time.get_ticks_msec()
	if now - int(_p90_ev_at.get(tag, -1000000)) < 5000:
		return
	_p90_ev_at[tag] = now
	if OS.get_name() == "Android" and not p80_fresh(now) and p91b_may_exec():
		p80_read_async()
	_bb_line("MEMS " + JSON.stringify(p90_sample(tag)))

func p90_sample(tag: String) -> Dictionary:
	var m: = {"ev": tag, "totalMb": -1, "availMb": -1, "rssMb": -1, "peakMb": -1}
	if OS.get_name() == "Android":
		for k in ["totalMb", "availMb", "rssMb", "peakMb"]:
			if int(_p80_cache.get(k, -1)) > 0:
				m[k] = int(_p80_cache[k])
		m.devAgeS = int((Time.get_ticks_msec() - _p80_at) / 1000.0) if _p80_at > 0 else -1
		m.memSrc = str(_p80_cache.get("src", "none"))
	else:
		var oi: Dictionary = p_mem_info()
		if float(oi.get("physical", -1)) > 0.0:
			m.totalMb = int(float(oi.physical) / 1048576.0)
		if float(oi.get("available", -1)) > 0.0:
			m.availMb = int(float(oi.available) / 1048576.0)
	m.staticMb = int(OS.get_static_memory_usage() / 1048576.0)
	m.vidMb = int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	p_tex_fill(m)
	m.objs = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	m.nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	m.fx = FxPlayer.active.size()
	var cs = get_tree().current_scene if get_tree() != null else null
	if cs != null and cs.get("zone_loaded") != null:
		m.zone = str(cs.zone_loaded)
		var se = cs.get("self_ent")
		if se != null and is_instance_valid(se):
			m.x = snappedf(float(se.bx), 0.1)
			m.z = snappedf(float(se.bz), 0.1)
	return m





func p91b_may_exec() -> bool:
	return not Net.in_world




var _p133_prev: = {}
var _p133_nodes: = 0

func p133_spike(ms: int) -> void :
	var nodes: = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var cap: = (1000 / Engine.max_fps) if Engine.max_fps > 0 else 0
	if ms >= maxi(80, cap + 40) and not _p133_prev.is_empty():
		var d: Array = []
		for k in prof:
			var v: = int(prof[k]) - int(_p133_prev.get(k, 0))
			if v < 0:
				v = int(prof[k])
			if v >= 1000:
				d.append([v, k])
		d.sort()
		d.reverse()
		var parts: Array = []
		for x in d.slice(0, 8):
			parts.append("%s %.1f" % [x[1], float(x[0]) / 1000.0])
		var vm: = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		if p_verbose: print("JOBSRO SPIKE %d ms nodes %+d draws %d prims %d objs %d vmem %+.1f MB [%s]" % [ms, nodes - _p133_nodes, 
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), 
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), 
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), 
			float(vm - _p133_vm) / 1048576.0, ", ".join(parts)])
	_p133_prev = prof.duplicate()
	_p133_nodes = nodes
	_p133_vm = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
var _p133_vm: = 0





static func p_tex_fill(m: Dictionary) -> void :
	var v: = float(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	if v < 0.0 or v > 1e+15:
		var signed: = v - 1.8446744e+19 if v > 9e+18 else v
		m.texMb = -1
		m.texRawMb = int(signed / 1048576.0)
	else:
		m.texMb = int(v / 1048576.0)






var p_wd_beat: = 0
var p_wd_phase: = 0
var p_wd_last: = ""
var p_wd_thread: Thread = null
var p_wd_quit: = false
var p_wd_said: = false

func p_wd_start() -> void :
	RenderingServer.frame_pre_draw.connect( func(): p_wd_phase = 2)
	RenderingServer.frame_post_draw.connect( func():
		p_wd_phase = 3
		p_wd_beat = Time.get_ticks_msec())
	p_wd_beat = Time.get_ticks_msec()
	p_wd_thread = Thread.new()
	p_wd_thread.start(p_wd_loop)

func p_wd_loop() -> void :
	while not p_wd_quit:
		OS.delay_msec(1000)
		var age: = Time.get_ticks_msec() - p_wd_beat
		if p_wd_paused:
			if age < 2000:
				p_wd_paused = false
			continue
		if age > 8000 and not p_wd_said:
			p_wd_said = true
			var ph: String = ["start", "scripts", "rendering", "after rendering"][clampi(p_wd_phase, 0, 3)]
			var t: = "STALL main loop %d s in %s (last crumb '%s')" % [age / 1000, ph, p_wd_last.left(120)]
			print("JOBSRO " + t)
			if _bb != null:
				_bb.store_line("%s t=%d CRUMB %s" % [Time.get_datetime_string_from_system(), Time.get_ticks_msec(), t])
				_bb.flush()
		elif age < 2000 and p_wd_said:
			p_wd_said = false
			print("JOBSRO STALL over (the main loop runs again)")

func _exit_tree() -> void :
	p_wd_quit = true
	if p_wd_thread != null and p_wd_thread.is_started():
		p_wd_thread.wait_to_finish()
var p_wd_paused: = false



var p_bb_ring: Array = []
var p_fsec: Array = []
func p_diag_tick(delta: float) -> void :
	var sec: = Time.get_ticks_msec() / 1000
	var ms: = delta * 1000.0
	if p_fsec.is_empty() or int(p_fsec[-1][0]) != sec:
		p_fsec.append([sec, ms, 1 if ms > 500.0 else 0])
		if p_fsec.size() > 10:
			p_fsec.pop_front()
	else:
		p_fsec[-1][1] = maxf(float(p_fsec[-1][1]), ms)
		if ms > 500.0:
			p_fsec[-1][2] = int(p_fsec[-1][2]) + 1

func p_diag_frames() -> Dictionary:
	var mx: = 0.0
	var over: = 0
	var now: = Time.get_ticks_msec() / 1000
	for e in p_fsec:
		if now - int(e[0]) <= 10:
			mx = maxf(mx, float(e[1]))
			over += int(e[2])
	return {"max": int(mx), "over500": over}


const P_BG_FRAME_S: = 0.034
const P_BG_EVERY_MS: = 1000
var p_bg_frame: = -1
var p_bg_ok: = true
var p_bg_skip: = 0
func p_bg_allow() -> bool:
	var f: = Engine.get_process_frames()
	if f != p_bg_frame:
		p_bg_frame = f
		var now: = Time.get_ticks_msec()
		var cs = get_tree().current_scene
		var covered: bool = cs != null and cs.has_method("p_still_covered") and bool(cs.p_still_covered())
		p_bg_cover = covered
		if covered:
			var stream_left: = 0
			if cs.get("statics") != null and cs.get("terrain") != null:
				stream_left = int(cs.statics.pending()) + int(cs.terrain.pending())

			p_bg_ok = stream_left == 0 or get_process_delta_time() <= P_BG_COVER_S
		elif get_process_delta_time() <= P_BG_FRAME_S:
			p_bg_ok = true
		else:
			p_bg_ok = now - p_bg_skip >= P_BG_EVERY_MS
		if p_bg_ok:
			p_bg_skip = now
	return p_bg_ok
const P_BG_COVER_S: = 0.02


var p_java_mem_ok: = true

func p_java_meminfo() -> void :
	if not p_java_mem_ok or not Engine.has_singleton("JavaClassWrapper"):
		return
	var raf = null
	var cls = JavaClassWrapper.wrap("java.io.RandomAccessFile")
	if cls != null:
		raf = cls.RandomAccessFile("/proc/meminfo", "r")
	if raf == null:
		p_java_mem_ok = false
		print("JOBSRO java meminfo: unavailable - the device reading stays as it was")
		return
	var total: = -1.0
	var avail: = -1.0
	for i in 40:
		var ln = raf.readLine()
		if ln == null:
			break
		var t: = str(ln)
		if t.begins_with("MemTotal:"):
			total = float(t.get_slice(":", 1).strip_edges().get_slice(" ", 0))
		elif t.begins_with("MemAvailable:"):
			avail = float(t.get_slice(":", 1).strip_edges().get_slice(" ", 0))
		if total > 0.0 and avail > 0.0:
			break
	raf.close()
	var p_jst: = Time.get_ticks_usec()
	p_java_self()
	p_js_us = Time.get_ticks_usec() - p_jst
	if avail > 0.0:
		_p80_cache["availMb"] = int(avail / 1024.0)
		if total > 0.0:
			_p80_cache["totalMb"] = int(total / 1024.0)
		_p80_cache["src"] = "java"
		_p80_at = Time.get_ticks_msec()


var p_verbose: = OS.has_feature("staging")
var p_bg_cover: = false



func p_streaming() -> bool:
	var cs = get_tree().current_scene
	if cs == null or not cs.has_method("p_still_covered") or not bool(cs.p_still_covered()):
		return false
	if cs.get("statics") == null or cs.get("terrain") == null:
		return false
	return int(cs.statics.pending()) + int(cs.terrain.pending()) > 0




const P_PC_NAMES: = ["PIPELINE_COMPILATIONS_CANVAS", "PIPELINE_COMPILATIONS_MESH", "PIPELINE_COMPILATIONS_SURFACE", 
	"PIPELINE_COMPILATIONS_DRAW", "PIPELINE_COMPILATIONS_SPECIALIZATION", "RENDER_VIDEO_MEM_USED"]
var p_pc_ids: Array = []
var p_pc_prev: Array = []
var p_pc_t: = 0

func p_pc_tick(_delta: float) -> void :
	if not p_verbose:
		return
	if p_pc_ids.is_empty():
		for nm in P_PC_NAMES:
			p_pc_ids.append(ClassDB.class_get_integer_constant("Performance", nm) if ClassDB.class_has_integer_constant("Performance", nm) else -1)
	var cur: Array = []
	for id in p_pc_ids:
		cur.append(Performance.get_monitor(id) if int(id) >= 0 else -1.0)
	var now_us: = Time.get_ticks_usec()
	var gap: = (now_us - p_pc_t) / 1000000.0 if p_pc_t > 0 else 0.0
	p_pc_t = now_us
	if gap > 2.0 and p_pc_prev.size() == cur.size():
		var d: Array = []
		for i in cur.size():
			d.append(float(cur[i]) - float(p_pc_prev[i]) if float(cur[i]) >= 0.0 else -1.0)
		print("JOBSRO LONGFRAME %.1f s: pipelines compiled canvas %d mesh %d surface %d draw %d specialization %d | video mem %+.1f MB (last crumb '%s')" % [
			gap, int(d[0]), int(d[1]), int(d[2]), int(d[3]), int(d[4]), float(d[5]) / 1048576.0, p_wd_last.left(80)])
	p_pc_prev = cur




var p_orphans: Array = []

func p_orphan(task_id: int) -> void :
	if task_id >= 0:
		p_orphans.append(task_id)

func p_orphan_tick() -> void :
	var i: = p_orphans.size() - 1
	while i >= 0:
		var t: = int(p_orphans[i])
		if WorkerThreadPool.is_task_completed(t):
			WorkerThreadPool.wait_for_task_completion(t)
			p_orphans.remove_at(i)
		i -= 1






func p_java_self() -> void :
	var cls = JavaClassWrapper.wrap("java.io.RandomAccessFile")
	if cls == null:
		return
	var raf = cls.RandomAccessFile("/proc/self/status", "r")
	if raf == null:
		return
	var rss: = -1.0
	var hwm: = -1.0
	for i in 60:
		var ln = raf.readLine()
		if ln == null:
			break
		var t: = str(ln)
		if t.begins_with("VmRSS:"):
			rss = float(t.get_slice(":", 1).strip_edges().get_slice(" ", 0))
		elif t.begins_with("VmHWM:"):
			hwm = float(t.get_slice(":", 1).strip_edges().get_slice(" ", 0))
		if rss > 0.0 and hwm > 0.0:
			break
	raf.close()
	if rss > 0.0:
		_p80_cache["rssMb"] = int(rss / 1024.0)
	if hwm > 0.0:
		_p80_cache["peakMb"] = int(hwm / 1024.0)

func p_rss_budget(total_mb: int) -> int:
	return int(total_mb * 0.5) if total_mb > 0 else -1

func p_rss_over(rss_mb: int, total_mb: int) -> bool:
	var b: = p_rss_budget(total_mb)
	return b > 0 and rss_mb > b


func p_mem_purge(why: String) -> void :
	var cs = get_tree().current_scene if is_inside_tree() else null
	if cs != null and cs.has_method("p_mem_purge"):
		cs.p_mem_purge(why)





var p_pso_world_done: = false

func p_pso_save(why: String) -> void :
	var rd = RenderingServer.get_rendering_device()
	if rd == null or not rd.has_method("pipeline_cache_save"):
		return
	var t0: = Time.get_ticks_usec()
	rd.call("pipeline_cache_save")
	print("JOBSRO PSO cache save (%s) in %d ms" % [why, (Time.get_ticks_usec() - t0) / 1000])


var p_pb_prof: = {}



const P_BEAT2_PATH: = "res://scripts/ui/perf_beat.gd"
var p_beat2_s = null
var p_beat2_tried: = false

func p_beat2() -> void :
	if not p_beat2_tried:
		p_beat2_tried = true
		if ResourceLoader.exists(P_BEAT2_PATH):
			p_beat2_s = load(P_BEAT2_PATH)
	if p_beat2_s == null or _bb == null or not is_inside_tree():
		return
	_bb_line(str(p_beat2_s.line(get_tree())))




var p_mi_last: = {}
var p_mi_busy: = false

func p_mem_info() -> Dictionary:
	if OS.get_name() != "Windows":
		return OS.get_memory_info()
	if not p_mi_busy:
		p_mi_busy = true
		WorkerThreadPool.add_task( func() -> void :
			var r: = OS.get_memory_info()
			p_mi_done.call_deferred(r))
	return p_mi_last

func p_mi_done(r: Dictionary) -> void :
	p_mi_last = r
	p_mi_busy = false


var p_js_us: = 0

func p_jm_note(us: int) -> void :
	padd("java_mem", us)
	if p_verbose:
		print("JOBSRO javamem total %d us (self %d us)" % [us, p_js_us])



func p_bb_stub(p: String) -> bool:
	if not FileAccess.file_exists("user://blackbox_prev.log"):
		return false
	var f: = FileAccess.open(p, FileAccess.READ)
	if f == null:
		return false
	var n: = f.get_length()
	var txt: = f.get_as_text() if n < 4096 else ""
	f.close()
	return n < 4096 and txt.contains("CRUMB EXIT") and txt.contains("restart")





func p_pso_chunk() -> void :
	ProjectSettings.set_setting("rendering/rendering_device/pipeline_cache/save_chunk_size_mb", 0.25)



var p_sl_max_us: = 0
var p_sl_path: = ""
var p_sl_n: = 0

func p_sync_load(path: String, us: int) -> void :
	padd("load_sync", us)
	p_sl_last = path.get_file()
	p_sl_n += 1
	if us > p_sl_max_us:
		p_sl_max_us = us
		p_sl_path = path.get_file()
	if p_verbose and us >= 8000:
		print("JOBSRO syncload %d ms %s" % [us / 1000, path])
var p_sl_last: = ""





var p_quitting: = false

func p_quit() -> void :
	if p_quitting:
		return
	p_quitting = true
	p20zf_crumb("EXIT quit")
	var EA = load("res://scripts/anim.gd")
	var t0: = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000:
		(EA._p91b_q as Array).clear()
		if not bool(EA._p91b_busy):
			break
		await get_tree().process_frame
	get_tree().quit()
