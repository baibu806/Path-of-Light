extends Control

signal solved

const Style := preload("res://scripts/repair_panel_style.gd")
const DIRECTIONS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const MASKS := [10, 3, 11, 1]
const FIXED := {Vector2i(0, 1): 9, Vector2i(1, 0): 10, Vector2i(2, 1): 3}
const GAPS := [Vector2i(0, 0), Vector2i(2, 0)]
const NAMES := ["直管", "弯管", "三通", "堵头"]
const GRID := Vector2(270, 205)
const CELL := 105.0
const ATLAS := preload("res://assets/ui/Floors/Floor02_Pipes/floor02_atlas.png")
const TEST := Rect2(366,538,100,90)
const RACK := [Vector2(155,217),Vector2(155,315),Vector2(155,412),Vector2(155,509)]
var pieces: Dictionary = {}
var selected := -1
var dragging := false
var cursor := Vector2.ZERO
var message := "挑选管件补上两处断口，右键旋转管件。"
var complete := false
var testing := false
var bypass := false
var pressure := 0.0
const ROUTE := Rect2(246,538,100,90)
const LOWER := [Vector2i(0,2),Vector2i(1,2),Vector2i(2,2)]
const DRAIN := Vector2i(1,1)

func _gaps() -> Array:
	return LOWER if bypass else GAPS

func _change_route() -> void:
	bypass = not bypass
	testing = false
	pieces[Vector2i(0,1)] = 12 if bypass else 9
	pieces[Vector2i(2,1)] = 6 if bypass else 3
	message = "下路已开，用弯管和直管绕行，三通需封口。" if bypass else "上路已开，用两个弯管接通原管路。"
	queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func reset() -> void:
	bypass = false
	pressure = 0.0
	pieces.clear()
	pieces.merge(FIXED)
	selected = -1
	dragging = false
	complete = false
	testing = false
	message = "挑选管件补上两处断口，右键旋转管件。"
	queue_redraw()

func _scale_factor() -> float:
	return minf(size.x / 724.0, size.y / 724.0)

func _native(p: Vector2) -> Vector2:
	return (p - (size - Vector2(724, 724) * _scale_factor()) * 0.5) / _scale_factor()

func _cell(p: Vector2) -> Vector2i:
	var grid_pos := (p - GRID) / CELL
	var c := Vector2i(floori(grid_pos.x), floori(grid_pos.y))
	return c if c in _gaps() or (bypass and c == DRAIN) else Vector2i(-1, -1)

func _rotate(mask: int) -> int:
	return ((mask << 1) | (mask >> 3)) & 15

# 放下管件时，自动挑选与相邻已装管道对接最多、悬空开口最少的朝向。
func _best_orientation(cell: Vector2i, base_mask: int) -> int:
	var best_mask := base_mask
	var best_metric := -999
	var current := base_mask
	for turn in range(4):
		var score := 0
		var open_count := 0
		for d in range(4):
			if (current & (1 << d)) == 0:
				continue
			open_count += 1
			var neighbor: Vector2i = cell + DIRECTIONS[d]
			if pieces.has(neighbor) and (int(pieces[neighbor]) & (1 << ((d + 2) % 4))) != 0:
				score += 1
		# 对接数权重最高，其次尽量减少悬空开口。
		var metric := score * 10 - open_count
		if metric > best_metric:
			best_metric = metric
			best_mask = current
		current = _rotate(current)
	return best_mask

func _gui_input(event: InputEvent) -> void:
	if complete:
		return
	if event is InputEventMouseMotion and dragging:
		cursor = _native(event.position)
		queue_redraw()
		return
	if not event is InputEventMouseButton:
		return
	var p := _native(event.position)
	var c := _cell(p)
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and pieces.has(c):
		pieces[c] = _rotate(pieces[c])
		testing = false
		message = "管段已旋转。检查接口是否接通。"
		queue_redraw()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		if ROUTE.has_point(p):
			_change_route()
			return
		if bypass and (p.distance_to(Vector2(322,255)) < 38 or p.distance_to(Vector2(532,255)) < 38):
			_change_route()
			return
		if p.distance_to(Vector2(360,80)) < 55:
			message = "下路中段用直管，或三通向上接堵头。" if bypass else "比较两侧管口，拖入弯管并右键调整方向。"
			queue_redraw()
			return
		for index in range(MASKS.size()):
			if p.distance_to(RACK[index]) < 47:
				selected = MASKS[index]
				dragging = true
				cursor = p
				queue_redraw()
				return
		if pieces.has(c):
			selected = pieces[c]
			pieces.erase(c)
			testing = false
			dragging = true
			cursor = p
			queue_redraw()
	elif dragging:
		dragging = false
		if c.x >= 0:
			# 自动旋转到对接最佳的朝向，降低新手旋转门槛。
			pieces[c] = _best_orientation(c, selected)
			testing = false
			message = "管件已就位，接口会自动对准；右键仍可手动旋转。"
		selected = -1
		queue_redraw()
		return
	if not event.pressed and TEST.has_point(p):
		check_network()

