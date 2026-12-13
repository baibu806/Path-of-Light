extends RefCounted

const FONT := preload("res://assets/fonts/SourceHanSerifSC-SemiBold.otf")
const UI_FONT := preload("res://assets/fonts/HarmonyOS_Sans_SC_Medium.ttf")
const FRAME := preload("res://assets/ui/Common/Buttons/button_icon_square_normal.png")
const SOCKET := preload("res://assets/ui/Floors/Floor05_Lens/Panels/lens_installation.png")
const SOURCE := preload("res://assets/ui/Floors/Floor06_Focus/Panels/focus_source_position.png")
const HELP := Vector2(362, 86)
const SWITCHBOARD := preload("res://assets/ui/Floors/Floor04_Electric/Panels/electric_circuit_assembly.png")
const METAL := preload("res://assets/ui/Floors/Floor04_Electric/Panels/electric_voltage_test.png")
const DRIVE := preload("res://assets/ui/Floors/Floor03_Gears/Panels/gear_jam_diagnosis.png")
const WALL := preload("res://assets/ui/Floors/Floor06_Focus/Panels/focus_mirror_alignment.png")
const THERMAL := preload("res://assets/ui/Floors/Floor06_Focus/Panels/focus_thermal_range_test.png")
const TRIM := preload("res://assets/ui/Floors/Floor05_Lens/Panels/lens_cleaning.png")

# Preserve the bolts and chamfered edges; stretch only the empty painted interior.
static func inset(c: CanvasItem, dst: Rect2, art: Texture2D, src: Rect2, border: float, lip: float) -> void:
	var dx := [dst.position.x,dst.position.x+lip,dst.end.x-lip,dst.end.x]
	var dy := [dst.position.y,dst.position.y+lip,dst.end.y-lip,dst.end.y]
	var sx := [src.position.x,src.position.x+border,src.end.x-border,src.end.x]
	var sy := [src.position.y,src.position.y+border,src.end.y-border,src.end.y]
	for i in range(3):
		for j in range(3):
			c.draw_texture_rect_region(art,Rect2(dx[i],dy[j],dx[i+1]-dx[i],dy[j+1]-dy[j]),Rect2(sx[i],sy[j],sx[i+1]-sx[i],sy[j+1]-sy[j]))

static func recess(c: CanvasItem, rect: Rect2) -> void:
	inset(c,rect,SOCKET,Rect2(477,537,222,144),29,19)
	# Repeat the diamond pattern at its painted scale inside the metal lip.
	var inside := rect.grow(-13)
	for y in range(int(inside.position.y),int(inside.end.y),74):
		for x in range(int(inside.position.x),int(inside.end.x),148):
			var tile := Vector2(minf(148,inside.end.x-x),minf(74,inside.end.y-y))
			c.draw_texture_rect_region(SOCKET,Rect2(Vector2(x,y),tile),Rect2(Vector2(515,568),tile))

static func banner(c: CanvasItem, rect: Rect2) -> void:
	inset(c,rect,SWITCHBOARD,Rect2(64,604,593,83),28,25)

static func glow(c: CanvasItem, p: Vector2, radii: Vector2, color: Color) -> void:
	for i in range(24):
		var v := Vector2.from_angle(TAU*i/24)*radii
		var w := Vector2.from_angle(TAU*(i+1)/24)*radii
		c.draw_primitive(PackedVector2Array([p,p+v,p+w]),PackedColorArray([color,Color(color,0),Color(color,0)]),PackedVector2Array())

static func bolt(c: CanvasItem, p: Vector2, r := 10.0) -> void:
	disc(c,METAL,p,Vector2.ONE*r,Vector2(233,180),Vector2.ONE*12)

static func header(c: CanvasItem, left: String, right: String, y := 87.0) -> void:
	caption(c,left,y,115,230,25)
	caption(c,right,y,115,494,25)

static func masonry(c: CanvasItem, rect: Rect2) -> void:
	for y in range(int(rect.position.y),int(rect.end.y),118):
		for x in range(int(rect.position.x),int(rect.end.x),120):
			var w := minf(120,rect.end.x-x)
			var h := minf(118,rect.end.y-y)
			c.draw_texture_rect_region(WALL,Rect2(x,y,w,h),Rect2(279,151,w,h),Color("cad2dd"))

static func caption(canvas: CanvasItem, message: String, y: float, width := 540.0, x := 362.0, px := 23) -> void:
	while px > 13 and FONT.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	var pos := Vector2(x - width / 2, y + (FONT.get_ascent(px) - FONT.get_descent(px)) / 2)
	canvas.draw_string(FONT, pos + Vector2.DOWN, message, HORIZONTAL_ALIGNMENT_CENTER, width, px, Color("182432"))
	canvas.draw_string(FONT, pos, message, HORIZONTAL_ALIGNMENT_CENTER, width, px, Color("f8e1ae"))

static func help_button(canvas: CanvasItem, p: Vector2) -> void:
	canvas.draw_circle(p, 34, Color(0.02, 0.08, 0.12, 0.7))
	canvas.draw_circle(p, 30, Color("2a3b46"))
	canvas.draw_arc(p, 30, 0, TAU, 40, Color("edba71"), 4)
	canvas.draw_arc(p, 25, 0, TAU, 40, Color("ffe1a0"), 2)
	var bulb := Color("ffe9b0")
	canvas.draw_arc(p + Vector2(0,-4), 11, PI, TAU, 20, bulb, 3)
	canvas.draw_rect(Rect2(p + Vector2(-5,6),Vector2(10,5)), bulb)
	canvas.draw_line(p + Vector2(-6,15), p + Vector2(6,15), bulb, 2.5)
	canvas.draw_string(UI_FONT, p + Vector2(26,8), "提示", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("ffe1a0"))

static func plate(canvas: CanvasItem, rect: Rect2) -> void:
	# Keep the brass corners square on wide action buttons.
	var edge := minf(rect.size.x,rect.size.y) * 0.31
	var middle := rect.size.x - 2 * edge
	canvas.draw_texture_rect_region(FRAME, Rect2(rect.position, Vector2(edge, rect.size.y)), Rect2(29,7,55,178))
	canvas.draw_texture_rect_region(FRAME, Rect2(rect.position + Vector2(edge,0), Vector2(middle,rect.size.y)), Rect2(84,7,89,178))
	canvas.draw_texture_rect_region(FRAME, Rect2(rect.position + Vector2(edge+middle,0), Vector2(edge,rect.size.y)), Rect2(173,7,55,178))

# Use circular atlas regions without bringing the surrounding panel into the scene.
static func disc(canvas: CanvasItem, texture: Texture2D, center: Vector2, radius: Vector2, uv_center: Vector2, uv_radius: Vector2, angle := 0.0, tint := Color.WHITE) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for n in range(48):
		var v := Vector2.from_angle(n * TAU / 48)
		points.append(center + (v * radius).rotated(angle))
		uv.append((uv_center + v * uv_radius) / texture.get_size())
	canvas.draw_polygon(points, PackedColorArray([tint]), uv, texture)

static func socket(canvas: CanvasItem, point: Vector2, radius: float) -> void:
	disc(canvas, SOCKET, point, Vector2.ONE * radius, Vector2(362,466), Vector2.ONE * 33)

static func rail(canvas: CanvasItem, x: float, y: float, length: float) -> void:
	canvas.draw_texture_rect_region(SOURCE, Rect2(x,y-12,length,24),Rect2(148,389,177,39))
	for end in [x,x+length]:
		disc(canvas,SOURCE,Vector2(end,y),Vector2.ONE*15,Vector2(361,407),Vector2.ONE*31)
