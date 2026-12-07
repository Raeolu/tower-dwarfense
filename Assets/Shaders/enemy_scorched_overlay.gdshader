shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// Per-instance parameters so every enemy can share a single ShaderMaterial.
instance uniform float damage_ratio : hint_range(0.0, 1.0) = 0.0;
instance uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
instance uniform float pattern_seed = 0.0;

// Inspector-tweakable surface look.
uniform vec3 ash_light_color : source_color = vec3(0.45, 0.43, 0.41);
uniform vec3 ash_dark_color : source_color = vec3(0.08, 0.07, 0.07);
uniform vec3 ember_color : source_color = vec3(1.0, 0.30, 0.04);
uniform vec3 ember_hot_color : source_color = vec3(1.0, 0.80, 0.30);
uniform vec3 hit_flash_color : source_color = vec3(1.0, 0.68, 0.35);

uniform float crack_scale : hint_range(1.0, 12.0) = 4.2;
uniform float crack_width : hint_range(0.005, 0.12) = 0.038;
uniform float crack_jaggedness : hint_range(0.0, 0.5) = 0.22;
uniform float ash_dust_strength : hint_range(0.0, 0.85) = 0.38;
uniform float ash_roughness : hint_range(0.0, 1.0) = 0.95;
uniform float ember_strength : hint_range(0.0, 8.0) = 2.0;
uniform float flicker_speed : hint_range(0.0, 12.0) = 3.5;
uniform float low_hp_rim_strength : hint_range(0.0, 3.0) = 0.45;
uniform float hit_flash_strength : hint_range(0.0, 6.0) = 1.5;

varying vec3 local_pos;


void vertex() {
	local_pos = VERTEX;
}


vec3 hash33(vec3 p) {
	p = vec3(
		dot(p, vec3(127.1, 311.7, 74.7)),
		dot(p, vec3(269.5, 183.3, 246.1)),
		dot(p, vec3(113.5, 271.9, 124.6))
	);
	// Keep cell centers away from cell boundaries to avoid degenerate distances.
	return mix(vec3(0.08), vec3(0.92), fract(sin(p) * 43758.5453123));
}


float hash31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453123);
}


float edge_hash(vec3 a, vec3 b) {
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	return fract(sin(dot(lo, vec3(19.19, 47.37, 83.11)) + dot(hi, vec3(131.7, 211.3, 59.9))) * 43758.5453123);
}


float value_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, u.x);
	float nx10 = mix(n010, n110, u.x);
	float nx01 = mix(n001, n101, u.x);
	float nx11 = mix(n011, n111, u.x);

	return mix(mix(nx00, nx10, u.y), mix(nx01, nx11, u.y), u.z);
}


// Returns vec3(min_edge_dist, edge_maturity, cell_id) using 2-pass 3D Voronoi.
// Closed edges (eid > open_ratio) are skipped in pass 2 so open cracks stay continuous.
vec3 voronoi_cracks(vec3 p, float open_ratio) {
	vec3 ip = floor(p);
	vec3 fp = fract(p);

	vec3 min_cell = vec3(0.0);
	vec3 min_r = vec3(0.0);
	float min_dist2 = 8.0;

	for (int k = -1; k <= 1; k++) {
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec3 g = vec3(float(i), float(j), float(k));
				vec3 cell = ip + g;
				vec3 o = hash33(cell);
				vec3 r = g + o - fp;
				float d2 = dot(r, r);
				if (d2 < min_dist2) {
					min_dist2 = d2;
					min_cell = cell;
					min_r = r;
				}
			}
		}
	}

	float min_edge_dist = 8.0;
	float edge_maturity = 0.0;

	for (int k = -1; k <= 1; k++) {
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec3 g = vec3(float(i), float(j), float(k));
				vec3 cell = ip + g;
				float eid = edge_hash(min_cell, cell);
				if (eid > open_ratio) {
					continue;
				}

				vec3 o = hash33(cell);
				vec3 r = g + o - fp;
				vec3 diff = r - min_r;
				float diff_len2 = dot(diff, diff);
				if (diff_len2 > 0.0001) {
					float d = dot(0.5 * (min_r + r), diff * inversesqrt(diff_len2));
					if (d < min_edge_dist) {
						min_edge_dist = d;
						edge_maturity = clamp((open_ratio - eid) / 0.25, 0.3, 1.0);
					}
				}
			}
		}
	}

	return vec3(min_edge_dist, edge_maturity, hash31(min_cell));
}


