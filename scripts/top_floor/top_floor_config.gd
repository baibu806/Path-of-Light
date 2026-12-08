class_name TopFloorConfig
extends RefCounted

# 第七层（塔顶主灯室）所有可调参数集中在此，便于校准而不影响逻辑。

# ---------- 视觉风格（与全局金属 + 深蓝海图统一） ----------
const DARK := Color("101e2b")
const DARK_2 := Color("16293c")
const BLUE := Color("3e5966")
const GOLD := Color("f2c675")
const EDGE := Color("b08a50")
const TEXT := Color("e8eef2")
const MUTED := Color("9fb4c2")
const GREEN := Color("87d4ad")
const RED := Color("ed9789")
const YELLOW := Color("e8c667")
const SEA := Color("0a1826")
const ROCK := Color("1d2430")
const LANE := Color("2f7d5c")
const WARM := Color("ffcf7a")

# ---------- 物理点位（场景图坐标，已确认在可行走区域内） ----------
const CONSOLE_POINT := Vector2(635, 730)
const PORTHOLE_POINT := Vector2(390, 650)
const INTERACT_RANGE := 150.0

# ---------- 全塔巡检：六个下层系统 ----------
const SYSTEMS := [
	{"name": "地基稳定", "ok": "地基承压正常，无明显沉降", "flaw": "地基存在轻微盐蚀残留，旋转会产生微小抖动，灯光存在漂移风险"},
	{"name": "排水状态", "ok": "排水泵运行平稳，舱内无积水", "flaw": "排水略有阻滞，潮湿残留可能影响设备稳定"},
	{"name": "电力状态", "ok": "供电稳定，电压在标定区间", "flaw": "电压轻微波动，灯光亮度可能断续"},
	{"name": "旋转机械", "ok": "齿轮啮合顺畅，转速平稳", "flaw": "机械存在轻微旷量，旋转节奏略有偏差"},
	{"name": "反射光路", "ok": "反射镜光路准确，无明显偏移", "flaw": "反射角轻微偏差，光束落点存在漂移"},
	{"name": "透镜聚光", "ok": "透镜焦点准确，光束集中", "flaw": "焦点轻微偏移，光斑边缘略发散"},
]

# ---------- 灯质节奏（目标：两短一长，每 12 秒循环） ----------
const PATTERN_TARGET := ["short", "short", "long", "gap"]
const SHORT_NOMINAL := 1.2
const LONG_NOMINAL := 3.6
const GAP_NOMINAL := 6.0
const SHORT_MIN := 0.7
const SHORT_MAX := 1.8
const LONG_MIN := 2.8
const LONG_MAX := 5.0
const GAP_MIN := 3.5
const GAP_MAX := 7.0
const TYPE_BOUNDARY := 2.2          # 时长 >= 此值判定为长闪，否则短闪
const GAP_WARN_BELOW := 4.2         # 暗间隔低于此值：临界黄警告
const CYCLE_TARGET := 12.0

# ---------- 方位角（角度） ----------
const SAFE_CENTER := 45.0
const SAFE_HALF := 16.0             # 合格扇形半宽
const PERFECT_HALF := 6.0           # 完美中心半宽
const ROCK_START := 110.0
const ROCK_END := 150.0

# ---------- 配重 / 转速 / 抖动 ----------
const WEIGHT_MIN := 0.0
const WEIGHT_MAX := 100.0
const WEIGHT_NOMINAL := 52.0
const GREEN_START := 40.0
const GREEN_END := 65.0
const PERFECT_START := 48.0
const PERFECT_END := 57.0
const SLOW_BELOW := 30.0
const FAST_ABOVE := 80.0

# 配重 -> 扫海周期（秒）：配重越高周期越短。标称配重对应约 12 秒。
static func sweep_period(weight: float) -> float:
	var t := clampf(weight, WEIGHT_MIN, WEIGHT_MAX) / WEIGHT_MAX
	return lerp(20.0, 5.0, t)

# 配重 -> 基础抖动等级（0..1）
static func base_shake(weight: float) -> float:
	var t := clampf(weight, WEIGHT_MIN, WEIGHT_MAX) / WEIGHT_MAX
	return t * t * 0.9

# 黄瑕疵会放大抖动
static func shake_level(weight: float, has_flaw: bool) -> float:
	var s := base_shake(weight)
	if has_flaw:
		s = clampf(s + 0.18, 0.0, 1.0)
	return s

static func angle_wrap(a: float) -> float:
	return fposmod(a + 360.0, 360.0)

# 与目标方位的最小夹角
static func angle_diff(a: float, b: float) -> float:
	return absf(wrapf(a - b + 180.0, 0.0, 360.0) - 180.0)
