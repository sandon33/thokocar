shader_type spatial;
varying vec3 local;
void vertex() {
	local = VERTEX;
}
void fragment() {
	float y = local.y + 1.75;
	float x = local.x;
	float seam = abs(fract(x / 4.0) - 0.5);
	if (y > 1.05) {
		vec2 wire = vec2(x+y,x-y)*4.5;
		vec2 line = abs(fract(wire)-0.5);
		float dist = min(line.x,line.y);
		if (seam > 0.014 && y < 3.41 && dist > 0.042) {
			discard;
		}
		ALBEDO = vec3(.075,.095,.115);
	} else {
		vec3 stripe = mix(vec3(.012),vec3(.98,.42,.012),step(.5,fract((x-y*.72)*1.35)));
		ALBEDO = y > .18 && y < .95 && seam < .47 ? stripe : vec3(.44,.43,.4);
	}
	ROUGHNESS = .66;
}
