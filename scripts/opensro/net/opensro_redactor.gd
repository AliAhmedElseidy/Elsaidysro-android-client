class_name OpenSRORedactor
extends RefCounted

## Strict secret/token/credential redaction for all logs and UI diagnostic exports.
static var _known_secrets: Array[String] = []
static var _regex_bearer: RegEx = null
static var _regex_json_secret: RegEx = null
static var _regex_kv_secret: RegEx = null


static func register_secret(secret: String) -> void:
	var s := secret.strip_edges()
	if s.length() < 4:
		return
	if not _known_secrets.has(s):
		_known_secrets.append(s)


static func clear_secrets() -> void:
	_known_secrets.clear()


static func _ensure_regex() -> void:
	if _regex_bearer == null:
		_regex_bearer = RegEx.new()
		_regex_bearer.compile("(?i)(Authorization\\s*:\\s*Bearer\\s+|Bearer\\s+)([A-Za-z0-9._~+/=-]{6,})")
	if _regex_json_secret == null:
		_regex_json_secret = RegEx.new()
		_regex_json_secret.compile("(?i)(\"(?:password|sessionToken|token|authToken|admissionToken|resumeToken|cookie|set-cookie)\"\\s*:\\s*\")([^\"]+)(\")")
	if _regex_kv_secret == null:
		_regex_kv_secret = RegEx.new()
		_regex_kv_secret.compile("(?i)\\b(password|sessionToken|admissionToken|enterworldToken|authToken|resumeToken)\\s*=\\s*([^\\s&,;\"']+)")


static func redact(text: String) -> String:
	_ensure_regex()
	var out := text
	for secret in _known_secrets:
		if not secret.is_empty():
			out = out.replace(secret, "[REDACTED]")
	out = _regex_bearer.sub(out, "$1[REDACTED]", true)
	out = _regex_json_secret.sub(out, "$1[REDACTED]$3", true)
	out = _regex_kv_secret.sub(out, "$1=[REDACTED]", true)
	return out