func check_network() -> void:
	testing = true
	var result := inspect_network()
	if result.success:
		complete = true
		message = "管路接通，水流抵达排水口。"
		queue_redraw()
		solved.emit()
	else:
		message = _diagnose()
		queue_redraw()

# 针对失败情况给出可操作的具体提示。
func _diagnose() -> String:
	if bypass:
		return "检查下路三个接口，三通多出的口要装堵头。"
	for gap in GAPS:
		if not pieces.has(gap):
			return "还有断口没有安装管件，先把两个断口都补上。"
	for gap in GAPS:
		var m := int(pieces[gap])
		var bits := 0
		for d in range(4):
			if (m & (1 << d)) != 0:
				bits += 1
		if bits == 1:
			return "堵头会封死管路，断口处请改用弯管接通两侧。"
		if bits == 3:
			return "三通带有多余开口会漏水，这里只需弯管接通两侧。"
		if bits == 2 and (m == 10 or m == 5):
			return "直管无法转弯对接，断口处请改用弯管。"
	# 管件类型正确但朝向没对上。
	return "有接口方向没对上，右键旋转管件，让接口对准相邻管道。"

func inspect_network() -> Dictionary:
	var start := Vector2i(0, 1)
	if not pieces.has(start) or (int(pieces[start]) & 8) == 0:
		return {"success": false, "wet": {}}
	var queue: Array[Vector2i] = [start]
	var wet := {start: 3}
	var reaches_exit := false
	var leaks := false
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		var mask := int(pieces[c])
		for d in range(4):
			if (mask & (1 << d)) == 0:
				continue
			var next: Vector2i = c + DIRECTIONS[d]
			if c == start and d == 3:
				continue
			if c == Vector2i(2, 1) and d == 1:
				reaches_exit = true
				continue
			if not pieces.has(next) or (int(pieces[next]) & (1 << ((d + 2) % 4))) == 0:
				leaks = true
			elif not wet.has(next):
				wet[next] = (d+2)%4
				queue.append(next)
	return {"success": reaches_exit and not leaks, "wet": wet}

var flow_time := 0.0

func _process(delta: float) -> void:
	if is_visible_in_tree() and (testing or pressure > 0 or not pieces.has(_gaps()[0])):
		var target := 1.0 if complete else (0.38 if testing else 0.0)
		pressure = move_toward(pressure,target,delta*3.2)
		flow_time = fmod(flow_time + delta, 1.0)
		queue_redraw()

func _draw_leaks(cell: Vector2i, center: Vector2) -> void:
	for d in range(4):
		var next: Vector2i = cell + DIRECTIONS[d]
		if (int(pieces[cell]) & (1 << d)) == 0 or (cell == Vector2i(0,1) and d == 3) or (cell == Vector2i(2,1) and d == 1):
			continue
		if int(pieces.get(next,0)) & (1 << ((d+2)%4)):
			continue
		var dir := Vector2(DIRECTIONS[d])
		for k in range(4):
			var t := fposmod(flow_time * 2 + k/4.0, 1)
			var p := center + dir * (CELL/2 + t*42) + Vector2.DOWN * (t*t*48)
			draw_circle(p,4-t*2,Color(0.50,0.90,1.0,1-t))

func _region(dst: Rect2, src: Rect2, tint := Color.WHITE) -> void:
	draw_texture_rect_region(ATLAS,dst,src,tint)

