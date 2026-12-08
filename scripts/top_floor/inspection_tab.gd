extends Control

const CFG := preload("res://scripts/top_floor/top_floor_config.gd")
const UI := preload("res://scripts/ui_typography.gd")

var host: Control
var lamps: Array[Control] = []
var name_labels: Array[Label] = []
var desc_labels: Array[Label] = []
var send_btn: Button
var base_positions: Array[Vector2] = []
var elapsed := 0.0
var running := false
var audio_a: AudioStreamPlayer
var audio_b: AudioStreamPlayer


func bind(h: Control) -> void:
	host = h
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	var hint := Label.new()
	hint.position = Vector2(20, 6)
	hint.size = Vector2(1200, 36)
	UI.body(hint, 20)
	hint.add_theme_color_override("font_color", CFG.MUTED)
	hint.text = "下发巡检信号，确认灯塔每一层系统的回应。站得稳、转得动、照得准，还要让远处的人认得出。"
	add_child(hint)

	# 六个系统行
	for i in range(CFG.SYSTEMS.size()):
		var y := 60 + i * 78
		var lamp := Lamp.new()
		lamp.position = Vector2(30, y)
		lamp.size = Vector2(40, 40)
		add_child(lamp)
		lamps.append(lamp)
		base_positions.append(lamp.position)

		var nm := Label.new()
		nm.position = Vector2(90, y + 2)
		nm.size = Vector2(180, 36)
		UI.heading(nm, 22)
		nm.add_theme_color_override("font_color", CFG.TEXT)
		nm.text = CFG.SYSTEMS[i].name
		add_child(nm)
		name_labels.append(nm)

		var desc := Label.new()
		desc.position = Vector2(280, y + 4)
		desc.size = Vector2(900, 36)
		UI.body(desc, 19)
		desc.add_theme_color_override("font_color", CFG.MUTED)
		desc.text = "等待巡检…"
		add_child(desc)
		desc_labels.append(desc)

	send_btn = Button.new()
	send_btn.position = Vector2(30, 560)
	send_btn.custom_minimum_size = Vector2(260, 60)
	UI.button(send_btn, 22)
	send_btn.text = "下发巡检信号"
	send_btn.pressed.connect(_on_send)
	add_child(send_btn)

	# 音效播放器
	audio_a = AudioStreamPlayer.new()
	audio_b = AudioStreamPlayer.new()
	add_child(audio_a)
	add_child(audio_b)


func on_show() -> void:
	_refresh()


func _refresh() -> void:
	var done := bool(host.state.inspection.done)
	for i in range(lamps.size()):
		var st: String = host.state.inspection.statuses[i]
		if not done:
			lamps[i].set_data("none", false)
		else:
			lamps[i].set_data(st, st == "yellow")
			desc_labels[i].text = _desc_text(i, st)
			desc_labels[i].add_theme_color_override("font_color", _status_color(st))
	send_btn.disabled = running or done


func _desc_text(i: int, st: String) -> String:
	match st:
		"green":
			return CFG.SYSTEMS[i].ok
		"yellow":
			return CFG.SYSTEMS[i].flaw
		"red":
			return "严重故障，本层操作已锁定，请返回下层排查修复"
	return "等待巡检…"


func _status_color(st: String) -> Color:
	match st:
		"green":
			return CFG.GREEN
		"yellow":
			return CFG.YELLOW
		"red":
			return CFG.RED
	return CFG.MUTED


func _on_send() -> void:
	if running or host.state.inspection.done:
		return
	running = true
	host.state.inspection.running = true
	send_btn.disabled = true
	host.show_message("巡检信号下发中，正在读取各层回应…")
	_play_sound()
	# 灯进入抖动
	for i in range(lamps.size()):
		var st: String = host.state.inspection.statuses[i]
		lamps[i].start_jitter(st == "yellow")
	elapsed = 0.0
	set_process(true)
	await get_tree().create_timer(2.3)
	_finish_inspection()


func _process(delta: float) -> void:
	if not running:
		return
	elapsed += delta
	for i in range(lamps.size()):
		var big: bool = host.state.inspection.statuses[i] == "yellow"
		var amp := 7.0 if big else 3.0
		var t := elapsed * 26.0 + i
		var off := Vector2(sin(t) * amp, cos(t * 1.3) * amp * 0.6)
		lamps[i].position = base_positions[i] + off
	if elapsed >= 2.3:
		set_process(false)


func _finish_inspection() -> void:
	running = false
	host.state.inspection.running = false
	host.state.inspection.done = true
	for i in range(lamps.size()):
		lamps[i].position = base_positions[i]
		lamps[i].stop_jitter()
	_refresh()
	if host.has_red():
		host.show_message("下层存在严重故障，请返回灯塔下层排查修复。", "error")
		host.play_sfx("ui/ui_error.wav", -8.0)
	else:
		host.show_message("巡检完成，无严重故障。可继续灯质与方位调试。", "ok")
		host.play_sfx("ui/ui_confirm.wav", -8.0)


func _play_sound() -> void:
	var crackle: AudioStream = load("res://assets/audio/sfx/floor_03/electric_crackle.wav")
	if crackle:
		audio_a.stream = crackle
		audio_a.volume_db = -8.0
		audio_a.play()
	var gear: AudioStream = load("res://assets/audio/sfx/floor_07/compass_rotate.wav")
	if gear:
		audio_b.stream = gear
		audio_b.volume_db = -12.0
		audio_b.pitch_scale = 0.7
		audio_b.play()


# 内部指示灯控件
class Lamp extends Control:
	var status := "none"
	var blink := false
	var jitter := false
	var t := 0.0

	func set_data(s: String, b: bool) -> void:
		status = s
		blink = b
		queue_redraw()

	func start_jitter(big: bool) -> void:
		jitter = true

	func stop_jitter() -> void:
		jitter = false
		queue_redraw()

	func _process(delta: float) -> void:
		t += delta
		if blink or jitter:
			queue_redraw()

	func _draw() -> void:
		var col: Color
		match status:
			"green":
				col = CFG.GREEN
			"yellow":
				# 黄色闪烁
				var on := fmod(t, 0.8) < 0.5
				col = CFG.YELLOW if on else CFG.YELLOW.darkened(0.4)
			"red":
				col = CFG.RED
			_:
				col = Color(0.35, 0.4, 0.45)
		var ctr := size * 0.5
		var r := 15.0
		if jitter:
			r = 14.0 + sin(t * 20.0) * 1.5
		draw_circle(ctr, r + 5.0, Color(col.r, col.g, col.b, 0.18))
		draw_circle(ctr, r, col)
		draw_arc(ctr, r + 4.0, 0, TAU, 32, Color(col.r, col.g, col.b, 0.5), 2.0)
