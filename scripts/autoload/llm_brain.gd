extends Node

signal config_changed

const CONFIG_PATH: String = "user://llm_config.cfg"
const REQUEST_TIMEOUT_SECONDS: float = 8.0
const DEFAULT_REQUEST_INTERVAL: float = 2.5
const MIN_REQUEST_INTERVAL: float = 1.2
const MAX_REQUEST_INTERVAL: float = 6.0

const PROTOCOL_OPENAI: StringName = &"openai"
const PROTOCOL_ANTHROPIC: StringName = &"anthropic"
const PROTOCOL_GEMINI: StringName = &"gemini"

const VALID_PROTOCOLS: Array[StringName] = [
	PROTOCOL_OPENAI,
	PROTOCOL_ANTHROPIC,
	PROTOCOL_GEMINI,
]

const VALID_ACTIONS: Array[StringName] = [
	&"hunt",
	&"farm",
	&"pickup",
	&"evade",
	&"boss_attack",
	&"rescue",
	&"capture_zone",
	&"use_ultimate",
	&"detonate_remote",
	&"hold",
]

const PROVIDER_ORDER: Array[StringName] = [
	&"local",
	&"deepseek",
	&"doubao",
	&"openai",
	&"anthropic",
	&"xai",
	&"gemini",
	&"openrouter",
	&"siliconflow",
	&"ollama",
	&"custom",
]

const PROVIDER_PRESETS: Dictionary = {
	&"local": {
		"label": "内置战术 AI（离线零延迟）",
		"short": "内置 AI",
		"protocol": PROTOCOL_OPENAI,
		"base_url": "",
		"requires_key": false,
		"models": [],
	},
	&"deepseek": {
		"label": "DeepSeek（官方 API）",
		"short": "DeepSeek",
		"protocol": PROTOCOL_OPENAI,
		"base_url": "https://api.deepseek.com/v1",
		"requires_key": true,
		"models": ["deepseek-chat", "deepseek-reasoner"],
	},
	&"doubao": {
		"label": "豆包 · 火山方舟（字节官方）",
		"short": "豆包方舟",
		"protocol": PROTOCOL_OPENAI,
		"base_url": "https://ark.cn-beijing.volces.com/api/v3",
		"requires_key": true,
		"models": ["doubao-1-5-pro-32k-250115", "doubao-1-5-lite-32k-250115", "doubao-seed-1-6-250615"],
	},
	&"openai": {
		"label": "OpenAI（GPT 系列）",
		"short": "OpenAI",
		"protocol": PROTOCOL_OPENAI,
		"base_url": "https://api.openai.com/v1",
		"requires_key": true,
		"models": ["gpt-4o-mini", "gpt-4.1-mini", "gpt-4o", "o4-mini"],
	},
	&"anthropic": {
		"label": "Anthropic（Claude 官方）",
		"short": "Claude",
		"protocol": PROTOCOL_ANTHROPIC,
		"base_url": "https://api.anthropic.com/v1",
		"requires_key": true,
		"models": ["claude-3-5-haiku-latest", "claude-sonnet-4-20250514", "claude-3-7-sonnet-latest"],
	},
	&"xai": {
		"label": "xAI（Grok 官方）",
		"short": "Grok",
		"protocol": PROTOCOL_OPENAI,
		"base_url": "https://api.x.ai/v1",
		"requires_key": true,
		"models": ["grok-3-mini", "grok-2-latest", "grok-3"],
	},
	&"gemini": {
		"label": "Google Gemini（官方）",
		"short": "Gemini",
		"protocol": PROTOCOL_GEMINI,
		"base_url": "https://generativelanguage.googleapis.com/v1beta",
		"requires_key": true,
		"models": ["gemini-2.5-flash", "gemini-2.0-flash", "gemini-2.5-pro"],
	},
	&"openrouter": {
		"label": "OpenRouter（多模型聚合）",
		"short": "OpenRouter",
		"protocol": PROTOCOL_OPENAI,
		"base_url": "https://openrouter.ai/api/v1",
		"requires_key": true,
		"models": [
			"deepseek/deepseek-chat-v3-0324",
			"openai/gpt-4o-mini",
			"anthropic/claude-3.5-haiku",
			"google/gemini-2.5-flash",
		],
	},
	&"siliconflow": {
		"label": "硅基流动 SiliconFlow",
		"short": "硅基流动",
		"protocol": PROTOCOL_OPENAI,
		"base_url": "https://api.siliconflow.cn/v1",
		"requires_key": true,
		"models": [
			"deepseek-ai/DeepSeek-V3",
			"Qwen/Qwen2.5-72B-Instruct",
			"THUDM/GLM-4-9B-Chat",
		],
	},
	&"ollama": {
		"label": "本地 Ollama（免费免 Key）",
		"short": "Ollama",
		"protocol": PROTOCOL_OPENAI,
		"base_url": "http://127.0.0.1:11434/v1",
		"requires_key": false,
		"models": ["qwen2.5:7b", "deepseek-r1:8b", "llama3.1:8b"],
	},
	&"custom": {
		"label": "自定义接口（中转站 / 私有部署）",
		"short": "自定义",
		"protocol": PROTOCOL_OPENAI,
		"base_url": "https://api.openai.com/v1",
		"requires_key": true,
		"models": ["deepseek-chat", "gpt-4o-mini", "claude-3-5-haiku-latest"],
	},
}

