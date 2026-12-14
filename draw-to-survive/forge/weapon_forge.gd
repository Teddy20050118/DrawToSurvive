extends Control

const SketchCanvas = preload("res://forge/sketch_canvas.gd")
const ThuWeaponApi = preload("res://forge/thu_weapon_api.gd")
const WeaponStats = preload("res://forge/weapon_stats.gd")
const PixelWeaponArt = preload("res://weapons/pixel_weapon_art.gd")
const GAME_SCENE := "res://scense/main.tscn"
const INITIAL_STATUS := "畫好後可送交 AI 評分。本機試玩請先選武器類型。"
const TYPES := {
	"blade": "刀劍",
	"axe": "斧頭",
	"hammer": "戰槌",
	"spear": "長矛",
	"staff": "法杖",
}
const EFFECT_NAMES := {
	"slash": "斬光",
	"embers": "餘火",
	"frost": "冰晶",
	"sparks": "電火花",
	"runes": "符文",
}
const STATUS_COLOR := Color("bdc9b8")
const ERROR_COLOR := Color("f6b296")

var _busy := false
var _result: Dictionary = {}
var _result_art: Image

@onready var _sketch: SketchCanvas = %SketchCanvas
@onready var _stat_bars: Array[ProgressBar] = [%Attack, %Speed, %Reach]
@onready var _stat_values: Array[Label] = [%AttackValue, %SpeedValue, %ReachValue]
@onready var _stat_scale: Label = %StatScale
@onready var _weapon_type: OptionButton = %WeaponType
@onready var _clear: Button = %ClearSketch
@onready var _analyze: Button = %Analyze
@onready var _local_play: Button = %LocalPlay
@onready var _enter_game: Button = %EnterGame
@onready var _status: Label = %Status
@onready var _result_name: Label = %ResultName
@onready var _result_preview: TextureRect = %ResultArt
@onready var _result_effect: Label = %ResultEffect
@onready var _api: ThuWeaponApi = $WeaponAPI


func _ready() -> void:
	_weapon_type.add_item("自動辨識")
	for kind: String in TYPES:
		_weapon_type.add_item(TYPES[kind])
		_weapon_type.set_item_metadata(_weapon_type.item_count - 1, kind)
	_weapon_type.select(0)
	_weapon_type.item_selected.connect(_on_weapon_type_changed)
	_sketch.sketch_changed.connect(_on_draft_changed)
	_clear.pressed.connect(_sketch.clear_sketch)
	_analyze.pressed.connect(_on_analyze)
	_local_play.pressed.connect(_on_local_play)
	_enter_game.pressed.connect(_on_enter_game)
	_stat_scale.text = "各項 %d–%d 分" % [WeaponStats.MIN_LEVEL, WeaponStats.MAX_LEVEL]
	_set_status(INITIAL_STATUS)
	_refresh_buttons()


func _on_draft_changed() -> void:
	_clear_result()
	_set_status(INITIAL_STATUS)
	_refresh_buttons()


func _clear_result() -> void:
	_result.clear()
	_result_art = null
	_result_name.text = "尚未製作"
	_result_name.tooltip_text = ""
	_result_preview.texture = null
	_result_effect.text = ""
	_update_stat_display()


func _update_stat_display() -> void:
	for index in WeaponStats.FIELDS.size():
		var level: int = _result.get(WeaponStats.FIELDS[index], 0)
		_stat_bars[index].value = level
		_stat_values[index].text = str(level) if level > 0 else "—"


func _selected_kind() -> String:
	if _weapon_type.selected <= 0:
		return ""
	return _weapon_type.get_item_metadata(_weapon_type.selected)


func _on_weapon_type_changed(_index: int) -> void:
	var kind := _selected_kind()
	if kind.is_empty():
		_on_draft_changed()
		return
	if _result.is_empty():
		_set_status("可用固定屬性的本機試玩，或將所選類型提供給 AI 參考。")
	elif _result.get("type") != kind:
		var corrected := _result.duplicate()
		corrected["type"] = kind
		corrected["name"] = "手繪%s" % TYPES[kind]
		_show_result(corrected, "武器類型已校正，沿用目前的屬性。")
	_refresh_buttons()


func _on_analyze() -> void:
	if _busy:
		_api.cancel()
		return
	if not _sketch.has_ink():
		return
	var draft := _sketch.export_sketch()
	var hint := _selected_kind()
	_clear_result()
	_busy = true
	_set_status("正在分析草圖、評估屬性並設計像素武器…")
	_refresh_buttons()
	var response: Dictionary = await _api.analyze(draft, hint)
	_busy = false
	if response.get("ok", false) and response.get("profile") is Dictionary:
		_show_result(response["profile"], "東海 AI 已根據草圖評分。")
	else:
		_set_status(str(response.get("error", "分析失敗，請稍後重試。")), true)
	_refresh_buttons()


func _on_local_play() -> void:
	var kind := _selected_kind()
	if _busy or not _sketch.has_ink() or kind.is_empty():
		return
	var profile := {"name": "手繪%s" % TYPES[kind], "type": kind}
	for property: String in WeaponStats.FIELDS:
		profile[property] = WeaponStats.DEFAULT_LEVEL
	_show_result(profile, "本機試作採用固定屬性，攻擊、攻速與距離各 %d 分。" % WeaponStats.DEFAULT_LEVEL)
	_refresh_buttons()


func _show_result(profile: Dictionary, status_message: String) -> void:
	var kind: Variant = profile.get("type")
	if not TYPES.has(kind):
		_clear_result()
		_set_status("辨識結果沒有可用的類型，請補畫或手動選擇。", true)
		return
	_result = profile.duplicate()
	_result_art = PixelWeaponArt.build(_result)
	_result_preview.texture = ImageTexture.create_from_image(_result_art)
	var weapon_name := str(_result.get("name", "手繪武器")).replace("\n", " ").replace("\r", " ")
	_result_name.text = "%s｜%s" % [weapon_name, TYPES[kind]]
	_result_name.tooltip_text = _result_name.text
	_update_stat_display()
	_result_effect.text = "特效  %s" % EFFECT_NAMES.get(_result.get("effect"), "斬光")
	_set_status(status_message)


func _on_enter_game() -> void:
	if _busy or _result.is_empty() or _result_art == null:
		return
	var loadout := get_node_or_null("/root/WeaponLoadout")
	if loadout == null:
		_set_status("裝備資料尚未就緒。", true)
		return
	loadout.equip(_result, _result_art)
	var status := get_tree().change_scene_to_file(GAME_SCENE)
	if status != OK:
		_set_status("無法載入遊戲場景。", true)


func _set_status(message: String, failed := false) -> void:
	_status.text = message
	_status.tooltip_text = message
	_status.add_theme_color_override(&"font_color", ERROR_COLOR if failed else STATUS_COLOR)


func _refresh_buttons() -> void:
	_sketch.editable = not _busy
	_clear.disabled = _busy or not _sketch.has_ink()
	_analyze.disabled = not _busy and not _sketch.has_ink()
	_analyze.text = "取消分析" if _busy else "AI 分析並製作"
	_local_play.disabled = _busy or not _sketch.has_ink() or _selected_kind().is_empty()
	_enter_game.disabled = _busy or _result.is_empty()
	_weapon_type.disabled = _busy
