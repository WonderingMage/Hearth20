extends Window
class_name Hearth20FxStudioWindow
## Local study. Only a subsequent cast on the board sends a request.
const PRESETS: Array=[["Ember comet","rocket","Fire"],["Sunlit aegis","shield","Holy"],["Crystal eruption","nova","Frost"],["Void rift","nova","Death"],["Blood impact","splatter","Blood"],["Arcane lance","missile","Magic"],["Tidal crown","explode","Water"],["Corrosive surge","breath","Acid"],["Ash plume","burn","Smoke"],["Heart bloom","burst","Charm"],["Roaring pyre","burn","Fire"],["Forked lightning","beam","Magic"],["Dragon breath","breath","Fire"],["Bog bubbles","bubbling","Slime"],["Stardust","sparkle","Holy"],["Winter gale","breath","Frost"],["Fire missile","missile","Fire"],["Fire nova","nova","Fire"],["Cinder bomb","bomb","Fire"],["Sunbeam","beam","Holy"]]
var app: Hearth20App
var actor: Hearth20FxActor3D
var world: Node3D
var camera: Camera3D
var viewport: SubViewport
var surface: SubViewportContainer
var preset_list: ItemList
var element: OptionButton
var shape: OptionButton
var timeline: HSlider
var time_label: Label
var play_button: Button
var heading: Label
var frame_note: Label
var age:=0.0
var total:=7.0
var playing:=true
var looping:=true
var speed:=1.0
var drag:=false
var yaw:=.45
var elevation:=.65
var distance:=7.8
var current: Dictionary={}
var source:=Vector2.ZERO
var target:=Vector2.ZERO
const ATLAS=preload("res://hearth20/fx_atlas.png")
var stage:=Hearth20FxStage3D.new()
var study:=Control.new()
var orbit_view:=SubViewport.new()
var terrain:=Button.new()
var view_mode:=OptionButton.new()
var magnitude:=SpinBox.new()
var duration:=SpinBox.new()
var finder:=LineEdit.new()
var catalog: Array=[]
var counter:=Label.new()
var orbit_actor: Hearth20FxActor3D
var plane_view:=SubViewport.new()
var floor_fx:=preload("res://hearth20/fx_ground.gd").new()
var plane_layer:=MeshInstance3D.new()
var selected_index:=-1
var pixels:=0.
var revision:=-1