const TACTICAL_SYSTEM_PROMPT: String = (
	"You are the tactical AI brain inside a fast 2D Bomberman party game (Token Garden, 17x15 grid). "
	+ "Reply ONLY with ONE compact JSON object, no prose, no markdown fences: "
	+ "{\"action\":\"hunt|farm|pickup|evade|boss_attack|rescue|capture_zone|use_ultimate|detonate_remote|hold\","
	+ "\"target\":\"gpt|claude|grok|deepseek|doubao|chinatsu|boss|nearest\","
	+ "\"bomb\":true|false,\"dash\":true|false,\"say\":\"4到10字中文短播报\"}. "
	+ "Choose the smartest win-oriented action for the current mode. In boss_raid, prioritize rescue when allies are downed or boss_attack. "
	+ "In king_of_garden, prioritize capture_zone. In survival/gold_rush, balance pickup, farm, and hunt low-HP rivals."
)

var slot_configs: Dictionary = {} # StringName(character_id) -> Dictionary
var provider_keys: Dictionary = {} # StringName(provider_id) -> String
var request_interval: float = DEFAULT_REQUEST_INTERVAL
var show_thought_bubbles: bool = true

## 可选测试桩：Callable(slot_cfg: Dictionary, system_prompt: String, user_prompt: String) -> Dictionary
## 返回 {"ok": bool, "http_code": int, "body": String, "error": String}
var mock_responder: Callable = Callable()

var _next_request_id: int = 1
var _active_requests: Dictionary = {} # int -> HTTPRequest


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_config()


func _exit_tree() -> void:
	cancel_all_match_requests()


func _make_default_slot_config() -> Dictionary:
	return {
		"provider": &"local",
		"protocol": PROTOCOL_OPENAI,
		"base_url": "",
		"model": "",
		"api_key": "",
	}


func get_provider_preset(provider_id: StringName) -> Dictionary:
	if PROVIDER_PRESETS.has(provider_id):
		return (PROVIDER_PRESETS[provider_id] as Dictionary).duplicate(true)
	return (PROVIDER_PRESETS[&"local"] as Dictionary).duplicate(true)


func get_slot_config(char_id: StringName) -> Dictionary:
	if slot_configs.has(char_id):
		return (slot_configs[char_id] as Dictionary).duplicate(true)
	return _make_default_slot_config()


func resolve_api_key(char_id: StringName, override_cfg: Dictionary = {}) -> String:
	var cfg: Dictionary = override_cfg if not override_cfg.is_empty() else get_slot_config(char_id)
	var direct_key: String = String(cfg.get("api_key", "")).strip_edges()
	if not direct_key.is_empty():
		return direct_key
	var prov: StringName = StringName(String(cfg.get("provider", "local")))
	return String(provider_keys.get(prov, "")).strip_edges()


