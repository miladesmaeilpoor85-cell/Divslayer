extends Control
## Boss HUD (v18): a framed bar at the top centre (skull, name, health with a damage trail, the
## stagger meter that glows when full, phase pips, the King's armour state) and the big banners
## ("Phase II", "VANQUISHED", "Again!"). Hints go to the HUD's message queue. Never takes input.

const Bar = preload("res://scripts/ui/bar.gd")
const W := 320.0

var boss: Node = null
var bar: PanelContainer
var name_l: Label
var action_l: Label
var hp: Control
var stag: Control
var pips: Control
var banner_box: VBoxContainer
var banner_a: Label
var banner_b: Label
var banner_orn: Control
var banner_tw: Tween
var _col := UI.GOLD

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	bar = PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UI.box(Color(UI.INK, 0.86), Color(UI.GOLD, 0.8), 2, 10, 10, 6))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.offset_left = -W * 0.5
	bar.offset_right = W * 0.5
	bar.offset_top = 6
	bar.visible = false
	add_child(bar)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(v)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	top.add_child(UI.icon_rect("skull", 14, UI.GOLD))
	name_l = UI.label("", 13, UI.GOLD_HI, 3)

	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(name_l)
	hp = Bar.new()
	hp.custom_minimum_size = Vector2(0, 12)
	hp.radius = 4.0
	v.add_child(hp)
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 8)
	low.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(low)
	stag = Bar.new()
	stag.custom_minimum_size = Vector2(0, 5)
	stag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stag.fill = Color(1, 0.8, 0.38)
	stag.fill_hi = Color(1, 0.95, 0.7)
	stag.trail = false
	stag.radius = 2.0
	low.add_child(stag)
	pips = Control.new()
	pips.custom_minimum_size = Vector2(42, 10)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pips.draw.connect(_draw_pips)
	low.add_child(pips)
	action_l = UI.label("", 13, UI.GOLD_HI, 3)
	action_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action_l.hide()
	v.add_child(action_l)

	banner_box = VBoxContainer.new()
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_box.anchor_left = 0.0
	banner_box.anchor_right = 1.0
	banner_box.anchor_top = 0.23
	banner_box.anchor_bottom = 0.23
	banner_box.offset_bottom = 70
	banner_box.add_theme_constant_override("separation", 2)
	banner_box.modulate.a = 0.0
	add_child(banner_box)
	banner_a = UI.label("", 28, Color(1, 0.97, 0.9), 8)
	banner_a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_box.add_child(banner_a)
	banner_orn = Control.new()
	banner_orn.custom_minimum_size = Vector2(0, 10)
	banner_orn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_orn.draw.connect(_draw_orn)
	banner_box.add_child(banner_orn)
	banner_b = UI.label("", 14, Color(0.93, 0.87, 0.74), 4)
	banner_b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_box.add_child(banner_b)

func showing() -> bool:
	return bar.visible

## a banner is on screen (or about to be)
func banner_showing() -> bool:
	return banner_box.modulate.a > 0.02 or (banner_tw != null and banner_tw.is_valid() and banner_tw.is_running())

func track(b: Node) -> void:
	boss = b
	var c: Color = b.rgb
	hp.fill = Color(c.r * 0.5 + 0.42, c.g * 0.38 + 0.12, c.b * 0.32 + 0.1)
	hp.fill_hi = hp.fill.lightened(0.35)
	hp.set_value(clamp(b.hp / b.max_hp, 0.0, 1.0), true)
	name_l.add_theme_font_override("font", UI.display_font())
	bar.visible = true

## A temporary action row is taller than the default boss bar; keep toasts below it.
func visible_bar_bottom() -> float:
	return bar.position.y + bar.size.y if bar.is_visible_in_tree() else 0.0

## (v0.26, the critic: "«سطح ۱۵!» shows through the victory message") a banner is never under a tall toast: it sits just
## below whatever the message bar is showing
func _banner_clear() -> void:
	var hud := get_parent().get_parent()
	var dy := 0.0
	if hud and hud.get("notify") != null and hud.notify.panel.modulate.a > 0.05:
		var bottom: float = (get_global_transform().affine_inverse() * hud.notify.panel.get_global_rect().end).y
		dy = max(0.0, bottom + 6.0 - size.y * 0.23)
	if not is_equal_approx(banner_box.offset_top, dy):
		banner_box.offset_top = dy
		banner_box.offset_bottom = 70.0 + dy

## Read the native warning and its own geometry; no extra timer or damage logic.
func _boss_warning_threatens_player(kind: String, source: String) -> bool:
	for cue in boss.bfx.tele:
		if cue.get("en") == boss and cue.get("kind") == kind and cue.get("src") == source \
				and not cue.get("done", false) and boss.bfx.inside(cue):
			return true
	return false

