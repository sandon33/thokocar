shader_type sky;
uniform sampler2D panorama : filter_linear_mipmap, repeat_enable;

void sky() {
	// Align the sun in the panorama with the key light over the eastern lane.
	float u = atan(EYEDIR.z, EYEDIR.x) / TAU + 0.54;
	float v = 0.5 - asin(clamp(EYEDIR.y, -1.0, 1.0)) * 1.26 / PI;
	vec3 radiance = texture(panorama, vec2(u, v)).rgb;
	float horizon = smoothstep(0.36, 0.51, v);
	COLOR = min(radiance * mix(vec3(0.12,0.26,0.48),vec3(0.56,0.31,0.25),horizon),vec3(6.0));
}
