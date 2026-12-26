#pragma header
uniform float uHue;
uniform float uSat;

vec3 toHsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1.0e-10)), d / (q.x + 1.0e-10), q.x);
}

vec3 toRgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void main() {
	vec4 px = flixel_texture2D(bitmap, openfl_TextureCoordv);
	if (px.a <= 0.0) {
		gl_FragColor = px;
		return;
	}
	vec3 hsv = toHsv(px.rgb / px.a);
	hsv.x = fract(hsv.x + uHue);
	hsv.y = min(hsv.y * uSat, 1.0);
	gl_FragColor = vec4(toRgb(hsv) * px.a, px.a);
}
