extends Node3D

var xr_Interface: XRInterface

func _ready() -> void:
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
