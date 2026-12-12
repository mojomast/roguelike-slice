class_name EmitterBlock
extends VfxBlock
## Particle burst or loop. Configured as CPUParticles2D, then converted to
## GPUParticles2D when the renderer profile allows it. One-shots replay with
## restart() (emit_particle() and sub-emitters do nothing on Compatibility).
## Particles live in world space so they stay behind moving sources.

const KNOWN_PARAMS: Array[String] = ["amount", "lifetime", "speed", "spread", "angle", "gravity",
	"scale", "shrink", "colors", "texture", "blend", "explosiveness", "damping", "continuous",
	"align", "emission_radius", "cpu_only", "size_px", "angular_velocity", "randomness"]

var _particles: Node2D
var _lifetime := 0.5
var _continuous := false
var _stopped_at := -1.0


func _build() -> void:
	var cpu := CPUParticles2D.new()
	_lifetime = float(p("lifetime", 0.5))
	_continuous = bool(p("continuous", false))
	cpu.amount = maxi(1, int(p("amount", 16)))
	cpu.lifetime = _lifetime
	cpu.one_shot = not _continuous
	cpu.explosiveness = float(p("explosiveness", 0.0 if _continuous else 1.0))
	cpu.randomness = float(p("randomness", 0.3))
	cpu.local_coords = false
	cpu.emitting = false
	cpu.direction = Vector2.RIGHT.rotated(deg_to_rad(float(p("angle", 0.0))))
	cpu.spread = float(p("spread", 180.0))
	var speed: Array = p("speed", [80.0, 240.0])
	cpu.initial_velocity_min = float(speed[0])
	cpu.initial_velocity_max = float(speed[1])
	var damping: Array = p("damping", [0.0, 0.0])
	cpu.damping_min = float(damping[0])
	cpu.damping_max = float(damping[1])
	cpu.gravity = p("gravity", Vector2.ZERO)
	var size_px := float(p("size_px", 16.0))
	var scale_range: Array = p("scale", [0.6, 1.0])
	var tex := def.texture if def.texture else VfxTextures.get_texture(String(p("texture", "soft")))
	var tex_size := maxf(tex.get_width(), tex.get_height())
	cpu.scale_amount_min = float(scale_range[0]) * size_px / tex_size
	cpu.scale_amount_max = float(scale_range[1]) * size_px / tex_size
	var shrink := String(p("shrink", "shrink"))
	if shrink != "none":
		var curve := Curve.new()
		if shrink == "grow":
			curve.add_point(Vector2(0, 0.4))
			curve.add_point(Vector2(1, 1.0))
		else:
			curve.add_point(Vector2(0, 1.0))
			curve.add_point(Vector2(1, 0.0))
		cpu.scale_amount_curve = curve
	cpu.particle_flag_align_y = bool(p("align", false))
	var av: Array = p("angular_velocity", [0.0, 0.0])
	cpu.angular_velocity_min = float(av[0])
	cpu.angular_velocity_max = float(av[1])
	var radius := float(p("emission_radius", 0.0))
	if radius > 0.0:
		cpu.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		cpu.emission_sphere_radius = radius
	var colors: Array = p("colors", [Color(2, 2, 2, 1), Color(1, 0.4, 0.1, 0)])
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array()
	grad.colors = PackedColorArray()
	for i in colors.size():
		var c := VfxBlock.color_param(colors[i], Color.WHITE)
		if c.r > 1.0 or c.g > 1.0 or c.b > 1.0:
			c = Color(c.r * profile.overbright / 1.8, c.g * profile.overbright / 1.8, c.b * profile.overbright / 1.8, c.a)
		grad.add_point(float(i) / maxf(1.0, colors.size() - 1), c)
	cpu.color_ramp = grad
	cpu.texture = tex
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX if String(p("blend", "add")) == "mix" \
		else CanvasItemMaterial.BLEND_MODE_ADD
	if def.material:
		cpu.material = def.material
	else:
		cpu.material = mat
	if profile.gpu_particles and not profile.compat and not bool(p("cpu_only", false)):
		var gpu := GPUParticles2D.new()
		gpu.convert_from_particles(cpu)
		gpu.local_coords = false
		gpu.emitting = false
		gpu.amount_ratio = profile.amount_ratio
		gpu.texture = tex
		gpu.material = cpu.material
		gpu.visibility_rect = Rect2(-2000, -2000, 4000, 4000)
		cpu.free()
		_particles = gpu
	else:
		_particles = cpu
	add_child(_particles)


func _start() -> void:
	modulate = tint()
	_stopped_at = -1.0
	if _particles is GPUParticles2D:
		var g: GPUParticles2D = _particles
		g.restart()
		g.emitting = true
	else:
		var c: CPUParticles2D = _particles
		c.restart()
		c.emitting = true


func _stop() -> void:
	_particles.set("emitting", false)
	_stopped_at = elapsed


func _reset() -> void:
	_particles.set("emitting", false)


func _finished() -> bool:
	if _continuous:
		return _stopped_at >= 0.0 and elapsed - _stopped_at > _lifetime
	return elapsed >= _lifetime * 1.25


func particle_node() -> Node2D:
	return _particles
