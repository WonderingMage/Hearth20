extends Node
class_name Hearth20Updater
signal changed
const REPOSITORY="WonderingMage/Hearth20"
const RELEASES_PAGE="https://github.com/"+REPOSITORY+"/releases"
const API="https://api.github.com/repos/"+REPOSITORY+"/releases?per_page=100"
const ASSET="Hearth20_Beta_Portable.exe"
const MANIFEST="Hearth20-Beta-Manifest.json"
const STABLE_MANIFEST="Hearth20-Manifest.json"
const TEST_MANIFEST="Hearth20-Steam-Test-Manifest.json"
const LIMIT=1500*1024*1024
const DOWNLOAD_IDLE_MSEC=45000
var app: Hearth20App
var request: HTTPRequest
var release={}
var manifest={}
var stage="idle"
var busy=false
var verified=false
var progress=0.
var message="Check when you are ready. Updates are downloaded only when you ask."
var staged_path=""
var hashing: Thread
var hash_cancelled=false
var download_touched=0
var download_seen=0
var install_worker: Thread
var tick=0.
var channel=Hearth20Preferences.values.get("update_channel",Hearth20Identity.UPDATE_CHANNEL_DEFAULT)
var startup_checked=false
var startup_watch=false
var startup_prompt: ConfirmationDialog
var startup_note: Label
var startup_progress: ProgressBar
var install_requested=false
static func service(owner: Node) -> Hearth20Updater:
	var shared=owner.get_node_or_null("/root/Updates")
	if shared!=null:return shared
	var updater=Hearth20Updater.new();owner.add_child(updater);return updater
func _ready() -> void:
	request=HTTPRequest.new();request.use_threads=true;request.timeout=30.;add_child(request);request.request_completed.connect(_received)
	changed.connect(_startup_status)
	var previous=JSON.parse_string(FileAccess.get_file_as_string(Hearth20Identity.UPDATE_ROOT+"/install-plan.json.result")) if FileAccess.file_exists(Hearth20Identity.UPDATE_ROOT+"/install-plan.json.result") else null
	if previous is Dictionary:
		message="Last update installed successfully." if previous.get("ok",false) else str(previous.get("message","The last update could not be installed.")).strip_edges().left(240)
func startup_check() -> void:
	if startup_checked:return
	startup_checked=true
	if not _startup_allowed() or not Hearth20Preferences.values.get("startup_updates",true):return
	channel=Hearth20Preferences.values.update_channel;startup_watch=true;check()
func _startup_allowed() -> bool:
	return DisplayServer.get_name()!="headless" and not OS.has_feature("editor") and "--script" not in OS.get_cmdline_args() and Hearth20MultiplayerLab.child_slot().is_empty()
func _startup_status() -> void:
	if startup_watch and not busy:
		startup_watch=false
		if not release.is_empty():show_startup_prompt()
	if not is_instance_valid(startup_prompt):return
	startup_note.text=message
	startup_progress.visible=busy;startup_progress.value=progress
	startup_prompt.get_ok_button().disabled=busy or install_requested
	startup_prompt.ok_button_text="Restart & update" if verified else "Update & restart"
	startup_prompt.get_cancel_button().text="Cancel download" if can_cancel_download() else "Later"
