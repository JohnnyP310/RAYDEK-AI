extends Node3D

var xr_Interface: XRInterface

## Contenedor que muestra el menú de calibración (panel 3D en VR o
## CanvasLayer en escritorio). Se oculta al terminar la calibración.
var _calibration_menu_container: Node
var _is_calibrated: bool = false

@onready var server_client: Node = $ServerClient
@onready var person_marker: Node3D = $PersonMarker
@onready var sensor_node: Node3D = $SensorNode
@onready var calibration_panel: XRToolsViewport2DIn3D = $CalibrationPanel

func _ready() -> void:
	server_client.position_received.connect(_on_position_received)

	# Durante la calibración no se muestran los marcadores.
	_set_markers_visible(false)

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
	menu.calibration_requested.connect(_on_calibration_requested)


func _on_calibration_requested() -> void:
	# TODO: enviar la solicitud de calibración al servidor cuando éste
	# admita mensajes desde la app (formato aún por definir con el servidor).
	print("[main] Calibración solicitada (simulada, no se envía nada al servidor)")
	_is_calibrated = true
	_calibration_menu_container.set("visible", false)
	_set_markers_visible(true)


func _set_markers_visible(value: bool) -> void:
	person_marker.visible = value
	sensor_node.visible = value


## Mueve el marcador a la posición recibida del servidor.
## Conversión PROVISIONAL: se intercambian y y z, porque en el servidor la altura
## es z y en Godot es y. Cambiar cuando se defina el sistema de coordenadas.
func _on_position_received(server_position: Vector3) -> void:
	person_marker.position = Vector3(server_position.x, server_position.z, server_position.y)
	if _is_calibrated:
		print("[main] PersonMarker movido a ", person_marker.position)
