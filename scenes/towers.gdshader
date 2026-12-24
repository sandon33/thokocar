shader_type spatial;
varying vec3 pos;
varying vec3 facing;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	facing = MODEL_MATRIX[0].xyz * NORMAL.x + MODEL_MATRIX[2].xyz * NORMAL.z;
}

void fragment() {
	float block = hash(floor(MODEL_MATRIX[3].xz));
	vec2 uv = vec2(abs(facing.z) > 0.5 ? pos.x : pos.z, pos.y) * vec2(.65+block*.38, .38+block*.19);
	vec2 pane = abs(fract(uv) - 0.5);
	bool offices = MODEL_MATRIX[3].x > 52.0;
	bool brick = MODEL_MATRIX[3].x < -52.0;
	float glass = step(pane.x, offices ? .45 : .35) * step(pane.y, offices ? .42 : .28);
	float floor_light = hash(vec2(floor(uv.y),block));
	float lit = step(.92-.31*floor_light,hash(floor(uv)+block));
	vec3 wall = mix(vec3(.07,.09,.14),vec3(.25,.23,.22),block);
	if (brick) {
		vec2 masonry = uv * vec2(3.0, 9.0);
		masonry.x += .5 * mod(floor(masonry.y),2.0);
		wall = vec3(.26,.104,.065) * (.6 + .5*hash(floor(masonry)));
	}
	wall *= 1.0 - 0.42*step(.455,pane.x);
	wall += vec3(.08)*step(.445,pane.y);
	float mullion = 1.0 - .75*(1.0-step(.025,pane.x));
	glass *= mullion;
	ALBEDO = mix(wall,vec3(.035,.065,.12),glass);
	EMISSION = glass * mix(vec3(.04,.07,.11) * (0.65+0.65*floor_light),vec3(1.6,.79,.26),lit);
	ROUGHNESS = mix(.84,.25,glass);
}
