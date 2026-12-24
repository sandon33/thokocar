shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.2,0.84,1.0,1.0);
void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0),2.5);
	float band = smoothstep(0.94,1.0,cos(UV.y*100.0));
	ALBEDO = tint.rgb * (1.25+fresnel);
	ALPHA = 0.035 + fresnel*0.95 + band*0.085;
}
