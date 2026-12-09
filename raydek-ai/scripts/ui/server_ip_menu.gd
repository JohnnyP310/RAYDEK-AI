extends Control
## Panel para escribir la IP del servidor WebSocket (SOLUCIÓN TEMPORAL
## mientras el servidor no tenga una IP fija).
##
## Incluye un teclado numérico propio (0-9, ".", "Borrar") porque el teclado
## de XR Tools es un QWERTY completo en otro panel y envía las teclas al
## viewport principal, no a este panel.
##
## Solo se encarga de la interfaz: emite ip_submitted con la IP escrita y
## main.gd decide qué hacer (conectar, mostrar error, pasar a la calibración).
## La última IP con la que se conectó se guarda en user:// para no tener que
## escribirla cada vez.

## Se emite al pulsar "Conectar" con una IP válida (p. ej. "192.168.1.50").
signal ip_submitted(ip: String)

const SAVE_PATH := "user://server_ip.cfg"
const MAX_LENGTH := 15  # "255.255.255.255"
const KEYS := ["1", "2", "3", "Borrar", "4", "5", "6", ".", "7", "8", "9", "0"]

var _ip: String = ""

@onready var _ip_label: Label = %IpLabel
@onready var _status_label: Label = %StatusLabel
@onready var _keypad: GridContainer = %Keypad
@onready var _connect_button: Button = %ConnectButton


func _ready() -> void:
	for key: String in KEYS:
		var button := Button.new()
		button.text = key
		button.custom_minimum_size = Vector2(0, 64)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 26 if key == "Borrar" else 36)
		button.pressed.connect(_on_key_pressed.bind(key))
		_keypad.add_child(button)

	_connect_button.pressed.connect(_on_connect_pressed)
	_ip = _load_ip()
	_set_status("")
	_refresh()


## Lo llama main.gd tras enviar la IP.
func show_connecting(ip: String) -> void:
	_set_status("Conectando a %s..." % ip)
	_connect_button.disabled = true


## Lo llama main.gd si no se pudo conectar: permite corregir la IP.
func show_error(message: String) -> void:
	_set_status(message, true)
	_connect_button.disabled = false


## Lo llama main.gd al conectarse: guarda la IP para la próxima vez.
func on_connected() -> void:
	var config := ConfigFile.new()
	config.set_value("server", "ip", _ip)
	config.save(SAVE_PATH)


func _on_key_pressed(key: String) -> void:
	if key == "Borrar":
		_ip = _ip.left(-1)
	elif _ip.length() < MAX_LENGTH:
		_ip += key
	_connect_button.disabled = false
	_set_status("")
	_refresh()


func _on_connect_pressed() -> void:
	if not _is_valid_ip(_ip):
		_set_status("IP no válida (ej. 192.168.1.50)", true)
		return
	ip_submitted.emit(_ip)


func _refresh() -> void:
	_ip_label.text = _ip if not _ip.is_empty() else "_._._._"


func _set_status(text: String, is_error: bool = false) -> void:
	_status_label.text = text
	_status_label.modulate = Color(1, 0.45, 0.45) if is_error else Color.WHITE


func _is_valid_ip(ip: String) -> bool:
	var parts := ip.split(".")
	if parts.size() != 4:
		return false
	for part in parts:
		if part.is_empty() or not part.is_valid_int() or int(part) < 0 or int(part) > 255:
			return false
	return true


func _load_ip() -> String:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return ""
	return str(config.get_value("server", "ip", ""))
