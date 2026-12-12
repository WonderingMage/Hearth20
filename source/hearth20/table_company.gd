extends Node3D
class_name Hearth20TableCompany
## Public company only: no character stats, browser textures, or private sheets.
var session: Hearth20Session
var avatars: Dictionary={}
func setup(owner_session: Hearth20Session) -> void:
	session=owner_session;name="PartyAtTheTable";session.table_presence_changed.connect(rebuild)
	rebuild(session.presence_for("dm-local") if session.local_role=="dm" else session.table_roster)
static func seat(index: int,count: int) -> Vector3:
	var angle=lerpf(-.90,.90,float(index)/maxi(1,count-1)) if count>1 else 0.
	return Vector3(sin(angle)*2.85,.79,.10-cos(angle)*2.22)
func rebuild(roster: Array) -> void:
	for child in get_children():remove_child(child);child.queue_free()
	avatars.clear()
	var others=roster.filter(func(entry):return not entry.get("mine",false))
	var fitting=minf(1.,6./maxi(1,others.size()))
	for i in others.size():
		var entry=others[i];var wizard=Hearth20WizardAvatar.new();add_child(wizard);wizard.setup(entry.style,entry.host)
		wizard.position=seat(i,others.size());wizard.rotation.y=atan2(-wizard.position.x,2.45-wizard.position.z);wizard.scale=Vector3.ONE*fitting;avatars[entry.id]=wizard
		var head_position: Vector3=wizard.transform*wizard.hood.position
		wizard.hood.rotation.y=atan2(-head_position.x,-head_position.z)-wizard.rotation.y
		wizard.hood.rotation.x=deg_to_rad(8.0)
		if wizard.style.model!="wizard":wizard.rotation.y=atan2(-wizard.position.x,-wizard.position.z)
		var nameplate=Label3D.new();nameplate.name="PublicDisplayName";nameplate.text=str(entry.name).left(40);nameplate.font_size=42;nameplate.pixel_size=.0017;nameplate.position=Vector3(0,1.55,0);nameplate.modulate=Color("#ead3a0");nameplate.outline_size=8;nameplate.billboard=BaseMaterial3D.BILLBOARD_ENABLED;wizard.add_child(nameplate)