func show_startup_prompt() -> void:
	if is_instance_valid(startup_prompt):return
	startup_prompt=ConfirmationDialog.new();startup_prompt.name="StartupUpdatePrompt";startup_prompt.title="A new chapter for Hearth20";startup_prompt.theme=Hearth20Design.theme();startup_prompt.exclusive=false;startup_prompt.dialog_hide_on_ok=false;startup_prompt.size=Vector2i(560,260)
	var column=VBoxContainer.new();column.custom_minimum_size=Vector2(500,180);column.add_theme_constant_override("separation",16);startup_prompt.add_child(column)
	var heading=Label.new();heading.text="HEARTH20 "+str(release.version);heading.add_theme_font_override("font",Hearth20Design.font(true));heading.add_theme_font_size_override("font_size",27);heading.add_theme_color_override("font_color",Hearth20Regal.swatch(Hearth20Regal.GOLD));column.add_child(heading)
	startup_note=Label.new();startup_note.custom_minimum_size.x=500;startup_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;startup_note.size_flags_horizontal=Control.SIZE_EXPAND_FILL;column.add_child(startup_note)
	startup_progress=ProgressBar.new();startup_progress.custom_minimum_size.y=16;column.add_child(startup_progress)
	var detail=Label.new();detail.custom_minimum_size.x=500;detail.text="Download the verified release, then confirm the restart when it is ready.";detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(detail)
	startup_prompt.confirmed.connect(_accept_startup_update);startup_prompt.canceled.connect(_dismiss_startup_update);startup_prompt.close_requested.connect(_dismiss_startup_update)
	get_tree().root.add_child(startup_prompt);_startup_status();Hearth20Regal.sync(startup_prompt);startup_prompt.popup_centered(Vector2i(560,280))
func _accept_startup_update() -> void:
	if busy:return
	if verified:install()
	else:download()
func _dismiss_startup_update() -> void:
	if install_requested or (busy and stage=="install"):return
	if can_cancel_download():cancel()
	if is_instance_valid(startup_prompt):startup_prompt.queue_free();startup_prompt=null
static func version_parts(value: String) -> Array:
	if value.length()>80:return []
	var rx=RegEx.new();rx.compile("^(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)(?:-([0-9A-Za-z]+(?:[.-][0-9A-Za-z]+)*))?$")
	var match_value=rx.search(value)
	return [] if match_value==null else [int(match_value.get_string(1)),int(match_value.get_string(2)),int(match_value.get_string(3)),match_value.get_string(4)]
static func newer(candidate: String,current: String) -> bool:
	var a=version_parts(candidate);var b=version_parts(current)
	if a.is_empty() or b.is_empty():return false
	for index in 3:
		if a[index]!=b[index]:return a[index]>b[index]
	if a[3]==b[3]:return false
	if a[3].is_empty():return true
	if b[3].is_empty():return false
	var left=a[3].split(".");var right=b[3].split(".")
	for index in mini(left.size(),right.size()):
		if left[index]==right[index]:continue
		if left[index].is_valid_int() and right[index].is_valid_int():return int(left[index])>int(right[index])
		if left[index].is_valid_int()!=right[index].is_valid_int():return not left[index].is_valid_int()
		return left[index]>right[index]
	return left.size()>right.size()
static func valid_asset(asset: Dictionary,tag: String,name_value: String) -> bool:
	var digest=str(asset.get("digest",""));var size_value=asset.get("size",0)
	return asset.get("name","")==name_value and asset.get("state","")=="uploaded" and Hearth20Contracts._integer_number(size_value) and size_value>0 and size_value<=LIMIT and digest.begins_with("sha256:") and digest.length()==71 and digest.substr(7).is_valid_hex_number(false) and asset.get("browser_download_url","")=="https://github.com/"+REPOSITORY+"/releases/download/"+tag+"/"+name_value
