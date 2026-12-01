extends RefCounted
class_name Hearth20CharacterAvatars
## Immutable supplied busts, uniformly fitted; UV coloring preserves baked trim and face shadows.
const CLOTH=preload("character_models/cloth.gdshader")
const FIGURES={
	"crimson_sentinel":preload("character_models/crimson_sentinel.glb"),
	"faceless_rogue":preload("character_models/faceless_rogue.glb"),
	"horned_shadowguard":preload("character_models/horned_shadowguard.glb"),
	"leafshadow_wanderer":preload("character_models/leafshadow_wanderer.glb"),
	"sunless_oracle":preload("character_models/sunless_oracle.glb"),
	"plumed_courtier":preload("character_models/plumed_courtier.glb"),
}
static var materials={}
static func make(style: Dictionary) -> Node3D:
	var figure: Node3D=FIGURES[style.model].instantiate()
	figure.name="CharacterModel"
	var meshes: Array=figure.find_children("*","MeshInstance3D",true,false)
	if figure is MeshInstance3D:meshes.append(figure)
	var limits:=AABB()
	for mesh in meshes:
		var pose:=_relative_pose(mesh,figure)
		var box: AABB=pose*mesh.mesh.get_aabb()
		limits=box if limits.size==Vector3.ZERO else limits.merge(box)
		for surface in mesh.mesh.get_surface_count():
			var original=mesh.get_active_material(surface)
			if not original is StandardMaterial3D:continue
			var key=style.model+":"+style.robe+":"+str(surface)
			if not materials.has(key):
				var material:=ShaderMaterial.new();material.shader=CLOTH
				material.set_shader_parameter("albedo_map",original.albedo_texture)
				material.set_shader_parameter("dye",Color(Hearth20AvatarStyle.ROBES[style.robe]))
				material.set_shader_parameter("cloth_kind",FIGURES.keys().find(style.model))
				materials[key]=material
			mesh.set_surface_override_material(surface,materials[key])
	var fit:=minf(1.08/limits.size.x,1.42/limits.size.y)
	var root:=Node3D.new();root.name="CharacterBust";root.add_child(figure)
	figure.scale*=fit
	figure.position-=Vector3(limits.get_center().x,limits.position.y,limits.get_center().z)*fit
	figure.position.y+=.05
	root.set_meta("model",style.model);root.set_meta("height",limits.size.y*fit)
	return root

static func _relative_pose(node: Node3D,root: Node3D) -> Transform3D:
	var pose:=node.transform
	var parent=node.get_parent()
	while parent!=null:
		if node==root:break
		if parent is Node3D:pose=parent.transform*pose
		if parent==root:break
		parent=parent.get_parent()
	return pose
