extends Node
## Cliente WebSocket que se conecta al servidor central de RAYDEK-AI
## y recibe los mensajes de detección (por ahora datos simulados).
##
## Solo se encarga de la comunicación: recibe el JSON, lo valida y emite
## señales. No mueve marcadores ni convierte coordenadas; eso lo hace
## main.gd.
##
## Mensajes del servidor (Servidor_WebSockets de Jason, rama calibracion-ws,
## ruta /ws). Todos llevan un campo "type":
##
##   person_position     servidor -> app  (1 por segundo, datos simulados)
##     {"type": "person_position", "t_ms": 1733000000000, "presence": true,
##      "prob": 0.91, "zone": "B2", "position": {"x": 1.4, "y": 2.2, "z": 0.0},
##      "confidence": 0.7}
##     Sin persona: "presence" es false y "zone", "position" y "confidence" son null.
##
##   calibration_request app -> servidor  (ver send_calibration_request)
##     {"type": "calibration_request"}
##
##   calibration_nodes   servidor -> app  (respuesta a calibration_request)
##     {"type": "calibration_nodes", "nodes": [{"id": 1, "x": 0.0, "y": 0.0, "z": 0.0}, ...]}
##     El servidor envía las 5 posiciones reales (pentágono, en metros, z = 0).
##     main.gd las convierte a ejes de Godot (intercambia y y z).

## Se emite con cada mensaje válido (diccionario completo del servidor).
signal data_received(data: Dictionary)
## Se emite cuando llega un "person_position" con una posición válida.
## Valores tal cual los envía el servidor (x, y, z), SIN convertir a ejes de Godot.
## probability es "prob" (de 0 a 1), o -1 si falta o no es un número.
signal position_received(position: Vector3, probability: float)
## Se emite cuando un "person_position" indica que no hay persona que mostrar:
## "presence" es false, o hay presencia pero el servidor no pudo ubicarla
## ("position" es null).
signal person_lost
## Se emite al recibir un "calibration_nodes" válido. Cada elemento del array es
## {"id": int, "position": Vector3}, con x, y, z tal cual los envía el servidor.
signal calibration_nodes_received(nodes: Array)
signal connected
signal disconnected

## Dirección del servidor. En el PC: ws://127.0.0.1:8000/ws
## En Meta Quest 2 hay que poner la IP del PC en la red local, p. ej. ws://192.168.1.50:8000/ws
@export var server_url: String = "ws://127.0.0.1:8000/ws"
## Si es true se conecta a server_url al iniciar. TEMPORAL: en main.tscn está
## en false porque la IP se escribe en el panel inicial (connect_to_ip).
@export var auto_connect: bool = true
## Segundos de espera antes de intentar reconectar.
@export var reconnect_delay: float = 3.0
## Imprime en el panel Output cada posición recibida.
@export var debug_print: bool = true

var last_data: Dictionary = {}
var last_position: Vector3 = Vector3.ZERO

var _socket := WebSocketPeer.new()
var _was_open: bool = false
var _reconnect_timer: float = 0.0
## false hasta que haya una dirección a la que conectarse.
var _active: bool = false


func _ready() -> void:
	if auto_connect:
		_active = true
		_connect_to_server()


func _process(delta: float) -> void:
	if not _active:
		return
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


func is_server_connected() -> bool:
	return _socket.get_ready_state() == WebSocketPeer.STATE_OPEN


## Envía {"type": "calibration_request"} al servidor. Devuelve false si no hay
## conexión abierta o el envío falla (en ese caso no se envió nada).
func send_calibration_request() -> bool:
	if not is_server_connected():
		push_warning("[ServerClient] No se puede pedir la calibración: sin conexión con el servidor")
		return false
	var error := _socket.send_text(JSON.stringify({"type": "calibration_request"}))
	if error != OK:
		push_warning("[ServerClient] Error %d al enviar la petición de calibración" % error)
		return false
	print("[ServerClient] Petición de calibración enviada")
	return true


## TEMPORAL (hasta tener IP fija): arma la URL con la IP escrita en el panel
## inicial y (re)inicia la conexión. Si falla, se sigue reintentando sola.
func connect_to_ip(ip: String) -> void:
	server_url = "ws://" + ip + ":8000/ws"
	_socket.close()
	_socket = WebSocketPeer.new()
	_was_open = false
	_active = true
	_connect_to_server()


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

	match data.get("type"):
		"person_position":
			_handle_person_position(data, text)
		"calibration_nodes":
			_handle_calibration_nodes(data, text)
		_:
			push_warning("[ServerClient] Mensaje con 'type' desconocido: " + text)


func _handle_person_position(data: Dictionary, text: String) -> void:
	var presence: Variant = data.get("presence")
	var has_null_position: bool = data.has("position") and data["position"] == null
	if (typeof(presence) == TYPE_BOOL and not presence) or has_null_position:
		person_lost.emit()
		return

	var position: Variant = _parse_position(data.get("position"))
	if position == null:
		push_warning("[ServerClient] Mensaje sin 'position' válida: " + text)
		return

	last_position = position
	if debug_print:
		print("[ServerClient] Posición recibida: x=%.2f y=%.2f z=%.2f" % [position.x, position.y, position.z])

	var raw_prob: Variant = data.get("prob")
	var has_prob: bool = typeof(raw_prob) == TYPE_FLOAT or typeof(raw_prob) == TYPE_INT
	position_received.emit(position, float(raw_prob) if has_prob else -1.0)


func _handle_calibration_nodes(data: Dictionary, text: String) -> void:
	var raw_nodes: Variant = data.get("nodes")
	if typeof(raw_nodes) != TYPE_ARRAY or (raw_nodes as Array).is_empty():
		push_warning("[ServerClient] Calibración sin lista 'nodes' válida: " + text)
		return

	var nodes: Array = []
	for raw_node: Variant in raw_nodes:
		var position: Variant = _parse_position(raw_node)
		var id: Variant = (raw_node as Dictionary).get("id") if typeof(raw_node) == TYPE_DICTIONARY else null
		if position == null or (typeof(id) != TYPE_INT and typeof(id) != TYPE_FLOAT):
			push_warning("[ServerClient] Calibración con un nodo inválido: " + text)
			return
		nodes.append({"id": int(id), "position": position})

	print("[ServerClient] Calibración recibida: %d nodos" % nodes.size())
	calibration_nodes_received.emit(nodes)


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