func set_provider_key(provider_id: StringName, api_key: String, persist: bool = true) -> void:
	if not PROVIDER_PRESETS.has(provider_id) or provider_id == &"local":
		return
	provider_keys[provider_id] = api_key.strip_edges()
	if persist:
		save_config()
	config_changed.emit()


func set_slot_config(
	char_id: StringName,
	provider_id: StringName,
	model_name: String,
	base_url: String = "",
	protocol_id: StringName = &"",
	api_key: String = "",
	persist: bool = true
) -> Dictionary:
	var prov: StringName = provider_id if PROVIDER_PRESETS.has(provider_id) else &"local"
	var preset: Dictionary = get_provider_preset(prov)
	var proto: StringName = protocol_id if (protocol_id in VALID_PROTOCOLS) else StringName(String(preset.get("protocol", "openai")))
	var resolved_url: String = base_url.strip_edges()
	if resolved_url.is_empty() and prov != &"local":
		resolved_url = String(preset.get("base_url", ""))
	var resolved_model: String = model_name.strip_edges()
	if resolved_model.is_empty() and prov != &"local":
		var models: Array = preset.get("models", []) as Array
		if not models.is_empty():
			resolved_model = String(models[0])
	var clean_key: String = api_key.strip_edges()
	if not clean_key.is_empty() and prov != &"local":
		provider_keys[prov] = clean_key

	var cfg: Dictionary = {
		"provider": prov,
		"protocol": proto,
		"base_url": resolved_url,
		"model": resolved_model,
		"api_key": clean_key,
	}
	slot_configs[char_id] = cfg
	if persist:
		save_config()
	config_changed.emit()
	return cfg.duplicate(true)


func apply_slot_to_all(source_char_id: StringName, persist: bool = true) -> void:
	var src: Dictionary = get_slot_config(source_char_id)
	for cid: StringName in CharacterCatalog.get_ids():
		slot_configs[cid] = src.duplicate(true)
	if persist:
		save_config()
	config_changed.emit()


func reset_all_to_local(persist: bool = true) -> void:
	for cid: StringName in CharacterCatalog.get_ids():
		slot_configs[cid] = _make_default_slot_config()
	if persist:
		save_config()
	config_changed.emit()


func set_preferences(interval_sec: float, show_bubbles: bool, persist: bool = true) -> void:
	request_interval = clampf(interval_sec, MIN_REQUEST_INTERVAL, MAX_REQUEST_INTERVAL)
	show_thought_bubbles = show_bubbles
	if persist:
		save_config()
	config_changed.emit()


func is_config_api_ready(cfg: Dictionary, char_id: StringName = &"") -> bool:
	var prov: StringName = StringName(String(cfg.get("provider", "local")))
	if prov == &"local":
		return false
	var base_url: String = String(cfg.get("base_url", "")).strip_edges()
	var model_name: String = String(cfg.get("model", "")).strip_edges()
	if base_url.is_empty() or model_name.is_empty():
		return false
	var preset: Dictionary = get_provider_preset(prov)
	var needs_key: bool = bool(preset.get("requires_key", true))
	var lower_url: String = base_url.to_lower()
	if lower_url.begins_with("http://127.0.0.1") or lower_url.begins_with("http://localhost"):
		needs_key = false
	if needs_key:
		var key_str: String = resolve_api_key(char_id, cfg)
		if key_str.is_empty():
			return false
	return true


func is_slot_api_ready(char_id: StringName) -> bool:
	return is_config_api_ready(get_slot_config(char_id), char_id)


func get_configured_api_slot_count() -> int:
	var count: int = 0
	for cid: StringName in CharacterCatalog.get_ids():
		if is_slot_api_ready(cid):
			count += 1
	return count


func get_slot_short_model_label(char_id: StringName) -> String:
	var cfg: Dictionary = get_slot_config(char_id)
	var prov: StringName = StringName(String(cfg.get("provider", "local")))
	if prov == &"local":
		return "内置 AI"
	var model_name: String = String(cfg.get("model", "")).strip_edges()
	if model_name.is_empty():
		return String(get_provider_preset(prov).get("short", String(prov)))
	var slash_pos: int = model_name.rfind("/")
	var compact: String = model_name.substr(slash_pos + 1) if slash_pos >= 0 else model_name
	if compact.length() > 18:
		compact = compact.substr(0, 17) + "…"
	return compact


