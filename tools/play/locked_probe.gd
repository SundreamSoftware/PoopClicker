extends CanvasLayer

const BASE := "__LOCKED_ORIGIN__"
var status := Label.new()

func _ready() -> void:
	layer = 100
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.position = Vector2(8, 30)
	status.add_theme_font_size_override("font_size", 14)
	status.add_theme_constant_override("outline_size", 5)
	status.text = "TEST | Checking backend..."
	add_child(status)
	var http := HTTPRequest.new()
	http.timeout = 20.0
	http.max_redirects = 0
	http.body_size_limit = 4096
	add_child(http)
	var ok := await probe(http, "/live", 200)
	if ok:
		ok = await probe(http, "/health", 503)
	status.text = "TEST | Backend OK | Billing OFF" if ok else "TEST | Backend lock unverified"
	print(status.text)
	http.queue_free()
	await get_tree().create_timer(12.0).timeout
	queue_free()

func probe(http: HTTPRequest, path: String, expected: int) -> bool:
	if http.request(BASE + path) != OK:
		return false
	var result: Array = await http.request_completed
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != expected:
		return false
	var data: Variant = JSON.parse_string(result[3].get_string_from_utf8())
	if not data is Dictionary:
		return false
	if expected == 200:
		return data.get("package") == "pl.sundreamsoftware.poopclicker" and data.get("billing_enabled") == false
	return data.get("configured") == false and data.get("error") == "billing_disabled"
