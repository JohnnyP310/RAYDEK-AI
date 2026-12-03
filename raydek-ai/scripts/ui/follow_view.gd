extends Node
## Mantiene un objeto 3D (por ejemplo, el panel del menú de calibración)
## siempre delante de la vista del usuario.
##
## Cada fotograma calcula un punto a `distance` metros delante de la cámara
## (las gafas en VR) y mueve el objeto hacia allí de forma suave, girándolo
## para que siempre mire al usuario. Si el objeto está oculto no hace nada.

## Objeto que debe seguir la vista.
@export var target: Node3D

## Distancia (en metros) entre los ojos del usuario y el objeto.
@export var distance: float = 1.2

## Desplazamiento vertical (en metros) respecto a la altura de los ojos.
## Un valor negativo lo deja un poco por debajo de la línea de la vista.
@export var height_offset: float = -0.1

## Si es true el objeto también sube y baja cuando el usuario mira arriba o
## abajo. Si es false solo gira a izquierda y derecha (queda a la altura de
## los ojos).
@export var follow_pitch: bool = true

## Rapidez con la que el objeto alcanza su posición. Más alto = más rápido.
## Un valor bajo hace que el movimiento sea más suave y menos mareante.
@export var follow_speed: float = 6.0

var _snapped: bool = false


func _process(delta: float) -> void:
	if target == null or not target.is_visible_in_tree():
		_snapped = false
		return

	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return

	var desired := _desired_transform(camera.global_transform)

	# La primera vez se coloca directamente, sin animación, para que el
	# panel no aparezca "volando" desde otro sitio.
	if not _snapped:
		target.global_transform = desired
		_snapped = true
		return

	var weight := 1.0 - exp(-follow_speed * delta)
	target.global_transform = target.global_transform.interpolate_with(desired, weight)


func _desired_transform(camera_transform: Transform3D) -> Transform3D:
	var forward := -camera_transform.basis.z
	if not follow_pitch:
		forward.y = 0.0
	if forward.length_squared() < 0.0001:
		# Mirando justo arriba o abajo sin seguir la inclinación: usar la
		# dirección "arriba" de la cámara para saber hacia dónde mira.
		forward = camera_transform.basis.y
		forward.y = 0.0
	forward = forward.normalized()

	var position := camera_transform.origin + forward * distance
	position.y += height_offset

	# El panel se ve por su cara +Z, así que su -Z debe apuntar en la misma
	# dirección que la vista. Se usa "arriba" del mundo para que el texto no
	# se incline al ladear la cabeza, salvo mirando casi en vertical.
	var up := Vector3.UP
	if absf(forward.dot(Vector3.UP)) > 0.95:
		up = camera_transform.basis.y
	return Transform3D(Basis.looking_at(forward, up), position)
