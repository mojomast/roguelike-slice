class_name TrackArt
extends RefCounted
## Background loading for track textures. Chunks request their file as they
## stream in (well ahead of the screen) and pick it up once it's ready; when
## the last chunk holding a texture is freed, Godot drops it from memory.

## Load synchronously instead (tools and tests).
static var synchronous := false

## Paths whose threaded load this run started and has not collected yet. A
## threaded request holds a token that only load_threaded_get() releases, so a
## request still pending when the scene is freed leaks at exit.
static var _pending: Dictionary = {}

## Textures the last drain() collected, kept until fetch() takes them so a
## teardown does not throw away loads that already finished. Empty while
## playing (drain only runs when a track is torn down).
static var _collected: Dictionary = {}


static func exists(path: String) -> bool:
	return path != "" and ResourceLoader.exists(path)


static func request(path: String) -> void:
	if synchronous or _collected.has(path) or not exists(path) or ResourceLoader.has_cached(path):
		return
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path, "Texture2D")
		_pending[path] = true


## Paths requested in the background and not collected by drain() yet.
static func pending_count() -> int:
	return _pending.size()


## Collects every pending threaded load (blocking until each finishes; call
## only at teardown) and forgets it, so nothing is left pending at exit. The
## finished textures wait for a final fetch().
static func drain() -> void:
	_collected.clear()
	for path: String in _pending.keys():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var res: Resource = ResourceLoader.load_threaded_get(path)
			if res != null:
				_collected[path] = res
	_pending.clear()


## The texture if it has finished loading, else null (and the load is
## started if nobody asked yet).
static func fetch(path: String) -> Texture2D:
	if _collected.has(path):
		var done: Texture2D = _collected[path]
		_collected.erase(path)
		return done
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
