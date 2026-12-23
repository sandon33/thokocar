shader_type spatial;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 cell = ground * 0.25;
	vec2 edge = abs(fract(cell + 0.5) - 0.5);
	vec2 aa = max(fwidth(cell), vec2(0.0001));
	vec2 grid = 1.0 - smoothstep(vec2(0.001), aa + 0.002, edge);
	float seam = max(grid.x, grid.y);
	float checker = mod(floor(cell.x) + floor(cell.y), 2.0);
	// Match Dock Six's 80 x 72 m rectangular outer loop (inner court 52 x 44 m).
	vec2 outer = abs(ground) - vec2(26.0, 22.0);
	float lane = smoothstep(-0.3, 0.1, max(outer.x, outer.y));
	vec3 base = mix(vec3(0.105,0.146,0.205),vec3(0.065,0.098,0.15),lane);
	ALBEDO = base * (1.0 + checker * 0.055 - 0.22 * seam);
	ROUGHNESS = 0.9;
}
