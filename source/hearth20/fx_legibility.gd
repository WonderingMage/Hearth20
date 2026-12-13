extends Node2D
## Restore only already-composited token pixels, including local fog and name masking.
## The capture is disabled between casts. No actor lists or images cross the network.
var backup := BackBufferCopy.new()
var tiles: Array[Rect2]=[]
var circles: Array[Vector3]=[]
var renderer: Hearth20FxRenderer
var dirty:=true
func setup(board: Control, fx: Hearth20FxRenderer) -> void:
	renderer=fx
	backup.z_index=fx.z_index-1
	backup.copy_mode=BackBufferCopy.COPY_MODE_DISABLED
	board.add_child(backup)
	z_index=fx.z_index+5
	board.add_child(self)
	var shade:=Shader.new()
	shade.code="""shader_type canvas_item;
	render_mode unshaded;
	uniform sampler2D board_pixels : hint_screen_texture, filter_nearest, repeat_disable;
	void fragment(){COLOR=vec4(texture(board_pixels,SCREEN_UV).rgb,COLOR.a);}
	"""
	var ink:=ShaderMaterial.new()
	ink.shader=shade
	material=ink
	hide()

func reset() -> void:
	tiles.clear()
	circles.clear()
	dirty=true
func _process(_dt: float) -> void:
	var active:=not renderer.events.is_empty() and (not tiles.is_empty() or not circles.is_empty())
	if visible!=active:
		visible=active
		backup.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT if active else BackBufferCopy.COPY_MODE_DISABLED
		dirty=true
	if active and dirty:
		dirty=false
		queue_redraw()

func _draw() -> void:
	for point in circles:
		draw_circle(Vector2(point.x,point.y),point.z,Color.WHITE,true,-1,true)
	for rect in tiles:draw_rect(rect,Color.WHITE)

