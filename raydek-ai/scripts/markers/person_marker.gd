extends Node3D

@export var radio: float = 0.4
@export var grosor: float = 0.01
@export var color: Color = Color(1.0, 0.2, 0.2, 0.7)
@export var pulsar: bool = true

var _disco: MeshInstance3D
var _material: StandardMaterial3D

func _ready() -> void:
	_crear_disco()
	if pulsar:
		_iniciar_pulso()

func _crear_disco() -> void:
	var malla := CylinderMesh.new()
	malla.top_radius = radio
	malla.bottom_radius = radio
	malla.height = grosor
	malla.radial_segments = 48

	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = color

	_disco = MeshInstance3D.new()
	_disco.name = "Disco"
	_disco.mesh = malla
	_disco.material_override = _material
	
	_disco.position.y = grosor / 2.0
	add_child(_disco)


func _iniciar_pulso() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(_disco, "scale", Vector3(1.2, 1.0, 1.2), 0.6)
	tween.tween_property(_disco, "scale", Vector3.ONE, 0.6)

func set_color(nuevo_color: Color) -> void:
	color = nuevo_color
	if _material:
		_material.albedo_color = nuevo_color
