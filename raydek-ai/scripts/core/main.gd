extends Node3D

## Escena reutilizable de cada nodo sensor. Se crea una instancia por cada
## nodo que devuelve el servidor en la calibración.
const SENSOR_NODE_SCENE: PackedScene = preload("res://scenes/markers/sensor_node.tscn")

## Altura (en metros, respecto a los ojos) del panel en "Confirmar
## calibración": queda por encima de la vista para no tapar los nodos.
const CONFIRM_PANEL_HEIGHT_OFFSET := 0.5

## Segundos que se espera la respuesta "calibration_nodes" antes de dar error.
@export var calibration_timeout: float = 5.0

var xr_Interface: XRInterface

## Contenedor que muestra el menú de calibración (panel 3D en VR o
## CanvasLayer en escritorio). Se oculta al terminar la calibración.
var _calibration_menu_container: Node
## El menú de calibración en sí (para mostrar la espera o un error).
var _calibration_menu: Node
var _is_calibrated: bool = false
var _waiting_calibration: bool = false
## Aumenta con cada petición para que un temporizador antiguo no dé error
## sobre una petición más nueva.
var _calibration_attempt: int = 0

## Posición del Nodo 1 en Godot: el suelo bajo el visor cuando el usuario
## pulsó "Siguiente" en el paso "Párate sobre el Nodo 1".
var _node_1_floor_position: Vector3 = Vector3.ZERO
var _has_node_1_position: bool = false
## Transformación calculada al pulsar "Calibrar"; se aplica cuando llega la
## respuesta del servidor.
var _pending_server_to_godot: Transform3D = Transform3D.IDENTITY
## Convierte una posición del sistema del equipo (metros; X del Nodo 1 al
## Nodo 2, Y hacia adentro del pentágono, Z arriba) a coordenadas de Godot.
var _server_to_godot: Transform3D = Transform3D.IDENTITY

@onready var server_client: Node = $ServerClient
@onready var xr_origin: XROrigin3D = $XROrigin3D
## Cámara del visor: su posición y orientación se usan para calibrar.
@onready var xr_camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var person_marker: Node3D = $PersonMarker
## Aquí se crean los SensorNode recibidos en la calibración.
@onready var sensor_nodes: Node3D = $SensorNodes
@onready var calibration_panel: XRToolsViewport2DIn3D = $CalibrationPanel
@onready var calibration_panel_follower: Node = $CalibrationPanelFollower
## Valores normales del panel, para restaurarlos al recalibrar.
@onready var _panel_height_offset: float = calibration_panel_follower.height_offset
@onready var _panel_follow_pitch: bool = calibration_panel_follower.follow_pitch
## TEMPORAL: panel inicial para escribir la IP del servidor.
@onready var server_ip_panel: XRToolsViewport2DIn3D = $ServerIpPanel

## Segundos que se espera la conexión antes de avisar en el panel de IP.
const SERVER_CONNECT_TIMEOUT := 5.0
var _server_ip_menu_container: Node
var _server_ip_menu: Node
var _server_connect_attempt: int = 0

func _ready() -> void:
	server_client.position_received.connect(_on_position_received)
	server_client.person_lost.connect(_on_person_lost)
	server_client.calibration_nodes_received.connect(_on_calibration_nodes_received)

	# Durante la calibración no se muestran los marcadores.
	person_marker.visible = false

	xr_Interface = XRServer.find_interface("OpenXR")

	if xr_Interface and xr_Interface.is_initialized():
		print("OpenXR iniciado")

		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

		get_viewport().transparent_bg = true
		get_viewport().use_xr = true

		var modes = xr_Interface.get_supported_environment_blend_modes()
		print("Modos disponibles: ", modes)

		if modes.has(XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND):
			print("Alpha Blend disponible: passthrough compatible")
		else:
			print("Alpha Blend NO disponible en este runtime")

	else:
		print("OpenXR no iniciado")

	_setup_calibration_menu(xr_Interface != null and xr_Interface.is_initialized())
	_setup_server_ip_menu(xr_Interface != null and xr_Interface.is_initialized())


