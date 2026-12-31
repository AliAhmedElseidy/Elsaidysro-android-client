class_name OpenSROHttpClient
extends Node

## Pure native Godot HTTPRequest client for OpenSRO Agent/GameWorld HTTP routes.
## Always sends X-OpenSRO-Protocol: 35 and omits Origin (native client).

var base_url: String = OpenSROConstants.DEFAULT_BASE_URL
var logger: OpenSROLogger = null
var timeout_seconds: float = 15.0


func _make_headers(bearer_token: String = "", include_json: bool = false) -> PackedStringArray:
	var headers := PackedStringArray([
		"%s: %s" % [OpenSROConstants.RELEASE_PROTOCOL_HEADER, OpenSROConstants.RELEASE_PROTOCOL_VERSION],
		"Accept: application/json",
	])
	if include_json:
		headers.append("Content-Type: application/json")
	if not bearer_token.is_empty():
		headers.append("Authorization: Bearer " + bearer_token)
	return headers


func _request_json(
	path: String,
	method: int,
	body_dict: Dictionary = {},
	bearer_token: String = ""
) -> Dictionary:
	var url := OpenSROConstants.build_api_url(base_url, path)
	var req := HTTPRequest.new()
	req.timeout = timeout_seconds
	req.use_threads = true
	req.set_tls_options(TLSOptions.client())
	add_child(req)

	var body_str := ""
	var include_json := false
	if method == HTTPClient.METHOD_POST:
		body_str = JSON.stringify(body_dict)
		include_json = true

	var headers := _make_headers(bearer_token, include_json)
	var err := req.request(url, headers, method, body_str)
	if err != OK:
		req.queue_free()
		if logger != null:
			logger.error("HTTP", "%s request start failed: err=%d" % [path, err])
		return {"ok": false, "http_status": 0, "error": "Request start failed (err=%d)" % err}

	var result: Array = await req.request_completed
	req.queue_free()

	var result_code: int = int(result[0])
	var http_status: int = int(result[1])
	var raw_body: PackedByteArray = result[3]
	var body_text := raw_body.get_string_from_utf8()

	if result_code != HTTPRequest.RESULT_SUCCESS:
		if logger != null:
			logger.error("HTTP", "%s failed: result=%d http=%d" % [path, result_code, http_status])
		return {
			"ok": false,
			"http_status": http_status,
			"result_code": result_code,
			"error": "Network error (result=%d, http=%d)" % [result_code, http_status],
		}

	var json := JSON.new()
	var parse_err := json.parse(body_text)
	if parse_err != OK:
		if logger != null:
			logger.warn("HTTP", "%s non-JSON response http=%d bytes=%d" % [path, http_status, raw_body.size()])
		return {
			"ok": false,
			"http_status": http_status,
			"raw_text": body_text.left(256),
			"error": "HTTP %d (non-JSON response)" % http_status,
		}

	if logger != null:
		logger.info("HTTP", "%s -> HTTP %d (%d bytes)" % [path, http_status, raw_body.size()])

	return {
		"ok": http_status >= 200 and http_status < 300,
		"http_status": http_status,
		"data": json.data,
	}


func get_build_info() -> Dictionary:
	return await _request_json(OpenSROConstants.PATH_BUILD, HTTPClient.METHOD_GET)


func get_servers() -> Dictionary:
	return await _request_json(OpenSROConstants.PATH_SERVERS, HTTPClient.METHOD_GET)


func login(account_id: String, password: String, server_id: String) -> Dictionary:
	OpenSRORedactor.register_secret(password)
	var payload := {
		"id": account_id,
		"password": password,
		"serverId": server_id,
		"divisionId": server_id,
	}
	var resp := await _request_json(OpenSROConstants.PATH_LOGIN, HTTPClient.METHOD_POST, payload)
	if resp.get("ok", false) and typeof(resp.get("data")) == TYPE_DICTIONARY:
		var tok := str(resp["data"].get("sessionToken", ""))
		if not tok.is_empty():
			OpenSRORedactor.register_secret(tok)
	return resp


func get_character_list(session_token: String) -> Dictionary:
	return await _request_json(OpenSROConstants.PATH_CHARACTER_LIST, HTTPClient.METHOD_GET, {}, session_token)


func send_select_start(session_token: String, char_name: String, division_id: String) -> Dictionary:
	var payload := {
		"nativeOpcode": OpenSROConstants.OPCODE_SELECT_START_REQ,
		"characterName": char_name,
		"divisionId": division_id,
	}
	return await _request_json(OpenSROConstants.PATH_AGENT_PACKET, HTTPClient.METHOD_POST, payload, session_token)


func mint_transport_token(session_token: String) -> Dictionary:
	var resp := await _request_json(OpenSROConstants.PATH_TRANSPORT_TOKEN, HTTPClient.METHOD_POST, {}, session_token)
	if resp.get("ok", false) and typeof(resp.get("data")) == TYPE_DICTIONARY:
		var tok := str(resp["data"].get("token", ""))
		if not tok.is_empty():
			OpenSRORedactor.register_secret(tok)
	return resp


func mint_enterworld_token(session_token: String, char_name: String, division_id: String) -> Dictionary:
	var payload := {
		"characterName": char_name,
		"divisionId": division_id,
	}
	var resp := await _request_json(OpenSROConstants.PATH_ENTERWORLD_TOKEN, HTTPClient.METHOD_POST, payload, session_token)
	if resp.get("ok", false) and typeof(resp.get("data")) == TYPE_DICTIONARY:
		var tok := str(resp["data"].get("token", ""))
		if not tok.is_empty():
			OpenSRORedactor.register_secret(tok)
	return resp


func logout(session_token: String) -> Dictionary:
	return await _request_json(OpenSROConstants.PATH_LOGOUT, HTTPClient.METHOD_POST, {}, session_token)
