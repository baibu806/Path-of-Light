extends Control

signal solved
const Style := preload("res://scripts/repair_panel_style.gd")
const POINTS := [Vector2(135, 250), Vector2(135, 454), Vector2(260, 250), Vector2(340, 250), Vector2(435, 250), Vector2(515, 250), Vector2(570, 360), Vector2(570, 454)]
const ELECTRIC := Style.SWITCHBOARD
var wires: Array = []
var fuse_installed := false
var switch_on := false
var dragging := -1
var cursor := Vector2.ZERO
var message := "先断开开关，安装保险丝，再连接接线端。"
var complete := false
var spark := 0.0
var current_time := 0.0
var order := {}

func _process(delta: float) -> void:
	if is_visible_in_tree() and (spark > 0 or (switch_on and current_time < 0.45)):
		spark = maxf(0,spark-delta)
		current_time += delta
		queue_redraw()

func _cable(a: Vector2, b: Vector2, powered: bool, color_index := 0) -> void:
	var line := PackedVector2Array()
	var sag := minf(27,a.distance_to(b)*0.18)
	for n in range(21):
		var t := n/20.0
		line.append(a.lerp(b,t)+Vector2.DOWN*4*t*(1-t)*sag)
	var rubber: Color = [Color("cc2f23"),Color("1674c7"),Color("059b55")][color_index]
	draw_polyline(Transform2D(0,Vector2(1,4))*line,Color("050606bc"),15,true)
	draw_polyline(line,Color("090e12"),14,true)
	draw_polyline(line,rubber.darkened(0.55),11,true)
	draw_polyline(Transform2D(0,Vector2(0,-1))*line,rubber,8,true)
	draw_polyline(Transform2D(0,Vector2(0,-3))*line,Color("fff2a0") if powered else rubber.lightened(0.46),2,true)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func reset() -> void:
	spark = 0
	current_time = 0
	order.clear()
	wires.clear()
	fuse_installed = false
	switch_on = false
	dragging = -1
	complete = false
	message = "先断开开关，安装保险丝，再连接接线端。"
	queue_redraw()

func _scale_factor() -> float:
	return minf(size.x / 724.0, size.y / 724.0)

func _native(p: Vector2) -> Vector2:
	return (p - (size - Vector2(724, 724) * _scale_factor()) * 0.5) / _scale_factor()

func _terminal(p: Vector2) -> int:
	for i in range(POINTS.size()):
		if p.distance_to(POINTS[i]) <= 22:
			return i
	return -1

func _gui_input(event: InputEvent) -> void:
	if complete:
		return
	if event is InputEventMouseMotion and dragging >= 0:
		cursor = _native(event.position)
		queue_redraw()
		return
	if not event is InputEventMouseButton:
		return
	var p := _native(event.position)
	var terminal := _terminal(p)
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and terminal >= 0 and not switch_on:
		for i in range(wires.size() - 1, -1, -1):
			if terminal in wires[i]:
				wires.remove_at(i)
		queue_redraw()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		if p.distance_to(Style.HELP) < 38:
			message = "依次连通电源、开关、保险丝与灯泡，再回到电源。"
		elif Rect2(394, 300, 130, 135).has_point(p) and not switch_on:
			fuse_installed = true
			message = "保险丝已装入。拖动端子之间的导线。"
		elif Rect2(246, 290, 108, 180).has_point(p):
			switch_on = not switch_on
			if switch_on:
				_test_circuit()
			else:
				message = "电源已断开，可调整接线。"
		elif terminal >= 0:
			if switch_on:
				message = "先断开开关，再调整线路。"
			else:
				dragging = terminal
				cursor = p
	elif dragging >= 0:
		if terminal >= 0 and terminal != dragging:
			_connect(dragging, terminal)
		dragging = -1
	queue_redraw()

func _connect(a: int, b: int) -> void:
	for wire in wires:
		if a in wire or b in wire:
			message = "端子已接线；断电后右键端子可拆除。"
			return
	wires.append([a, b])
	message = "已连接。右键端子可拆除导线。"

func _reachable(avoid_lamp: bool, omit_switch := false, omit_fuse := false) -> bool:
	var links: Array = wires.duplicate(true)
	if switch_on and not omit_switch:
		links.append([2, 3])
	if fuse_installed and not omit_fuse:
		links.append([4, 5])
	if not avoid_lamp:
		links.append([6, 7])
	var seen := {0: 0}
	var queue: Array[int] = [0]
	while not queue.is_empty():
		var node: int = queue.pop_front()
		for link in links:
			if node not in link:
				continue
			var next: int = link[1] if link[0] == node else link[0]
			if not seen.has(next):
				seen[next] = int(seen[node]) + 1
				queue.append(next)
	if not avoid_lamp and not omit_switch and not omit_fuse:
		order = seen
	return seen.has(1)