func get_slot_display_badge(char_id: StringName) -> String:
	var cfg: Dictionary = get_slot_config(char_id)
	var prov: StringName = StringName(String(cfg.get("provider", "local")))
	if prov == &"local":
		return "内置战术 AI"
	var short_prov: String = String(get_provider_preset(prov).get("short", String(prov)))
	var short_model: String = get_slot_short_model_label(char_id)
	var ready_prefix: String = "🧠 " if is_slot_api_ready(char_id) else "⚠缺Key "
	if short_model.to_lower().begins_with(short_prov.to_lower()):
		return "%s%s" % [ready_prefix, short_model]
	return "%s%s · %s" % [ready_prefix, short_prov, short_model]


func load_config(path: String = CONFIG_PATH) -> void:
	slot_configs.clear()
	provider_keys.clear()
	request_interval = DEFAULT_REQUEST_INTERVAL
	show_thought_bubbles = true
	for cid: StringName in CharacterCatalog.get_ids():
		slot_configs[cid] = _make_default_slot_config()

	var cfg_file := ConfigFile.new()
	if cfg_file.load(path) != OK:
		return

	var interval_val: Variant = cfg_file.get_value("general", "request_interval", DEFAULT_REQUEST_INTERVAL)
	if typeof(interval_val) in [TYPE_INT, TYPE_FLOAT]:
		request_interval = clampf(float(interval_val), MIN_REQUEST_INTERVAL, MAX_REQUEST_INTERVAL)
	var bubble_val: Variant = cfg_file.get_value("general", "show_thought_bubbles", true)
	if typeof(bubble_val) == TYPE_BOOL:
		show_thought_bubbles = bool(bubble_val)

	for prov: StringName in PROVIDER_ORDER:
		if prov == &"local":
			continue
		var k_val: Variant = cfg_file.get_value("provider_keys", String(prov), "")
		if typeof(k_val) in [TYPE_STRING, TYPE_STRING_NAME]:
			var ks: String = String(k_val).strip_edges()
			if not ks.is_empty():
				provider_keys[prov] = ks

	for cid: StringName in CharacterCatalog.get_ids():
		var sec: String = "slot_" + String(cid)
		if not cfg_file.has_section(sec):
			continue
		var prov := StringName(String(cfg_file.get_value(sec, "provider", "local")))
		if not PROVIDER_PRESETS.has(prov):
			prov = &"local"
		var preset: Dictionary = get_provider_preset(prov)
		var proto := StringName(String(cfg_file.get_value(sec, "protocol", String(preset.get("protocol", "openai")))))
		if not (proto in VALID_PROTOCOLS):
			proto = StringName(String(preset.get("protocol", "openai")))
		slot_configs[cid] = {
			"provider": prov,
			"protocol": proto,
			"base_url": String(cfg_file.get_value(sec, "base_url", String(preset.get("base_url", "")))).strip_edges(),
			"model": String(cfg_file.get_value(sec, "model", "")).strip_edges(),
			"api_key": String(cfg_file.get_value(sec, "api_key", "")).strip_edges(),
		}


func save_config(path: String = CONFIG_PATH) -> void:
	var cfg_file := ConfigFile.new()
	cfg_file.set_value("general", "request_interval", request_interval)
	cfg_file.set_value("general", "show_thought_bubbles", show_thought_bubbles)
	for prov_key: Variant in provider_keys.keys():
		var prov_s: String = String(prov_key)
		var val_s: String = String(provider_keys[prov_key]).strip_edges()
		if not val_s.is_empty():
			cfg_file.set_value("provider_keys", prov_s, val_s)
	for cid: StringName in CharacterCatalog.get_ids():
		var c: Dictionary = get_slot_config(cid)
		var sec: String = "slot_" + String(cid)
		cfg_file.set_value(sec, "provider", String(c.get("provider", "local")))
		cfg_file.set_value(sec, "protocol", String(c.get("protocol", "openai")))
		cfg_file.set_value(sec, "base_url", String(c.get("base_url", "")))
		cfg_file.set_value(sec, "model", String(c.get("model", "")))
		cfg_file.set_value(sec, "api_key", String(c.get("api_key", "")))
	var err: int = cfg_file.save(path)
	if err != OK:
		push_error("无法保存 AI 模型配置：%s（错误码 %d）" % [path, err])


