class_name OpenSROLogger
extends RefCounted

## Redacted ring-buffer + user:// file logger.
signal entry_added(formatted_line: String)

const MAX_LINES := 500
const LOG_DIR := "user://logs"
const LOG_PATH := "user://logs/opensro_client.log"

var _lines: Array[String] = []
var _file_enabled: bool = true


func _init() -> void:
	var err := DirAccess.make_dir_recursive_absolute(LOG_DIR)
	if err != OK and err != ERR_ALREADY_EXISTS:
		_file_enabled = false


func info(tag: String, message: String) -> void:
	_log("INFO", tag, message)


func warn(tag: String, message: String) -> void:
	_log("WARN", tag, message)


func error(tag: String, message: String) -> void:
	_log("ERROR", tag, message)


func _log(level: String, tag: String, message: String) -> void:
	var dt := Time.get_datetime_dict_from_system(true)
	var ts := "%02d:%02d:%02dZ" % [dt.hour, dt.minute, dt.second]
	var safe_msg := OpenSRORedactor.redact(message)
	var line := "[%s] [%s] [%s] %s" % [ts, level, tag, safe_msg]
	_lines.append(line)
	if _lines.size() > MAX_LINES:
		_lines.pop_front()
	print("OpenSRO ", line)
	if _file_enabled:
		var f := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE)
		if f == null:
			f = FileAccess.open(LOG_PATH, FileAccess.WRITE)
		if f != null:
			f.seek_end()
			f.store_line(line)
			f.close()
	entry_added.emit(line)


func get_all_text() -> String:
	return "\n".join(_lines)


func clear() -> void:
	_lines.clear()
