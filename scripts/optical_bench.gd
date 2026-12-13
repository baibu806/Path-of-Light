extends Control

signal solved
const Style := preload("res://scripts/repair_panel_style.gd")
const REFLECTOR := preload("res://assets/ui/Floors/Floor05_Lens/Panels/lens_damage_inspection.png")
const ALIGN := preload("res://assets/ui/Floors/Floor06_Focus/Panels/focus_mirror_alignment.png")
const HUBS := [Vector2(235,475), Vector2(235,290), Vector2(485,290)]
const TARGET := Vector2(485,510)
const FIELD := Rect2(97,219,530,338)
const GOLD := Color("f6c77b")
const ICE := Color("8de5ee")
const AXIS := 373.0
const SCREEN := 610.0
const BAFFLE := Rect2(343,289,34,99)
const HANDLE := Vector2(582,310)
var rail_y := 310.0
var sliding := false
var mirrors := false

func _hub(i: int) -> Vector2:
	return HUBS[i] if i == 0 else Vector2(HUBS[i].x,rail_y)
var angles := [0, 0, 0]
var positions := [0.0, 0.0]
var diverging := false
var held := -1
var start := Vector2.ZERO
var initial := 0.0
var help := false
var locked := false
var clock := 0.0

func reset(reflection: bool) -> void:
	mirrors = reflection
	rail_y = 310
	sliding = false
	angles = [45, 45, 90]
	positions = [180.0, 350.0]
	diverging = false
	held = -1
	help = false
	locked = false
	queue_redraw()

func _process(delta: float) -> void:
	if is_visible_in_tree():
		clock = fmod(clock + delta, 10.0)
		queue_redraw()

func panel(p: Vector2) -> Vector2:
	return size * 0.5 + (p - Vector2(362,362)) * (minf(size.x,size.y) / 724.0)

func _gui_input(event: InputEvent) -> void:
	if locked or not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	var p: Vector2 = (event.position - size * 0.5) * 724.0 / minf(size.x,size.y) + Vector2(362,362)
	if event is InputEventMouseMotion:
		if sliding:
			rail_y = clampf(snappedf(p.y,5),250,310)
		elif held >= 0:
			_move(p)
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		start = p
		if p.distance_to(Vector2(362,65)) < 48:
			help = not help
			return
		if mirrors and p.distance_to(Vector2(HANDLE.x,rail_y)) < 32:
			sliding = true
			return
		for i in range(3 if mirrors else 2):
			if mirrors and p.distance_to(_hub(i)) < 53:
				held = i
				initial = angles[i]
				return
			if not mirrors and absf(p.x - positions[i]) < 30 and absf(p.y - AXIS) < 110:
				held = i
				initial = positions[i]
				return
		if not mirrors and Rect2(280,500,222,100).has_point(p):
			diverging = p.x >= 391
			_check()
	elif sliding:
		rail_y = clampf(snappedf(p.y,5),250,310)
		sliding = false
		_check()
	elif held >= 0:
		_move(p)
		if mirrors and p.distance_to(start) < 5:
			angles[held] = (int(initial) + 45) % 180
		held = -1
		_check()

func _move(p: Vector2) -> void:
	if mirrors:
		var offset: Vector2 = p - _hub(held)
		if offset.length() >= 15:
			angles[held] = posmod(roundi(rad_to_deg(offset.angle()) / 15.0) * 15, 180)
	else:
		var x := snappedf(initial + p.x - start.x, 5.0)
		positions[held] = clampf(x, maxf(155, positions[1] - 200), positions[1] - 65) if held == 0 else clampf(x, positions[0] + 65, minf(550, positions[0] + 200))

func _check() -> void:
	locked = trace().hit if mirrors else absf(ray(60)[3].y - AXIS) <= 3.0
	if locked:
		solved.emit()