## 构建标准 HTTP 请求参数（纯函数，便于测试与多协议统一调度）
func build_http_request_spec(
	slot_cfg: Dictionary,
	system_prompt: String,
	user_prompt: String,
	max_tokens: int = 120,
	char_id: StringName = &""
) -> Dictionary:
	var proto: StringName = StringName(String(slot_cfg.get("protocol", "openai")))
	var base_url: String = String(slot_cfg.get("base_url", "")).strip_edges()
	while base_url.ends_with("/"):
		base_url = base_url.substr(0, base_url.length() - 1)
	var model_name: String = String(slot_cfg.get("model", "")).strip_edges()
	var api_key: String = resolve_api_key(char_id, slot_cfg)
	var url: String = ""
	var headers: PackedStringArray = PackedStringArray(["Content-Type: application/json"])
	var payload: Dictionary = {}

	match proto:
		PROTOCOL_ANTHROPIC:
			url = base_url if base_url.ends_with("/messages") else (base_url + "/messages")
			if not api_key.is_empty():
				headers.append("x-api-key: " + api_key)
			headers.append("anthropic-version: 2023-06-01")
			payload = {
				"model": model_name,
				"max_tokens": max_tokens,
				"temperature": 0.4,
				"system": system_prompt,
				"messages": [
					{"role": "user", "content": user_prompt},
				],
			}
		PROTOCOL_GEMINI:
			var endpoint_base: String = base_url
			if not endpoint_base.contains(":generateContent"):
				endpoint_base = "%s/models/%s:generateContent" % [base_url, model_name]
			url = endpoint_base if api_key.is_empty() else ("%s?key=%s" % [endpoint_base, api_key.uri_encode()])
			payload = {
				"system_instruction": {
					"parts": [{"text": system_prompt}],
				},
				"contents": [
					{
						"role": "user",
						"parts": [{"text": user_prompt}],
					},
				],
				"generationConfig": {
					"temperature": 0.4,
					"maxOutputTokens": max_tokens,
				},
			}
		_:
			# OpenAI 兼容协议（DeepSeek / OpenAI / Grok / OpenRouter / 硅基流动 / Ollama / 自定义中转站）
			url = base_url if base_url.ends_with("/chat/completions") else (base_url + "/chat/completions")
			if not api_key.is_empty():
				headers.append("Authorization: Bearer " + api_key)
			if String(slot_cfg.get("provider", "")) == "openrouter":
				headers.append("HTTP-Referer: https://github.com/XYUUrbuu/Bubble-Fighter")
				headers.append("X-Title: Token Garden")
			payload = {
				"model": model_name,
				"temperature": 0.4,
				"max_tokens": max_tokens,
				"messages": [
					{"role": "system", "content": system_prompt},
					{"role": "user", "content": user_prompt},
				],
			}

	return {
		"url": url,
		"headers": headers,
		"body": JSON.stringify(payload),
		"protocol": proto,
	}


func _parse_json_dict_silent(text: String) -> Dictionary:
	var clean: String = text.strip_edges()
	if clean.is_empty():
		return {}
	var parser := JSON.new()
	if parser.parse(clean) != OK:
		return {}
	if parser.data is Dictionary:
		return parser.data as Dictionary
	return {}


