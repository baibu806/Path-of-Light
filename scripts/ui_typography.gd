class_name UITypography
extends RefCounted

const SANS_REGULAR := preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
const SANS_MEDIUM := preload("res://assets/fonts/HarmonyOS_Sans_SC_Medium.ttf")
const SANS_BOLD := preload("res://assets/fonts/HarmonyOS_Sans_SC_Bold.ttf")
const SERIF_DISPLAY := preload("res://assets/fonts/SourceHanSerifSC-SemiBold.otf")
const STORY := preload("res://assets/fonts/LXGWWenKai-Regular.ttf")


static func display(control: Control, size: int) -> void:
	control.add_theme_font_override("font", SERIF_DISPLAY)
	control.add_theme_font_size_override("font_size", size)


static func heading(control: Control, size: int) -> void:
	control.add_theme_font_override("font", SANS_BOLD)
	control.add_theme_font_size_override("font_size", size)


static func body(control: Control, size: int) -> void:
	control.add_theme_font_override("font", SANS_REGULAR)
	control.add_theme_font_size_override("font_size", size)


static func button(control: Control, size: int) -> void:
	control.add_theme_font_override("font", SANS_MEDIUM)
	control.add_theme_font_size_override("font_size", size)


static func story(control: Control, size: int) -> void:
	control.add_theme_font_override("font", STORY)


# 自绘 draw_string 用：返回对应字体对象（字号需在 draw_string 末尾单独传入）
static func body_font(_size: int) -> Font:
	return SANS_REGULAR


static func heading_font(_size: int) -> Font:
	return SANS_BOLD


static func display_font(_size: int) -> Font:
	return SERIF_DISPLAY
