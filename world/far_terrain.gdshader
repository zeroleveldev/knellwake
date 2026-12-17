shader_type spatial;
// The whole island at low detail. Cut away wherever real chunks stand.
render_mode specular_disabled;
uniform vec2 eye;
uniform float cut = 250.0;
varying vec2 at;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}
void fragment() {
	if (distance(at, eye) < cut) { discard; }
	ALBEDO = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	ROUGHNESS = 1.0;
}
