extends Panel

# ================= 字体设置 =================
const MY_FONT = preload("res://assets/fonts/HarmonyOS_Sans_SC_Regular.ttf")
# ============================================

@onready var left_vbox = $LeftPageScroll/LeftPageVBox
@onready var right_vbox = $RightPageScroll/RightPageVBox

func _ready():
	hide()
	# 左右两页的段落间距
	left_vbox.add_theme_constant_override("separation", 20)
	right_vbox.add_theme_constant_override("separation", 40)
	_build_close_button()

func refresh_log():
	# 清空左右两页的旧内容
	for child in left_vbox.get_children(): child.queue_free()
	for child in right_vbox.get_children(): child.queue_free()
	
	# ==========================
	# 1. 生成【左页】：当前任务
	# ==========================
	var current_data = GameData.logs_data[GameData.current_level]
	
	var left_title = Label.new()
	left_title.text = "当前正在维修"
	left_title.add_theme_font_size_override("font_size", 22)
	left_title.add_theme_color_override("font_color", Color(0.3, 0.15, 0.05))
	left_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_title.add_theme_font_override("font", MY_FONT)
	left_vbox.add_child(left_title)
	
	var left_text = RichTextLabel.new()
	left_text.bbcode_enabled = true
	left_text.fit_content = true
	left_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_text.custom_minimum_size.x = 280
	left_text.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	left_text.add_theme_color_override("default_color", Color(0.25, 0.15, 0.1))
	left_text.add_theme_constant_override("line_separation", 6)
	left_text.add_theme_font_override("normal_font", MY_FONT)
	
	# 左页显示当前任务
	left_text.text = "【" + current_data["title"] + "】\n" + current_data["task"]
	left_vbox.add_child(left_text)


	# ==========================
	# 2. 生成【右页】：历史维修记录
	# ==========================
	# 如果第一层都还没修完，右边先显示一句提示
	if GameData.completed_levels.size() == 0:
		var empty_text = RichTextLabel.new()
		empty_text.bbcode_enabled = true
		empty_text.fit_content = true
		empty_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_text.custom_minimum_size.x = 280
		empty_text.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		empty_text.add_theme_color_override("default_color", Color(0.4, 0.3, 0.2))
		empty_text.add_theme_font_override("normal_font", MY_FONT)
		empty_text.text = "（这里还空着……\n完成维修后，你的笔记会出现在这里。）"
		right_vbox.add_child(empty_text)
		return
		
	# 遍历所有已完成的层
	for level in GameData.completed_levels:
		var data = GameData.logs_data[level]
		
		var right_title = Label.new()
		right_title.text = "========== " + data["title"] + " =========="
		right_title.add_theme_font_size_override("font_size", 18)
		right_title.add_theme_color_override("font_color", Color(0.3, 0.15, 0.05))
		right_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		right_title.add_theme_font_override("font", MY_FONT)
		right_vbox.add_child(right_title)
		
		var right_text = RichTextLabel.new()
		right_text.bbcode_enabled = true
		right_text.fit_content = true
		right_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_text.custom_minimum_size.x = 280
		right_text.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		right_text.add_theme_color_override("default_color", Color(0.25, 0.15, 0.1))
		right_text.add_theme_constant_override("line_separation", 5)
		right_text.add_theme_font_override("normal_font", MY_FONT)
		
		# 右页显示维修记录和知识点
		var record_text: String = "【今日维修】\n" + data["repair"] + "\n"
		if level == 7 and not GameData.top_floor_record.is_empty():
			record_text += _top_record_text()
		record_text += "\n【今日小知识】\n" + data["knowledge"] + "\n"
		right_text.text = record_text
		right_vbox.add_child(right_text)
		
		# 底下加个分隔
		var spacer = Control.new()
		spacer.custom_minimum_size.y = 20
		right_vbox.add_child(spacer)


func _top_record_text() -> String:
	var rec: Dictionary = GameData.top_floor_record
	var out := "\n【本次结论】\n"
	if bool(rec.get("perfect", false)):
		out += "完美通关：全塔巡检全绿，各项参数均在最优区间。\n"
	else:
		out += "普通通关：船只安全返航。\n"
		if bool(rec.get("flaw", false)):
			out += "黄色隐患备注：下层设备存在小瑕疵，灯光存在不稳定现象。\n"
		if bool(rec.get("drift", false)):
			out += "本次点灯存在光束漂移扰动。\n"
	var params: Variant = rec.get("params", {})
	if params is Dictionary and not (params as Dictionary).is_empty():
		var p: Dictionary = params
		out += "\n【塔顶观测笔记】\n"
		var blocks: Array = p.get("blocks", [])
		var idx := 1
		for b in blocks:
			var label := ""
			match str(b.type):
				"short":
					label = "短闪"
				"long":
					label = "长闪"
				"gap":
					label = "暗间隔"
			out += "闪光块%d（%s）：%.1f 秒\n" % [idx, label, float(b.duration)]
			idx += 1
		out += "配重档位：%.1f\n" % float(p.get("weight", 0.0))
		out += "光束抖动等级：%.2f\n" % float(p.get("shake", 0.0))
	return out


# ================= 右上角金属风关闭按钮 =================
func _build_close_button() -> void:
	var close_btn := Button.new()
	close_btn.name = "CloseButton"
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(46, 46)
	close_btn.add_theme_font_override("font", MY_FONT)
	close_btn.add_theme_font_size_override("font_size", 22)
	close_btn.focus_mode = Control.FOCUS_NONE
	# 定位到书页右上角（相对本面板，先给初始值，实机核对后微调）
	close_btn.anchor_left = 0.0
	close_btn.anchor_top = 0.0
	close_btn.anchor_right = 0.0
	close_btn.anchor_bottom = 0.0
	close_btn.offset_left = 826
	close_btn.offset_top = 108
	close_btn.offset_right = 872
	close_btn.offset_bottom = 154
	# 三态金属配色
	var gold := Color(0.80, 0.62, 0.28)
	var gold_bright := Color(0.96, 0.82, 0.48)
	close_btn.add_theme_stylebox_override("normal", _metal_style(Color(0.20, 0.13, 0.08), gold))
	close_btn.add_theme_stylebox_override("hover", _metal_style(Color(0.34, 0.23, 0.12), gold_bright))
	close_btn.add_theme_stylebox_override("pressed", _metal_style(Color(0.13, 0.08, 0.05), gold))
	close_btn.add_theme_color_override("font_color", gold)
	close_btn.add_theme_color_override("font_hover_color", gold_bright)
	close_btn.add_theme_color_override("font_pressed_color", gold)
	close_btn.pressed.connect(hide)
	add_child(close_btn)


func _metal_style(fill: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 1)
	return sb