func setup(owner_app: Hearth20App) -> void:
	app=owner_app
	title="Hearth20   /   FX library"
	size=Vector2i(1216,780)
	min_size=Vector2i(920,540)
	theme=Hearth20Design.theme()
	close_requested.connect(queue_free)
	var back:=ColorRect.new()
	back.color=Hearth20Regal.swatch(Hearth20Regal.BG)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var margin:=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,16)
	var body:=HBoxContainer.new()
	body.add_theme_constant_override("separation",18)
	margin.add_child(body)
	var rail:=VBoxContainer.new()
	rail.custom_minimum_size.x=230
	rail.add_theme_constant_override("separation",10)
	body.add_child(rail)
	Hearth20Design.section_title(rail,"FX library",24)
	# Keep the named spells first. Every remaining pair appears once.
	catalog=PRESETS.duplicate(true)
	for material_name in Hearth20BoardTools.COLORS:
		for kind in Hearth20BoardTools.EFFECTS:
			var present:=false
			for item in PRESETS:
				if item[1]==kind and item[2]==material_name:
					present=true
					break
			if not present:catalog.append([material_name+" "+kind.capitalize(),kind,material_name])
	finder.placeholder_text="Find spell, element or shape"
	finder.clear_button_enabled=true
	finder.text_changed.connect(_filter)
	rail.add_child(finder)
	preset_list=ItemList.new()
	preset_list.size_flags_vertical=Control.SIZE_EXPAND_FILL
	preset_list.fixed_icon_size=Vector2i(46,46)
	preset_list.add_theme_constant_override("icon_margin",12)
	preset_list.add_theme_constant_override("v_separation",8)
	preset_list.add_theme_font_size_override("font_size",15)
	preset_list.item_selected.connect(func(i):_preset(preset_list.get_item_metadata(i)))
	rail.add_child(preset_list)
	counter.add_theme_font_size_override("font_size",13)
	rail.add_child(counter)
	_filter("")
	var preview:=VBoxContainer.new()
	preview.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	preview.add_theme_constant_override("separation",10)
	body.add_child(preview)
	var header:=_row(preview)
	heading=_label("",27)
	heading.add_theme_font_override("font",Hearth20Design.font(true))
	heading.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.clip_text=true
	header.add_child(heading)
	terrain.text="Terrain"
	terrain.toggle_mode=true
	terrain.button_pressed=true
	terrain.toggled.connect(func(_v):study.queue_redraw())
	header.add_child(terrain)
	view_mode.add_item("Top down")
	view_mode.add_item("3D orbit")
	view_mode.item_selected.connect(_switch_view)
	header.add_child(view_mode)
	study.size_flags_vertical=Control.SIZE_EXPAND_FILL
	study.custom_minimum_size=Vector2(320,170)
	study.clip_contents=true
	study.draw.connect(_draw_study)
	preview.add_child(study)
	study.add_child(stage)
	stage.refresh_hz=10000.
	viewport=stage.viewport
	surface=SubViewportContainer.new();surface.stretch=true;surface.size_flags_horizontal=Control.SIZE_EXPAND_FILL;surface.size_flags_vertical=Control.SIZE_EXPAND_FILL;surface.custom_minimum_size=Vector2(320,170);surface.material=Hearth20FxPost.material();surface.gui_input.connect(_orbit);preview.add_child(surface)
	surface.hide();orbit_view.msaa_3d=Viewport.MSAA_4X;orbit_view.own_world_3d=true;surface.add_child(orbit_view);world=Node3D.new();orbit_view.add_child(world)
	camera=Camera3D.new();camera.current=true;camera.fov=44;world.add_child(camera);_camera()
	var env_node:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#0e0d0c");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#b1a28c");env.ambient_light_energy=.38;env.tonemap_mode=Environment.TONE_MAPPER_FILMIC;env_node.environment=env;world.add_child(env_node)
	for spec in [[Vector3(-42,-30,0),1.5,Color("#ffe1b2")],[Vector3(-15,140,0),.75,Color("#9eacc5")]]:
		var light:=DirectionalLight3D.new();light.rotation_degrees=spec[0];light.light_energy=spec[1];light.light_color=spec[2];light.shadow_enabled=true;light.directional_shadow_max_distance=30;world.add_child(light)
	var floor:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2.ONE*42;floor.mesh=plane;floor.position.y=-.055
	var shader:=Shader.new();shader.code="shader_type spatial; varying vec3 point;void vertex(){point=VERTEX;}void fragment(){vec2 grid=abs(fract(point.xz+.5)-.5);float line=1.-smoothstep(.009,.018,min(grid.x,grid.y));float grain=sin(point.x*51.+sin(point.z*37.))*sin(point.z*47.)*.006;ALBEDO=mix(vec3(.035,.031,.025)+grain,vec3(.16,.12,.062),line*.6);ROUGHNESS=.45;METALLIC=.18;}"
	var material_value:=ShaderMaterial.new();material_value.shader=shader;floor.material_override=material_value;world.add_child(floor)
	# Project the same terrain pass onto the orbit floor in world coordinates.
	plane_view.size=Vector2i(1024,1024)
	plane_view.disable_3d=true
	plane_view.transparent_bg=true
	plane_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	orbit_view.add_child(plane_view)
	plane_view.add_child(floor_fx)
	var ground_mesh:=PlaneMesh.new()
	ground_mesh.size=Vector2(1,1)
	plane_layer.mesh=ground_mesh
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_texture=plane_view.get_texture()
	paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	plane_layer.material_override=paint
	plane_layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(plane_layer)
	var transport:=_row(preview)
	play_button=_button(transport,"Pause",func():
		if age>=total:age=0
		_play(not playing))
	play_button.custom_minimum_size.x=76
	_button(transport,"Replay",func():age=0;_play(true))
	timeline=HSlider.new()
	timeline.step=.005
	timeline.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	timeline.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	timeline.value_changed.connect(func(value):age=value;_play(false))
	transport.add_child(timeline)
	time_label=_label("",13)
	time_label.custom_minimum_size.x=100
	transport.add_child(time_label)
	var rate:=OptionButton.new()
	for label in ["0.25×","0.5×","1×"]:rate.add_item(label)
	rate.selected=2
	rate.item_selected.connect(func(index):speed=[.25,.5,1.][index])
	transport.add_child(rate)
	var loop:=CheckBox.new()
	loop.text="Loop"
	loop.button_pressed=true
	loop.toggled.connect(func(value):looping=value)
	transport.add_child(loop)
	var settings:=_row(preview)
	element=OptionButton.new()
	shape=OptionButton.new()
	for v in Hearth20BoardTools.COLORS:element.add_item(v)
	for v in Hearth20BoardTools.EFFECTS:shape.add_item(v.capitalize())
	for choice in [element,shape]:
		choice.item_selected.connect(func(_i):_restart())
	_field(settings,"Material",element)
	_field(settings,"Projection",shape)
	_numeric(settings,"Scale",magnitude,25,400,5,100,"%")
	_numeric(settings,"Duration",duration,.3,8.,.1,3.,"s")
	var footer:=_row(preview)
	frame_note=_label("",14)
	frame_note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame_note.clip_text=true
	footer.add_child(frame_note)
	var equip:=_button(footer,"Use on map",_equip)
	equip.custom_minimum_size=Vector2(172,43)
	Hearth20Design.primary(equip)
	_preset(0)
	Hearth20Design.popup_window(self)

