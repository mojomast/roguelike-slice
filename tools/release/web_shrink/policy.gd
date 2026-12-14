extends RefCounted
## Decisions for the web export and for desktop exports tagged pages_pack.
## Release desktop presets do not set that feature, so they never apply these.
##
## The web pck is dominated by lossless backdrops (track, sky, boss layers).
## Those are re-saved as lossy WebP. Sprites, HUD, strips and anything under
## MIN_TEXTURE_EDGE stay lossless so UI and pixel-scale art stay crisp.
## Review sheets are editor contact sheets; SkinDef does not resolve them as
## keys and skips directories whose names start with "_".
## Music under assets/music at or above MUSIC_MIN_BYTES is re-encoded for the
## web pck only. Short stingers and assets/audio sound effects stay as authored.


const MIN_TEXTURE_EDGE: int = 1024
const LOSSY_QUALITY: float = 0.8
## Replace a texture only when lossy_bytes / lossless_bytes is strictly under 17/20.
## Flat images can get larger as lossy WebP than as lossless .ctex.
const LOSSY_RATIO_NUM: int = 17
const LOSSY_RATIO_DEN: int = 20
const MUSIC_DIR: String = "res://assets/music/"
const MUSIC_MIN_BYTES: int = 200 * 1024
const MUSIC_BITRATE_K: int = 96


static func texture_is_candidate(path: String, width: int, height: int) -> bool:
	if is_review_art(path) or is_crisp_art(path):
		return false
	return maxi(width, height) >= MIN_TEXTURE_EDGE


static func is_review_art(path: String) -> bool:
	var file := path.get_file().to_lower()
	return file.ends_with("_contact.png") or file.contains("contact_sheet")


static func is_crisp_art(path: String) -> bool:
	var file := path.get_file().to_lower()
	var lower := path.to_lower()
	if file.contains("strip"):
		return true
	return "/ui/" in lower or "/ui_hud/" in lower or file.begins_with("hud_") or "_hud" in file


static func lossy_is_smaller(lossy_bytes: int, lossless_bytes: int) -> bool:
	if lossy_bytes <= 0:
		return false
	if lossless_bytes <= 0:
		return true
	return lossy_bytes * LOSSY_RATIO_DEN < lossless_bytes * LOSSY_RATIO_NUM


static func music_needs_reencode(path: String, byte_size: int) -> bool:
	return byte_size >= MUSIC_MIN_BYTES and path.begins_with(MUSIC_DIR) and path.get_extension().to_lower() == "ogg"
