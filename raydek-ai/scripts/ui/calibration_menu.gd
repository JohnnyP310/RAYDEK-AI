extends Control
## Menú inicial y asistente de calibración de RAYDEK-AI.
##
## Solo se encarga de la interfaz: muestra los pasos al usuario y avisa
## con señales cuando confirma el Nodo 1 y cuando pulsa "Calibrar". No habla con el servidor ni
## controla los marcadores; eso lo coordina main.gd, que también le indica
## cuándo mostrar la espera (show_waiting) o un error (show_error).

## Se emite cuando el usuario pulsa "Siguiente" estando sobre el Nodo 1.
## main.gd guarda en ese momento la posición del visor.
signal node_1_confirmed
## Se emite cuando el usuario pulsa "Calibrar" mirando hacia el Nodo 2.
## main.gd guarda en ese momento la dirección de la vista.
signal calibration_requested

enum Step {
	START,           ## Menú inicial con el botón "Iniciar calibración".
	STAND_ON_NODE_1, ## "Párate sobre el Nodo 1" + "Siguiente".
	FACE_NODE_2,     ## "Mira hacia el Nodo 2" + "Calibrar".
	WAITING,         ## Petición enviada, esperando la respuesta del servidor.
}

var _step: Step = Step.START

@onready var _message_label: Label = %MessageLabel
@onready var _action_button: Button = %ActionButton


func _ready() -> void:
	_action_button.pressed.connect(_on_action_button_pressed)
	_show_step(Step.START)


## Lo llama main.gd tras enviar la petición: bloquea el botón mientras
## llega la respuesta del servidor.
func show_waiting() -> void:
	_show_step(Step.WAITING)


## Lo llama main.gd si la calibración falla: muestra el motivo y deja
## pulsar "Calibrar" otra vez.
func show_error(message: String) -> void:
	_show_step(Step.FACE_NODE_2)
	_message_label.text = message + "\nMira hacia el Nodo 2 y vuelve a intentarlo"


func _show_step(step: Step) -> void:
	_step = step
	_action_button.disabled = step == Step.WAITING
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
		Step.WAITING:
			_message_label.visible = true
			_message_label.text = "Calibrando, esperando al servidor..."
			_action_button.text = "Calibrando..."


func _on_action_button_pressed() -> void:
	match _step:
		Step.START:
			_show_step(Step.STAND_ON_NODE_1)
		Step.STAND_ON_NODE_1:
			node_1_confirmed.emit()
			_show_step(Step.FACE_NODE_2)
		Step.FACE_NODE_2:
			calibration_requested.emit()
