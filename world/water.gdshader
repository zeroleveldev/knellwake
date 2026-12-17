shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec4 deep : source_color = vec4(0.07, 0.16, 0.19, 1.0);
uniform vec4 shallow : source_color = vec4(0.24, 0.42, 0.42, 1.0);
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = world.xz;
	float a = sin(p.x * 0.55 + TIME * 0.9) + sin(p.y * 0.71 - TIME * 0.8) + sin((p.x + p.y) * 0.33 + TIME * 0.6);
	float b = cos(p.x * 0.62 - TIME * 0.7) + cos(p.y * 0.49 + TIME * 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(a * 0.035, 1.0, b * 0.035)), 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep.rgb, shallow.rgb, fres + a * 0.03);
	ROUGHNESS = 0.18;
	ALPHA = mix(0.78, 0.95, fres);
}
