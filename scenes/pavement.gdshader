shader_type spatial;
varying vec2 ground;
uniform vec2 bounds;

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
	// Follow the outer driving lanes.
	vec2 outer = abs(ground) - bounds + vec2(14.0);
	float lane = smoothstep(-0.3, 0.1, max(outer.x, outer.y));
	vec3 base = mix(vec3(0.125,0.14,0.175),vec3(0.11,0.125,0.15),lane);
	vec2 grit_uv = floor(ground * 84.0);
	vec3 noise = fract(grit_uv.xyx * vec3(.1031,.1030,.0973));
	noise += dot(noise,noise.yzx+33.33);
	float grit = fract((noise.x+noise.y)*noise.z);
	float grain = (grit-.5)*.34*(1.0-smoothstep(.01,.06,length(fwidth(ground))));
	vec2 bend = abs(ground)-bounds+vec2(18.0);
	float arc = length(max(bend,vec2(0.0))) + min(max(bend.x,bend.y),0.0);
	float rubber = 1.0-smoothstep(.055,.13,abs(abs(arc-10.0)-.76));
	float mark = abs(abs(ground.x)-bounds.x+12.0);
	bool stripe = mark < .08 || abs(mark-.84)<.07 || (mark < .84 && fract(ground.y*.6)<.08);
	if (stripe && abs(ground.y)<bounds.y-17.0) {
		base = vec3(.98,.48,.023);
	}
	ALBEDO = base * (1.0 + grain + checker * .045 - .52 * seam - .32 * rubber);
	ROUGHNESS = .72 + grain*.55 - .14 * rubber;
}
