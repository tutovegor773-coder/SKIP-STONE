shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D lattice : filter_linear, repeat_enable;
uniform vec3 ground_color : source_color;
uniform vec3 grain_color : source_color;
uniform vec3 vein_color : source_color;
uniform float bands;
uniform float phase;
uniform float rough;
uniform float glow;
uniform bool iridescent;
uniform bool agate;
uniform bool metal;
instance uniform float reveal = -1.0;
varying vec3 rest_position;

void vertex() {
	rest_position = VERTEX;
}

float noise_at(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 uv = cell.xy + vec2(37.0, 17.0) * cell.z + f.xy + 0.5;
	vec2 values = texture(lattice, uv * (1.0 / 256.0)).rg;
	return mix(values.x, values.y, f.z);
}

void fragment() {
	vec3 p = rest_position + vec3(phase);
	float slope = 0.32 * sin(phase * 2.6);
	vec3 rock = p + vec3(0.0, p.x * slope, p.x * 0.24);
	float strata = noise_at(rock * 3.8);
	float turbulence = noise_at(rock * 9.7 + strata * 1.74);
	float grains = noise_at(rock * 42.0);
	float detail_fade = 1.0 - smoothstep(0.003, 0.015, length(fwidth(p)));
	float dust = mix(0.5, noise_at(rock * 163.0), detail_fade);
	float mica = mix(0.5, noise_at(rock * 332.0), detail_fade);
	float phase_shift = 2.7 * strata + turbulence + 0.26 * grains + 0.095 * dust;
	float lines = sin((rock.y + rock.z * 0.31) * 6.28 * bands + phase_shift);
	if (agate) {
		float radial = length(rest_position.xz + vec2(0.12, -0.07)) + 0.08 * turbulence;
		lines = sin(6.283 * bands * radial * 1.5 + phase_shift);
	}
	float flakes = smoothstep(0.74, 0.89, (mica + dust) * 0.5);
	float ridge = 1.0 - smoothstep(0.015, 0.13 + fwidth(lines), abs(lines));
	float veins = ridge * smoothstep(0.19, 0.69, turbulence);
	float pattern = mix(strata, turbulence, 0.42) + (grains - 0.5) * 0.51 + (dust - 0.5) * 0.64 + (mica - 0.5) * 0.46;
	pattern += smoothstep(3.0, 9.0, bands) * lines * 0.18;
	vec3 albedo = mix(ground_color, grain_color, smoothstep(0.12, 0.87, pattern));
	albedo = mix(albedo, vein_color, clamp(veins * 0.86 + flakes * 0.87, 0.0, 1.0));
	// Surface gradients from model-locked feldspar grains follow the rotating mesh.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 rx = cross(dy, NORMAL);
	vec3 ry = cross(NORMAL, dx);
	float det = dot(dx, rx);
	float height = (0.32 * grains + 0.48 * dust + 0.2 * mica - 0.16 * ridge) * (0.0004 + 0.0024 * rough);
	float radius = length(MODEL_MATRIX[0].xyz);
	vec3 perturb = dFdx(height) * rx + dFdy(height) * ry;
	NORMAL = normalize(NORMAL - perturb * (radius * sign(det) / max(abs(det), 1e-10)));
	float rim = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 3.0);
	ALBEDO = albedo;
	SPECULAR = 0.43 + 0.12 * (1.0 - rough);
	ROUGHNESS = clamp(rough + (dust - 0.5) * 0.22 - 0.15 * veins, 0.08, 0.89);
	METALLIC = metal ? 0.88 : 0.05 + flakes * 0.31;
	EMISSION = vein_color * glow * (veins + rim * 0.75 + flakes) * (0.82 + 0.18 * sin(TIME * 1.35 + phase));
	if (iridescent) {
		vec3 spectral = 0.5 + 0.5*cos(vec3(0,2,4) + 13.0*strata + 11.0*rim + 5.0*turbulence);
		EMISSION += spectral * smoothstep(0.54,0.72,grains) * (0.32 + rim);
	}
	if (metal) EMISSION += grain_color * (0.12 + 0.38 * rim);
	EMISSION += vec3(1.2,1.52,1.88)*(1.0-smoothstep(0.0,0.12,abs(rest_position.x+rest_position.z*0.26-reveal)));
}
