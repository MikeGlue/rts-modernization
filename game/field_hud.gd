extends Control

const TEXT_MIN := 16
const TEXT_MAX := 24
const INK := Color("f6efdb")
const ACCENT := Color("9ee3d6")

@onready var brief: Label = $Brief/Column/Readout
@onready var session_buttons: HFlowContainer = $Brief/Column/Session
@onready var command_panel: PanelContainer = $Commands
@onready var actions: VBoxContainer = $Commands/Actions
@onready var status: Label = $Commands/Actions/Status
@onready var buildings: GridContainer = $Commands/Actions/Buildings
@onready var navigation: FlowContainer = $Navigation/Column/Buttons
@onready var help: PanelContainer = $Help
@onready var text_size_label: Label = $Navigation/Column/TextSize

var text_size := TEXT_MIN


func _ready() -> void:
	theme = Theme.new()
	for type in [&"Label", &"Button"]:
		theme.set_color("font_color", type, INK)
	theme.set_color("font_hover_color", &"Button", INK)
	theme.set_color("font_focus_color", &"Button", INK)
	theme.set_color("font_disabled_color", &"Button", Color("b4b8ac"))
	theme.set_constant("separation", &"VBoxContainer", 6)
	theme.set_constant("h_separation", &"FlowContainer", 5)
	theme.set_constant("v_separation", &"FlowContainer", 5)
	theme.set_stylebox("panel", &"PanelContainer", _surface(Color("252c28"), Color("535d51"), 10, 7))
	theme.set_stylebox("normal", &"Button", _surface(Color("313d37"), Color("58665b"), 9, 5))
	theme.set_stylebox("hover", &"Button", _surface(Color("3e4d44"), Color("849990"), 9, 5))
	theme.set_stylebox("pressed", &"Button", _surface(Color("233932"), ACCENT, 9, 5))
	theme.set_stylebox("disabled", &"Button", _surface(Color("2d3530"), Color("535d51"), 9, 5))
	var outline := _surface(Color.TRANSPARENT, ACCENT, 9, 5)
	outline.set_border_width_all(2)
	theme.set_stylebox("focus", &"Button", outline)
	set_text_size(TEXT_MIN)


func add_button(parent: Container, title: String, description: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.tooltip_text = description
	button.accessibility_name = title
	button.accessibility_description = description
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func set_text_size(points: int) -> void:
	text_size = clampi(points, TEXT_MIN, TEXT_MAX)
	theme.default_font_size = text_size
	text_size_label.text = "Text %d%%" % roundi(text_size * 100.0 / TEXT_MIN)


## Keeps the command box above a bottom screen strip of the given height. The controls guide is a
## temporary overlay and may cover the strip.
func reserve_bottom(height: float) -> void:
	command_panel.offset_top = -12.0 - height
	command_panel.offset_bottom = -12.0 - height


func _surface(fill: Color, edge: Color, horizontal: float, vertical: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_content_margin_all(vertical)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	return style