void fragment() {
	float dmg = clamp(damage_ratio, 0.0, 1.0);
	float flash = clamp(hit_flash, 0.0, 1.0);

	if (dmg <= 0.001 && flash <= 0.001) {
		discard;
	}

	float visual_dmg = pow(dmg, 0.72);
	vec3 seed_offset = vec3(pattern_seed * 1.37, pattern_seed * 2.13, pattern_seed * 0.79);
	vec3 base_p = local_pos * crack_scale + seed_offset;

	// Organic 3D domain warp so Voronoi borders read as jagged fractures.
	vec3 warp = vec3(
		value_noise3(base_p * 2.3 + vec3(3.1, 7.4, 1.9)) - 0.5,
		value_noise3(base_p * 2.3 + vec3(11.7, 2.3, 5.8)) - 0.5,
		value_noise3(base_p * 2.3 + vec3(6.2, 13.1, 9.4)) - 0.5
	) * crack_jaggedness;
	vec3 warped_p = base_p + warp;

	// Primary fracture network: opens progressively from the first hit onward.
	float open_ratio = mix(0.22, 0.96, visual_dmg) * step(0.001, dmg);
	vec3 primary = voronoi_cracks(warped_p, open_ratio);
	float p_dist = primary.x;
	float p_maturity = primary.y;
	float cell_id = primary.z;

	float p_aa = max(fwidth(p_dist), 0.005);
	float p_w = crack_width * (0.75 + 0.45 * visual_dmg);
	float p_core = (1.0 - smoothstep(p_w * 0.45, p_w + p_aa, p_dist)) * p_maturity;
	float p_lip = (1.0 - smoothstep(p_w * 1.1, p_w * 2.4 + p_aa * 1.5, p_dist)) * p_maturity;

	// Secondary finer hairline shatter cracks above 30% damage.
	float s_core = 0.0;
	float s_lip = 0.0;
	if (dmg > 0.30) {
		float sub_open = smoothstep(0.30, 1.0, dmg) * 0.78;
		vec3 secondary = voronoi_cracks(warped_p * 2.0 + vec3(19.7, 31.3, 13.9), sub_open);
		float s_dist = secondary.x;
		float s_maturity = secondary.y;
		float s_aa = max(fwidth(s_dist), 0.005);
		float s_w = crack_width * 0.75;
		s_core = (1.0 - smoothstep(s_w * 0.40, s_w + s_aa, s_dist)) * s_maturity;
		s_lip = (1.0 - smoothstep(s_w * 1.0, s_w * 2.2 + s_aa * 1.5, s_dist)) * s_maturity;
	}

	float crack_core = clamp(max(p_core, s_core * 0.85), 0.0, 1.0);
	float char_lip = clamp(max(p_lip, s_lip * 0.85), 0.0, 1.0);

	// Subtle, even matte weathered ash dusting across plates.
	float dust_alpha = visual_dmg * ash_dust_strength * (0.65 + 0.35 * cell_id) * step(0.001, dmg);

	// Faint critical-HP rim highlight so near-death enemies still read from afar.
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.0);
	float low_hp = smoothstep(0.65, 1.0, dmg);
	float rim_glow = fresnel * low_hp * low_hp_rim_strength;

	float flicker = 0.86 + 0.14 * sin(TIME * flicker_speed + pattern_seed * 6.283 + cell_id * 9.0);
	vec3 ember_tint = mix(ember_color, ember_hot_color, clamp(crack_core * 0.75 + low_hp * 0.35, 0.0, 1.0));

	vec3 emission_total = ember_tint * crack_core * ember_strength * (0.55 + 0.65 * visual_dmg) * flicker;
	emission_total += ember_color * rim_glow * flicker;
	emission_total += hit_flash_color * flash * hit_flash_strength;

	vec3 surface_albedo = mix(ash_light_color, ash_dark_color, char_lip * 0.92);
	surface_albedo = mix(surface_albedo, hit_flash_color, flash * 0.50);

	float overlay_alpha = clamp(max(dust_alpha, max(char_lip * 0.92, max(crack_core * 0.96, max(rim_glow * 0.35, flash * 0.60)))), 0.0, 0.96);

	if (overlay_alpha <= 0.002) {
		discard;
	}

	ALBEDO = surface_albedo;
	ROUGHNESS = ash_roughness;
	SPECULAR = 0.08;
	EMISSION = emission_total;
	ALPHA = overlay_alpha;
}