## 从 OpenAI / Anthropic / Gemini 原始 JSON 响应提取模型文本并解析为标准战术指令
func parse_api_response(protocol: StringName, raw_body: String) -> Dictionary:
	var result: Dictionary = {
		"ok": false,
		"action": &"hold",
		"target": "nearest",
		"target_cell": Vector2i(-1, -1),
		"bomb": false,
		"dash": false,
		"say": "",
		"raw_text": "",
		"error": "",
	}
	var root: Dictionary = _parse_json_dict_silent(raw_body)
	if root.is_empty():
		result["error"] = "返回非 JSON 格式"
		return result
	if root.has("error"):
		var err_obj: Variant = root["error"]
		if err_obj is Dictionary:
			result["error"] = String((err_obj as Dictionary).get("message", "API 返回错误"))
		else:
			result["error"] = String(err_obj)
		return result

	var text_out: String = _extract_model_text(protocol, root)
	result["raw_text"] = text_out
	if text_out.is_empty():
		result["error"] = "模型返回空内容"
		return result

	var cleaned: String = _strip_think_and_fences(text_out)
	var json_slice: String = _extract_first_json_object(cleaned)
	var cmd: Dictionary = _parse_json_dict_silent(json_slice) if not json_slice.is_empty() else {}
	if cmd.is_empty():
		# 容错回退：即便模型没严格输出 JSON，仍可尝试提取合法动作关键词
		var fallback_action: StringName = _infer_action_from_text(cleaned)
		if fallback_action != &"":
			result["ok"] = true
			result["action"] = fallback_action
			result["say"] = cleaned.substr(0, mini(cleaned.length(), 12))
			return result
		result["error"] = "无法解析战术 JSON"
		return result
	var act_str: String = String(cmd.get("action", "hold")).strip_edges().to_lower()
	var act_sn := StringName(act_str)
	if not (act_sn in VALID_ACTIONS):
		act_sn = &"hunt" if bool(cmd.get("bomb", false)) else &"hold"
	result["ok"] = true
	result["action"] = act_sn

	var tgt_val: Variant = cmd.get("target", "nearest")
	if tgt_val is Array and (tgt_val as Array).size() >= 2:
		var arr: Array = tgt_val as Array
		result["target"] = "cell"
		result["target_cell"] = Vector2i(int(arr[0]), int(arr[1]))
	else:
		result["target"] = String(tgt_val).strip_edges().to_lower()

	result["bomb"] = bool(cmd.get("bomb", false))
	result["dash"] = bool(cmd.get("dash", false))
	var say_str: String = String(cmd.get("say", "")).strip_edges().replace("\n", " ")
	if say_str.length() > 16:
		say_str = say_str.substr(0, 16)
	result["say"] = say_str
	return result


func _extract_model_text(protocol: StringName, root: Dictionary) -> String:
	match protocol:
		PROTOCOL_ANTHROPIC:
			var content_arr: Variant = root.get("content", [])
			if content_arr is Array:
				for block: Variant in (content_arr as Array):
					if block is Dictionary and String((block as Dictionary).get("type", "")) == "text":
						return String((block as Dictionary).get("text", "")).strip_edges()
			return ""
		PROTOCOL_GEMINI:
			var cands: Variant = root.get("candidates", [])
			if cands is Array and not (cands as Array).is_empty():
				var first_cand: Variant = (cands as Array)[0]
				if first_cand is Dictionary:
					var content_d: Variant = (first_cand as Dictionary).get("content", {})
					if content_d is Dictionary:
						var parts: Variant = (content_d as Dictionary).get("parts", [])
						if parts is Array and not (parts as Array).is_empty():
							var p0: Variant = (parts as Array)[0]
							if p0 is Dictionary:
								return String((p0 as Dictionary).get("text", "")).strip_edges()
			return ""
		_:
			var choices: Variant = root.get("choices", [])
			if choices is Array and not (choices as Array).is_empty():
				var ch0: Variant = (choices as Array)[0]
				if ch0 is Dictionary:
					var msg: Variant = (ch0 as Dictionary).get("message", {})
					if msg is Dictionary:
						var txt: String = String((msg as Dictionary).get("content", "")).strip_edges()
						if not txt.is_empty():
							return txt
						return String((msg as Dictionary).get("reasoning_content", "")).strip_edges()
			return ""