## TEMPORAL (hasta tener IP fija): primero se pide la IP del servidor. El menú
## de calibración queda oculto hasta que la conexión se abre.
func _setup_server_ip_menu(xr_active: bool) -> void:
	var menu: Node
	if xr_active:
		menu = server_ip_panel.get_scene_instance()
		_server_ip_menu_container = server_ip_panel
	else:
		server_ip_panel.visible = false
		var canvas := CanvasLayer.new()
		canvas.name = "ServerIpMenuLayer"
		menu = server_ip_panel.scene.instantiate()
		canvas.add_child(menu)
		add_child(canvas)
		_server_ip_menu_container = canvas

	if menu == null or not menu.has_signal("ip_submitted"):
		push_error("[main] No se encontró el menú de IP; se muestra la calibración")
		_server_ip_menu_container.set("visible", false)
		return
	_server_ip_menu = menu
	_calibration_menu_container.set("visible", false)
	menu.ip_submitted.connect(_on_server_ip_submitted)
	server_client.connected.connect(_on_server_connected)


func _on_server_ip_submitted(ip: String) -> void:
	server_client.connect_to_ip(ip)
	_server_ip_menu.show_connecting(ip)

	_server_connect_attempt += 1
	var attempt := _server_connect_attempt
	await get_tree().create_timer(SERVER_CONNECT_TIMEOUT).timeout
	if attempt == _server_connect_attempt and not server_client.is_server_connected() \
			and _server_ip_menu_container.get("visible"):
		_server_ip_menu.show_error("No se pudo conectar a %s" % ip)


## Al abrirse la conexión se cambia del panel de IP al de calibración.
func _on_server_connected() -> void:
	if not _server_ip_menu_container.get("visible"):
		return
	_server_ip_menu.on_connected()
	_server_ip_menu_container.set("visible", false)
	_calibration_menu_container.set("visible", true)


## En VR el menú se ve en el panel 3D (CalibrationPanel) y se pulsa con el
## láser del mando derecho. Sin VR (pruebas en el editor) se muestra como
## interfaz 2D normal para poder usarlo con el ratón.
func _setup_calibration_menu(xr_active: bool) -> void:
	var menu: Node
	if xr_active:
		menu = calibration_panel.get_scene_instance()
		_calibration_menu_container = calibration_panel
	else:
		calibration_panel.visible = false
		var canvas := CanvasLayer.new()
		canvas.name = "CalibrationMenuLayer"
		menu = calibration_panel.scene.instantiate()
		canvas.add_child(menu)
		add_child(canvas)
		_calibration_menu_container = canvas

	if menu == null or not menu.has_signal("calibration_requested"):
		push_error("[main] No se encontró el menú de calibración")
		return
	_calibration_menu = menu
	menu.node_1_confirmed.connect(_on_node_1_confirmed)
	menu.calibration_requested.connect(_on_calibration_requested)
	menu.calibration_confirmed.connect(_on_calibration_confirmed)
	menu.recalibration_requested.connect(_on_recalibration_requested)


## Paso "Párate sobre el Nodo 1" → "Siguiente": el punto del suelo justo
## debajo del visor pasa a ser el origen (0, 0, 0) del sistema del equipo.
func _on_node_1_confirmed() -> void:
	var head := xr_camera.global_position
	_node_1_floor_position = Vector3(head.x, xr_origin.global_position.y, head.z)
	_has_node_1_position = true
	print("[main] Nodo 1 guardado en ", _node_1_floor_position)


## Paso "Mira hacia el Nodo 2" → "Calibrar": la dirección horizontal de la
## vista pasa a ser el eje X del equipo. Después se pide al servidor la
## posición de los nodos; la calibración termina en _on_calibration_nodes_received.
func _on_calibration_requested() -> void:
	if not _has_node_1_position:
		push_warning("[main] Se pidió calibrar sin haber guardado el Nodo 1")
		_calibration_menu.show_error("Falta guardar la posición del Nodo 1")
		return

	_pending_server_to_godot = _build_server_to_godot(
		_node_1_floor_position, _horizontal_view_direction())
	print("[main] Eje X (hacia el Nodo 2) guardado: ", _pending_server_to_godot.basis.x)

	if not server_client.send_calibration_request():
		_calibration_menu.show_error("Sin conexión con el servidor")
		return

	_waiting_calibration = true
	_calibration_attempt += 1
	_calibration_menu.show_waiting()

	var attempt := _calibration_attempt
	await get_tree().create_timer(calibration_timeout).timeout
	if _waiting_calibration and attempt == _calibration_attempt:
		_waiting_calibration = false
		push_warning("[main] El servidor no respondió a la calibración")
		_calibration_menu.show_error("El servidor no respondió")


