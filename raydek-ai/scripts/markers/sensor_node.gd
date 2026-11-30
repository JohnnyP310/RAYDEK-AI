extends Node3D

@export var tamano: float = 0.15
@export var color: Color = Color(0.2, 0.6, 1.0, 1.0)
@export var etiqueta: String = "Nodo 1"

var _cubo: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	_crear_cubo()


func _crear_cubo() -> void:
	var malla := BoxMesh.new()
	malla.size = Vector3(tamano, tamano, tamano)

	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = color

	_cubo = MeshInstance3D.new()
	_cubo.name = "Cubo"
	_cubo.mesh = malla
	_cubo.material_override = _material
	
	_cubo.position.y = tamano / 2.0
	add_child(_cubo)


func set_color(nuevo_color: Color) -> void:
	color = nuevo_color
	if _material:
		_material.albedo_color = nuevo_color
