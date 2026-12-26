shader_type canvas_item;

// 4-band discrete palette swap shader for SleepSplice customer dream auras.
// Spatial pixels remain razor-sharp flat blocks (no blur or soft spatial gradients);
// palette colors smoothly interpolate over 1.5s via transition_progress.

uniform vec4 col_dark : source_color = vec4(0.0431, 0.0627, 0.1255, 1.0);
uniform vec4 col_mid : source_color = vec4(0.1059, 0.1569, 0.2706, 1.0);
uniform vec4 col_light : source_color = vec4(0.2431, 0.3608, 0.4627, 1.0);
uniform vec4 col_glow : source_color = vec4(0.8784, 0.6235, 0.2431, 1.0);

uniform vec4 target_dark : source_color = vec4(0.0431, 0.0627, 0.1255, 1.0);
uniform vec4 target_mid : source_color = vec4(0.1059, 0.1569, 0.2706, 1.0);
uniform vec4 target_light : source_color = vec4(0.2431, 0.3608, 0.4627, 1.0);
uniform vec4 target_glow : source_color = vec4(0.8784, 0.6235, 0.2431, 1.0);

uniform float transition_progress : hint_range(0.0, 1.0) = 1.0;
uniform float saturation_boost : hint_range(0.8, 1.4) = 1.12;
uniform float glow_pulse : hint_range(0.92, 1.08) = 1.0;

vec3 boost_saturation(vec3 rgb, float sat) {
	float luma = dot(rgb, vec3(0.299, 0.587, 0.114));
	return clamp(mix(vec3(luma), rgb, sat), 0.0, 1.0);
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	float lum = dot(src.rgb, vec3(0.299, 0.587, 0.114));

	vec4 c_dark = mix(col_dark, target_dark, transition_progress);
	vec4 c_mid = mix(col_mid, target_mid, transition_progress);
	vec4 c_light = mix(col_light, target_light, transition_progress);
	vec4 c_glow = mix(col_glow, target_glow, transition_progress);

	vec3 mapped = c_dark.rgb;
	if (lum > 0.80) {
		mapped = clamp(c_glow.rgb * glow_pulse, 0.0, 1.0);
	} else if (lum > 0.50) {
		mapped = c_light.rgb;
	} else if (lum > 0.20) {
		mapped = c_mid.rgb;
	}

	mapped = boost_saturation(mapped, saturation_boost);
	COLOR = vec4(mapped, src.a * COLOR.a);
}