func _row(parent: Container) -> HBoxContainer:
	var box:=HBoxContainer.new()
	box.add_theme_constant_override("separation",10)
	parent.add_child(box)
	return box

func _field(parent: Container,caption: String,field: Control) -> void:
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(col)
	col.add_child(_label(caption,13))
	col.add_child(field)

func _numeric(parent: Container,caption: String,field: SpinBox,low: float,high: float,step: float,initial: float,unit: String) -> void:
	field.min_value=low
	field.max_value=high
	field.step=step
	field.value=initial
	field.suffix=unit
	field.value_changed.connect(func(_v):_restart(true))
	_field(parent,caption,field)

func _filter(term: String) -> void:
	preset_list.clear()
	var tokens:=term.strip_edges().to_lower().split(" ",false)
	for i in catalog.size():
		var preset: Array=catalog[i]
		var haystack:=" ".join(preset).to_lower()
		var valid:=true
		for token in tokens:
			if not token in haystack:
				valid=false
				break
		if not valid:continue
		var thumb:=AtlasTexture.new()
		thumb.atlas=ATLAS
		thumb.region=Rect2(Hearth20BoardTools.EFFECTS.find(preset[1])*96,Hearth20BoardTools.COLORS.keys().find(preset[2])*96,96,96)
		thumb.filter_clip=true
		var idx:=preset_list.add_item(preset[0],thumb)
		preset_list.set_item_metadata(idx,i)
		preset_list.set_item_tooltip(idx,preset[2]+" / "+preset[1].capitalize())
		if i==selected_index:preset_list.select(idx)
	counter.text="%d of %d effects"%[preset_list.item_count,catalog.size()]
	if preset_list.item_count==0:
		preset_list.add_item("No matching spells")
		preset_list.set_item_disabled(0,true)

func _label(text: String, points: int) -> Label:
	var label:=Label.new();label.text=text;label.add_theme_font_size_override("font_size",points);label.add_theme_color_override("font_color",Hearth20Regal.swatch(Hearth20Regal.INK));return label
func _button(parent: Node, text: String, action: Callable) -> Button:
	var button:=Button.new();button.text=text;button.custom_minimum_size.y=36;button.pressed.connect(action);parent.add_child(button);return button
func _preset(index: int) -> void:
	selected_index=index
	for i in preset_list.item_count:
		if preset_list.get_item_metadata(i)==index:
			preset_list.select(i)
			preset_list.ensure_current_is_visible()
	var preset: Array=catalog[index]
	heading.text=preset[0]
	element.select(Hearth20BoardTools.COLORS.keys().find(preset[2]))
	shape.select(Hearth20BoardTools.EFFECTS.find(preset[1]))
	_restart(true)

func _settings() -> Dictionary:
	var mat:=element.get_item_text(element.selected)
	return {"effect":Hearth20BoardTools.EFFECTS[shape.selected],"material":mat,"color":Hearth20BoardTools.COLORS[mat],"duration":duration.value,"density":128,"size":magnitude.value*.01}

func _equip() -> void:
	app.board.fx_settings=_settings()
	app.toolbox.open("fx")
	queue_free()

func _play(value: bool) -> void:
	playing=value
	play_button.text="Pause" if value else "Play"

func _restart(keep_title: bool=false) -> void:
	var settings:=_settings()
	var cast: bool=settings.effect in Hearth20BoardTools.CAST_EFFECTS
	if not keep_title:
		heading.text=settings.material+" "+settings.effect.capitalize()
		selected_index=-1
		preset_list.deselect_all()
	source=Vector2(-3,0) if cast else Vector2.ZERO
	target=Vector2(2,0) if cast else Vector2.ZERO
	current=app.session.make_effect(settings,source,target)
	current.started_usec=0
	current.seed=7187+maxi(selected_index,0)
	total=duration.value+current.travel_usec*.000001
	timeline.max_value=total
	age=0.
	_play(not app.board.active_fx.reduced_motion)
	if not playing:age=total-duration.value*.68
	_switch_view(view_mode.selected)

