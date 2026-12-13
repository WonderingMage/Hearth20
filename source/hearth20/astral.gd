extends Control
## Decorative ink only. The native controls keep their input and layout.
const BRASS := Color("#e7bc78")
const LIGHT := Color("#fff0bd")
const ICE := Color("#83f5e8")
enum Motif { FRAME, ORRERY, PHASES, SEAL, INLAY }
var motif := Motif.FRAME
var rotor: Node2D
var dust: Node2D
var clock := 0.
var velocity := 0.
var impulse := 0.
var target := 0.

func _ready() -> void:
	set_process(false)
	if motif!=Motif.ORRERY: return
	rotor=Node2D.new()
	rotor.draw.connect(_graduations)
	add_child(rotor)
	dust=Node2D.new()
	dust.draw.connect(_sparks)
	add_child(dust)
	resized.connect(_resize_orbit)
	_resize_orbit()
	get_node("/root/Preferences").interface_motion.connect(_limit)
	_limit(Hearth20Preferences.values.reduce_flashes)

func _resize_orbit() -> void:
	rotor.position=size*.5
	rotor.scale=Vector2.ONE*minf(size.y*.5,size.x*.305)/100.

func _limit(reduced: bool) -> void:
	set_process(not reduced)
	dust.visible=not reduced
	if reduced:
		rotor.rotation=0.
		impulse=0.
		target=0.

func respond(side: float, press: bool) -> void:
	if not is_processing(): return
	target=side
	if press: impulse=1.

func _process(delta: float) -> void:
	clock+=delta
	velocity=lerpf(velocity,target,1.-exp(-6.*delta))
	impulse*=exp(-4.8*delta)
	rotor.rotation+=delta*(.095+velocity*.52+impulse*2.9)
	dust.queue_redraw()

func _graduations() -> void:
	for i in 64:
		var d := Vector2.from_angle(TAU*i/64.)
		rotor.draw_line(d*66,d*(73 if i%4==0 else 69),Color(BRASS,.85 if i%4==0 else .48),1.,true)
	for i in 3:
		var angle := i*TAU/3.
		var spot := Vector2.from_angle(angle)*78.
		for j in 7:
			rotor.draw_arc(Vector2.ZERO,78,angle-(7-j)*.073,angle-(6-j)*.073,7,Color(ICE,.07*(j+1)),1.6,true)
		for radius in [10,7,5]: rotor.draw_circle(spot,radius,Color(ICE,.09))
		rotor.draw_circle(spot,2.5,LIGHT,true,-1,true)

func _sparks() -> void:
	var c := size*.5
	var r := minf(c.y,size.x*.305)
	for i in 28:
		var t := fposmod(clock*(.13+.024*(i%5))+i*.618,1.)
		var w := sin(PI*t)
		var p := c+r*Vector2(sin(i*32.111)*1.49+.1*sin(t*6.+i),1.-2.25*t)
		if (p-c).length()<r*.46: continue
		var tint := ICE if i%3 else LIGHT
		dust.draw_circle(p,3.8*w,Color(tint,.11*w))
		dust.draw_circle(p,(1.+i%3*.35)*w,Color(tint,.92*w),true,-1,true)
	if impulse>.01:
		dust.draw_arc(c,r*(1.14-.68*impulse),0,TAU,96,Color(ICE,.85*impulse),2.,true)


func _init(kind := Motif.FRAME) -> void:
	motif = kind
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _star(c: Vector2, radius: float, tint: Color, ratio := 1.0) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var d := Vector2.from_angle(i * PI / 4.0)
		points.append(c + d * Vector2(ratio, 1) * radius * (1.0 if i%2 == 0 else .24))
	draw_colored_polygon(points, tint)
	if radius>3:
		points.append(points[0])
		draw_polyline(points,Color(tint,.42),.65,true)

func _draw() -> void:
	var c := size * .5
	match motif:
		Motif.FRAME:
			_frame()
		Motif.ORRERY:
			_orrery(c)
		Motif.SEAL:
			draw_set_transform(c, 0, Vector2.ONE * minf(size.x,size.y)/100.)
			draw_arc(Vector2.ZERO,44,0,TAU,64,BRASS,2.,true)
			_gem(false)
		Motif.PHASES:
			for side in [-1,1]:
				var d: Vector2 = Vector2.RIGHT * side
				draw_line(c+d*50, c+d*(size.x*.44), Color(BRASS,.66), 1.,true)
				_star(c+d*(size.x*.44),4,BRASS)
				_star(c+d*48,3,LIGHT)
				draw_circle(c+d*32,2,BRASS)
				# Two overlapping arcs form a crescent without masking the scene.
				var moon := PackedVector2Array()
				for i in 25:
					moon.append(c+d*17+Vector2(side*5.5*cos(i*PI/24.-PI/2.),5.5*sin(i*PI/24.-PI/2.)))
				for i in 25:
					moon.append(c+d*17+Vector2(side*1.4*cos(PI/2.-i*PI/24.),5.5*sin(PI/2.-i*PI/24.)))
				draw_colored_polygon(moon,BRASS)
			_star(c,10,LIGHT,.68)
		Motif.INLAY:
			for side in [-1,1]:
				var p := Vector2(c.x+side*(c.x-7),c.y)
				_star(p,5,BRASS,.66)
				for y in [-1,1]:
					draw_line(p+Vector2(0,7*y),p+Vector2(0,(c.y-6)*y),Color(BRASS,.6),1.,true)