# Trace finite mirror segments. A parallel ray passes the edge of a mirror.
func trace() -> Dictionary:
	var origin := Vector2(132,475)
	var direction := Vector2.RIGHT
	var path := PackedVector2Array([origin])
	var visited := {}
	for bounce in range(8):
		var distance := INF
		var hit := -1
		var surface := Vector2.ZERO
		for i in range(3):
			var tangent := Vector2.from_angle(deg_to_rad(angles[i]))
			var det := direction.cross(tangent)
			if absf(det) < 0.001:
				continue
			var delta: Vector2 = _hub(i) - origin
			var t := delta.cross(tangent) / det
			if t > 0.1 and t < distance and absf(delta.cross(direction) / det) <= 42:
				distance = t
				hit = i
				surface = tangent
		var stop: Variant = null
		var corners := [BAFFLE.position,Vector2(BAFFLE.end.x,BAFFLE.position.y),BAFFLE.end,Vector2(BAFFLE.position.x,BAFFLE.end.y)]
		for edge in range(4):
			var cross: Variant = Geometry2D.segment_intersects_segment(origin,origin+direction*minf(distance,1000.0),corners[edge],corners[(edge+1)%4])
			if cross is Vector2 and (stop == null or origin.distance_to(cross) < origin.distance_to(stop)):
				stop = cross
		if stop is Vector2:
			path.append(stop)
			break
		if direction.y > 0.001:
			var to_screen := (TARGET.y - origin.y) / direction.y
			var end := origin + direction * to_screen
			if to_screen > 0 and to_screen < distance and absf(end.x - TARGET.x) <= 18:
				path.append(end)
				return {"path": path, "hit": visited.size() == 3, "lit": visited}
		if hit < 0:
			for axis in range(2):
				if absf(direction[axis]) > 0.001:
					var bound := FIELD.end[axis] if direction[axis] > 0 else FIELD.position[axis]
					distance = minf(distance, (bound - origin[axis]) / direction[axis])
			path.append(origin + direction * distance)
			break
		origin += direction * distance
		path.append(origin)
		visited[hit] = true
		direction = direction.bounce(surface.orthogonal())
	return {"path": path, "hit": false, "lit": visited}

# Paraxial thin lenses: refraction changes slope by -height / focal length.
func ray(height: float) -> PackedVector2Array:
	var slope := 0.0
	var x := 133.0
	var path := PackedVector2Array([Vector2(x, AXIS + height)])
	for i in range(2):
		height += slope * (positions[i] - x)
		x = positions[i]
		path.append(Vector2(x, AXIS + height))
		slope -= height / (200.0 if i == 0 else (-150.0 if diverging else 150.0))
	path.append(Vector2(SCREEN, AXIS + height + slope * (SCREEN - x)))
	return path

func _halo(p: Vector2, r: float, color: Color) -> void:
	Style.glow(self,p,Vector2.ONE*r,Color(color,0.78))

func _beam(path: PackedVector2Array, bright: bool) -> void:
	var tint := Color("ffae31")
	for width in [36, 24, 15, 8]:
		draw_polyline(path, Color(tint, 1.6 / width), width * (1.0 if bright else 0.45), true)
	draw_polyline(path, Color("fff6c0"), 3.0 if bright else 1.25, true)
	var dist := 0.0
	for i in range(1,path.size()):
		var length := path[i].distance_to(path[i-1])
		var t := fposmod(clock * 160 - dist, 100)
		while t < length:
			draw_circle(path[i-1].lerp(path[i],t/length),2.5 if bright else 1.4,Color.WHITE)
			t += 100
		dist += length