static func select_release(records: Variant,current: String,update_channel="beta") -> Dictionary:
	if not records is Array:return {}
	var current_parts=version_parts(current)
	if current_parts.is_empty():return {}
	var best={}
	for item in records:
		if not item is Dictionary or item.get("draft",true):continue
		var tag=str(item.get("tag_name",""))
		var version: String
		var channel_id: String
		var manifest_name: String
		if tag.begins_with("v"):
			version=tag.trim_prefix("v")
			channel_id="stable"
			manifest_name=STABLE_MANIFEST
		elif tag.begins_with("hearth20-beta-v"):
			version=tag.trim_prefix("hearth20-beta-v")
			channel_id="beta"
			manifest_name=MANIFEST
		elif tag.begins_with("hearth20-steam-test-v") and update_channel=="steam-test":
			version=tag.trim_prefix("hearth20-steam-test-v")
			channel_id="steam-test"
			manifest_name=TEST_MANIFEST
		else:continue
		var parts=version_parts(version)
		if parts.is_empty() or not newer(version,current):continue
		var prerelease: bool=bool(item.get("prerelease",true)) or not str(parts[3]).is_empty()
		if prerelease and (channel_id=="stable" or (channel_id=="beta" and str(current_parts[3]).is_empty())):continue
		var executable={}
		var metadata={}
		if not item.get("assets",[]) is Array:continue
		for asset in item.get("assets",[]):
			if not asset is Dictionary:continue
			if valid_asset(asset,tag,ASSET):executable=asset
			if valid_asset(asset,tag,manifest_name) and int(asset.size)<=65536:metadata=asset
		if executable.is_empty() or metadata.is_empty():continue
		# The standard tag wins over a same-version compatibility listing.
		var preferred: bool=not best.is_empty() and version==best.version and channel_id=="stable" and best.channel!="stable"
		if best.is_empty() or preferred or newer(version,best.version):
			best={"tag":tag,"version":version,"channel":channel_id,"exe":executable.duplicate(true),"metadata":metadata.duplicate(true)}
	return best
static func valid_manifest(value: Variant,selected: Dictionary) -> bool:
	if not value is Dictionary or not selected.get("exe",{}) is Dictionary:return false
	if not Hearth20Contracts._integer_number(selected.exe.get("size")):return false
	for field in ["edition","product","version","tag","asset","sha256"]:
		if not value.get(field) is String:return false
	for field in ["bytes","schema","protocol"]:
		if not Hearth20Contracts._integer_number(value.get(field)):return false
	for field in ["version","tag"]:
		if not selected.get(field) is String:return false
	var selected_channel=selected.get("channel","beta")
	if not selected_channel is String or selected_channel not in ["beta","steam-test","stable"]:return false
	if value.has("channel") and (not value.channel is String or value.channel!=selected_channel):return false
	if selected_channel in ["steam-test","stable"] and value.get("channel","")!=selected_channel:return false
	return value is Dictionary and value.get("edition","")==Hearth20Identity.EDITION and value.get("product","")==Hearth20Identity.PRODUCT_ID and value.get("version","")==selected.get("version","") and value.get("tag","")==selected.get("tag","") and value.get("asset","")==ASSET and value.get("bytes",0)==selected.get("exe",{}).get("size",-1) and value.get("sha256","")==str(selected.get("exe",{}).get("digest","")).trim_prefix("sha256:") and value.get("schema",-1)==Hearth20Identity.SCHEMA_VERSION and value.get("protocol",-1)==Hearth20Identity.NETWORK_PROTOCOL
func set_channel(value: String) -> void:
	if busy or install_requested or value not in ["beta","steam-test"]:return
	startup_watch=false;_dismiss_startup_update()
	channel=value;release={};manifest={};verified=false;stage="idle";_notify("Update channel changed. Check for updates to see its releases.")
func _notify(text: String) -> void:message=text;changed.emit()
func _fail(text: String) -> void:
	busy=false;stage="idle";request.download_file="";_notify(text)
func check() -> void:
	if busy or install_requested:return
	busy=true;verified=false;release={};manifest={};stage="check";request.download_file="";request.body_size_limit=4*1024*1024;request.timeout=30.;_notify("Checking GitHub · "+("Public releases and Steam tests…" if channel=="steam-test" else "Public releases…"))
	if request.request(API,["Accept: application/vnd.github+json","User-Agent: Hearth20-Beta"])!=OK:_fail("GitHub could not be reached. Try again when you are online.")
func download() -> void:
	if busy or install_requested or release.is_empty():return
	busy=true;stage="metadata";request.download_file="";request.body_size_limit=65536;request.timeout=30.;_notify("Checking the release information…")
	if request.request(release.metadata.browser_download_url,["User-Agent: Hearth20-Beta"])!=OK:_fail("The release information could not be downloaded.")