func _frame() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2063
	for i in int(size.x*size.y/5100):
		var p := Vector2(16+rng.randf()*size.x*.405,16+rng.randf()*(size.y-32))
		if p.y>size.y*.43 and p.y<size.y*.82 and p.x<size.x*.4: continue
		var tint := Color(ICE if i%3 else LIGHT,rng.randf_range(.18,.77))
		if i%14 == 0: _star(p,rng.randf_range(2,4),tint)
		else: draw_circle(p,rng.randf_range(.5,1.35),tint,true,-1,true)
	var pad := 12. if size.x>760 else 6.
	draw_rect(Rect2(Vector2.ONE*pad,size-Vector2.ONE*pad*2),Color(BRASS,.46),false,1.,true)
	for x in [-1,1]:
		for y in [-1,1]:
			draw_set_transform(Vector2(pad if x==1 else size.x-pad,pad if y==1 else size.y-pad),0,Vector2(x,y)*(.64 if size.y<600 else 1.))
			draw_polyline(PackedVector2Array([Vector2(0,84),Vector2(0,23),Vector2(23,0),Vector2(84,0)]),BRASS,1.3,true)
			draw_polyline(PackedVector2Array([Vector2(5,53),Vector2(5,31),Vector2(31,5),Vector2(53,5)]),Color(BRASS,.8),1.,true)
			_star(Vector2(6,6),6,LIGHT)
			_star(Vector2(15,15),6,BRASS)
			_star(Vector2(84,0),4,BRASS)
			_star(Vector2(0,84),4,BRASS)

func _orrery(c: Vector2) -> void:
	var r := minf(size.y*.5, size.x*.305)
	draw_set_transform(c,0,Vector2.ONE*r/100.)
	var o := Vector2.ZERO
	for i in 15:
		draw_circle(o,46.+i*2.,Color(ICE,.019*(1.-float(i)/15.)))
	for radius in [49,55,74,78]:
		draw_arc(o,radius,0,TAU,144,Color(BRASS,.8 if radius==74 else .44),.9,true)
	for i in 8:
		var a := TAU*i/8.
		var d := Vector2.from_angle(a)
		draw_arc(o,84,a+.08,a+PI/4.-.08,30,Color(BRASS,.44),.8,true)
		draw_line(d*55,d*66,BRASS,.9,true)
		_star(d*78,7, LIGHT if i%2==0 else BRASS)
		draw_circle(d*55,2.2,ICE)
		draw_line(d*55,Vector2.from_angle(a+PI*.75)*55, Color(ICE,.25),.85,true)
	for side in [-1,1]:
		var d: Vector2 = Vector2.RIGHT*side
		draw_line(d*85,d*145,Color(BRASS,.65),1.,true)
		for k in [100,127,145]: _star(d*k,7 if k==100 else 3.3,BRASS,.6)
		_star(Vector2.UP*side*87,13,LIGHT,.47)
	_gem(true)

func _gem(numbered: bool) -> void:
	var ring := PackedVector2Array()
	var tri := PackedVector2Array([Vector2(-29,-16),Vector2(29,-16),Vector2(0,33)])
	for i in 6: ring.append(Vector2.UP.rotated(i*TAU/6.)*41)
	var stroke := 1.3 if numbered else 3.0
	draw_colored_polygon(ring,Color("#126477"))
	for i in 3:
		var a := tri[i]
		var b := tri[(i+1)%3]
		var tip := ring[i*2]
		var wing := ring[i*2+1]
		draw_colored_polygon(PackedVector2Array([a,tip,b]),[Color("#39cfc4"),Color("#159dab"),Color("#236688")][i])
		draw_colored_polygon(PackedVector2Array([tip,wing,b]),[Color("#8ff4e4"),Color("#205079"),Color("#258394")][i])
		draw_polyline(PackedVector2Array([a,tip,b,wing]),ICE,stroke,true)
	draw_colored_polygon(tri,Color("#0c324d"))
	tri.append(tri[0])
	ring.append(ring[0])
	draw_polyline(tri,LIGHT,stroke,true)
	draw_polyline(ring,ICE,stroke,true)
	if numbered:
		draw_string(Hearth20Design.font(true),Vector2(-20,5),"20",HORIZONTAL_ALIGNMENT_CENTER,40,21,LIGHT)
		_star(Vector2(35,-21),10,Color.WHITE)

