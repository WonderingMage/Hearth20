extends RefCounted
## One shared shader, no extra hit targets or per-button update loop.
const LIGHT := """
shader_type canvas_item;
uniform vec2 extent;
uniform vec2 pointer;
uniform vec2 origin;
uniform float warmth = 0.;
uniform float depth = 0.;
uniform float wave = 1.;
uniform float phase = 0.;
uniform float idle = 0.;
uniform float enabled = 1.;
varying vec2 local;
void vertex() {
	local = VERTEX;
	vec2 middle = extent * .5;
	VERTEX = middle + (VERTEX - middle) * (1. - .038*depth + .009*warmth);
	VERTEX.y += 1.7*depth;
}
void fragment() {
	vec2 uv = local / max(extent,vec2(1.));
	vec2 border = min(local,extent-local);
	float rim = 1. - smoothstep(1.,4.5,min(border.x,border.y));
	float t = TIME + phase;
	float breath = .5+.5*sin(1.65*t);
	float passage = fract(.17*t)*4.-1.;
	float silk = max(0.,1.-abs(uv.x+.12*uv.y-passage)*5.);
	float ember = length((local-pointer)/vec2(95.,58.));
	float falloff = max(0.,1.-ember);
	float shine = warmth*(.045+.26*falloff*falloff+.27*rim);
	float edge = abs(uv.x-(.5+.48*sin(.96*t)));
	float glint = (1.-smoothstep(0.,.085,edge))*rim;
	// A tiny four-point glint travels along the engraved edge.
	vec2 tip = vec2(edge*extent.x,abs(border.y-3.));
	float spark = max(0., 1.-min(tip.x*.07+tip.y*.7,tip.x*.75+tip.y*.105));
	float light = idle*(.15*silk*silk+.13*breath*rim+.045*breath+.38*glint+.85*spark);
	float radius = length(local-origin);
	float splash = (1.-smoothstep(0.,13.,abs(radius-wave*length(extent)*.77)))*(1.-wave);
	float halo = 1.-smoothstep(0.,extent.y*.68,radius);
	vec3 gleam = vec3(.46,.96,1.) * (shine+light*.36) + vec3(1.,.84,.47) * (light*.65+.65*splash+.24*depth*halo);
	// Keep dark lettering crisp on the illuminated faces.
	float ink = smoothstep(.13,.35,max(COLOR.g,COLOR.b));
	COLOR.rgb = COLOR.rgb*(1.-max(depth,0.)*.14) + gleam * ink * enabled;
}
"""
static var program: Shader
var source: WeakRef
var fx: ShaderMaterial
var highlight: Tween
var compression: Tween
var ripple: Tween
var reduced := false
var hovering := false
var pointer := Vector2.ZERO

func attach(b: Button, preferences: Node) -> void:
	if b.material != null or b.use_parent_material or b.get_script() != null: return
	if program == null:
		program=Shader.new()
		program.code=LIGHT
	b.set_meta("starlight",self)
	source=weakref(b)
	fx=ShaderMaterial.new()
	fx.shader=program
	fx.set_shader_parameter("warmth",0.)
	fx.set_shader_parameter("depth",0.)
	fx.set_shader_parameter("wave",1.)
	fx.set_shader_parameter("phase",float(b.get_instance_id()%121)*.057)
	b.material=fx
	b.mouse_entered.connect(_enter)
	b.mouse_exited.connect(_leave)
	b.focus_entered.connect(_highlight)
	b.focus_exited.connect(_highlight)
	b.gui_input.connect(_input)
	b.button_down.connect(_down)
	b.button_up.connect(_up)
	b.resized.connect(_layout)
	b.visibility_changed.connect(_layout)
	b.draw.connect(_layout)
	# Disconnect the global signal as soon as the control leaves the scene.
	var change: Signal = preferences.interface_motion
	change.connect(_motion)
	b.tree_exiting.connect(func():
		if change.is_connected(_motion): change.disconnect(_motion))
	b.tree_entered.connect(func():
		if not change.is_connected(_motion): change.connect(_motion)
		_motion(Hearth20Preferences.values.reduce_flashes))
	_motion(Hearth20Preferences.values.reduce_flashes)

func _motion(limit: bool) -> void:
	reduced=limit
	if reduced:
		for tween in [highlight,compression,ripple]:
			if tween!=null: tween.kill()
		fx.set_shader_parameter("depth",0.)
		fx.set_shader_parameter("warmth",0.)
		fx.set_shader_parameter("wave",1.)
	_layout()

func _layout() -> void:
	var b: Button=source.get_ref()
	if not is_instance_valid(b): return
	if fx.get_shader_parameter("extent") != b.size:
		fx.set_shader_parameter("extent",b.size)
	var idle := 0.
	if not reduced and not b.disabled:
		if b.get_meta("h20_primary",false): idle=1.
		elif b.is_in_group("astral_action"): idle=.8
		elif b.button_pressed: idle=.48
		elif not b.flat and b.theme_type_variation!=&"QuietButton": idle=.16
	if fx.get_shader_parameter("idle") != idle: fx.set_shader_parameter("idle",idle)
	var active := 0. if reduced or b.disabled else 1.
	if fx.get_shader_parameter("enabled") != active: fx.set_shader_parameter("enabled",active)

func _animate(tween: Tween, key: String, target: float, duration: float) -> void:
	tween.tween_method(func(v): fx.set_shader_parameter(key,v),float(fx.get_shader_parameter(key)),target,duration)

func _highlight() -> void:
	var b: Button=source.get_ref()
	if reduced or not is_instance_valid(b) or not b.is_inside_tree(): return
	if highlight: highlight.kill()
	var over := hovering and not b.disabled
	var target := 1. if over else (.48 if b.has_focus() else 0.)
	if not over: fx.set_shader_parameter("pointer",b.size*.5)
	highlight=b.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_animate(highlight,"warmth",target,.14 if over else .28)

func _leave() -> void:
	hovering=false
	_highlight()

func _enter() -> void:
	hovering=true
	var b: Button=source.get_ref()
	pointer=b.get_local_mouse_position()
	fx.set_shader_parameter("pointer",pointer)
	_highlight()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not hovering and Rect2(Vector2.ZERO,source.get_ref().size).has_point(event.position): _enter()
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:
		pointer=event.position
		fx.set_shader_parameter("pointer",pointer)
		if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
			fx.set_shader_parameter("origin",pointer)

func _down() -> void:
	var b: Button=source.get_ref()
	if reduced or not is_instance_valid(b) or not b.is_inside_tree() or b.disabled: return
	if compression: compression.kill()
	if ripple: ripple.kill()
	fx.set_shader_parameter("origin",pointer if hovering else b.size*.5)
	fx.set_shader_parameter("wave",0.)
	ripple=b.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_animate(ripple,"wave",1.,.58)
	compression=b.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_animate(compression,"depth",1.,.085)

func _up() -> void:
	var b: Button=source.get_ref()
	if reduced or not is_instance_valid(b) or not b.is_inside_tree(): return
	if compression: compression.kill()
	compression=b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_animate(compression,"depth",0.,.29)

