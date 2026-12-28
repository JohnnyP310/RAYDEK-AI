extends Node3D
## Marcador de la persona: un disco en el suelo que late suavemente, con la
## probabilidad de presencia encima. El color del disco depende de ella.

## Desde este porcentaje el marcador es amarillo; por debajo, rojo.
const PORCENTAJE_AMARILLO := 40
## Desde este porcentaje el marcador es verde.
const PORCENTAJE_VERDE := 80

const COLOR_ROJO := Color(1.0, 0.2, 0.2, 0.7)
const COLOR_AMARILLO := Color(1.0, 0.85, 0.1, 0.7)
const COLOR_VERDE := Color(0.2, 0.9, 0.3, 0.7)
## Si el servidor no envía una probabilidad válida.
const COLOR_SIN_DATO := Color(0.8, 0.8, 0.8, 0.7)

@export var radio: float = 0.3
@export var grosor: float = 0.01
@export var color: Color = COLOR_SIN_DATO
@export var pulsar: bool = true
## Cuánto crece el disco al latir (1.0 = nada).
@export var escala_pulso: float = 1.1
## Segundos que tarda en crecer, y otros tantos en encogerse.
@export var duracion_pulso: float = 1.2
## Altura (en metros) del texto sobre el suelo.
@export var altura_texto: float = 0.35

var _disco: MeshInstance3D
var _material: StandardMaterial3D
var _texto: Label3D

func _ready() -> void:
	_crear_disco()
	_crear_texto()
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


## Texto que siempre mira al usuario, con borde negro para leerse sobre la
## imagen real de las cámaras.
func _crear_texto() -> void:
	_texto = Label3D.new()
	_texto.name = "TextoProbabilidad"
	_texto.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_texto.font_size = 96
	_texto.outline_size = 24
	_texto.pixel_size = 0.002
	_texto.position.y = altura_texto
	_texto.visible = false
	add_child(_texto)


## La curva seno frena al llegar a cada extremo, así el latido no da tirones.
func _iniciar_pulso() -> void:
	var tween := create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_disco, "scale", Vector3(escala_pulso, 1.0, escala_pulso), duracion_pulso)
	tween.tween_property(_disco, "scale", Vector3.ONE, duracion_pulso)


## Muestra la probabilidad (de 0 a 1) como porcentaje y cambia el color.
## Un valor negativo significa "sin dato": se oculta el texto.
func set_probabilidad(probabilidad: float) -> void:
	_texto.visible = probabilidad >= 0.0
	if probabilidad < 0.0:
		set_color(COLOR_SIN_DATO)
		return

	# El color se decide con el porcentaje redondeado, el mismo que se lee.
	var porcentaje := roundi(clampf(probabilidad, 0.0, 1.0) * 100.0)
	_texto.text = "%d%%" % porcentaje
	if porcentaje < PORCENTAJE_AMARILLO:
		set_color(COLOR_ROJO)
	elif porcentaje < PORCENTAJE_VERDE:
		set_color(COLOR_AMARILLO)
	else:
		set_color(COLOR_VERDE)

func set_color(nuevo_color: Color) -> void:
	color = nuevo_color
	if _material:
		_material.albedo_color = nuevo_color
