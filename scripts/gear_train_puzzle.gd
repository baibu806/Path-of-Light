extends Control

signal solved
const Style := preload("res://scripts/repair_panel_style.gd")
const CENTERS := [Vector2(180, 330), Vector2(300, 330), Vector2(460, 330)]
const RADII := [50.0, 70.0, 90.0]
const TEETH := [10, 14, 18]
const TRAY := [Vector2(140, 565), Vector2(285, 565), Vector2(430, 565)]
var metal_texture: Texture2D
var slots := [-1, -1, -1]
var picked := -1
var cursor := Vector2.ZERO
var running := false
var reverse_train := false
var moving_axle := false
const SELECTOR := Rect2(275,465,96,42)

func _center(i: int) -> Vector2:
	return Vector2(340,330) if reverse_train and i == 1 else CENTERS[i]

var fitting := -1
var seat_time := 0.0
var belt_angle := 0.0
const PULLEY := Vector2(583,214)
var elapsed := 0.0
var speeds := [0.0, 0.0, 0.0]
var angles := [0.0, 0.0, 0.0]
var message := "把齿轮拖到轴上，啮合后试转。"

func _ready() -> void:
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			running = false
			picked = -1
	)
	mouse_filter = Control.MOUSE_FILTER_STOP

	metal_texture = load("res://assets/ui/Floors/Floor03_Gears/Panels/gear_replacement.png")

func reset() -> void:
	reverse_train = false
	moving_axle = false
	fitting = -1
	seat_time = 0
	belt_angle = 0
	slots = [-1, -1, -1]
	picked = -1
	running = false
	elapsed = 0.0
	speeds = [0.0, 0.0, 0.0]
	angles = [0.0, 0.0, 0.0]
	message = "把齿轮拖到轴上，啮合后试转。"
	queue_redraw()

func _scale_factor() -> float:
	return minf(size.x / 724.0, size.y / 724.0)

func _native(p: Vector2) -> Vector2:
	return (p - (size - Vector2(724, 724) * _scale_factor()) * 0.5) / _scale_factor()

func _gui_input(event: InputEvent) -> void:
	if running:
		return
	if event is InputEventMouseMotion and moving_axle:
		reverse_train = _native(event.position).x >= 320
		queue_redraw()
		return
	if event is InputEventMouseMotion and picked >= 0:
		cursor = _native(event.position)
		queue_redraw()
		return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var p := _native(event.position)
	if event.pressed:
		if SELECTOR.has_point(p):
			moving_axle = true
			return
		if p.distance_to(Style.HELP) < 38:
			message = "比较轴距和齿轮大小，让相邻齿轮边缘接触。"
			queue_redraw()
			return
		if p.distance_to(Vector2(578,570)) <= 54:
			start_test()
			return
		for i in range(3):
			if slots[i] >= 0 and p.distance_to(_center(i)) <= RADII[slots[i]]:
				picked = slots[i]
				slots[i] = -1
				cursor = p
				queue_redraw()
				return
		for i in range(3):
			if i not in slots and p.distance_to(TRAY[i]) <= 40:
				picked = i
				cursor = p
				queue_redraw()
				return
	elif moving_axle:
		moving_axle = false
		reverse_train = p.x >= 320
		message = "中轴靠右，大轮在左端。" if reverse_train else "中轴靠左，小轮在左端。"
		queue_redraw()
	elif picked >= 0:
		for i in range(3):
			if p.distance_to(_center(i)) <= 45:
				slots[i] = picked
				fitting = i
				seat_time = 0.24
				break
		picked = -1
		queue_redraw()

