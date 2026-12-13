extends Node2D

# Anchors in the 1448 x 1086 painted floor, independent of camera zoom.
const SCONCES := [
	[Vector2(278,92),Vector2(991,152)], [Vector2(284,142),Vector2(1296,431)],
	[Vector2(284,134),Vector2(1190,239)], [Vector2(278,130),Vector2(1107,203)],
	[Vector2(290,110),Vector2(1211,265)], [Vector2(266,133),Vector2(1185,237)],
	[Vector2(245,235),Vector2(1203,243)]
]
const LOG_SPOTS := [Vector2(1287,424),Vector2(1298,448),Vector2(1301,385),Vector2(1246,385),Vector2(1250,432),Vector2(1190,423),Vector2(958,483)]
const NOTES := [
	"石缝里的纸条｜初九，涨潮\n今夜的浪越过了第三道石阶。盐霜下面那条裂缝，正对着泵房。",
	"泵房值班簿｜初十，凌晨\n排水管的弯头冻裂了。水已经漫过鞋跟，我把配电室的钥匙交给了小舟。",
	"焦黑的电工签｜初十，四点\n我亲手拉下总闸，才保住这组线圈。黑暗中，海上传来两短一长的汽笛声。",
	"工具箱夹页｜初十，拂晓\n停转的齿轮里卡着一小块铜。原来是那条旧船送来的铭牌，上面还刻着「归潮」。",
	"镜架后的照片｜初十，傍晚\n照片里的小舟站在归潮号船头。他说，只要看见这道光，再浓的雾也能找到家。",
	"镜筒刻字｜十一，夜\n用凹镜收住太早相交的光。若你接过了这班岗，请朝礁石外的航道看一眼。",
	"最后一页｜交班\n我乘救生艇去接小舟。灯再亮时，我们会回三次短闪。请替我等到最后一次。"
]
var floor_id := 0
var done: Array = []
var elapsed := 0.0
var water := 1.0
var near_note := false
var discovered := false
var muted := false

func setup(index: int, flags: Array) -> void:
	floor_id = index
	done = flags
	water = _water_level()
	z_index = -12

func _water_level() -> float:
	return maxf(0.0,1.0 - (0.25 if done[0] else 0.0) - (0.5 if done[1] else 0.0) - (0.25 if done[2] else 0.0))

func _process(delta: float) -> void:
	if done.is_empty():
		return
	elapsed += delta
	water = move_toward(water,_water_level(),delta*0.5)
	queue_redraw()

func _glow(p: Vector2, r: float, color: Color, strength: float) -> void:
	for i in range(1,10):
		draw_circle(p,r*i/9.0,Color(color,strength*(10-i)/55.0))

func _draw() -> void:
	if done.is_empty():
		return
	var t := elapsed
	for lamp in SCONCES[floor_id]:
		_glow(lamp,80,Color("ffac42"),0.29 + 0.07*sin(t*5+lamp.x)+0.04*sin(t*13))
		for i in range(9):
			var p: Vector2 = lamp + Vector2(sin(t+i*5)*48, fposmod(i*43-t*12,160)-45)
			draw_circle(p,1.5,Color(1,0.82,0.49,0.24+0.14*sin(t*2+i)))
	match floor_id:
		0,1:
			var leak := Vector2(652,195) if floor_id == 0 else Vector2(973,366)
			if not done[1]:
				for i in range(8):
					var u := fposmod(t*1.5+i/8.0,1)
					var p := leak + Vector2(10*sin(i*23.0)*u,136*u*u)
					draw_line(p,p+Vector2(0,3+8*u),Color(0.56,0.84,1,0.6),2,true)
			for i in range(5):
				var u := fposmod(t*0.64+i*0.23,1)
				var p := leak + Vector2((i-2)*66,151+i*26)
				draw_set_transform(p,0,Vector2(1,0.42))
				draw_circle(Vector2.ZERO,water*66,Color(0.12,0.48,0.66,0.10))
				draw_arc(Vector2.ZERO,5+u*42,0,TAU,36,Color(0.5,0.84,1,(1-u)*water*0.7),2,true)
			draw_set_transform(Vector2.ZERO)
			if floor_id == 1 and done[1]:
				for i in range(9):
					var u := fposmod(t*0.44+i/9.0,1)
					draw_circle(Vector2(768+sin(t*2+i)*u*24,222-u*115),4+u*15,Color(0.8,0.91,1,0.08*(1-u)))
		2:
			for i in range(3):
				if done[i]:
					_glow(Vector2(526+i*56,155),46,Color("70ecff"),0.75+sin(t*4+i)*0.12)
			if done[1]:
				_glow(Vector2(929,268),180,Color("ffbf51"),0.35)
		3:
			if done[1]:
				for i in range(2):
					var angle := t * (1.2 if i == 0 else -1.8)
					var center := Vector2(718,289) if i == 0 else Vector2(896,346)
					draw_set_transform(center,-0.28,Vector2(0.72,1))
					for n in range(6):
						var v := Vector2.from_angle(angle+n*TAU/6)
						draw_line(v*22,v*(87 if i==0 else 58),Color(1,0.68,0.29,0.28),4,true)
					draw_set_transform(Vector2.ZERO)
		4,5:
			var path := [Vector2(365,470),Vector2(480,315),Vector2(710,260),Vector2(800,115)] if floor_id == 4 else [Vector2(1210,325),Vector2(1070,327),Vector2(930,329),Vector2(790,330)]
			for i in range(3):
				if done[i]:
					_glow(path[i],40,Color("ffdf97"),0.4)
				if not done.has(false):
					draw_line(path[i],path[i+1],Color(1,0.78,0.36,0.18),9,true)
					draw_line(path[i],path[i+1],Color(1,0.94,0.62,0.68),2,true)
					_glow(path[i].lerp(path[i+1],fposmod(t,1)),30,Color("ffe9ab"),0.6)
		6:
			_glow(Vector2(716,354),175,Color("ffca62"),0.85 if done[0] else 0.22)
	if muted:
		return
	var spot: Vector2 = LOG_SPOTS[floor_id]
	if not discovered or near_note:
		_glow(spot,30,Color("ffdb7d"),0.5+0.2*sin(t*3))
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			var arm: Vector2 = axis*(8+3*sin(t*3))
			draw_line(spot-arm,spot+arm,Color("ffe5a1"),2,true)
	if near_note:
		var font := preload("res://assets/fonts/SourceHanSerifSC-SemiBold.otf")
		var at := spot+Vector2(-135,-57)
		draw_string_outline(font,at,"查看守塔人手记  [Q]",HORIZONTAL_ALIGNMENT_CENTER,260,22,6,Color("151f2b"))
		draw_string(font,at,"查看守塔人手记  [Q]",HORIZONTAL_ALIGNMENT_CENTER,260,22,Color("fff0bc"))
