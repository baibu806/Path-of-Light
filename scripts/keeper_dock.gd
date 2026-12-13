extends Control

signal activated(index: int)
const Bag := preload("res://scripts/keeper_bag.gd")
const Style := preload("res://scripts/repair_panel_style.gd")
var equipped := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(9):
		var button := TextureButton.new()
		var r := _slot(i)
		button.position = r.position
		button.size = r.size
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(activated.emit.bind(i))
		button.mouse_entered.connect(_hover.bind(button,true))
		button.mouse_exited.connect(_hover.bind(button,false))
		add_child(button)
		var icon := TextureRect.new()
		var art := AtlasTexture.new()
		art.atlas = Bag.HUD
		art.region = Bag.TOOL_ART[i] if i < 5 else Bag.MENU_ART[i-5]
		icon.texture = art
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size = r.size-Vector2(26,26)
		icon.position = Vector2(13,13)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon)

func _hover(button: Control, active: bool) -> void:
	button.modulate = Color(1.35,1.25,1.1) if active else Color.WHITE

func _slot(i: int) -> Rect2:
	return Rect2(24+90*i if i<5 else 1158+90*(i-5),897,84,84)

func _draw() -> void:
	for i in range(9):
		var r := _slot(i)
		Style.recess(self,r)
		if i == equipped:
			Style.glow(self,r.get_center(),Vector2.ONE*66,Color("ffb11ac4"))
			Style.disc(self,Style.METAL,Vector2(r.get_center().x,r.end.y),Vector2.ONE*12,Vector2(462,421),Vector2.ONE*34)
