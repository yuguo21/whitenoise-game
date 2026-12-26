extends Node
## 应用更名 Symbio 后，桌面端沿用旧版「白夜行」目录里的用户数据（设置、人设、聊天记录、收藏、已下载音频与模型）
## 只在桌面平台运行；移动端 user:// 跟着包名走，不受应用显示名影响

const LEGACY_APP_NAME := "白夜行"


func _ready() -> void:
	if OS.has_feature("mobile") or OS.has_feature("web"):
		return
	var new_dir := OS.get_user_data_dir()
	if new_dir.get_file() == LEGACY_APP_NAME:
		return
	var old_dir := new_dir.get_base_dir().path_join(LEGACY_APP_NAME)
	if old_dir == new_dir or not DirAccess.dir_exists_absolute(old_dir):
		return
	if not DirAccess.dir_exists_absolute(new_dir):
		DirAccess.make_dir_recursive_absolute(new_dir)
	_merge_move(old_dir, new_dir)


func _merge_move(old_dir: String, new_dir: String) -> void:
	var d := DirAccess.open(old_dir)
	if d == null:
		return
	d.include_hidden = true
	d.include_navigational = false
	for f in d.get_files():
		var src := old_dir.path_join(f)
		var dst := new_dir.path_join(f)
		if not FileAccess.file_exists(dst):
			DirAccess.rename_absolute(src, dst)
	for sub in d.get_directories():
		var src_dir := old_dir.path_join(sub)
		var dst_dir := new_dir.path_join(sub)
		if not DirAccess.dir_exists_absolute(dst_dir):
			DirAccess.rename_absolute(src_dir, dst_dir)
		else:
			_merge_move(src_dir, dst_dir)