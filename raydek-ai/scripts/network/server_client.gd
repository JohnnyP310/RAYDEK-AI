extends Node
## Cliente WebSocket que se conecta al servidor central de RAYDEK-AI
## y recibe los mensajes de detección (por ahora datos simulados).
##
## Solo se encarga de la comunicación: recibe el JSON, lo valida y emite
## señales. No mueve marcadores ni convierte coordenadas; eso lo hará
## otro componente cuando se defina el sistema de coordenadas.
##
## Formato actual del servidor (main.py, ruta /ws, 1 mensaje por segundo):
## {
##   "t_ms": 1733000000000,
##   "presence": true,
##   "prob": 0.91,
##   "zone": "B2",
##   "position": {"x": 1.4, "y": 2.2, "z": 0.0},
##   "confidence": 0.7
## }

## Se emite con cada mensaje válido (diccionario completo del servidor).
signal data_received(data: Dictionary)
## Se emite cuando el mensaje trae una posición válida.
## Valores tal cual los envía el servidor (x, y, z), SIN convertir a ejes de Godot.
signal position_received(position: Vector3)
signal connected
signal disconnected

## Dirección del servidor. En el PC: ws://127.0.0.1:8000/ws
## En Meta Quest 2 hay que poner la IP del PC en la red local, p. ej. ws://192.168.1.50:8000/ws
@export var server_url: String = "ws://127.0.0.1:8000/ws"
## Segundos de espera antes de intentar reconectar.
@export var reconnect_delay: float = 3.0
## Imprime en el panel Output cada posición recibida.
@export var debug_print: bool = true

var last_data: Dictionary = {}
var last_position: Vector3 = Vector3.ZERO

var _socket := WebSocketPeer.new()
var _was_open: bool = false
var _reconnect_timer: float = 0.0


func _ready() -> void:
	_connect_to_server()


func _process(delta: float) -> void:
	_socket.poll()

	match _socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _was_open:
				_was_open = true
				print("[ServerClient] Conectado a ", server_url)
				connected.emit()
			while _socket.get_available_packet_count() > 0:
				_handle_message(_socket.get_packet().get_string_from_utf8())

		WebSocketPeer.STATE_CLOSED:
			if _was_open:
				_was_open = false
				print("[ServerClient] Desconectado (código %d)" % _socket.get_close_code())
				disconnected.emit()
			_reconnect_timer -= delta
			if _reconnect_timer <= 0.0:
				_connect_to_server()


func _exit_tree() -> void:
	_socket.close()


func _connect_to_server() -> void:
	_reconnect_timer = reconnect_delay
	var error := _socket.connect_to_url(server_url)
	if error != OK:
		push_warning("[ServerClient] No se pudo iniciar la conexión a %s (error %d)" % [server_url, error])


func _handle_message(text: String) -> void:
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("[ServerClient] Mensaje no es un JSON válido: " + text)
		return

	var data: Dictionary = parsed
	last_data = data
	data_received.emit(data)

	var position: Variant = _parse_position(data.get("position"))
	if position == null:
		push_warning("[ServerClient] Mensaje sin 'position' válida: " + text)
		return

	last_position = position
	if debug_print:
		print("[ServerClient] Posición recibida: x=%.2f y=%.2f z=%.2f" % [position.x, position.y, position.z])
	position_received.emit(position)


## Devuelve un Vector3 con x, y, z del servidor, o null si faltan datos.
func _parse_position(raw: Variant) -> Variant:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var pos: Dictionary = raw
	for axis in ["x", "y", "z"]:
		var value: Variant = pos.get(axis)
		if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
			return null
	return Vector3(float(pos["x"]), float(pos["y"]), float(pos["z"]))