func _test_circuit() -> void:
	current_time = 0.0
	order.clear()
	if _reachable(true):
		var through_fuse := fuse_installed and not _reachable(true,false,true)
		if through_fuse:
			fuse_installed = false
			spark = 0.42
		switch_on = false
		message = "保险丝已熔断，拆除短路线后重新安装。" if through_fuse else "检测到短路，开关已断开；检查导线。"
	elif _reachable(false) and not _reachable(false, true, false) and not _reachable(false, false, true):
		complete = true
		message = "回路闭合，灯亮了。"
		queue_redraw()
		solved.emit()
	else:
		message = "回路尚未闭合；断电后检查保险丝和导线。"

func _draw() -> void:
	var f := _scale_factor()
	draw_set_transform((size - Vector2(724, 724) * f) * 0.5, 0.0, Vector2.ONE * f)
	draw_texture_rect(ELECTRIC,Rect2(0,0,724,724),false)
	Style.header(self,"电路","检修",102)
	# Insulated backplate fitted inside the original distribution box.
	Style.masonry(self,Rect2(100,152,554,339))
	for x in [104,646]:
		draw_texture_rect_region(Style.METAL,Rect2(x-6,157,13,331),Rect2(161,153,13,80))
		for y in [174,319,470]:
			Style.bolt(self,Vector2(x,y))
	for x in [135,300,468,570]:
		draw_texture_rect_region(Style.METAL,Rect2(x-6,161,12,318),Rect2(161,153,13,80))
	Style.recess(self,Rect2(112,174,98,305))
	Style.recess(self,Rect2(219,175,158,300))
	Style.recess(self,Rect2(381,175,157,300))
	Style.recess(self,Rect2(542,175,99,300))
	Style.caption(self,"电源",203,74,161,19)
	Style.caption(self,"开关",203,110,299,19)
	Style.caption(self,"保险丝",203,114,460,19)
	Style.caption(self,"灯泡",203,70,591,18)
	draw_texture_rect_region(Style.METAL,Rect2(249,288,102,149),Rect2(523,312,134,233))
	if switch_on:
		Style.disc(self,Style.METAL,Vector2(302,319),Vector2.ONE*14,Vector2(462,421),Vector2.ONE*28)
		draw_texture_rect_region(Style.METAL,Rect2(265,332,72,93),Rect2(545,382,94,-139))
	draw_texture_rect_region(ELECTRIC,Rect2(398,311,124,83),Rect2(109,192,181,98),Color.WHITE if not fuse_installed else Color("54596a"))
	Style.caption(self,"已装入" if fuse_installed else "装入",421,93,460,17)
	for i in range(2):
		Style.disc(self,ELECTRIC,Vector2(165,315+72*i),Vector2.ONE*24,Vector2(361 if i==0 else 448,192),Vector2.ONE*26)
		Style.caption(self,"+" if i==0 else "−",314+72*i,40,165,22)
	Style.caption(self,"断开" if switch_on else "合闸",450,96,300,16)
	var lit := complete and current_time > 0.22
	var bulb := Vector2(592,270)
	var tint := Color.WHITE if lit else Color("686675")
	Style.disc(self,ELECTRIC,bulb,Vector2(25,27),Vector2(609,266),Vector2(20,21),0,tint)
	draw_texture_rect_region(ELECTRIC,Rect2(573,293,38,48),Rect2(594,285,30,36))
	Style.glow(self,bulb,Vector2.ONE*46,Color("ffbc4e7f") if lit else Color("16244160"))
	draw_texture_rect_region(Style.METAL,Rect2(586,341,12,112),Rect2(161,153,13,80))
	for y in [360,454]:
		Style.bolt(self,Vector2(592,y))
	if spark > 0:
		Style.glow(self,Vector2(472,250),Vector2(90,66),Color(1,0.55,0.12,spark*2))
	if lit:
		Style.glow(self,Vector2(592,270),Vector2(84,90),Color("ffb42f9a"))
	for i in range(wires.size()):
		var wire: Array = wires[i]
		var depth := mini(order.get(wire[0],99),order.get(wire[1],99))
		_cable(POINTS[wire[0]],POINTS[wire[1]],switch_on and current_time >= depth*0.045,i%3)
	if dragging >= 0:
		var target := _terminal(cursor)
		var snap: Vector2 = POINTS[target] if target >= 0 else cursor
		_cable(POINTS[dragging],snap,false,wires.size()%3)
		if target >= 0 and target != dragging:
			Style.glow(self,snap,Vector2.ONE*39,Color("8efaffbb"))
	if switch_on:
		draw_texture_rect_region(ELECTRIC,Rect2(260,244,80,12),Rect2(381,262,48,10))
	if fuse_installed:
		draw_texture_rect_region(ELECTRIC,Rect2(435,234,80,32),Rect2(148,215,125,49))
	for i in range(POINTS.size()):
		var point: Vector2 = POINTS[i]
		Style.disc(self,Style.METAL,point,Vector2.ONE*20,Vector2(391,421),Vector2.ONE*34)
		Style.socket(self,point,15)
		for wire in wires:
			if i in wire:
				Style.bolt(self,point,12)
				break
		if order.has(i) and switch_on and current_time >= order[i]*0.045:
			Style.glow(self,point,Vector2.ONE*22,Color("ffca5570"))
	Style.caption(self,message,639,515,362,20)
	draw_set_transform(Vector2.ZERO)
