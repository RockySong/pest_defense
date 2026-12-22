shader_type canvas_item;
render_mode unshaded;

uniform float phase : hint_range(0.0, 1.0);

// Keep the rim equally wide on every side, including ultrawide viewports.
void fragment() {
	vec2 edge = min(UV, 1.0 - UV);
	vec2 d = edge * min(SCREEN_PIXEL_SIZE.x, SCREEN_PIXEL_SIZE.y) / SCREEN_PIXEL_SIZE;
	float border = min(d.x, d.y);
	float pulse = smoothstep(0.0, 0.13, phase) * (1.0 - smoothstep(0.18, 1.0, phase));
	float spread = 0.035 + 0.14 * phase;
	float halo = exp(-border / spread);
	float rim = exp(-border * 195.0);
	// Paired glints travel out of the corners and meet at each edge midpoint.
	vec2 sweep = (edge - 0.56 * (1.0 - pow(1.0 - phase, 2.0))) * 9.0;
	vec2 glints = exp(-sweep * sweep - d.yx * 36.0);
	float shine = glints.x + glints.y;
	vec3 amber = mix(vec3(1.0, 0.48, 0.045), vec3(1.0, 0.82, 0.29), halo);
	vec3 tint = mix(amber, vec3(1.0, 1.0, 0.86), min(1.0, rim + shine));
	float alpha = pulse * (0.68 * halo + 0.54 * rim + 0.59 * shine);
	COLOR = vec4(tint, min(1.0, alpha) * (1.0 - smoothstep(0.14, 0.25, border)));
}