func _process(_dt: float) -> void:
	_banner_clear()
	if boss == null or not is_instance_valid(boss) or boss.dead:
		if bar.visible:
			bar.visible = false
		boss = null
		return
	hp.set_value(clamp(boss.hp / boss.max_hp, 0.0, 1.0))
	var full: bool = boss.staggered > 0.0
	stag.set_value(1.0 if full else boss.stag / 100.0)
	stag.glow = 1.0 if full else 0.0
	pips.queue_redraw()
	var nm := Game.boss_name(boss.type)
	var action := ""
	var cue_color := UI.GOLD_HI
	var story_arzhang: bool = boss.type == "boss" and boss.world.key == "dungeon" and Game.q(1) == "active" \
		and not Game.rehearsal and Game.rush.is_empty()
	var hold_shield_row: bool = story_arzhang and (boss.motion.get("kind") == "dash" \
		or boss.fight_t < boss.pillar_impact_cue_until)
	if boss.type == "boss":
		if _boss_warning_threatens_player("lane", "charge"):
			action = Game.t("Move sideways out of the charge lane", "به پهلو از مسیر یورش بیرون برو")
		elif _boss_warning_threatens_player("cone", "sweep"):
			action = Game.t("Step out of the sweep", "از محدودهٔ ضربه بیرون برو")
		elif story_arzhang and _boss_warning_threatens_player("circle", "eclipse"):
			action = Game.t("Move out of the marked circle", "از دایرهٔ مشخص‌شده بیرون برو")
		cue_color = Color8(255, 195, 115)
	elif boss.type == "anvilward" and boss.world.key == "emberforge" and not Game.rehearsal and Game.rush.is_empty():
		if _boss_warning_threatens_player("lane", "furrows"):
			action = Game.t("Step between the fire lanes", "به فاصلهٔ میان شیارهای آتش برو")
			cue_color = Color8(255, 195, 115)
			# The entrance title can still be fading when the first lanes
			# appear; clear it so the hero and the safe gap stay unobstructed.
			if banner_a.text == nm and banner_showing():
				clear_msgs()
	elif boss.type == "ignarok" and boss.world.key == "emberforge" and not Game.rehearsal and Game.rush.is_empty():
		if _boss_warning_threatens_player("lane", "charge"):
			action = Game.t("Step out of the charge lane", "از مسیر یورش کنار برو")
		elif boss.bfx.move_cue(boss, "volley") == "windup":
			# The circle is the source of the bolts, not their impact area.
			# Players outside the circle also need this warning.
			action = Game.t("Firebolts spread outward", "گلوله‌های آتش به هر سو می‌روند")
		if not action.is_empty():
			cue_color = Color8(255, 195, 115)
			if banner_a.text == nm and banner_showing():
				clear_msgs()
	elif boss.type == "matriarch":
		if _boss_warning_threatens_player("lane", "tongue"):
			action = Game.t("Dodge the tongue lash", "از مسیر زبان جاخالی بده")
			cue_color = Color8(255, 195, 115)
		elif boss.dazed > 0.0 and not boss.cloaked and boss.inv <= 0.0:
			action = Game.t("Strike while she is dazed", "تا گیج است، ضربه بزن")
			cue_color = Color8(202, 249, 203)
	elif boss.type == "alborzwarden":
		if _boss_warning_threatens_player("circle", "vortex"):
			var hero: Node = boss.bfx.player()
			if is_instance_valid(hero) and hero.can_dodge():
				action = Game.t("Roll toward open ground", "به فضای باز غلت بزن")
			else:
				action = Game.t("Leave the wind ring", "از حلقهٔ باد بیرون برو")
		elif _boss_warning_threatens_player("cone", "gale_fan"):
			action = Game.t("Step out of the wind arc", "از کمان باد کنار برو")
		elif _boss_warning_threatens_player("lane", "crosswind"):
			action = Game.t("Move sideways into a gap", "به پهلو برو، میان دو مسیر باد")
		cue_color = Color8(255, 195, 115)
	elif boss.type == "boss2" and boss.heat >= 0.0:
		match boss.bfx.move_cue(boss, "erupt"):
			"windup":
				action = Game.t("Eruption incoming", "فوران نزدیک است")
				cue_color = Color8(255, 195, 115)
			"waves":
				action = Game.t("Dodge the shockwaves", "از موج‌ها جاخالی بده")
				cue_color = Color8(255, 171, 130)
			_:
				if (boss.vent > 0.0 or boss.eruption_core_exposed) and boss.inv <= 0.0:
					action = Game.t("Strike the core", "هسته را بزن")
					cue_color = Color8(202, 249, 203)
				elif boss.armor:
					nm += Game.t("  · magma armour", "، زرهِ مذاب")
	# (v0.23, playtest: "Shielded" and nobody knew why) the shield and what breaks it, on the bar itself
	if int(boss.get("shield")) > 0:
		var pillars: int = int(boss.shield)
		if boss.type == "boss" and Game.rehearsal and Game.practice_stage == "DuelQuickStart":
			nm += Game.t("  · Bait into pillar (%d)" % pillars, "، یورش را به ستون بکشان (%s)" % Game.num(pillars))
		elif story_arzhang:
			nm += Game.t("  · shielded (%d)" % pillars, "، سپر دارد (%s)" % Game.num(pillars))
			# Live danger takes priority. While Arzhang dashes or collides with a
			# pillar, keep the shield count but leave room for the world feedback.
			if action.is_empty() and not hold_shield_row:
				if not boss.first_pillar_spent:
					action = Game.t("Break for mana or lure a charge for +1s", "شکستن برای مانا یا یورش برای گیجی بیشتر")
				elif full:
					action = Game.t("Staggered · Break the next pillar", "گیج است، ستون بعدی را بشکن")
				else:
					action = Game.t("Break pillars or lure a charge into one", "ستون‌ها را بشکن یا یورش را به یکی بکشان")
				cue_color = UI.GOLD_HI
		else:
			nm += Game.t("  · shielded: break the pillars (%d)" % pillars, "، سپر دارد: ستون‌ها را بشکن (%s)" % Game.num(pillars))
	elif boss.type == "boss" and full and action.is_empty():
		nm += Game.t("  · Strike now", "، اکنون ضربه بزن")
	elif boss.type == "zahhak" and boss.has_method("zh_chains") and boss.zh_chains() > 0:
		nm += Game.t("  · chains %d" % boss.zh_chains(), "، زنجیرها %s" % Game.num(boss.zh_chains()))
	if not Game.rush.is_empty():
		# (v0.21) the Boss Rush: which memory, and the clock
		nm += Game.sep() + "%s/%s" % [Game.num(int(Game.rush.get("i", 0)) + 1), Game.num(Game.Rush.ORDER.size())] + Game.sep() + Game.Rush.clock(float(Game.rush.get("elapsed", 0.0)))
	if name_l.text != nm:
		name_l.text = nm
	if action_l.text != action:
		action_l.text = action
		action_l.visible = not action.is_empty()
		if hold_shield_row and not action_l.visible:
			# The PanelContainer keeps its last height even after hiding a child.
			bar.set_deferred("size", Vector2(bar.size.x, 0.0))
		action_l.add_theme_color_override("font_color", cue_color)