## Respuesta del servidor: se crea un SensorNode por cada nodo recibido
## y se pide al usuario que confirme la calibración.
func _on_calibration_nodes_received(nodes: Array) -> void:
	if not _waiting_calibration:
		print("[main] Calibración recibida sin haberla pedido; se ignora")
		return
	_waiting_calibration = false

	_server_to_godot = _pending_server_to_godot
	_place_sensor_nodes(nodes)

	calibration_panel_follower.height_offset = CONFIRM_PANEL_HEIGHT_OFFSET
	calibration_panel_follower.follow_pitch = false
	_calibration_menu.show_confirmation()
	print("[main] %d nodos colocados; falta confirmar la calibración" % nodes.size())


## "Continuar": se cierra el menú y ya se puede mostrar a la persona.
func _on_calibration_confirmed() -> void:
	_is_calibrated = true
	_calibration_menu_container.set("visible", false)
	print("[main] Calibración confirmada")


## "Recalibrar": se descarta la calibración; el menú vuelve por sí solo al
## paso "Párate sobre el Nodo 1".
func _on_recalibration_requested() -> void:
	_is_calibrated = false
	_has_node_1_position = false
	person_marker.visible = false
	_clear_sensor_nodes()
	calibration_panel_follower.height_offset = _panel_height_offset
	calibration_panel_follower.follow_pitch = _panel_follow_pitch
	print("[main] Se repite la calibración")


## Se sacan del árbol antes de borrarlos para que los nuevos puedan usar
## los mismos nombres (SensorNode1, SensorNode2...).
func _clear_sensor_nodes() -> void:
	for old_node in sensor_nodes.get_children():
		sensor_nodes.remove_child(old_node)
		old_node.queue_free()


func _place_sensor_nodes(nodes: Array) -> void:
	_clear_sensor_nodes()

	for node_data: Dictionary in nodes:
		var sensor: Node3D = SENSOR_NODE_SCENE.instantiate()
		sensor.name = "SensorNode%d" % node_data["id"]
		sensor.etiqueta = "Nodo %d" % node_data["id"]
		sensor_nodes.add_child(sensor)
		sensor.global_position = _server_to_godot * (node_data["position"] as Vector3)
		print("[main] %s colocado en %s" % [sensor.name, sensor.global_position])


## Dirección horizontal (sin inclinación) hacia la que mira el visor.
func _horizontal_view_direction() -> Vector3:
	var view := xr_camera.global_basis
	var forward := -view.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		# Mirando justo arriba o abajo: la parte de arriba de la cámara
		# indica hacia dónde está orientada la cabeza.
		forward = view.y if view.z.y > 0.0 else -view.y
		forward.y = 0.0
	return forward.normalized()


## Transformación del sistema del equipo a Godot.
##   X del equipo (Nodo 1 → Nodo 2)       → dirección de la vista (horizontal)
##   Z del equipo (arriba)                → arriba en Godot (+Y)
##   Y del equipo (hacia adentro)         → arriba × X, a la izquierda de la vista
## Así se conserva el sentido antihorario de los nodos vistos desde arriba,
## y el origen (0, 0, 0) cae en el suelo sobre el Nodo 1.
func _build_server_to_godot(origin: Vector3, x_axis: Vector3) -> Transform3D:
	var z_axis := Vector3.UP
	var y_axis := z_axis.cross(x_axis)
	return Transform3D(Basis(x_axis, y_axis, z_axis), origin)


## Mueve el marcador a la posición recibida del servidor (solo tras calibrar),
## convertida con la misma transformación que los nodos.
func _on_position_received(server_position: Vector3, probability: float) -> void:
	if not _is_calibrated:
		return
	person_marker.global_position = _server_to_godot * server_position
	person_marker.set_probabilidad(probability)
	person_marker.visible = true
	print("[main] PersonMarker movido a ", person_marker.position)


## Sin persona (o sin posición conocida) no se deja el marcador en el último
## punto. Vuelve a mostrarse con la siguiente posición válida.
func _on_person_lost() -> void:
	if person_marker.visible:
		print("[main] Sin persona: PersonMarker oculto")
	person_marker.visible = false
