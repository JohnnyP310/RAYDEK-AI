extends Node3D

## Escena reutilizable de cada nodo sensor. Se crea una instancia por cada
## nodo que devuelve el servidor en la calibración.
const SENSOR_NODE_SCENE: PackedScene = preload("res://scenes/markers/sensor_node.tscn")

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

@onready var server_client: Node = $ServerClient
@onready var person_marker: Node3D = $PersonMarker
## Aquí se crean los SensorNode recibidos en la calibración.
@onready var sensor_nodes: Node3D = $SensorNodes
@onready var calibration_panel: XRToolsViewport2DIn3D = $CalibrationPanel

func _ready() -> void:
	server_client.position_received.connect(_on_position_received)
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
	menu.calibration_requested.connect(_on_calibration_requested)


## El usuario pulsó "Calibrar": se pide al servidor la posición de los nodos.
## La calibración termina en _on_calibration_nodes_received.
func _on_calibration_requested() -> void:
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
## y se termina la calibración.
func _on_calibration_nodes_received(nodes: Array) -> void:
	if not _waiting_calibration:
		print("[main] Calibración recibida sin haberla pedido; se ignora")
		return
	_waiting_calibration = false

	_place_sensor_nodes(nodes)

	_is_calibrated = true
	_calibration_menu_container.set("visible", false)
	print("[main] Calibración completada con %d nodos" % nodes.size())


func _place_sensor_nodes(nodes: Array) -> void:
	# Si se vuelve a calibrar, se quitan los nodos anteriores.
	# Se sacan del árbol antes de borrarlos para que los nuevos puedan usar
	# los mismos nombres (SensorNode1, SensorNode2...).
	for old_node in sensor_nodes.get_children():
		sensor_nodes.remove_child(old_node)
		old_node.queue_free()

	for node_data: Dictionary in nodes:
		var sensor: Node3D = SENSOR_NODE_SCENE.instantiate()
		sensor.name = "SensorNode%d" % node_data["id"]
		sensor.etiqueta = "Nodo %d" % node_data["id"]
		sensor.position = _calibration_to_godot(node_data["position"])
		sensor_nodes.add_child(sensor)
		print("[main] %s colocado en %s" % [sensor.name, sensor.position])


## Conversión PROVISIONAL de las posiciones de los nodos de calibración.
## Las posiciones falsas actuales ya vienen en ejes de Godot (y = altura),
## así que se usan tal cual. Cambiar cuando se defina el sistema de coordenadas.
func _calibration_to_godot(server_position: Vector3) -> Vector3:
	return server_position


## Mueve el marcador a la posición recibida del servidor (solo tras calibrar).
## Conversión PROVISIONAL: se intercambian y y z, porque en el servidor la altura
## es z y en Godot es y. Cambiar cuando se defina el sistema de coordenadas.
func _on_position_received(server_position: Vector3) -> void:
	if not _is_calibrated:
		return
	person_marker.position = Vector3(server_position.x, server_position.z, server_position.y)
	person_marker.visible = true
	print("[main] PersonMarker movido a ", person_marker.position)
