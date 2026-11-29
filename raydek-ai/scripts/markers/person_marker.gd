extends Node3D

var hologram_material: StandardMaterial3D


func _ready():
	create_hologram_material()
	create_human()


func create_hologram_material():
	hologram_material = StandardMaterial3D.new()

	hologram_material.albedo_color = Color(0.05, 0.85, 1.0, 0.55)

	hologram_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	hologram_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	
	hologram_material.emission_enabled = true
	hologram_material.emission = Color(0.0, 0.8, 1.0)
	hologram_material.emission_energy_multiplier = 2.0


func create_capsule(part_name: String, radius: float, height: float,
		pos: Vector3, rot: Vector3 = Vector3.ZERO):

	var mesh_instance = MeshInstance3D.new()
	var capsule = CapsuleMesh.new()

	capsule.radius = radius
	capsule.height = height

	mesh_instance.name = part_name
	mesh_instance.mesh = capsule
	mesh_instance.material_override = hologram_material

	mesh_instance.position = pos
	mesh_instance.rotation_degrees = rot

	add_child(mesh_instance)


func create_head():
	var head = MeshInstance3D.new()
	var sphere = SphereMesh.new()

	sphere.radius = 0.18
	sphere.height = 0.36

	head.name = "Head"
	head.mesh = sphere
	head.material_override = hologram_material
	head.position = Vector3(0, 1.78, 0)

	add_child(head)


func create_human():
	create_head()

	create_capsule(
		"Torso",
		0.22,
		0.85,
		Vector3(0, 1.15, 0)
	)

	create_capsule(
		"LeftArm",
		0.09,
		0.72,
		Vector3(-0.43, 1.35, 0),
		Vector3(0, 0, 90)
	)

	create_capsule(
		"RightArm",
		0.09,
		0.72,
		Vector3(0.43, 1.35, 0),
		Vector3(0, 0, 90)
	)

	create_capsule(
		"LeftLeg",
		0.12,
		0.85,
		Vector3(-0.14, 0.43, 0)
	)

	create_capsule(
		"RightLeg",
		0.12,
		0.85,
		Vector3(0.14, 0.43, 0)
	)
