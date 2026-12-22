shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float power = 0.0;

void vertex() {
	float radius = length(MODEL_MATRIX[0].xyz);
	// Face the camera even as the ant rolls. Keep depth testing against scenery.
	MODELVIEW_MATRIX = mat4(vec4(radius, 0., 0., 0.), vec4(0., radius, 0., 0.),
		vec4(0., 0., radius, 0.), MODELVIEW_MATRIX[3]);
	VERTEX.xy *= 6.0;
	VERTEX.z += 1.16;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float haze = exp(-7.5 * dot(p, p));
	float glint = exp(-3.5 * p.x*p.x - 850.0 * p.y*p.y);
	float falloff = 1.0 - smoothstep(0.72, 1.0, length(p));
	ALBEDO = tint.rgb * 1.7 + vec3(0.65 * glint);
	ALPHA = power * falloff * (0.39 * haze + 0.58 * glint);
}
