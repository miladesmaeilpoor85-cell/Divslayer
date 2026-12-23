extends Node
## Native Label font measurements, not estimated character counts or full 200px holder bounds.
## Actual production pool; manually stepped at 60 fps for deterministic comparison.

var failures := 0

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + name + " " + str(detail))

func ink(l: Label) -> Rect2:
	var s: Vector2 = (l.get_minimum_size() + Vector2(8,8)) * l.scale
	return Rect2(l.position + l.pivot_offset - s * 0.5,s)

func overlaps(pool: Node) -> int:
	var count := 0
	for i in pool._labels.size():
		if not pool._labels[i].visible: continue
		for j in range(i+1,pool._labels.size()):
			if pool._labels[j].visible and ink(pool._labels[i]).intersects(ink(pool._labels[j])):
				count += 1
	return count

func run(main: Node) -> void:
	await get_tree().process_frame
	var pool := FloatTextPool.new()
	pool.set_font(UI.font_bold)
	add_child(pool)
	await get_tree().process_frame
	for rtl in [false,true]:
		var suffix := "fa" if rtl else "en"
		var cues := ["ترکیب ×4","سپر دارد — ستون‌ها را بشکن","به خود آمد","12!"] if rtl else ["Combo x4","Shielded — break the pillars","Recovers","12!"]
		pool.clear_all()
		seed(1047)
		pool.spawn(Vector2(400,200),cues[0],Color.WHITE,false,rtl)
		pool.spawn(Vector2(455,194),cues[1],Color.WHITE,false,rtl)
		pool.spawn(Vector2(410,187),cues[2],Color.WHITE,false,rtl)
		pool.spawn(Vector2(454,200),cues[3],Color.WHITE,true,rtl)
		pool.set_process(false)
		var peak := overlaps(pool)
		check("mixed_texts_retained_"+suffix,pool._active_count>=2 and pool._labels.any(func(l): return l.visible and l.text.contains("!") and l.text.length()>1),"visible="+str(pool._active_count))
		check("real_text_not_empty_"+suffix,pool._labels.all(func(l): return not l.visible or not l.text.is_empty()))
		for frame in 50:
			pool._process(1.0/60)
			peak=maxi(peak,overlaps(pool))
		check("same_frame_mixed_text_no_overlap_"+suffix,peak==0,"peak="+str(peak))
		pool.clear_all()
		pool.spawn(Vector2(400,200),cues[1],Color.WHITE,false,rtl)
		pool.set_process(false)
		for frame in 18: pool._process(1.0/60)
		pool.spawn(Vector2(408,184),cues[2],Color.WHITE,true,rtl)
		pool.set_process(false)
		peak=overlaps(pool)
		for frame in 50:
			pool._process(1.0/60)
			peak=maxi(peak,overlaps(pool))
		check("older_text_drift_no_overlap_"+suffix,peak==0,"peak="+str(peak))
	pool.queue_free()
	for viewport_size in [Vector2i(640,360),Vector2i(854,400),Vector2i(1280,576)]:
		var vp := SubViewport.new()
		vp.size=viewport_size
		add_child(vp)
		pool = FloatTextPool.new()
		pool.set_font(UI.font_bold)
		vp.add_child(pool)
		await get_tree().process_frame
		var view: Rect2=pool.get_global_transform_with_canvas().affine_inverse()*vp.get_visible_rect()
		check("native_viewport_size_"+str(viewport_size),view.size==Vector2(viewport_size),str(view.size))
		for rtl in [false,true]:
			pool.clear_all()
			var origin:=view.position+Vector2(view.size.x*0.45,12)
			pool.spawn(origin,"!",Color.RED,true,rtl)
			for i in 16:
				pool.spawn(origin,"Shielded" if not rtl else "سپر دارد",Color.WHITE,false,rtl)
			pool.set_process(false)
			var peak:=overlaps(pool)
			var inside:=true
			var warning:=false
			for i in 50:
				for l in pool._labels:
					if l.visible:
						inside=inside and view.grow(0.1).encloses(ink(l))
						warning=warning or l.text=="!"
				pool._process(1.0/60)
				peak=maxi(peak,overlaps(pool))
			check("edge_dense_burst_"+str(viewport_size)+"_"+str(rtl),inside and peak==0 and warning,"inside="+str(inside)+",peak="+str(peak)+",warning="+str(warning))
		vp.queue_free()
	get_tree().quit(1 if failures else 0)
