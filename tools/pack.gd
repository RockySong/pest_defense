extends SceneTree
# Builds a portable pack using the installed official Windows engine.
# Imports must already exist. The executable and the pack share a basename.
func _initialize():
	var out=ProjectSettings.globalize_path("res://build/")
	DirAccess.make_dir_recursive_absolute(out)
	var file=FileAccess.open(out+".gdignore",FileAccess.WRITE)
	file.close()
	var pck=PCKPacker.new()
	var err=pck.pck_start(out+"Swarmfall.pck")
	if err!=OK:
		push_error(error_string(err))
		quit(1)
		return
	var include=["project.godot","main.tscn",".godot/global_script_class_cache.cfg",".godot/uid_cache.bin"]
	for folder in ["src","sound","art","tests",".godot/imported"]:
		for path in DirAccess.get_files_at("res://"+folder):
			if not path.ends_with(".md5"):
				include.append(folder+"/"+path)
	for path in include:
		err=pck.add_file("res://"+path,"res://"+path)
		if err!=OK:
			push_error(path+": "+error_string(err))
			quit(1)
			return
	err=pck.flush()
	if err!=OK:
		push_error(error_string(err))
		quit(1)
		return
	var exe=OS.get_executable_path().replace("_console.exe",".exe")
	err=DirAccess.copy_absolute(exe,out+"Swarmfall.exe")
	if err!=OK:
		push_error(error_string(err))
		quit(1)
		return
	file=FileAccess.open(out+"GODOT_LICENSES.txt",FileAccess.WRITE)
	file.store_line(Engine.get_license_text())
	for part in Engine.get_copyright_info():
		file.store_line("\n"+part.name)
		for entry in part.parts:
			for holder in entry.copyright: file.store_line("Copyright "+holder)
			file.store_line("License: "+entry.license)
	var texts=Engine.get_license_info()
	for id in texts: file.store_line("\n"+id+"\n"+texts[id])
	file.close()
	print("Packed ",include.size()," files in ",out)
	quit()