func _draw() -> void:
	var factor := _scale_factor()
	draw_set_transform((size-Vector2(724,724)*factor)*0.5,0,Vector2.ONE*factor)
	# The imported panel crop includes part of the neighbouring panel. Read the complete bezel.
	_region(Rect2(6,0,712,724),Rect2(845,0,643,724))
	_region(Rect2(90,158,127,480),Rect2(900,155,142,480))
	_region(Rect2(643,225,22,391),Rect2(1050,189,18,415))
	# Brickwork behind the live assembly, retaining the riveted frame.
	for row in range(8):
		_region(Rect2(237,179+row*54,408,55),Rect2(294,158,289,63),Color("c1c9d2"))
	_region(Rect2(237,605,408,11),Rect2(306,481,266,11))
	for x in [250,622]:
		_region(Rect2(x,186,18,337),Rect2(524,422,19,53))
		for y in [206,493]:
			_region(Rect2(x-6,y,30,17),Rect2(504,427,44,18))
	# Four recessed tool sockets. Both rack and cursor use the same cutouts.
	for i in range(4):
		_region(Rect2(94,169+97*i,122,95),Rect2(905,288,130,110))
		_region(Rect2(104,180+97*i,102,73),Rect2(973,300,19,9))
		_draw_pipe(RACK[i],MASKS[i],false,0.76)
	_region(Rect2(90,555,127,81),Rect2(904,562,132,71))
	Style.plate(self,Rect2(90,555,127,83))
	Style.caption(self,NAMES[MASKS.find(selected)] if dragging else "备件",595,110,155,22)
	Style.caption(self,"管路",92,115,235,26)
	Style.caption(self,"检修",92,115,490,26)
	# Suspend the supply run from the top beam.
	for x in [394,461]:
		draw_texture_rect_region(Style.THERMAL,Rect2(x-10,171,20,66),Rect2(213,179,23,71))
		Style.bolt(self,Vector2(x,169),11)
	if bypass:
		# Keep the isolated pipe behind the shutoff wheels on the return line.
		for x in [362,427,492]:
			_draw_pipe(Vector2(x,255),10,false,0.85)
		for pos in [Vector2(322,255),Vector2(532,255)]:
			Style.disc(self,ATLAS,pos,Vector2.ONE*38,Vector2(1616,380),Vector2.ONE*59)
	var wet: Dictionary = inspect_network().wet if testing else {}
	# Supply port and discharge elbow are permanent parts of the wall.
	_draw_pipe(Vector2(244,362.5),10,testing,0.66)
	Style.disc(self,ATLAS,Vector2(245,362.5),Vector2.ONE*38,Vector2(1105,223),Vector2.ONE*42)
	_region(Rect2(585,345,46,35),Rect2(945,221,51,35))
	_region(Rect2(600,380,31,80),Rect2(1358,242,26,52))
	Style.disc(self,ATLAS,Vector2(615,476),Vector2(38,30),Vector2(1379,573),Vector2(58,45),0,Color.WHITE if complete else Color("787b87"))
	Style.disc(self,ATLAS,Vector2(615,362.5),Vector2.ONE*30,Vector2(1616,380),Vector2.ONE*59,pressure*PI)
	if complete:
		_region(Rect2(602,392,26,77),Rect2(1366,477,26,77))
	for c in pieces:
		if (bypass and c.y == 0) or (not bypass and (c.y == 2 or c == DRAIN)):
			continue
		var center: Vector2 = GRID + (Vector2(c)+Vector2.ONE*0.5)*CELL
		_draw_pipe(center,pieces[c],wet.has(c),1.0,wet.get(c,3))

	for c in _gaps():
		if pieces.has(c):
			continue
		var center := GRID+(Vector2(c)+Vector2.ONE*0.5)*CELL
		for d in range(4):
			var neighbor: Vector2i = c+DIRECTIONS[d]
			if int(pieces.get(neighbor,0)) & (1<<((d+2)%4)):
				var mouth := center+Vector2(DIRECTIONS[d])*47
				Style.disc(self,ATLAS,mouth,Vector2.ONE*20,Vector2(1102,320),Vector2.ONE*23)
				if not testing and neighbor == Vector2i(0,1):
					var drop := mouth + Vector2(0,16+flow_time*flow_time*59)
					Style.glow(self,mouth,Vector2.ONE*19,Color("0594d3ae"))
					draw_circle(drop,4,Color(0.15,0.68,1.0,1-flow_time))
					draw_circle(drop-Vector2.ONE,1.6,Color(0.9,1,1,1-flow_time))
		if dragging and _cell(cursor) == c:
			draw_circle(center,39,Color(0.4,0.86,1,0.14))
	if testing and not complete:
		for c in wet:
			_draw_leaks(c,GRID+(Vector2(c)+Vector2.ONE*0.5)*CELL)
	# Physical selector, valve and pressure gauge.
	_region(Rect2(237,522,408,94),Rect2(288,157,291,81))
	_region(Rect2(237,518,408,9),Rect2(306,481,266,11))
	Style.disc(self,ATLAS,Vector2(296,581),Vector2.ONE*43,Vector2(1876,591),Vector2.ONE*61)
	Style.disc(self,ATLAS,Vector2(416,581),Vector2.ONE*43,Vector2(1616,380),Vector2.ONE*59,pressure*PI)
	Style.disc(self,ATLAS,Vector2(557,580),Vector2.ONE*45,Vector2(2046,242),Vector2.ONE*55)
	draw_circle(Vector2(557,580),23,Color("f3e6c5"))
	draw_line(Vector2(557,580),Vector2(557,580)+Vector2.from_angle(2.95+pressure*1.76)*27,Color("281910"),4,true)
	Style.bolt(self,Vector2(557,580),6)
	Style.caption(self,"换上路" if bypass else "换下路",531,95,296,17)
	Style.caption(self,"开阀",532,90,416,17)
	Style.plate(self,Rect2(80,633,565,44))
	Style.caption(self,message,655,520,362,19)
	if dragging and selected >= 0:
		var gap := _cell(cursor)
		if gap.x >= 0:
			_draw_pipe(GRID+(Vector2(gap)+Vector2.ONE*0.5)*CELL,_best_orientation(gap,selected),false)
		else:
			_draw_pipe(cursor,selected,false,0.8)
	draw_set_transform(Vector2.ZERO)