func _received(result: int,code: int,_headers: PackedStringArray,body: PackedByteArray) -> void:
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200:
		_fail("No Hearth20 release is published yet." if stage=="check" and code==404 else "Windows could not save the update. Check free space, folder access and antivirus protection history. Your current game is unchanged." if result==HTTPRequest.RESULT_DOWNLOAD_FILE_WRITE_ERROR else "The update could not be fetched (HTTP %d). Your game is unchanged."%code);return
	if stage=="check":
		var records=JSON.parse_string(body.get_string_from_utf8())
		if not records is Array:_fail("GitHub returned unreadable release information. Try checking again.");return
		release=select_release(records,Hearth20Identity.VERSION,channel);busy=false;stage="idle"
		if release.is_empty():
			var other=select_release(records,Hearth20Identity.VERSION,"steam-test") if channel=="beta" else {}
			_notify("No newer public release. Steam test "+str(other.version)+" is available; select Public releases + Steam test to download it." if not other.is_empty() else "No newer "+("public or Steam test" if channel=="steam-test" else "public")+" release. You are running "+Hearth20Identity.VERSION+".")
		else:_notify("Hearth20 "+str(release.version)+(" · Steam test" if release.channel=="steam-test" else "")+" is available. Download size: %.0f MB."%(float(release.exe.size)/1048576.))
		return
	if stage=="metadata":
		if Hearth20Contracts.sha256(body)!=str(release.metadata.digest).trim_prefix("sha256:"):_fail("Release information failed its GitHub checksum. Nothing was installed.");return
		var parsed=JSON.parse_string(body.get_string_from_utf8())
		if not valid_manifest(parsed,release):_fail("This release belongs to another edition or needs a different campaign/network version. Open the release page for instructions.");return
		manifest=parsed
		var folder=ProjectSettings.globalize_path(Hearth20Identity.UPDATE_ROOT+"/staged");DirAccess.make_dir_recursive_absolute(folder);staged_path=folder.path_join("Hearth20-"+str(release.version)+".exe")
		request.download_file=staged_path+".partial";request.body_size_limit=LIMIT;request.timeout=0.;stage="download";progress=0.
		download_touched=Time.get_ticks_msec();download_seen=0
		_notify("Downloading the verified release. You can cancel and keep playing.")
		if request.request(release.exe.browser_download_url,["User-Agent: Hearth20-Beta"])!=OK:_fail("The update download could not start.")
	elif stage=="download":
		var path=staged_path+".partial"
		var downloaded=FileAccess.open(path,FileAccess.READ)
		if downloaded==null or downloaded.get_length()!=int(release.exe.size):_fail("The downloaded file is incomplete. Nothing was installed.");return
		downloaded.close()
		stage="hash";hash_cancelled=false;hashing=Thread.new()
		if hashing.start(func():return FileAccess.get_sha256(path))!=OK:
			hashing=null;_remove_partial();_fail("Could not start verifying the download. Try again.");return
		_notify("Checking the complete download against GitHub’s SHA-256 checksum…")
func _process(delta: float) -> void:
	tick+=delta
	if tick<.15:return
	tick=0.
	if busy and stage=="download":
		var received=request.get_downloaded_bytes()
		var now=Time.get_ticks_msec()
		if received>download_seen:download_seen=received;download_touched=now
		elif now-download_touched>=DOWNLOAD_IDLE_MSEC:
			request.cancel_request();_remove_partial();_fail("The download stopped transferring data. You can retry when the connection is ready.");return
		progress=100.*float(received)/maxf(1.,float(release.exe.size));changed.emit()
	if hashing!=null and not hashing.is_alive():
		var digest=hashing.wait_to_finish();hashing=null
		if hash_cancelled:
			_remove_partial();_fail("Download cancelled. Your current portable is unchanged.");return
		if digest!=manifest.get("sha256",""):_fail("The download checksum did not match GitHub. Nothing was installed.");return
		if DirAccess.rename_absolute(staged_path+".partial",staged_path)!=OK:_fail("The verified update could not be staged. Check free disk space.");return
		verified=true;busy=false;stage="ready";progress=100.;_notify("Verified and ready. Leave multiplayer, then restart to update. Your previous EXE is retained as a backup.")