func _strip_think_and_fences(raw_text: String) -> String:
	var s: String = raw_text.strip_edges()
	while true:
		var t_start: int = s.find("<think>")
		if t_start < 0:
			break
		var t_end: int = s.find("</think>", t_start)
		if t_end >= 0:
			s = (s.substr(0, t_start) + s.substr(t_end + 8)).strip_edges()
		else:
			s = s.substr(0, t_start).strip_edges()
			break
	if s.begins_with("```"):
		var nl: int = s.find("\n")
		if nl >= 0:
			s = s.substr(nl + 1)
		if s.ends_with("```"):
			s = s.substr(0, s.length() - 3)
	return s.strip_edges()


func _extract_first_json_object(text: String) -> String:
	var start: int = text.find("{")
	if start < 0:
		return ""
	var depth: int = 0
	var in_str: bool = false
	var escaped: bool = false
	for i: int in range(start, text.length()):
		var ch: String = text.substr(i, 1)
		if escaped:
			escaped = false
			continue
		if ch == "\\" and in_str:
			escaped = true
			continue
		if ch == "\"":
			in_str = not in_str
			continue
		if in_str:
			continue
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				return text.substr(start, i - start + 1)
	return ""


func _infer_action_from_text(text: String) -> StringName:
	var lower: String = text.to_lower()
	for act: StringName in VALID_ACTIONS:
		if lower.contains(String(act)):
			return act
	return &""


## 异步发起一次真实大模型战术决策请求，返回 request_id（0 表示未发起）
func request_tactical_decision(char_id: StringName, state_prompt: String, callback: Callable) -> int:
	var cfg: Dictionary = get_slot_config(char_id)
	if not is_config_api_ready(cfg, char_id):
		return 0
	return _dispatch_request(cfg, char_id, TACTICAL_SYSTEM_PROMPT, state_prompt, 120, false, callback)


## 异步测试当前表单中的 API 连通性（返回 {ok, latency_ms, http_code, message}）
func test_connection(slot_cfg: Dictionary, char_id: StringName, callback: Callable) -> int:
	if not is_config_api_ready(slot_cfg, char_id):
		if callback.is_valid():
			callback.call({
				"ok": false,
				"latency_ms": 0,
				"http_code": 0,
				"message": "请先选择提供商、填写模型名与接口地址（及所需 API Key）",
			})
		return 0
	var sys_p: String = "You are a connectivity probe. Reply ONLY with {\"action\":\"hold\",\"say\":\"连接正常\"}."
	var usr_p: String = "Ping"
	return _dispatch_request(slot_cfg, char_id, sys_p, usr_p, 48, true, callback)


func _dispatch_request(
	slot_cfg: Dictionary,
	char_id: StringName,
	system_prompt: String,
	user_prompt: String,
	max_tokens: int,
	is_probe: bool,
	callback: Callable
) -> int:
	var req_id: int = _next_request_id
	_next_request_id += 1
	var spec: Dictionary = build_http_request_spec(slot_cfg, system_prompt, user_prompt, max_tokens, char_id)
	var proto: StringName = spec["protocol"] as StringName
	var start_ms: int = Time.get_ticks_msec()

	if mock_responder.is_valid():
		var mock_res: Dictionary = mock_responder.call(slot_cfg, system_prompt, user_prompt) as Dictionary
		call_deferred("_deliver_mock_response", req_id, proto, start_ms, is_probe, mock_res, callback)
		return req_id

	var http := HTTPRequest.new()
	http.name = "LlmHttpReq_%d" % req_id
	http.timeout = REQUEST_TIMEOUT_SECONDS
	http.use_threads = true
	add_child(http)
	_active_requests[req_id] = http

	http.request_completed.connect(
		_on_http_completed.bind(req_id, proto, start_ms, is_probe, callback),
		CONNECT_ONE_SHOT
	)
	var err: int = http.request(
		String(spec["url"]),
		spec["headers"] as PackedStringArray,
		HTTPClient.METHOD_POST,
		String(spec["body"])
	)
	if err != OK:
		_cleanup_request(req_id)
		if callback.is_valid():
			if is_probe:
				callback.call({
					"ok": false,
					"latency_ms": Time.get_ticks_msec() - start_ms,
					"http_code": 0,
					"message": "发起网络请求失败（错误码 %d）" % err,
				})
			else:
				callback.call({"ok": false, "error": "request_error_%d" % err})
		return 0
	return req_id


