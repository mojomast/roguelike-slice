@tool
extends EditorExportPlugin
## Shrinks the web export, and a desktop export whose features include
## pages_pack. The release Windows and Linux presets omit that feature, so
## their hooks return null and the lossless imports stay on disk.

const Policy := preload("res://tools/release/web_shrink/policy.gd")

var _textures: int = 0
var _music: int = 0
var _saved_bytes: int = 0
var _is_web: bool = false
var _ffmpeg_ok: bool = false
var _ffmpeg_checked: bool = false


func _shrinks(features: PackedStringArray) -> bool:
	return features.has("web") or features.has("pages_pack")


func _get_name() -> String:
	return "WebShrink"


func _get_customization_configuration_hash() -> int:
	return hash("web-shrink-v1|%s|%d|%d" % [Policy.LOSSY_QUALITY, Policy.MIN_TEXTURE_EDGE, Policy.MUSIC_BITRATE_K])


func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	_is_web = _shrinks(features)
	_textures = 0
	_music = 0
	_saved_bytes = 0
	if _is_web:
		# The saver drops the WebP payload unless this is set before create_from_image.
		PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
		print("WebShrink: web export, lossy q=%.2f edge>=%d, music %dk" % [Policy.LOSSY_QUALITY, Policy.MIN_TEXTURE_EDGE, Policy.MUSIC_BITRATE_K])


func _export_end() -> void:
	if not _is_web:
		return
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(false)
	print("WebShrink: lossy textures=%d (~%d KiB saved vs ctex), music=%d" % [_textures, int(_saved_bytes / 1024.0), _music])
	if _textures == 0:
		push_error("WebShrink encoded no textures; the web pck was not shrunk")
	if _music == 0:
		push_error("WebShrink re-encoded no music")


func _begin_customize_resources(_platform: EditorExportPlatform, features: PackedStringArray) -> bool:
	return _shrinks(features)


func _export_file(path: String, _type: String, features: PackedStringArray) -> void:
	if _shrinks(features) and Policy.is_review_art(path):
		skip()


func _customize_resource(resource: Resource, path: String) -> Resource:
	if resource is AudioStreamOggVorbis and Policy.music_needs_reencode(path, _file_size(path)):
		return _reencode_music(resource as AudioStreamOggVorbis, path)
	if resource is CompressedTexture2D and path != "" and not Policy.is_crisp_art(path) and not Policy.is_review_art(path):
		return _lossy_texture(resource as CompressedTexture2D, path)
	return null


func _lossy_texture(texture: CompressedTexture2D, path: String) -> Resource:
	var image := texture.get_image()
	if image == null or image.is_empty():
		return null
	image = image.duplicate()
	if image.is_compressed():
		image.decompress()
	if not Policy.texture_is_candidate(path, image.get_width(), image.get_height()):
		return null
	var fmt := image.get_format()
	if fmt != Image.FORMAT_RGB8 and fmt != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var webp := image.save_webp_to_buffer(true, Policy.LOSSY_QUALITY)
	var lossless := _imported_byte_size(path)
	if not Policy.lossy_is_smaller(webp.size(), lossless):
		return null
	var portable := PortableCompressedTexture2D.new()
	portable.keep_compressed_buffer = true
	var as_normal := path.get_file().to_lower().ends_with("_n.png")
	portable.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, as_normal, Policy.LOSSY_QUALITY)
	_textures += 1
	if lossless > webp.size():
		_saved_bytes += lossless - webp.size()
	return portable


func _reencode_music(stream: AudioStreamOggVorbis, path: String) -> Resource:
	if not _ffmpeg_ready():
		push_error("WebShrink ffmpeg is missing; %s stays at full bitrate" % path)
		return null
	var src := ProjectSettings.globalize_path(path)
	var dir := ProjectSettings.globalize_path("user://web_shrink")
	DirAccess.make_dir_recursive_absolute(dir)
	var dst := dir.path_join(path.get_file().get_basename() + "-web.ogg")
	var args := PackedStringArray([
		"-y", "-hide_banner", "-loglevel", "error",
		"-i", src,
		"-map_metadata", "0",
		"-c:a", "libvorbis",
		"-b:a", "%dk" % Policy.MUSIC_BITRATE_K,
		dst,
	])
	var output: Array = []
	var code := OS.execute("ffmpeg", args, output, true)
	if code != 0 or not FileAccess.file_exists(dst):
		push_error("WebShrink ffmpeg failed (%d) for %s" % [code, path])
		return null
	var fresh := AudioStreamOggVorbis.load_from_file(dst)
	if fresh == null:
		push_error("WebShrink could not read re-encoded %s" % path)
		return null
	fresh.loop = stream.loop
	fresh.loop_offset = stream.loop_offset
	fresh.bpm = stream.bpm
	fresh.beat_count = stream.beat_count
	fresh.bar_beats = stream.bar_beats
	fresh.tags = stream.tags
	_music += 1
	return fresh


func _ffmpeg_ready() -> bool:
	if _ffmpeg_checked:
		return _ffmpeg_ok
	_ffmpeg_checked = true
	var output: Array = []
	_ffmpeg_ok = OS.execute("ffmpeg", PackedStringArray(["-version"]), output, true) == 0
	return _ffmpeg_ok


func _file_size(path: String) -> int:
	var abs_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_path):
		return 0
	var handle := FileAccess.open(abs_path, FileAccess.READ)
	if handle == null:
		return 0
	var length := int(handle.get_length())
	handle.close()
	return length


func _imported_byte_size(path: String) -> int:
	var cfg := ConfigFile.new()
	if cfg.load(path + ".import") != OK:
		return 0
	var dest: Variant = cfg.get_value("deps", "dest_files", PackedStringArray())
	var rel := ""
	if dest is PackedStringArray:
		var files: PackedStringArray = dest
		if files.size() > 0:
			rel = String(files[0])
	elif dest is Array and (dest as Array).size() > 0:
		rel = str((dest as Array)[0])
	if rel == "":
		return 0
	return _file_size(rel)