func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	draw_set_transform(panel(Vector2.ZERO),0,Vector2.ONE * minf(size.x,size.y) / 724.0)
	# Omit the painted rotation arrows and the original fixed optics.
	for band in [Rect2(0,0,724,163),Rect2(0,447,724,84),Rect2(0,531,724,183)]:
		draw_texture_rect_region(Style.SOCKET,band,band)
	for x in [0,665]:
		draw_texture_rect_region(Style.SOCKET,Rect2(x,163,59,284),Rect2(x,176,59,69))
	Style.header(self,"三镜" if mirrors else "双镜","引光" if mirrors else "聚焦",65)
	# Rebuild the movable apparatus against the recessed stone arch.
	Style.masonry(self,Rect2(59,163,606,357))
	Style.rail(self,73,165,579)
	for x in [62,640]:
		draw_texture_rect_region(ALIGN,Rect2(x,165,22,350),Rect2(181,279,20,43))
		for y in [205,383,489]:
			draw_texture_rect_region(ALIGN,Rect2(x-7,y-14,36,28),Rect2(174,323,35,37))
	Style.recess(self,Rect2(27,529,672,160))
	Style.banner(self,Rect2(48,602,628,76))
	Style.rail(self,75,517,575)
	var tip := _mirrors() if mirrors else _lenses()
	if locked:
		tip = "光路已接通" if mirrors else "焦点已锁定"
	Style.caption(self, tip, 640,556,362,21)
	draw_set_transform(Vector2.ZERO)

func _lamp(y: float) -> void:
	draw_texture_rect_region(ALIGN, Rect2(75,y-18,33,36), Rect2(26,244,44,32))
	Style.disc(self,ALIGN,Vector2(115,y),Vector2(20,23),Vector2(83,259),Vector2(21,22))
	_halo(Vector2(133,y),35,GOLD)

func _mirrors() -> String:
	var result := trace()
	Style.rail(self,135,388,450)
	Style.rail(self,235,rail_y,347)
	draw_texture_rect_region(Style.THERMAL,BAFFLE,Rect2(212,179,25,73))
	for y in [300,383]:
		Style.bolt(self,Vector2(360,y),15)
	Style.rail(self,240,571,240)
	for i in range(3):
		var light := Vector2(280+80*i,571)
		Style.disc(self,Style.METAL,light,Vector2.ONE*20,Vector2(391,421),Vector2.ONE*35,0,Color.WHITE if result.lit.has(i) else Color("524944"))
	draw_texture_rect_region(ALIGN,Rect2(573,226,18,110),Rect2(181,277,20,47))
	Style.disc(self,Style.SOURCE,Vector2(HANDLE.x,rail_y),Vector2.ONE*23,Vector2(361,407),Vector2.ONE*31)
	Style.bolt(self,Vector2(582,221))
	Style.bolt(self,Vector2(582,344))
	draw_texture_rect_region(ALIGN,Rect2(475,388,20,91),Rect2(181,277,20,47))
	for i in range(3):
		var p: Vector2 = _hub(i)
		var top := minf(388,p.y)
		draw_texture_rect_region(ALIGN,Rect2(p.x-10,top,20,absf(388-p.y)),Rect2(181,277,20,47))
		Style.glow(self,p+Vector2(2,7),Vector2.ONE*88,Color("020610ed"))
		Style.socket(self,p,66)
		Style.disc(self,Style.TRIM,p,Vector2.ONE*62,Vector2(304,307),Vector2.ONE*195)
		Style.socket(self,p,51)
		for n in range(8):
			Style.bolt(self,p+Vector2.from_angle(n*PI/4)*56,4)
		var angle := deg_to_rad(angles[i])
		var v := Vector2.from_angle(angle)
		Style.disc(self,REFLECTOR,p,Vector2(51,23),Vector2(159,306),Vector2.ONE*89,angle)
		for side in [-1,1]:
			Style.disc(self,Style.SOURCE,p+v*50*side,Vector2.ONE*9,Vector2(361,407),Vector2.ONE*31)
		if result.lit.has(i):
			_halo(p,35,GOLD)
		if held == i:
			draw_arc(p,72,0,TAU,64,ICE,2,true)
	Style.socket(self,TARGET,42)
	Style.disc(self,Style.SOURCE,TARGET,Vector2.ONE*32,Vector2(561,589),Vector2.ONE*55)
	_lamp(475)
	_beam(result.path,true)
	_halo(result.path[-1],36 if locked else 15,GOLD)
	if rail_y >= BAFFLE.position.y:
		return "按住右侧铜钮向上推，让两面镜子越过挡板。" if help else "移动右侧铜钮避开挡板，转动镜面引光。"
	return "先向上，再向右，最后照入下方灯座。" if help else "轻点或拖动镜面，将光引入右下方灯座。"