func transmission() -> Dictionary:
	if slots.has(-1):
		return {"valid": false, "reason": "还有空轴，先安装齿轮。"}
	var links := [[], [], []]
	for i in range(3):
		for j in range(i + 1, 3):
			var distance: float = _center(i).distance_to(_center(j))
			var expected: float = RADII[slots[i]] + RADII[slots[j]]
			if distance < expected - 2.0:
				return {"valid": false, "reason": "齿轮互相挤压，无法转动。"}
			if absf(distance - expected) <= 2.0:
				links[i].append(j)
				links[j].append(i)
	var velocity := [0.0, 0.0, 0.0]
	var visited := {0: true}
	var queue: Array[int] = [0]
	velocity[0] = 1.0
	while not queue.is_empty():
		var node: int = queue.pop_front()
		for next in links[node]:
			var next_speed: float = -velocity[node] * RADII[slots[node]] / RADII[slots[next]]
			if visited.has(next):
				if absf(velocity[next] - next_speed) > 0.01:
					return {"valid": false, "reason": "传动方向冲突，机构卡住了。"}
			else:
				visited[next] = true
				velocity[next] = next_speed
				queue.append(next)
	if visited.size() < 3:
		return {"valid": false, "reason": "部分齿轮没有啮合，动力无法传到末端。"}
	return {"valid": true, "speeds": velocity}

func start_test() -> void:
	var result := transmission()
	if not result.valid:
		message = result.reason
		queue_redraw()
		return
	speeds = result.speeds
	# Centre the outer teeth on the shaft line and the middle gaps opposite them.
	for i in range(3):
		angles[i] = (0.125 if i == 1 else -0.375) * TAU / TEETH[slots[i]]
	running = true
	elapsed = 0.0
	message = "传动已接通，相邻齿轮反向转动。"
	queue_redraw()

func _process(delta: float) -> void:
	if seat_time > 0:
		seat_time = maxf(0,seat_time-delta)
		queue_redraw()
	if not running:
		return
	var before: float = angles[2]
	elapsed += delta
	for i in range(3):
		angles[i] += float(speeds[i]) * delta * smoothstep(0.0, 0.38, elapsed) * smoothstep(0.0, 0.45, 3.0 - elapsed)
	belt_angle += (angles[2]-before)*0.6
	queue_redraw()
	if elapsed >= 3.0:
		running = false
		solved.emit()