func _draw_pips() -> void:
	if boss == null or not is_instance_valid(boss):
		return
	var n: int = boss.cfg.get("phases", []).size() + 1 if boss.cfg.has("phases") else 0
	for i in n:
		var c := Vector2(6 + i * 14, 5)
		var pts := PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5), c + Vector2(-5, 0)])
		pips.draw_colored_polygon(pts, UI.GOLD_HI if i < boss.ph else Color(1, 1, 1, 0.15))
		var outline := pts.duplicate()
		outline.append(pts[0])
		pips.draw_polyline(outline, Color(UI.GOLD, 0.8), 1.0, true)

func _draw_orn() -> void:
	var w := banner_orn.size.x
	var mid := Vector2(w * 0.5, 5)
	for i in 12:
		var a := 1.0 - float(i) / 12.0
		var x0 := 150.0 * float(i) / 12.0
		var x1 := 150.0 * float(i + 1) / 12.0
		banner_orn.draw_line(mid + Vector2(8 + x0, 0), mid + Vector2(8 + x1, 0), Color(_col, a), 2.0)
		banner_orn.draw_line(mid - Vector2(8 + x0, 0), mid - Vector2(8 + x1, 0), Color(_col, a), 2.0)
	banner_orn.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -5), mid + Vector2(5, 0), mid + Vector2(0, 5), mid + Vector2(-5, 0)]), _col.lightened(0.3))

func banner(a: String, b: String, col: Color, sec := 1.8) -> void:
	_col = col
	banner_a.text = a
	banner_b.text = b
	banner_a.add_theme_font_override("font", UI.display_font())
	banner_a.add_theme_color_override("font_outline_color", Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, 0.95))
	banner_orn.queue_redraw()
	if banner_tw:
		banner_tw.kill()
	banner_box.scale = Vector2(1.08, 1.08)
	banner_box.pivot_offset = Vector2(banner_box.size.x * 0.5, 30)
	banner_tw = create_tween()
	banner_tw.set_parallel(true)
	banner_tw.tween_property(banner_box, "modulate:a", 1.0, 0.25)
	banner_tw.tween_property(banner_box, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	banner_tw.chain().tween_interval(sec)
	banner_tw.chain().tween_property(banner_box, "modulate:a", 0.0, 0.4)

## hints go through the HUD's message queue
func tip(text: String) -> void:
	var hud := get_parent().get_parent()
	if hud and hud.has_method("hint"):
		hud.hint(text)

## a new map: last map's banners go
func clear_msgs() -> void:
	if banner_tw:
		banner_tw.kill()
	banner_box.modulate.a = 0.0