# Map the original tray glass to the curved outline of the moving lens.
func _glass(x: float, concave: bool) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for side in [-1,1]:
		for j in range(-20,21):
			var t: float = side*j/20.0
			var width: float = 9+14*t*t if concave else 24*sqrt(maxf(0.02,1-t*t))
			points.append(Vector2(x+side*width,AXIS+t*80))
			var u: float = 412+side*(9+14*t*t) if concave else 151+side*23*sqrt(maxf(0.02,1-t*t))
			uv.append(Vector2(u,614+t*45)/Style.SOCKET.get_size())
	draw_polygon(points,PackedColorArray([Color.WHITE]),uv,Style.SOCKET)
	points.append(points[0])
	draw_polyline(points,Color("e7f6ff"),1.5,true)

func _lenses() -> String:
	for y in [278,468]:
		Style.rail(self,110,y,505)
		for x in [110,615]:
			Style.bolt(self,Vector2(x,y),14)
	for i in range(2):
		var x: float = positions[i]
		_glass(x,i == 1 and diverging)
		for y in [285,461]:
			var p := Vector2(x,y)
			draw_texture_rect_region(ALIGN,Rect2(x-22,y-16,44,32),Rect2(174,323,35,37))
			Style.bolt(self,p,10)
			if held == i:
				draw_arc(p,22,0,TAU,44,ICE,2,true)
	draw_texture_rect_region(Style.SOURCE,Rect2(582,288,59,171),Rect2(553,203,114,145))
	draw_texture_rect_region(Style.SOCKET,Rect2(112,305,21,136),Rect2(349,218,20,141))
	for y in [AXIS-60,AXIS-30,AXIS,AXIS+30,AXIS+60]:
		_halo(Vector2(125,y),25,GOLD)
	_lamp(AXIS)
	var spread := absf(ray(60)[3].y-AXIS)
	if spread <= 80:
		_halo(Vector2(SCREEN,AXIS),clampf(13+spread*0.55,13,45),Color("ffbf56"))
	for h in range(-60,61,15):
		var path := ray(h)

		if absf(path[3].y - AXIS) > 80:
			var limit := AXIS + signf(path[3].y - AXIS) * 80
			path[3] = path[2].lerp(path[3], (limit - path[2].y)/(path[3].y - path[2].y))
		_beam(path,false)
		if path[3].x >= SCREEN:
			_halo(path[3],19,GOLD)
	for i in range(2):
		var p := Vector2(335+111*i,552)
		var region := Rect2(111,555,83,118) if i == 0 else Rect2(374,555,84,118)
		if i == int(diverging):
			Style.plate(self,Rect2(p-Vector2(38,49),Vector2(76,98)))
		draw_texture_rect_region(Style.SOCKET,Rect2(p-Vector2(32,44),Vector2(64,88)),region)
		if i == int(diverging):
			_halo(p,34,ICE)
	if help:
		return "换上凹镜，把前镜移到左侧，再左右移动后镜。"
	var miss := ray(60)[3].y-AXIS
	if absf(miss) <= 3:
		return "松开镜组锁定焦点。"
	if not diverging:
		return "试着换一片后镜，观察光束交点如何移动。"
	if positions[0] > 350:
		return "将前镜向左移，再调整后镜的位置。"
	return "焦点在屏前，向左移动后镜。" if miss < 0 else "焦点在屏后，向右移动后镜。"
