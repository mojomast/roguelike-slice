class_name RenderDeviceProbe
extends RefCounted
## Asks "is a RenderingDevice available?" without a static reference to
## RenderingServer.get_rendering_device(). The Web export templates are built
## without RenderingDevice, so that static call (and the RenderingDevice,
## RDShaderFile and Texture2DRD classes) do not exist there and any script that
## names them fails to compile. Going through has_method()/call() keeps every
## caller compilable on all platforms; the compute-only code in
## gpu_field_compute.gd is loaded by path only after this returns true.


static func has_device() -> bool:
	if not RenderingServer.has_method("get_rendering_device"):
		return false
	return RenderingServer.call("get_rendering_device") != null
