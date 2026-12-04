// swarm.gdshader - every swarmling of the endless run, drawn in one batch
// (swarm.gd). The art is the small slime's own sheet (art/enemy/slime.png,
// 48 px cells); nothing is drawn here that is not on it.
//
// ONE MULTIMESH, NO NODES. Each instance is a swarmling: its transform holds
// where it stands now, and the rest of what it needs rides in its colour and
// custom data, written by swarm.gd at its own step (20 a second):
//
//   CUSTOM.xy  where it stood one step ago, less where it stands now - the
//              walk is drawn between the two by `blend`, set every frame,
//              so 20 steps a second look like every frame
//   CUSTOM.z   which way it faces (0 right, 1 left, 2 down, 3 up) plus its
//              own phase, 0-1, so a crowd does not hop in step
//   CUSTOM.w   the element's hue, 0-1 (Element.hue_for() / 360) - or, for a
//              marbled one, its second and third cuts (below)
//   COLOR.r    how white it flashes, 0-1, when hit
//   COLOR.g    0 alive; above 0, how far through dying (0-1]
//   COLOR.b    0 for one land; MARBLED (0.184.0), 1 + which lands (a bit
//              each, swarm.gd's LANDS order) x 16 + the first cut, and
//              CUSTOM.w is -(1 + the second cut x 16 + the third). A cut is
//              where the next land's share starts, in sixteenths. Whole
//              numbers under 2,049: the web build keeps these as halves.
//   COLOR.a    0 for a cell nobody holds - it draws nothing
//
// swarm.gd keeps the facing, so one standing still keeps the way it last
// went.
//
// THE RECOLOUR is element_recolour.gdshader's: the hue replaced, shading kept,
// greys left alone. Copied rather than shared because a canvas shader cannot
// include another's fragment() - keep the two in step.
//
// MARBLED: a slime holding more than one land is drawn in swirls of each
// land's hue (land_hues, set by swarm.gd), each the size of its share - the
// colours mock-up the owner chose. Smooth noise on the art's own pixels, so
// each pixel is one land, drifting slowly; NOISE_Q is where the noise's
// values fall in sixteenths (measured), so a land's share of the noise is
// its share of the body.
shader_type canvas_item;

uniform float blend : hint_range(0.0, 1.0) = 1.0;
// Sheet size in px, and where each facing's rows start (walk; death is a row
// below it). Right, left, down, up - the order swarm.gd's ROWS uses.
uniform vec2 sheet = vec2(432.0, 1824.0);
uniform vec4 walk_rows = vec4(1152.0, 1344.0, 1536.0, 1728.0);
uniform float cell = 48.0;
uniform float walk_frames = 9.0;
// Frames a second: the Field's small slime walks at 5 (its smallwalk rows).
// At 9 the crowd squashed and stretched twice as fast as any slime, which
// read as wobbling.
uniform float walk_speed = 5.0;
uniform float death_frames = 5.0;
// A little brighter than drawn: the crypt is dark, and a crowd of small
// slimes in it read as a shadow.
uniform float brightness = 1.35;
// MARBLED: each land's hue, in swarm.gd's LANDS order.
uniform float land_hues[7];
// Swirls this many of the art's pixels across, and how far they sway.
const float NOISE_CELL = 2.3333;
const float SWAY = 0.6;
const float NOISE_Q[17] = {0.0, 0.1652, 0.2346, 0.2894, 0.3370, 0.3806, 0.4216, 0.4612,
	0.5001, 0.5390, 0.5784, 0.6196, 0.6633, 0.7109, 0.7654, 0.8347, 1.0};

varying vec2 v_cell;      // the cell's top left corner on the sheet, px
varying float v_flash;
varying float v_hue;
varying float v_alpha;
varying float v_mix;      // COLOR.b: 0 for one land
varying float v_seed;     // its phase, so no two marble alike

vec3 rgb_to_hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float smooth_noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = q - i;
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x);
	float b = mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x);
	return mix(a, b, f.y);
}

// The hue of the land at this pixel of the art, for a marbled slime.
float marble_hue(vec2 pixel, float mix_code, float cut_code, float seed, float time) {
	int code = int(round(mix_code)) - 1;
	int lands = code >> 4;
	int rest = int(round(-cut_code)) - 1;
	int cuts[3] = int[3](code & 15, rest >> 4, rest & 15);
	int count = 0;
	for (int k = 0; k < 7; k++) {
		count += (lands >> k) & 1;
	}
	vec2 q = (pixel + 0.5) / NOISE_CELL + vec2(SWAY * sin(time * 0.7), SWAY * cos(time * 0.5))
		+ vec2(seed * 61.0, seed * 37.0);
	float n = smooth_noise(q);
	int region = 0;
	for (int c = 0; c < 3; c++) {
		if (c < count - 1 && n >= NOISE_Q[cuts[c]]) {
			region = c + 1;
		}
	}
	int seen = 0;
	float hue = land_hues[0];
	for (int k = 0; k < 7; k++) {
		if (((lands >> k) & 1) == 1) {
			if (seen == region) {
				hue = land_hues[k];
			}
			seen += 1;
		}
	}
	return hue;
}

void vertex() {
	// Drawn between the last step and this one.
	VERTEX += INSTANCE_CUSTOM.xy * (1.0 - blend);
	float facing = floor(INSTANCE_CUSTOM.z);
	float phase = fract(INSTANCE_CUSTOM.z);
	float row = facing < 0.5 ? walk_rows.x : (facing < 1.5 ? walk_rows.y : (facing < 2.5 ? walk_rows.z : walk_rows.w));
	float frame;
	float dying = COLOR.g;
	if (dying > 0.0) {
		row += cell;
		frame = min(death_frames - 1.0, floor(dying * death_frames));
	} else {
		frame = mod(floor(TIME * walk_speed + phase * walk_frames), walk_frames);
	}
	v_cell = vec2(frame * cell, row);
	v_flash = COLOR.r;
	v_hue = INSTANCE_CUSTOM.w;
	v_alpha = COLOR.a;
	v_mix = COLOR.b;
	v_seed = phase;
}

void fragment() {
	vec2 at = (v_cell + UV * cell) / sheet;
	vec4 src = texture(TEXTURE, at);
	vec3 rgb = src.rgb;
	if (src.a > 0.004) {
		vec3 hsv = rgb_to_hsv(src.rgb);
		if (hsv.y >= 0.08) {
			float hue = v_hue;
			if (v_mix > 0.5) {
				hue = marble_hue(floor(UV * cell), v_mix, v_hue, v_seed, TIME);
			}
			rgb = hsv_to_rgb(vec3(hue, hsv.y, hsv.z));
		}
	}
	rgb = mix(rgb * brightness, vec3(1.0), v_flash);
	COLOR = vec4(rgb, src.a * v_alpha);
}
