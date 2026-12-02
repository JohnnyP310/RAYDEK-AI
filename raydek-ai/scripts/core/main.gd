extends Node3D

var xr_Interface: XRInterface

@onready var server_client: Node = $ServerClient
@onready var person_marker: Node3D = $PersonMarker

func _ready() -> void:
	server_client.position_received.connect(_on_position_received)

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


## Mueve el marcador a la posición recibida del servidor.
## Conversión PROVISIONAL: se intercambian y y z, porque en el servidor la altura
## es z y en Godot es y. Cambiar cuando se defina el sistema de coordenadas.
func _on_position_received(server_position: Vector3) -> void:
	person_marker.position = Vector3(server_position.x, server_position.z, server_position.y)
	print("[main] PersonMarker movido a ", person_marker.position)
