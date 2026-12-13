extends Control

signal equip(index: int)
signal close_requested

const Style := preload("res://scripts/repair_panel_style.gd")
const HUD := preload("res://assets/ui/Global/gameplay_hud.png")
const BOOK := preload("res://scripts/lighthouse_atmosphere.gd")
const COMMON := preload("res://assets/ui/Common/common_ui_atlas_v2.png")
const TOOLS := ["放大镜","清洁刷","扳手","油壶","备用齿轮"]
const USES := ["检查裂缝、水迹与光路。","清除盐霜，清理受潮的触点和镜片。","锁紧管件、接线端子和镜架。","润滑传动轴，检查空载运转。","替换断齿，恢复齿轮啮合。"]
const TOOL_ART := [Rect2(44,871,67,70),Rect2(143,872,63,69),Rect2(239,870,66,71),Rect2(341,871,60,69),Rect2(430,869,67,70)]
const MENU_ART := [Rect2(1082,869,83,70),Rect2(1196,864,76,80),Rect2(1307,865,80,79),Rect2(1412,860,89,89)]
const TASK_TOOLS := [[1,0,2],[0,2,2],[1,2,0],[0,4,3],[1,2,0],[2,2,0]]
const USE_BUTTON := Rect2(591,646,354,70)
const CLOSE := Rect2(1160,176,68,68)
var selected := 0
var equipped := -1
var found := 0
var tasks: Array = []
var done: Array = []
var floor_id := 0

static func tool_for(floor_index: int, task: int) -> int:
	return TASK_TOOLS[floor_index][task] if floor_index < TASK_TOOLS.size() else -1

func open(index: int, tool: int, notes: int, floor_index: int, titles: Array, completed: Array) -> void:
	selected = index
	equipped = tool
	found = notes
	floor_id = floor_index
	tasks = titles
	done = completed
	show()
	queue_redraw()

func _slot(index: int) -> Rect2:
	if index < 5:
		return Rect2(413+149*index,313,112,108)
	return Rect2(440+96*(index-5),739,80,76)

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var p: Vector2 = event.position
	if CLOSE.has_point(p) or not Rect2(330,181,876,671).has_point(p):
		close_requested.emit()
	elif selected < 5 and USE_BUTTON.has_point(p):
		equip.emit(-1 if selected == equipped else selected)
	else:
		for i in range(12):
			if _slot(i).has_point(p):
				selected = i
				queue_redraw()
				return

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("030b15b8"))
	Style.recess(self,Rect2(330,181,876,671))
	Style.banner(self,Rect2(353,203,830,79))
	Style.caption(self,"守塔人的背包",241,420,768,32)
	Style.caption(self,"手记  %d / 7" % String.num_int64(found,2).count("1"),242,167,1038,20)
	draw_texture_rect_region(COMMON,CLOSE,Rect2(800,438,76,76))
	for i in range(12):
		var r := _slot(i)
		var tint := Color.WHITE if selected == i else Color("b5b6ba")
		if selected == i:
			Style.glow(self,r.get_center(),r.size,Color("ffb32b92"))
		Style.recess(self,r)
		var art: Rect2 = TOOL_ART[i] if i < 5 else MENU_ART[0]
		if i >= 5 and not (found & (1 << (i-5))):
			tint = Color("595457")
		draw_texture_rect_region(HUD,r.grow(-16),art,tint)
		if i < 5:
			Style.caption(self,"%d  %s" % [i+1,TOOLS[i]],449,145,r.get_center().x,21)
			if i == equipped:
				Style.disc(self,Style.METAL,r.end-Vector2(9,9),Vector2.ONE*13,Vector2(462,421),Vector2.ONE*34)
		else:
			Style.caption(self,str(i-4),r.end.y+5,42,r.get_center().x,18)
	Style.recess(self,Rect2(383,481,770,151))
	if selected < 5:
		Style.caption(self,USES[selected],525,713,768,24)
		var pending := PackedStringArray()
		for i in range(tasks.size()):
			if not done[i] and tool_for(floor_id,i) == selected:
				pending.append(tasks[i])
		var detail := "本层暂无适用的检修点" if pending.is_empty() else "可用于  " + "、".join(pending)
		Style.caption(self,detail,585,700,768,20)
		Style.banner(self,USE_BUTTON)
		Style.caption(self,"收回工具" if selected == equipped else "携带" + TOOLS[selected],680,300,768,24)
	else:
		var page := selected-5
		var lines: PackedStringArray = BOOK.NOTES[page].split("\n") if found & (1 << page) else PackedStringArray(["第 %d 层" % (page+1),"这一页还留在灯塔里。"])
		Style.caption(self,lines[0],519,690,768,24)
		Style.caption(self,lines[1],578,704,768,21)
		Style.caption(self,"守塔手记    %d / 7" % String.num_int64(found,2).count("1"),678,525,768,23)