func _draw() -> void:
	var f := _scale_factor()
	draw_set_transform((size - Vector2(724, 724) * f) * 0.5, 0.0, Vector2.ONE * f)
	draw_texture_rect(Style.DRIVE,Rect2(0,0,724,724),false)
	Style.header(self,"齿轮","传动",78)
	# The cast housing isolates the operating gears from the stationary train.
	Style.recess(self,Rect2(92,177,547,298))
	Style.masonry(self,Rect2(111,196,509,259))
	for x in [127,592]:
		draw_texture_rect_region(Style.DRIVE,Rect2(x,199,22,253),Rect2(165,168,24,32))
		for y in [215,439]:
			Style.bolt(self,Vector2(x+11,y),12)
	for i in range(3):
		var x := _center(i).x
		draw_texture_rect_region(metal_texture,Rect2(x-14,198,28,129),Rect2(111,323,26,76))
		var lamp := Vector2(x,217)
		Style.disc(self,metal_texture,lamp,Vector2.ONE*21,Vector2(471 if slots[i]>=0 else 139,633),Vector2.ONE*35)
	Style.rail(self,141,330,448)
	Style.rail(self,128,485,472)
	var slider := Vector2(_center(1).x,485)
	draw_texture_rect_region(Style.DRIVE,Rect2(slider.x-12,334,24,151),Rect2(165,168,24,32))
	Style.disc(self,Style.SOURCE,slider,Vector2.ONE*26,Vector2(206,474),Vector2.ONE*31)
	Style.caption(self,"‹",485,36,slider.x-42,32)
	Style.caption(self,"›",485,36,slider.x+42,32)
	for i in range(3):
		var center := _center(i)
		Style.glow(self,center,Vector2.ONE*90,Color("040710cf"))
		Style.disc(self,metal_texture,_center(i),Vector2.ONE*34,Vector2(470,491),Vector2.ONE*59)
		if slots[i] >= 0:
			var squash := sin(seat_time*31.0)*seat_time*0.65 if fitting == i else 0.0
			_draw_gear(_center(i),slots[i],angles[i],1.0+squash)
			if running:
				var arm := Vector2.from_angle(angles[i]) * float(RADII[slots[i]])
				Style.bolt(self,center + arm * 0.60, 6)
		if picked >= 0 and cursor.distance_to(_center(i)) <= 45:
			draw_arc(_center(i), RADII[picked], 0, TAU, 64, Color("ffd681"), 2, true)
	if slots[2] >= 0:
		var shaft: Vector2 = CENTERS[2]
		var axis := (PULLEY-shaft).normalized()
		for side in [-1,1]:
			var normal := axis.rotated(side*acos(-12.0/shaft.distance_to(PULLEY)))
			var a := shaft+normal*18
			var b := PULLEY+normal*30
			draw_line(a,b,Color("24180f"),8,true)
			draw_line(a,b,Color("a8733a"),3,true)
			for j in range(9):
				draw_circle(a.lerp(b,fposmod(j/9.0-side*belt_angle*30/shaft.distance_to(PULLEY),1)),1.5,Color("edd294"))
		Style.socket(self,shaft,18)
	Style.disc(self,Style.DRIVE,PULLEY,Vector2.ONE*36,Vector2(504,224),Vector2.ONE*34,belt_angle)
	Style.recess(self,Rect2(66,505,590,155))
	for i in range(3):
		Style.recess(self,Rect2(TRAY[i]-Vector2(63,53),Vector2(126,106)))
		if i not in slots and i != picked:
			_draw_gear(TRAY[i], i, 0, 0.49)
		else:
			Style.socket(self,TRAY[i],19)
	Style.disc(self,Style.THERMAL,Vector2(578,570),Vector2.ONE*50,Vector2(488,595),Vector2.ONE*63)
	Style.banner(self,Rect2(73,622,577,60))
	Style.caption(self, message,650,504,362,20)
	if picked >= 0:
		_draw_gear(cursor, picked, 0, 0.65)
	draw_set_transform(Vector2.ZERO)

func _draw_gear(center: Vector2, gear: int, angle: float, scale_value: float) -> void:
	var r: float = RADII[gear] * scale_value
	var count: int = TEETH[gear]
	var points := PackedVector2Array()
	for i in range(count * 4):
		var theta := TAU * float(i) / float(count * 4) + angle
		var radius := r + (4.0 if i % 4 in [1, 2] else -5.0) * scale_value
		points.append(center + Vector2.from_angle(theta) * radius)
	var shadow := PackedVector2Array()
	for point in points:
		shadow.append(point + Vector2(3, 5) * scale_value)
	draw_colored_polygon(shadow, Color(0.01, 0.03, 0.04, 0.65))
	# Keep the pitch and tooth count from the simulation, with a rotating painted hub.
	draw_colored_polygon(points,Color("713514"))
	points.append(points[0])
	draw_polyline(points,Color("2b170a"),maxf(2,6*scale_value),true)
	draw_polyline(points,Color("d49341"),maxf(1,3*scale_value),true)
	for i in range(count):
		var a := (i+0.375)*TAU/count + angle
		var dir := Vector2.from_angle(a)
		var p := center+dir*(r-1*scale_value)
		draw_line(p-dir*6*scale_value,p+dir*3*scale_value,Color("ce8531"),9*scale_value,true)
		draw_line(p+dir*3*scale_value-dir.orthogonal()*4*scale_value,p+dir*3*scale_value+dir.orthogonal()*4*scale_value,Color("ffde89"),1.6*scale_value,true)
	Style.disc(self,Style.DRIVE,center,Vector2.ONE*r*0.89,Vector2(550,508),Vector2.ONE*60,angle)
	Style.disc(self,metal_texture,center,Vector2.ONE*r*0.30,Vector2(470,491),Vector2.ONE*46,angle)
