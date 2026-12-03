extends Control
## Menú inicial y asistente de calibración de RAYDEK-AI.
##
## Solo se encarga de la interfaz: muestra los pasos al usuario y avisa
## con una señal cuando pulsa "Calibrar". No habla con el servidor ni
## controla los marcadores; eso lo coordina main.gd.

## Se emite cuando el usuario pulsa "Calibrar" en el último paso.
signal calibration_requested

enum Step {
	START,           ## Menú inicial con el botón "Iniciar calibración".
	STAND_ON_NODE_1, ## "Párate sobre el Nodo 1" + "Siguiente".
	FACE_NODE_2,     ## "Mira hacia el Nodo 2" + "Calibrar".
}

var _step: Step = Step.START

@onready var _message_label: Label = %MessageLabel
@onready var _action_button: Button = %ActionButton


func _ready() -> void:
	_action_button.pressed.connect(_on_action_button_pressed)
	_show_step(Step.START)


func _show_step(step: Step) -> void:
	_step = step
	match step:
		Step.START:
			_message_label.visible = false
			_action_button.text = "Iniciar calibración"
		Step.STAND_ON_NODE_1:
			_message_label.visible = true
			_message_label.text = "Párate sobre el Nodo 1"
			_action_button.text = "Siguiente"
		Step.FACE_NODE_2:
			_message_label.visible = true
			_message_label.text = "Mira hacia el Nodo 2"
			_action_button.text = "Calibrar"


func _on_action_button_pressed() -> void:
	match _step:
		Step.START:
			_show_step(Step.STAND_ON_NODE_1)
		Step.STAND_ON_NODE_1:
			_show_step(Step.FACE_NODE_2)
		Step.FACE_NODE_2:
			calibration_requested.emit()