func can_cancel_download() -> bool:
	return busy and not install_requested and stage in ["metadata","download","hash"] and not (stage=="hash" and hash_cancelled)
func _remove_partial() -> void:
	if not staged_path.is_empty() and FileAccess.file_exists(staged_path+".partial"):DirAccess.remove_absolute(staged_path+".partial")
func cancel() -> void:
	if install_requested:return
	var cancelled_download=can_cancel_download()
	if hashing!=null:
		if not hash_cancelled:
			hash_cancelled=true
			_notify("Cancelling verification…")
		return
	if request!=null:request.cancel_request()
	if stage=="download":_remove_partial()
	busy=false;stage="ready" if verified else "idle"
	if cancelled_download:message="Download cancelled. Your current portable is unchanged."
	changed.emit()
func install() -> void:
	if not verified or busy or install_requested:return
	install_requested=true;changed.emit()
	await _install_verified()
	install_requested=false;changed.emit()
func _install_verified() -> void:
	if not verified:return
	# A previously verified file can be quarantined before Restart is clicked.
	if not FileAccess.file_exists(staged_path):
		verified=false;_notify("The downloaded update is no longer available or has changed. Security software may have blocked or quarantined it. Check its protection history and the official GitHub release. Your current game is unchanged.");return
	if not is_instance_valid(app):app=null
	if OS.has_feature("editor"):_notify("Restart updates are available in the portable edition.");return
	if app!=null and not (app.session.multiplayer.multiplayer_peer is OfflineMultiplayerPeer):_notify("Leave the multiplayer session before restarting for an update.");return
	if app!=null and is_instance_valid(app.beyond_sheet):
		if not await app.beyond_sheet.release_for_shutdown():_notify("Return your browser to its own window before restarting to update.");return
	if not is_instance_valid(app):app=null
	var active_campaign=app.campaign if app!=null and app.session.local_role=="dm" else {}
	var snapshot=active_campaign.duplicate(true)
	var path_to_verify=staged_path
	var expected_hash=str(manifest.get("sha256",""))
	_notify("Rechecking the update and backing up the current table…")
	install_worker=Thread.new()
	if install_worker.start(func():return _prepare_install(path_to_verify,expected_hash,snapshot))!=OK:
		install_worker=null;_notify("Could not start checking the staged update. Try again.");return
	while install_worker.is_alive():await get_tree().process_frame
	var preparation=install_worker.wait_to_finish();install_worker=null
	if not preparation is Dictionary or not preparation.get("ok",false):
		if preparation is Dictionary and preparation.get("file_changed",false):verified=false
		_notify(str(preparation.get("error","Could not verify the staged update.")) if preparation is Dictionary else "Could not verify the staged update.");return
	if is_instance_valid(app):
		if not app.session.multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
			_notify("Leave the multiplayer session before restarting for an update.");return
		if not active_campaign.is_empty() and (not is_same(active_campaign,app.campaign) or app.campaign.get("revision")!=snapshot.get("revision")):
			_notify("The table changed during the backup. Try restarting again when the table is ready.");return
	var folder=ProjectSettings.globalize_path(Hearth20Identity.UPDATE_ROOT)
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:_notify("The update folder could not be prepared. Check that it is writable.");return
	var helper=folder.path_join("Hearth20UpdateHost.exe");var data=FileAccess.get_file_as_bytes("res://hearth20/updater/Hearth20UpdateHost.exe");var file=FileAccess.open(helper,FileAccess.WRITE)
	if file==null:_notify("Windows could not prepare the restart helper. Check folder access and antivirus protection history. Your current game is unchanged.");return
	file.store_buffer(data);file.flush();var helper_error=file.get_error();file.close()
	if helper_error!=OK:_notify("The update helper could not be written. Check free space and folder access.");return
	if not FileAccess.file_exists(helper) or FileAccess.get_sha256(helper)!=Hearth20Contracts.sha256(data):_notify("The restart helper was blocked, removed or changed. Check antivirus protection history. Your current game is unchanged.");return
	var plan={"edition":Hearth20Identity.EDITION,"version":release.version,"target":OS.get_executable_path(),"staged":staged_path,"sha256":manifest.sha256,"pid":OS.get_process_id()}
	var path=folder.path_join("install-plan.json")
	if not _write_json(path,plan):_notify("The update plan could not be written. Check free space and folder access, then try again.");return
	for suffix in [".ready",".confirmed",".result"]:
		if DirAccess.dir_exists_absolute(path+suffix) or (FileAccess.file_exists(path+suffix) and DirAccess.remove_absolute(path+suffix)!=OK):_notify("The previous update markers could not be cleared. Check folder access, then try again.");return
	var helper_pid := OS.create_process(helper,[path])
	if helper_pid<0:_notify("Windows could not start the restart helper. Check antivirus protection history for a blocked Hearth20UpdateHost.exe. Your game is unchanged.");return
	busy=true;stage="install";_notify("Preparing your replacement portable and backup. Hearth20 will restart when ready…")
	var deadline=Time.get_ticks_msec()+60000
	while is_inside_tree() and not FileAccess.file_exists(path+".ready") and not FileAccess.file_exists(path+".result") and OS.is_process_running(helper_pid) and Time.get_ticks_msec()<deadline:
		await get_tree().create_timer(.15).timeout
	if not is_inside_tree():return
	var result=JSON.parse_string(FileAccess.get_file_as_string(path+".result")) if FileAccess.file_exists(path+".result") else null
	if result is Dictionary and not result.get("ok",false):
		_fail(str(result.get("message","The replacement could not be prepared.")).strip_edges().left(240))
	elif FileAccess.file_exists(path+".ready") and OS.is_process_running(helper_pid):
		get_tree().quit()
	else:
		_fail("The replacement could not be prepared. Check free space, folder access and antivirus protection history for the update or restart helper.")
