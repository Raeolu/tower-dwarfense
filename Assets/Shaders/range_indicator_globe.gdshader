shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;

uniform vec4 indicator_color : source_color = vec4(0.25, 0.75, 1.0, 1.0);
uniform float fill_alpha : hint_range(0.0, 1.0) = 0.07;
uniform float rim_alpha : hint_range(0.0, 1.0) = 0.40;
uniform float rim_power : hint_range(0.5, 8.0) = 2.4;
uniform float intersection_alpha : hint_range(0.0, 1.0) = 0.65;
uniform float intersection_width : hint_range(0.05, 5.0) = 0.6;
uniform float grid_alpha : hint_range(0.0, 1.0) = 0.14;
uniform float grid_lines : hint_range(4.0, 48.0) = 12.0;

varying vec3 local_dir;

void vertex() {
	local_dir = normalize(VERTEX);
}

void fragment() {
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(clamp(1.0 - ndotv, 0.0, 1.0), rim_power);

	float line_count = round(grid_lines);
	float lat_wave = abs(sin(asin(clamp(local_dir.y, -1.0, 1.0)) * line_count));
	float lon_wave = abs(sin(atan(local_dir.z, local_dir.x) * line_count));

	float lat_fw = max(fwidth(lat_wave), 0.01);
	float lon_fw = max(fwidth(lon_wave), 0.01);
	float lat_line = 1.0 - smoothstep(0.0, lat_fw * 1.5, lat_wave);
	float lon_line = 1.0 - smoothstep(0.0, lon_fw * 1.5, lon_wave);
	float pole_fade = smoothstep(0.02, 0.15, 1.0 - abs(local_dir.y));
	float grid = max(lat_line, lon_line * pole_fade);

	float intersection = 0.0;
	float raw_depth = texture(depth_texture, SCREEN_UV).x;
	if (raw_depth > 0.0001 && raw_depth < 0.9999) {
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
		vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		if (abs(view_pos.w) > 0.0001) {
			view_pos.xyz /= view_pos.w;
			float depth_diff = (-view_pos.z) - (-VERTEX.z);
			if (depth_diff >= 0.0) {
				intersection = 1.0 - smoothstep(0.0, intersection_width, depth_diff);
			}
		}
	}

	float alpha = (fill_alpha + fresnel * rim_alpha + grid * grid_alpha + intersection * intersection_alpha) * indicator_color.a;
	ALBEDO = indicator_color.rgb;
	ALPHA = clamp(alpha, 0.0, 0.85);
}
