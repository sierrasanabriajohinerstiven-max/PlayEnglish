class_name NightDarkness
extends CanvasLayer
## Oscuridad de los mapas nocturnos: casi todo queda negro y solo se ve lo que alumba el farol
## de la moto (un resplandor corto alrededor y un haz hacia adelante). Va entre el mundo y el HUD.

const DARKNESS := 0.88        ## Opacidad de la oscuridad lejos de la luz (1 = negro total).
const GLOW_RADIUS := 46.0     ## Pequeño destello solo en el farol (px de pantalla).
const BEAM_LENGTH := 980.0    ## Largo del haz del farol.
const LAMP_OFFSET := Vector2(78.0, -52.0)   ## Dónde está el farol, en coordenadas del chasis.
const BEAM_WIDTH := 0.46      ## Apertura del haz (radianes, medio ángulo).

const SHADER := """
shader_type canvas_item;
uniform vec2 moto_px = vec2(640.0, 360.0);
uniform vec2 beam_dir = vec2(1.0, 0.0);
uniform float darkness = 0.93;
uniform float px_scale = 1.0;
uniform float glow_radius = 150.0;
uniform float beam_length = 520.0;
uniform float beam_width = 0.34;
void fragment() {
	vec2 p = (FRAGCOORD.xy - moto_px) / px_scale;
	float d = length(p);
	float glow = (1.0 - smoothstep(glow_radius * 0.2, glow_radius, d)) * 0.8;
	float along = dot(p, beam_dir);
	float ang = abs(atan(dot(p, vec2(-beam_dir.y, beam_dir.x)), max(along, 0.001)));
	float beam = (1.0 - smoothstep(0.0, beam_length, along)) * (1.0 - smoothstep(beam_width * 0.4, beam_width, ang)) * step(0.0, along);
	float light = clamp(glow + beam * 0.92, 0.0, 1.0);
	COLOR = vec4(0.01, 0.015, 0.05, darkness * (1.0 - light));
}
"""

var moto: Motorcycle
var _rect: ColorRect
var _mat: ShaderMaterial
var _dir: float = 1.0


func _ready() -> void:
	layer = 20
	var sh := Shader.new()
	sh.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_mat.set_shader_parameter("darkness", DARKNESS)
	_mat.set_shader_parameter("glow_radius", GLOW_RADIUS)
	_mat.set_shader_parameter("beam_length", BEAM_LENGTH)
	_mat.set_shader_parameter("beam_width", BEAM_WIDTH)
	_rect = ColorRect.new()
	_rect.material = _mat
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.full_rect(_rect)
	add_child(_rect)


func _process(_delta: float) -> void:
	if moto == null or moto.chassis == null:
		return
	var vp := get_viewport()
	var lamp := moto.chassis.global_transform * LAMP_OFFSET
	var screen := vp.get_canvas_transform() * lamp
	var win := vp.get_window()
	var ratio := Vector2(win.size) / vp.get_visible_rect().size if win != null else Vector2.ONE
	var power := moto.data.light_power if moto.data != null else 1.0
	_mat.set_shader_parameter("beam_length", BEAM_LENGTH * power)
	_mat.set_shader_parameter("beam_width", BEAM_WIDTH * (0.8 + 0.2 * power))
	_mat.set_shader_parameter("glow_radius", GLOW_RADIUS * power)
	_mat.set_shader_parameter("px_scale", ratio.x)
	_mat.set_shader_parameter("moto_px", screen * ratio)
	_mat.set_shader_parameter("beam_dir", Vector2.RIGHT.rotated(moto.chassis.global_rotation))