func _deliver_mock_response(
	_req_id: int,
	proto: StringName,
	start_ms: int,
	is_probe: bool,
	mock_res: Dictionary,
	callback: Callable
) -> void:
	if not callback.is_valid():
		return
	var latency: int = maxi(Time.get_ticks_msec() - start_ms, 1)
	var http_code: int = int(mock_res.get("http_code", 200))
	var ok_net: bool = bool(mock_res.get("ok", true)) and http_code >= 200 and http_code < 300
	var raw_body: String = String(mock_res.get("body", ""))
	if not ok_net:
		var err_txt: String = String(mock_res.get("error", "HTTP %d" % http_code))
		if is_probe:
			callback.call({"ok": false, "latency_ms": latency, "http_code": http_code, "message": "连接失败：" + err_txt})
		else:
			callback.call({"ok": false, "error": err_txt})
		return
	var parsed: Dictionary = parse_api_response(proto, raw_body)
	if is_probe:
		var reply_preview: String = String(parsed.get("say", ""))
		if reply_preview.is_empty():
			reply_preview = String(parsed.get("raw_text", "")).substr(0, 20)
		callback.call({
			"ok": true,
			"latency_ms": latency,
			"http_code": http_code,
			"message": "连接成功（%dms）· 回复：%s" % [latency, reply_preview],
		})
	else:
		callback.call(parsed)


func _on_http_completed(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray,
	req_id: int,
	proto: StringName,
	start_ms: int,
	is_probe: bool,
	callback: Callable
) -> void:
	_cleanup_request(req_id)
	if not callback.is_valid():
		return
	var latency: int = Time.get_ticks_msec() - start_ms
	var raw_body: String = body.get_string_from_utf8()
	if result != HTTPRequest.RESULT_SUCCESS:
		var reason: String = "请求超时" if result == HTTPRequest.RESULT_TIMEOUT else ("网络错误 #%d" % result)
		if is_probe:
			callback.call({"ok": false, "latency_ms": latency, "http_code": response_code, "message": "连接失败：" + reason})
		else:
			callback.call({"ok": false, "error": reason})
		return
	if response_code < 200 or response_code >= 300:
		var err_msg: String = "HTTP %d" % response_code
		var parsed_err: Dictionary = _parse_json_dict_silent(raw_body)
		if parsed_err.has("error"):
			var eo: Variant = parsed_err["error"]
			if eo is Dictionary and (eo as Dictionary).has("message"):
				err_msg = "HTTP %d: %s" % [response_code, String((eo as Dictionary)["message"]).substr(0, 60)]
		if is_probe:
			callback.call({"ok": false, "latency_ms": latency, "http_code": response_code, "message": "鉴权或接口失败（%s）" % err_msg})
		else:
			callback.call({"ok": false, "error": err_msg})
		return

	var parsed: Dictionary = parse_api_response(proto, raw_body)
	if is_probe:
		var preview: String = String(parsed.get("say", ""))
		if preview.is_empty():
			preview = String(parsed.get("raw_text", "")).substr(0, 24)
		callback.call({
			"ok": true,
			"latency_ms": latency,
			"http_code": response_code,
			"message": "连接成功（%dms）· 回复：%s" % [latency, preview if not preview.is_empty() else "OK"],
		})
	else:
		callback.call(parsed)


func cancel_request(req_id: int) -> void:
	if req_id <= 0:
		return
	_cleanup_request(req_id)


func cancel_all_match_requests() -> void:
	var ids: Array = _active_requests.keys()
	for id_val: Variant in ids:
		_cleanup_request(int(id_val))


func get_active_request_count() -> int:
	return _active_requests.size()


func _cleanup_request(req_id: int) -> void:
	var node: HTTPRequest = _active_requests.get(req_id) as HTTPRequest
	_active_requests.erase(req_id)
	if node != null and is_instance_valid(node):
		node.cancel_request()
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()
