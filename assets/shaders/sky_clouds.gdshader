shader_type sky;
// Gradient sky with drifting clouds from one tiling noise texture. The clouds are a flat layer projected
// onto the dome (cheap), but they read as thick: the noise is read a second time a little toward the sun,
// and the difference between the two reads lights the sunward edges and darkens the thick middles.
// Four texture reads per sky pixel at most; the gradient and sun need none.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec3 top_color : source_color = vec3(0.3, 0.55, 0.88);
uniform vec3 horizon_color : source_color = vec3(0.74, 0.85, 0.93);
uniform vec3 ground_color : source_color = vec3(0.4, 0.43, 0.46);
uniform vec3 cloud_lit : source_color = vec3(1.0);
uniform vec3 cloud_dark : source_color = vec3(0.55, 0.6, 0.68);
uniform vec3 sun_color : source_color = vec3(1.0, 0.96, 0.85);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);   // unit vector toward the sun (or the moon at night)
uniform float sun_glow = 1.0;                  // 0 hides the disc, 1 full
uniform float coverage = 0.3;                  // 0 clear .. 1 solid overcast
uniform vec2 wind = vec2(0.004, 0.0015);       // noise units per second
uniform float scale = 0.3;

void sky() {
	vec3 dir = EYEDIR;
	float h = dir.y;
	vec3 col;
	if (h >= 0.0) {
		col = mix(horizon_color, top_color, pow(h, 0.55));
	} else {
		col = mix(horizon_color, ground_color, clamp(-h * 3.0, 0.0, 1.0));
	}
	if (h > 0.0) {
		// Project the dome onto a flat layer; the 0.2 keeps the horizon from stretching to infinity.
		vec2 uv = dir.xz / (h + 0.2) * scale + wind * TIME;
		float big = texture(noise, uv).r;
		float fine = texture(noise, uv * 3.3 + 0.41).r;
		float d = big * 0.8 + fine * 0.2;
		float lo = mix(0.78, 0.22, coverage);
		float dens = smoothstep(lo, lo + 0.3, d);
		if (dens > 0.001) {
			vec2 toward_sun = normalize(sun_dir.xz + vec2(0.0001)) * 0.035;
			float d2 = texture(noise, uv + toward_sun).r * 0.8 + fine * 0.2;
			// Less cloud toward the sun means a thin lit edge; more means shadowed thickness.
			float lit = clamp(0.55 + (d - d2) * 5.0, 0.0, 1.0);
			vec3 c = mix(cloud_dark, cloud_lit, lit);
			c = mix(c, cloud_dark, clamp(dens * dens * coverage * 0.5, 0.0, 0.5));
			float fade = smoothstep(0.0, 0.22, h);   // clouds melt into the haze at the horizon
			col = mix(col, mix(horizon_color, c, 0.92), dens * fade);
		}
	}
	// The sun (or moon): a small bright disc with a soft glow, dimmed by cloud cover.
	float s = max(dot(dir, normalize(sun_dir)), 0.0);
	float disc = smoothstep(0.9988, 0.9994, s) + pow(s, 64.0) * 0.18;
	col += sun_color * disc * sun_glow * (1.0 - coverage * 0.85);
	COLOR = col;
}
