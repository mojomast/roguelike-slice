class_name TrackArt
extends RefCounted
## Background loading for track textures. Chunks request their file as they
## stream in (well ahead of the screen) and pick it up once it's ready; when
## the last chunk holding a texture is freed, Godot drops it from memory.

## Load synchronously instead (tools and tests).
static var synchronous := false


static func exists(path: String) -> bool:
	return path != "" and ResourceLoader.exists(path)


static func request(path: String) -> void:
	if synchronous or not exists(path) or ResourceLoader.has_cached(path):
		return
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path, "Texture2D")


## The texture if it has finished loading, else null (and the load is
## started if nobody asked yet).
static func fetch(path: String) -> Texture2D:
	if not exists(path):
		return null
	if synchronous or ResourceLoader.has_cached(path):
		return load(path) as Texture2D
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_LOADED:
			return ResourceLoader.load_threaded_get(path) as Texture2D
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			request(path)
	return null
