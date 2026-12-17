class_name KnockedHud extends Control
## Shows the local player's bleed while knocked, in the health bar's place, with
## what the keys do. Runs on each peer for its own player only; binds itself on
## Events.local_player_ready.

var _knock: KnockComponent = null
var _controls: KnockControlsComponent = null

@onready var bar: ProgressBar = %Bar
@onready var value_label: Label = %ValueLabel
@onready var prompt_label: Label = %PromptLabel
@onready var give_up_bar: ProgressBar = %GiveUpBar

func _ready() -> void:
	visible = false
	set_process(false)
	Events.local_player_ready.connect(_on_local_player_ready)
	Events.local_player_knocked.connect(_on_knocked)
	Events.local_player_revived.connect(_close)
	Events.local_player_died.connect(_close)
	Events.local_player_respawned.connect(_close)

func _process(_delta: float) -> void:
	if !is_instance_valid(_knock):
		_close()
		return
	bar.max_value = _knock.max_bleed
	bar.value = _knock.bleed
	value_label.text = str(ceili(_knock.bleed))
	give_up_bar.value = _controls.give_up_progress if _controls else 0.0
	give_up_bar.visible = give_up_bar.value > 0.0
	bar.visible = _knock.state == KnockComponent.State.DOWN
	if _knock.state == KnockComponent.State.GETTING_UP:
		prompt_label.text = "Getting up"
		give_up_bar.visible = false
	elif _knock.is_paused:
		prompt_label.text = "Being revived"
	elif _knock.carrier != null:
		prompt_label.text = "Space to break free   Hold E to give up"
	else:
		prompt_label.text = "Hold E to give up"

func _on_local_player_ready(player: Player) -> void:
	_knock = KnockComponent.find_in(player)
	_controls = KnockControlsComponent.find_in(player)

func _on_knocked() -> void:
	if !_knock:
		return
	visible = true
	set_process(true)

func _close() -> void:
	visible = false
	set_process(false)