func _switch_view(mode: int) -> void:
	stage.update_events([],1.,Vector2.ZERO,0,study.size)
	floor_fx.prune({})
	plane_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if is_instance_valid(orbit_actor):
		orbit_actor.queue_free()
		orbit_actor=null
	study.visible=mode==0
	terrain.visible=mode==0
	surface.visible=mode==1
	if mode==0:
		viewport=stage.viewport
		orbit_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
		frame_note.text={"missile":"Drag to fire a dart at one target.","rocket":"Drag to launch an explosive projectile.","beam":"Drag to channel a narrow beam.","breath":"Drag to aim a widening cone.","nova":"Click the center of the expanding wave.","bomb":"Click to set a delayed blast.","shield":"Click to surround a token."}.get(current.effect,"Click a square to place this effect.")
		study.queue_redraw()
	else:
		viewport=orbit_view
		orbit_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		plane_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		var side:=maxf(12.,7.*float(current.size))
		plane_layer.scale=Vector3(side,1.,side)
		orbit_actor=Hearth20FxActor3D.new()
		world.add_child(orbit_actor)
		orbit_actor.setup(current)
		actor=orbit_actor
		distance=maxf(9.,current.size*6.)
		_camera()
		frame_note.text="Drag to orbit   ·   Scroll to zoom"

func _draw_study() -> void:
	var rect:=Rect2(Vector2.ZERO,study.size)
	study.draw_rect(rect,Color("#101729"))
	if terrain.button_pressed:
		var map:=Hearth20MapLibrary.texture("sunspire-sanctum",false)
		if map:
			var crop:=study.size*minf(64./maxf(pixels,1.),minf(map.get_width()/study.size.x,map.get_height()/study.size.y))
			study.draw_texture_rect_region(map,rect,Rect2((map.get_size()-crop)*.5,crop),Color(.69,.73,.84,.77))
	if pixels<1.:return
	var middle:=study.size*.5
	var gold:=Color(1.,.88,.64,.19)
	for dim in 2:
		var along:=Vector2.RIGHT if dim==0 else Vector2.DOWN
		var across:=Vector2.DOWN if dim==0 else Vector2.RIGHT
		for i in range(-ceili(middle[dim]/pixels),ceili(middle[dim]/pixels)):
			var point:=along*(middle[dim]+(i+.5)*pixels)
			study.draw_line(point,point+across*study.size[1-dim],gold,1.,true)
	study.draw_rect(rect.grow(-1.),Color(gold,.52),false,1.)
	for corner in [Vector2(7,7),Vector2(study.size.x-7,7),Vector2(7,study.size.y-7),study.size-Vector2(7,7)]:
		var d: Vector2=(middle-corner).sign()
		study.draw_line(corner,corner+Vector2(d.x*20,0),Color(gold,.8),2,true)
		study.draw_line(corner,corner+Vector2(0,d.y*20),Color(gold,.8),2,true)

func _camera() -> void:
	var focus:=Vector3(0,1.,0);camera.position=focus+Vector3(sin(yaw)*cos(elevation),sin(elevation),cos(yaw)*cos(elevation))*distance;camera.look_at(focus)
func _orbit(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:drag=event.pressed
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:distance=clampf(distance+(-.45 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .45),3.5,30);_camera()
	if event is InputEventMouseMotion and drag:yaw-=event.relative.x*.008;elevation=clampf(elevation+event.relative.y*.006,.15,1.45);_camera()
func _process(delta: float) -> void:
	if current.is_empty():return
	if Hearth20Regal.revision!=revision:
		revision=Hearth20Regal.revision
		Hearth20Regal.sync(self)
	if playing:age+=delta*speed
	if age>total:
		if looping:age=fmod(age,total)
		else:age=total;_play(false)
	var scale_factor:=float(current.size)
	var now:=int(age*1000000.)
	if study.visible:
		var framing:=maxf(1.,scale_factor*.82)
		var px:=minf(study.size.y/(4.9*framing),study.size.x/(6.*framing if source==target else 6.+3.8*framing))
		if px<1:return
		if pixels!=px:
			pixels=px
			study.queue_redraw()
		stage.update_events([current],pixels,-study.size*.5,now,study.size)
		actor=stage.actors.get(current.id)
	else:
		var travel:=float(current.travel_usec)/1000000.
		var p:=clampf(age/maxf(.01,travel),0,1)
		var at:=source.lerp(target,p) if travel>0 else target
		actor.position=Vector3(at.x,sin(p*PI)*.6 if travel>0 and age<travel else 0,at.y)
		actor.scale=Vector3.ONE*scale_factor
		actor.animate(now,(source-target)/scale_factor)
		var unit:=1024./plane_layer.scale.x
		var center:=Vector2(512,512)
		floor_fx.update_event(current,center+source*unit,center+target*unit,unit*scale_factor,age,travel)
	timeline.set_value_no_signal(age)
	time_label.text="%.2f / %.1f s"%[age,total]