# Clip each painted brass part to its silhouette, so rotations never carry a tile of background.
const OUTLINES := [
	[927,215,943,215,943,221,999,221,999,215,1016,215,1016,261,999,261,999,255,943,255,943,261,927,261],
	[934,377,934,361,940,361,940,344,945,329,958,319,972,316,989,316,989,310,1005,310,1005,351,989,351,989,345,973,345,969,349,969,361,975,361,975,377],
	[926,423,943,423,943,429,996,429,996,423,1012,423,1012,465,996,465,996,458,984,458,984,478,990,478,990,493,950,493,950,478,956,478,956,458,943,458,943,465,926,465],
	[927,215,943,215,943,221,967,221,967,255,943,255,943,261,927,261]
]
const PIVOTS := [Vector2(972,238),Vector2(955,330),Vector2(970,444),Vector2(966,238)]
const BASE_TURNS := [0,-1,2,1]

func _draw_pipe(center: Vector2, mask: int, wet: bool, scale_factor := 1.0, inlet := 3) -> void:
	for i in range(MASKS.size()):
		var candidate: int = MASKS[i]
		for turn in range(4):
			if candidate == mask:
				var poly := PackedVector2Array()
				var uvs := PackedVector2Array()
				var shape: Array = OUTLINES[i]
				var angle: float = (BASE_TURNS[i]+turn)*PI/2
				for k in range(0,shape.size(),2):
					var pixel := Vector2(shape[k],shape[k+1])
					var offset: Vector2 = (pixel-PIVOTS[i])*[1.2,1.1,1.2,1.35][i]
					poly.append(center+offset.rotated(angle)*scale_factor)
					uvs.append(pixel/ATLAS.get_size())
				draw_colored_polygon(Transform2D(0,Vector2(2,4))*poly,Color(0,0,0,0.5))
				draw_polygon(poly,PackedColorArray([Color.WHITE]),uvs,ATLAS)
				if i == 3:
					Style.disc(self,ATLAS,center,Vector2.ONE*20*scale_factor,Vector2(1616,380),Vector2.ONE*23)
				if wet:
					_flow(center,mask,inlet,scale_factor)
				return
			candidate = _rotate(candidate)

func _flow(center: Vector2, mask: int, inlet: int, factor: float) -> void:
	var a := center + Vector2(DIRECTIONS[inlet])*52.5*factor
	for d in range(4):
		if d == inlet or not (mask & (1<<d)):
			continue
		var b := center + Vector2(DIRECTIONS[d])*52.5*factor
		var path := PackedVector2Array()
		for n in range(25):
			var t := n/24.0
			if mask in [3,6,9,12]:
				path.append(a.bezier_interpolate(center,center,b,t))
			else:
				path.append(a.lerp(center,t*2) if t < 0.5 else center.lerp(b,t*2-1))
		# Carry the painted discharge water through the bends with a moving UV strip.
		var strip := PackedVector2Array()
		var uv := PackedVector2Array()
		for n in range(path.size()):
			var tangent := path[mini(n+1,24)]-path[maxi(0,n-1)]
			var normal := tangent.normalized().orthogonal()*9*factor
			var v := 480.0+fposmod(n*2.0-flow_time*96,48.0)
			for side in [-1,1]:
				strip.append(path[n]+normal*side)
				uv.append(Vector2(1379+side*10,v)/ATLAS.get_size())
			if n > 0:
				var k := n*2
				draw_primitive(PackedVector2Array([strip[k-2],strip[k-1],strip[k+1],strip[k]]),PackedColorArray([Color.WHITE]),PackedVector2Array([uv[k-2],uv[k-1],uv[k+1],uv[k]]),ATLAS)
