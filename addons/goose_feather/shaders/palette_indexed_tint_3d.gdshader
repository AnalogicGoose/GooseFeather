shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D source_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D palette_tex : source_color, filter_nearest, repeat_disable;
uniform int palette_size : hint_range(1, 128) = 16;
uniform float color_tolerance : hint_range(0.0, 0.25) = 0.01;

// Active color indices (up to 32) and how many entries are populated
uniform int active_count : hint_range(0, 32) = 0;
uniform int active_indices[32];

// Runtime tinting
uniform vec4 tint_color : source_color = vec4(1.0, 0.2, 0.2, 1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.85;

// Editor preview highlight mode
uniform bool highlight_mode = false;
uniform vec4 highlight_color : source_color = vec4(1.0, 0.9, 0.1, 1.0);


bool is_index_active(int idx) {
	for (int j = 0; j < active_count; j++) {
		if (active_indices[j] == idx) {
			return true;
		}
	}
	return false;
}

void fragment() {
	vec4 tex_color = texture(source_tex, UV);
	vec3 final_rgb = tex_color.rgb;

	if (tex_color.a > 0.001 && palette_size > 0) {
		for (int i = 0; i < palette_size; i++) {
			float u = (float(i) + 0.5) / float(palette_size);
			vec3 pal_col = texture(palette_tex, vec2(u, 0.5)).rgb;

			if (distance(tex_color.rgb, pal_col) <= color_tolerance) {
				if (is_index_active(i)) {
					if (highlight_mode) {
						float pulse = 0.55 + 0.45 * sin(TIME * 8.0);
						final_rgb = mix(tex_color.rgb, highlight_color.rgb, pulse);
					} else {
						float lum = dot(tex_color.rgb, vec3(0.299, 0.587, 0.114));
						float shade = clamp(mix(0.35, 1.35, lum), 0.15, 1.6);
						vec3 tinted = tint_color.rgb * shade;
						final_rgb = mix(tex_color.rgb, tinted, tint_strength);
					}
				}
				break;
			}
		}
	}

	ALBEDO = final_rgb;
	ALPHA = tex_color.a;
	ALPHA_SCISSOR_THRESHOLD = 0.01;
}
