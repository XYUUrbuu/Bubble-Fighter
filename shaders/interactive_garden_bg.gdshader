shader_type canvas_item;

uniform float u_time = 0.0;
uniform vec2 u_mouse = vec2(0.5, 0.5);
uniform vec2 u_resolution = vec2(1280.0, 800.0);
uniform vec3 u_accent = vec3(0.42, 0.78, 0.56);
uniform vec3 u_secondary = vec3(0.46, 0.76, 0.90);
uniform vec2 u_pulse_pos = vec2(0.5, 0.5);
uniform float u_pulse_progress = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float smooth_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	for (int i = 0; i < 4; i++) {
		v += amp * smooth_noise(p);
		p = p * 2.02 + vec2(1.7, 9.2);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float aspect = u_resolution.x / max(u_resolution.y, 1.0);
	vec2 p = vec2((uv.x - 0.5) * aspect, uv.y - 0.5);
	vec2 m = vec2((u_mouse.x - 0.5) * aspect, u_mouse.y - 0.5);
	float d_mouse = length(p - m);

	// 柔和晴空绘本水彩底色：上方清透天蓝奶油，下方温暖阳光亚麻
	vec2 parallax = (u_mouse - 0.5) * 0.08;
	vec2 q = uv * 2.2 + parallax;
	float n1 = fbm(q + vec2(u_time * 0.045, -u_time * 0.03));
	float n2 = fbm(q * 1.4 - vec2(u_time * 0.04, u_time * 0.05) + n1 * 0.6);

	vec3 sky_top = vec3(0.895, 0.955, 0.978);
	vec3 cream_mid = vec3(0.978, 0.968, 0.932);
	vec3 meadow_bot = vec3(0.935, 0.958, 0.895);
	vec3 col = mix(sky_top, cream_mid, smoothstep(0.0, 0.58, uv.y));
	col = mix(col, meadow_bot, smoothstep(0.55, 1.0, uv.y));

	// 柔和水彩云霞丝带（随当前选中角色或地图主题色自然晕染）
	float ribbon_a = exp(-pow((uv.y - 0.24 + sin(uv.x * 3.6 + u_time * 0.40 + n1 * 1.8) * 0.12) * 3.8, 2.0));
	float ribbon_b = exp(-pow((uv.y - 0.78 + cos(uv.x * 3.2 - u_time * 0.34 + n2 * 1.6) * 0.13) * 3.6, 2.0));
	vec3 pastel_accent = mix(vec3(1.0, 0.985, 0.955), u_accent, 0.38);
	vec3 pastel_sec = mix(vec3(1.0, 0.99, 0.965), u_secondary, 0.32);
	col = mix(col, pastel_accent, clamp(ribbon_a * 0.34 + n2 * 0.09, 0.0, 0.42));
	col = mix(col, pastel_sec, clamp(ribbon_b * 0.30 + n1 * 0.07, 0.0, 0.36));

	// 左上角柔和午后日光斜射光束
	float sun_dist = length((uv - vec2(0.12, 0.06)) * vec2(aspect * 0.72, 1.0));
	float sun_glow = exp(-sun_dist * 2.1);
	float ray = 0.5 + 0.5 * sin((uv.x * 0.95 - uv.y * 0.65) * 14.0 + u_time * 0.25);
	col += vec3(1.0, 0.97, 0.84) * (sun_glow * 0.10 + ray * sun_glow * 0.045);

	// 鼠标柔和暖光追随晕染
	float mouse_glow = exp(-d_mouse * 2.8);
	col = mix(col, mix(vec3(1.0, 0.99, 0.93), u_accent, 0.24), mouse_glow * 0.20);

	// 点击/切换时的柔美水彩花环波纹
	if (u_pulse_progress < 0.999) {
		vec2 pp = vec2((u_pulse_pos.x - 0.5) * aspect, u_pulse_pos.y - 0.5);
		float dp = length(p - pp);
		float radius = u_pulse_progress * 1.35;
		float ring = exp(-pow((dp - radius) * 20.0, 2.0)) * (1.0 - u_pulse_progress);
		col = mix(col, mix(u_accent, vec3(1.0, 0.95, 0.76), 0.45), clamp(ring * 0.45, 0.0, 0.55));
	}

	// 极轻柔的纸感边缘微暖，保持画面通透明亮
	float vig = smoothstep(1.38, 0.35, length(p * vec2(0.82, 1.02)));
	col = mix(col * vec3(0.955, 0.945, 0.92), col, vig);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