static func _prepare_install(path: String,digest: String,snapshot: Dictionary) -> Dictionary:
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=digest:
		return {"ok":false,"file_changed":true,"error":"The downloaded update is no longer available or has changed. Check antivirus protection history or download it again."}
	if not snapshot.is_empty():
		if not Hearth20Contracts.validate_campaign(snapshot,false).ok:
			return {"ok":false,"error":"The current table could not be backed up. The update was not started."}
		var prefix=Hearth20Identity.SAVE_ROOT+"/"
		var suffix="."+Hearth20Identity.SAVE_EXTENSION
		var backup=prefix+"before-update-"+str(int(Time.get_unix_time_from_system()))+"-"+Crypto.new().generate_random_bytes(3).hex_encode()+suffix
		if not Hearth20Identity._save_campaign_checked(snapshot,backup).ok:
			return {"ok":false,"error":"A campaign backup could not be written. The update was not started."}
		if not Hearth20Identity._save_campaign_checked(snapshot,prefix+"table"+suffix).ok:
			return {"ok":false,"error":"Your campaign could not be saved. The update was not started."}
	return {"ok":true}
func _exit_tree() -> void:
	cancel()
	for worker in [hashing,install_worker]:
		if worker!=null and worker.is_started():worker.wait_to_finish()
static func _write_json(path: String,value: Dictionary) -> bool:
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify(value));file.flush()
	var error=file.get_error();file.close()
	return error==OK
static func confirm_startup() -> void:
	var args=OS.get_cmdline_user_args();var marker=args.find("--hearth20-update-confirm")
	if marker<0 or marker+1>=args.size():return
	var path=str(args[marker+1]).simplify_path();var root=ProjectSettings.globalize_path(Hearth20Identity.UPDATE_ROOT).simplify_path()
	if path.get_base_dir()!=root or path.get_file()!="install-plan.json":return
	var plan=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not plan is Dictionary or plan.get("edition","")!=Hearth20Identity.EDITION or plan.get("version","")!=Hearth20Identity.VERSION or str(plan.get("target","")).replace("\\","/")!=OS.get_executable_path().replace("\\","/"):return
	_write_json(path+".confirmed",{"version":Hearth20Identity.VERSION,"pid":OS.get_process_id()})
