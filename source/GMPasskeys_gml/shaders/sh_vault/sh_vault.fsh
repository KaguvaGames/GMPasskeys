// A round vault door, and a robot who needs no password. Everything is worked out here, there are no models or pictures.
#ifdef GL_ES
precision highp float; // phones start with half precision, which ends at 65504
#endif
varying vec2 v_uv;
uniform vec2 u_size;      // of the picture
uniform vec3 u_from;      // camera
uniform vec3 u_at;
uniform float u_zoom;
uniform vec4 u_clock;     // time, eyes open (0 to 1), joy (0 to 1), colour of the lights: 0 asking, 1 right
uniform vec4 u_door;      // the pad glows (0 to 1), how far the light has run (0 to 1), bolts drawn back (0 to 1), how far it is open (0 to 1)
uniform vec4 u_bot;       // hand on the pad (0 to 1), turn of the head, nod, step to the side

const float PI = 3.14159265;
const vec3 MID = vec3(0.62, 1.58, -2.0);      // the middle of the door
const vec3 PAD = vec3(-0.72, 0.0, 0.25);
const vec3 LAMP = vec3(0.62, 2.05, -3.45);    // the light behind the door

float hash1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1.0, 0.0)), f.x), mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec2 turn(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float melt(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return min(a, b) - h * h * k * 0.25;
}

float egg(vec3 p, vec3 r) {
	float k = length(p / r);
	return k * (k - 1.0) / length(p / (r * r));
}

float stick(vec3 p, vec3 a, vec3 b, float r) {
	vec3 q = p - a;
	vec3 w = b - a;
	return length(q - w * clamp(dot(q, w) / dot(w, w), 0.0, 1.0)) - r;
}

float box3(vec3 p, vec3 b, float r) {
	vec3 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}

float drum(vec2 q, float len, float h, float r, float e) {   // a cylinder with round edges: q across, len along
	vec2 d = vec2(length(q) - r, abs(len) - h) + e;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - e;
}

float hoop(vec2 q, float len, float r, float w) { return length(vec2(length(q) - r, len)) - w; }

vec2 near2(vec2 a, vec2 b) { return a.x < b.x ? a : b; }

/// Turns a point into the first of n equal pieces of a circle
vec2 piece(vec2 q, float n) {
	float a = atan(q.y, q.x);
	float w = 2.0 * PI / n;
	a = mod(a + w * 0.5, w) - w * 0.5;
	return vec2(cos(a), sin(a)) * length(q);
}

/// A point in the door's own space: the middle is 0, the front looks to +z
vec3 indoor(vec3 p) {
	vec3 q = p - MID - vec3(1.56, 0.0, 0.10);
	q.xz = turn(q.xz, u_door.w * 1.92);
	q.x += 1.56;
	return q;
}

// what a thing is made of: 1 floor 2 wall 3 steel 4 brass 5 dark steel 6 white shell 7 orange shell 8 face 9 pad 10 gold 11 the room behind
// 12 lamp 13 rubber 14 red velvet 15 lamps around the door 16 gem
vec2 door(vec3 p) {
	vec3 q = indoor(p);
	float d = drum(q.xy, q.z, 0.17, 1.39, 0.03);
	if (d > 0.7) return vec2(d - 0.3, 3.0);
	// grooves and a raised rim
	float r = length(q.xy);
	d = max(d, -(length(vec2(r - 1.16, q.z - 0.17)) - 0.028));
	vec2 o = vec2(d, 3.0);
	o = near2(o, vec2(hoop(q.xy, q.z - 0.16, 1.28, 0.055), 4.0));
	// its back: a ring of brass, a dark plate, and ribs like a star
	o = near2(o, vec2(hoop(q.xy, q.z + 0.17, 1.12, 0.050), 4.0));
	o = near2(o, vec2(drum(q.xy, q.z + 0.17, 0.05, 0.42, 0.02), 5.0));
	o = near2(o, vec2(hoop(q.xy, q.z + 0.215, 0.30, 0.028), 4.0));
	vec2 g = piece(turn(q.xy, 0.39), 8.0);
	o = near2(o, vec2(box3(vec3(g.x - 0.77, g.y, q.z + 0.17), vec3(0.32, 0.055, 0.045), 0.02), 5.0));
	// the plate in the middle
	o = near2(o, vec2(drum(q.xy, q.z - 0.17, 0.07, 0.60, 0.02), 5.0));
	o = near2(o, vec2(hoop(q.xy, q.z - 0.235, 0.60, 0.030), 4.0));
	// eight bolts in their guides
	vec2 e = piece(q.xy, 8.0);
	float back = u_door.z * 0.24;
	o = near2(o, vec2(drum(vec2(e.y, q.z - 0.235), e.x - 0.98 + back, 0.36, 0.066, 0.02), 3.0));
	o = near2(o, vec2(box3(vec3(e.x - 0.94, e.y, q.z - 0.20), vec3(0.085, 0.125, 0.085), 0.02), 5.0));
	// rivets
	e = piece(turn(q.xy, PI / 24.0), 24.0);
	o = near2(o, vec2(egg(vec3(e.x - 1.28, e.y, q.z - 0.21), vec3(0.030)), 4.0));
	// the wheel
	vec2 w = turn(q.xy, u_door.z * 4.2);
	o = near2(o, vec2(drum(w, q.z - 0.34, 0.12, 0.10, 0.03), 4.0));
	o = near2(o, vec2(hoop(w, q.z - 0.40, 0.43, 0.034), 4.0));
	e = piece(w, 5.0);
	o = near2(o, vec2(stick(vec3(e, q.z), vec3(0.05, 0.0, 0.40), vec3(0.52, 0.0, 0.40), 0.022), 4.0));
	o = near2(o, vec2(egg(vec3(e.x - 0.53, e.y, q.z - 0.40), vec3(0.046)), 13.0));
	return o;
}

vec2 robot(vec3 p) {
	vec3 q = p - vec3(-1.36 + u_bot.w, 0.055 * abs(sin(u_clock.x * 9.0)) * u_clock.z, 0.12);
	float d = length(q - vec3(0.0, 0.55, 0.0)) - 0.78;
	if (d > 0.4) return vec2(d, 6.0);
	q.xz = turn(q.xz, -0.62);           // looks to the pad, and a little to us. His front is +z, turned to +x
	q.xz = vec2(q.z, q.x) * vec2(-1.0, 1.0);
	vec3 m = vec3(abs(q.x), q.y, q.z);
	// body
	vec2 o = vec2(melt(egg(q - vec3(0.0, 0.40, 0.0), vec3(0.225, 0.235, 0.20)), box3(q - vec3(0.0, 0.36, 0.0), vec3(0.175, 0.14, 0.155), 0.09), 0.06), 6.0);
	o = near2(o, vec2(hoop(q.xz, q.y - 0.265, 0.185, 0.030), 7.0));
	// a round lamp on the chest
	o = near2(o, vec2(drum(q.xy - vec2(0.0, 0.42), q.z - 0.185, 0.022, 0.062, 0.01), 5.0));
	o = near2(o, vec2(drum(q.xy - vec2(0.0, 0.42), q.z - 0.196, 0.022, 0.042, 0.01), 12.0));
	// legs and feet
	o = near2(o, vec2(stick(m, vec3(0.095, 0.10, 0.0), vec3(0.095, 0.24, 0.0), 0.045), 13.0));
	o = near2(o, vec2(max(egg(m - vec3(0.105, 0.028, 0.035), vec3(0.092, 0.095, 0.14)), -q.y), 7.0));
	// head
	vec3 h = q - vec3(0.0, 0.66, 0.0);
	o = near2(o, vec2(drum(h.xz, h.y - 0.0, 0.05, 0.075, 0.01), 13.0));
	h.xz = turn(h.xz, u_bot.y);
	h.yz = turn(h.yz, u_bot.z);
	h.y -= 0.225;
	o = near2(o, vec2(box3(h, vec3(0.285, 0.205, 0.215), 0.15), 6.0));
	float face = box3(h - vec3(0.0, -0.005, 0.135), vec3(0.235, 0.145, 0.095), 0.085);
	o = near2(o, vec2(face, 8.0));
	vec3 k = vec3(abs(h.x), h.y, h.z);
	o = near2(o, vec2(drum(k.yz, k.x - 0.295, 0.035, 0.085, 0.02), 7.0));
	o = near2(o, vec2(stick(h, vec3(0.0, 0.18, 0.0), vec3(0.0, 0.31, 0.0), 0.012), 5.0));
	o = near2(o, vec2(egg(h - vec3(0.0, 0.335, 0.0), vec3(0.040)), 12.0));
	// arms: his left one hangs, the other goes to the pad
	float joy = u_clock.z;
	vec3 hand = mix(vec3(-0.315, 0.27, 0.06), vec3(-0.40, 0.90, 0.02), joy);
	vec3 elbow = mix(vec3(-0.300, 0.40, -0.02), vec3(-0.37, 0.62, -0.02), joy);
	o = near2(o, vec2(egg(m - vec3(0.225, 0.50, 0.0), vec3(0.062)), 7.0));
	o = near2(o, vec2(min(stick(q, vec3(-0.225, 0.50, 0.0), elbow, 0.030), stick(q, elbow, hand, 0.030)), 13.0));
	o = near2(o, vec2(egg(q - hand, vec3(0.064)), 6.0));
	hand = mix(mix(vec3(0.315, 0.27, 0.06), vec3(0.40, 0.90, 0.02), joy), vec3(0.135, 0.615, 0.565), u_bot.x);
	elbow = mix(mix(vec3(0.300, 0.40, -0.02), vec3(0.37, 0.62, -0.02), joy), vec3(0.285, 0.42, 0.24), u_bot.x);
	o = near2(o, vec2(min(stick(q, vec3(0.225, 0.50, 0.0), elbow, 0.030), stick(q, elbow, hand, 0.030)), 13.0));
	o = near2(o, vec2(egg(q - hand, vec3(0.064)), 6.0));
	return o;
}

vec3 onpad(vec3 p) {        // the pad's own space: its face looks to +y, tilted to the robot
	vec3 q = p - PAD - vec3(0.0, 0.56, 0.0);
	q.xy = turn(q.xy, -0.38);
	return q;
}

vec2 pedestal(vec3 p) {
	vec3 q = p - PAD;
	float d = length(q - vec3(0.0, 0.3, 0.0)) - 0.50;
	if (d > 0.3) return vec2(d, 5.0);
	vec2 o = vec2(drum(q.xz, q.y - 0.03, 0.03, 0.215, 0.012), 5.0);
	o = near2(o, vec2((drum(q.xz, q.y - 0.28, 0.25, 0.085 + 0.05 * smoothstep(0.35, 0.05, q.y) + 0.045 * smoothstep(0.40, 0.56, q.y), 0.01)) * 0.8, 3.0));
	o = near2(o, vec2(hoop(q.xz, q.y - 0.065, 0.165, 0.018), 4.0));
	q = onpad(p);
	o = near2(o, vec2(drum(q.xz, q.y, 0.032, 0.180, 0.014), 5.0));
	o = near2(o, vec2(hoop(q.xz, q.y - 0.030, 0.158, 0.014), 4.0));
	o = near2(o, vec2(drum(q.xz, q.y - 0.024, 0.014, 0.142, 0.004), 9.0));
	return o;
}

vec2 behind(vec3 p) {       // what the door hides
	vec3 q = (p - vec3(MID.x, 0.60, -3.05)) / 1.35;
	float d = length(q - vec3(0.0, 0.45, 0.0)) - 1.25;
	if (d > 0.4) return vec2(d * 1.35, 10.0);
	// coins: a heap with small steps
	float heap = egg(q - vec3(0.0, -0.05, 0.0), vec3(1.15, 0.40, 0.62));
	heap += 0.018 * sin(q.x * 47.0 + 3.0 * sin(q.z * 23.0)) * sin(q.z * 51.0 + 2.0 * sin(q.x * 19.0)) + 0.012 * sin(q.x * 83.0) * sin(q.z * 71.0);
	vec2 o = vec2(heap * 0.6, 10.0);
	// a cup
	vec3 c = q - vec3(-0.06, 0.60, 0.10);
	float r = 0.0;
	float k = length(c.xz);
	r = 0.225 * sqrt(clamp((c.y + 0.23) / 0.46, 0.0, 1.0)) + 0.02;
	float cup = max(abs(k - r) - 0.016, abs(c.y) - 0.23) * 0.5;
	cup = min(cup, stick(c, vec3(0.0, -0.36, 0.0), vec3(0.0, -0.20, 0.0), 0.030));
	cup = min(cup, drum(c.xz, c.y + 0.36, 0.035, 0.13, 0.015));
	cup = min(cup, length(vec2(length(vec2(abs(c.x) - 0.24, c.y - 0.06)) - 0.095, c.z)) - 0.018);
	o = near2(o, vec2(cup, 10.0));
	// gems
	c = q - vec3(0.52, 0.42, 0.24);
	c.xz = turn(c.xz, 0.5);
	o = near2(o, vec2((abs(c.x) + abs(c.y) + abs(c.z) - 0.16) * 0.55, 16.0));
	c = q - vec3(-0.60, 0.37, 0.28);
	c.xy = turn(c.xy, 0.4);
	o = near2(o, vec2((abs(c.x) + abs(c.y) + abs(c.z) - 0.13) * 0.55, 16.5));
	o.x *= 1.35;
	return o;
}

vec2 map(vec3 p) {
	vec2 o = vec2(p.y, 1.0);
	vec2 c = p.xy - MID.xy;
	float r = length(c);
	// the wall with its round hole, and the room behind
	float tunnel = max(r - 1.44, -(p.z + 4.3));
	float wall = max(p.z + 2.0, -tunnel);
	// big blocks with joints
	vec2 b = vec2(p.x + 0.55 * mod(floor(p.y / 0.78), 2.0), p.y);
	b = abs(mod(b, vec2(1.10, 0.78)) - vec2(0.55, 0.39)) - vec2(0.55, 0.39);
	float joint = max(b.x, b.y);
	wall += 0.022 * smoothstep(-0.022, 0.0, joint) * smoothstep(1.90, 1.92, r);
	o = near2(o, vec2(wall, p.z < -2.02 ? 11.0 : 2.0));
	o = near2(o, vec2(max(max(p.y - 0.60, r - 1.46), abs(p.z + 3.26) - 1.18), 11.0));
	// the frame
	if (p.z > -2.36) {
		float ring = max(drum(c, p.z + 2.0, 0.075, 1.90, 0.02), -(r - 1.45));
		o = near2(o, vec2(ring, 5.0));
		o = near2(o, vec2(hoop(c, p.z + 1.93, 1.49, 0.062), 3.0));
		o = near2(o, vec2(hoop(c, p.z + 1.925, 1.86, 0.035), 4.0));
		vec2 e = piece(turn(c, PI / 16.0), 16.0);
		o = near2(o, vec2(egg(vec3(e.x - 1.68, e.y, p.z + 1.925), vec3(0.062, 0.062, 0.040)), 15.0));
		// hinges
		vec3 h = p - MID - vec3(1.60, 0.0, 0.12);
		h.y = abs(h.y) - 0.52;
		o = near2(o, vec2(drum(h.xz, h.y, 0.20, 0.085, 0.02), 3.0));
		o = near2(o, door(p));
		if (u_door.w > 0.0 && r < 1.5) o.x = min(o.x, p.z + 2.40);      // don't jump over what lies behind
	} else if (u_door.w > 0.0) o = near2(o, behind(p));
	o = near2(o, robot(p));
	return near2(o, pedestal(p));
}

/// How far a point on the floor is along the light's way from the pad to the door, and how far beside it
vec2 way_of(vec2 p) {
	vec2 a = PAD.xz + vec2(0.10, -0.20);
	vec2 b = vec2(-0.28, -0.95);
	vec2 c = vec2(MID.x, -0.95);
	vec2 d = vec2(MID.x, -1.95);
	float s1 = length(b - a);
	float s2 = length(c - b);
	float s3 = length(d - c);
	float all = s1 + s2 + s3;
	float t = clamp(dot(p - a, b - a) / (s1 * s1), 0.0, 1.0);
	vec2 o = vec2(length(p - mix(a, b, t)), t * s1);
	t = clamp(dot(p - b, c - b) / (s2 * s2), 0.0, 1.0);
	float e = length(p - mix(b, c, t));
	if (e < o.x) o = vec2(e, s1 + t * s2);
	t = clamp(dot(p - c, d - c) / (s3 * s3), 0.0, 1.0);
	e = length(p - mix(c, d, t));
	if (e < o.x) o = vec2(e, s1 + s2 + t * s3);
	return vec2(o.x, o.y / all);
}

/// How much of the light behind the door gets to this point: through the round hole, past the door
float gold_at(vec3 p) {
	if (u_door.w <= 0.0) return 0.0;
	if (p.z < -2.0) return 1.0;
	vec3 d = p - LAMP;
	float t = (-2.0 - LAMP.z) / d.z;
	vec3 h = LAMP + d * t;
	float o = smoothstep(1.40, 1.12, length(h.xy - MID.xy));
	// the door as a disc: where does the way cross it?
	vec3 a = indoor(LAMP);
	vec3 b = indoor(p);
	float k = a.z / (a.z - b.z);
	if (k > 0.0 && k < 1.0) o *= smoothstep(1.30, 1.50, length(mix(a, b, k).xy));
	return o * smoothstep(0.0, 0.12, u_door.w);
}

vec3 tone() { return mix(vec3(0.10, 0.62, 1.0), vec3(0.18, 1.0, 0.42), u_clock.w); }

vec3 paint(float id, vec3 p, out float light) {
	light = 0.0;
	if (id < 1.5) {
		// polished tiles
		vec2 q = turn(p.xz, 0.0) / 0.62;
		vec2 f = abs(fract(q) - 0.5);
		float e = smoothstep(0.485, 0.496, max(f.x, f.y));
		float v = hash1(floor(q));
		vec3 c = mix(vec3(0.050, 0.062, 0.088), vec3(0.070, 0.085, 0.115), v) * (0.85 + 0.3 * grain(p.xz * 9.0));
		c = mix(c, vec3(0.016), e);
		vec2 w = way_of(p.xz);
		float strip = smoothstep(0.034, 0.026, w.x);
		c = mix(c, vec3(0.06, 0.07, 0.09), smoothstep(0.050, 0.044, w.x));
		light = strip * smoothstep(w.y - 0.004, w.y + 0.004, u_door.y * 1.5) + 0.35 * exp(-w.x * 9.0) * smoothstep(w.y - 0.03, w.y, u_door.y * 1.5) * step(0.001, u_door.y);
		return mix(c, vec3(0.10, 0.12, 0.15), strip * 0.7);
	}
	if (id < 2.5) {
		vec2 q = vec2(p.x + 0.55 * mod(floor(p.y / 0.78), 2.0), p.y) / vec2(1.10, 0.78);
		float v = hash1(floor(q) + 7.0);
		return mix(vec3(0.092, 0.104, 0.150), vec3(0.140, 0.150, 0.200), v) * (0.72 + 0.36 * grain(p.xy * 6.0) + 0.16 * grain(p.xy * 31.0));
	}
	if (id < 3.5) return vec3(0.46, 0.50, 0.56) * (0.93 + 0.09 * grain(vec2(atan(p.y - MID.y, p.x - MID.x) * 3.0, length(p.xy - MID.xy) * 90.0)));
	if (id < 4.5) return vec3(0.80, 0.50, 0.19);
	if (id < 5.5) return vec3(0.105, 0.125, 0.165);
	if (id < 6.5) return vec3(0.80, 0.82, 0.84);
	if (id < 7.5) return vec3(0.92, 0.29, 0.05);
	if (id < 8.5) return vec3(0.012, 0.016, 0.026);
	if (id < 9.5) {
		// the pad with a finger's lines
		vec2 q = onpad(p).xz;
		vec2 c = q + vec2(0.0, 0.0) + 0.006 * vec2(sin(q.y * 60.0), sin(q.x * 45.0));
		float r = length(c * vec2(1.0, 0.80));
		float l = smoothstep(0.35, 0.65, abs(fract(r * 62.0) - 0.5) * 2.0) * smoothstep(0.112, 0.102, r);
		float gap = step(0.5, hash1(vec2(floor(r * 62.0), floor(atan(c.y, c.x) * 2.2 + r * 40.0)))) * 0.75 + 0.25;
		float ring = smoothstep(0.012, 0.004, abs(length(q) - 0.128));
		float sweep = exp(-abs(q.x + 0.12 - 0.24 * fract(u_clock.x * 0.8)) * 45.0) * (1.0 - u_clock.w);
		light = u_door.x * (l * gap * 1.0 + ring * 1.3 + sweep * 0.9 + 0.10);
		return vec3(0.03, 0.05, 0.07);
	}
	if (id < 10.5) return vec3(1.0, 0.60, 0.13);
	if (id < 11.5) {
		float v = grain(vec2(atan(p.y - MID.y, p.x - MID.x) * 7.0, p.z * 5.0));
		return vec3(0.26, 0.105, 0.075) * (0.7 + 0.4 * v);
	}
	if (id < 12.5) { light = 0.9; return vec3(0.1); }
	if (id < 13.5) return vec3(0.050, 0.055, 0.065);
	if (id < 15.5) {
		// sixteen lamps, lit one after the other from below on both sides
		float a = abs(atan(p.x - MID.x, -(p.y - MID.y))) / PI;
		light = 0.10 + 1.5 * smoothstep(a - 0.02, a + 0.04, (u_door.y - 0.62) / 0.36);
		return vec3(0.10, 0.12, 0.14);
	}
	return id > 16.2 ? vec3(0.95, 0.06, 0.10) : vec3(0.08, 0.45, 0.95);
}

/// The room around, for metals
vec3 around(vec3 d) {
	vec3 c = mix(vec3(0.030, 0.036, 0.055), vec3(0.14, 0.18, 0.27), smoothstep(-0.3, 0.8, d.y));
	c += vec3(0.90, 0.95, 1.05) * smoothstep(0.80, 0.93, d.y) * 1.15;                              // the lamp above
	c += vec3(0.55, 0.65, 0.85) * smoothstep(0.86, 0.98, dot(d, normalize(vec3(-0.75, 0.35, 0.55)))) * 0.9;
	c += vec3(1.0, 0.55, 0.22) * smoothstep(0.72, 1.0, dot(d, normalize(vec3(0.85, 0.05, 0.5)))) * 0.55;
	return c;
}

void main() {
	vec2 uv = (v_uv - 0.5) * vec2(u_size.x / u_size.y, -1.0) * 2.0;
	vec3 fw = normalize(u_at - u_from);
	vec3 rt = normalize(cross(fw, vec3(0.0, 1.0, 0.0)));
	vec3 up = cross(rt, fw);
	vec3 rd = normalize(fw * u_zoom + rt * uv.x + up * uv.y);
	vec3 key = vec3(-1.7, 3.6, 2.6);
	// one loop for all: 0 the way to the thing, 1-4 its slope, 5 the shadow of the lamp, 6 how open the place is
	float t = 0.3;
	float job = 0.0;
	float id = 0.0;
	float steps = 0.0;
	float s = 0.03;
	float sh = 1.0;
	float ao = 0.0;
	float far = 0.0;
	vec3 hit = vec3(0.0);
	vec3 n = vec3(0.0);
	vec3 way = vec3(0.0);
	vec3 start = vec3(0.0);
	vec3 p = u_from + rd * t;
	for (int i = 0; i < 180; i++) {
		vec2 d = map(p);
		if (job < 0.5) {
			if (d.x < 0.0006 * (1.0 + t) || (steps > 118.0 && d.x < 0.02)) {
				hit = p;
				id = d.y;
				job = 1.0;
				p = hit + vec3(1.0, -1.0, -1.0) * 0.0012;
			} else {
				t += d.x;
				steps += 1.0;
				if (t > 16.0 || steps > 130.0) break;
				p = u_from + rd * t;
			}
		} else if (job < 4.5) {
			vec3 e = job < 1.5 ? vec3(1.0, -1.0, -1.0) : (job < 2.5 ? vec3(-1.0, -1.0, 1.0) : (job < 3.5 ? vec3(-1.0, 1.0, -1.0) : vec3(1.0)));
			n += e * d.x;
			job += 1.0;
			e = job < 2.5 ? vec3(-1.0, -1.0, 1.0) : (job < 3.5 ? vec3(-1.0, 1.0, -1.0) : vec3(1.0));
			p = hit + e * 0.0012;
			if (job > 4.5) {
				n = normalize(n);
				start = hit + n * 0.012;
				way = key - start;
				far = length(way);
				way /= far;
				p = start + way * s;
				steps = 0.0;
			}
		} else if (job < 5.5) {
			sh = min(sh, clamp(0.5 + 0.5 * 13.0 * d.x / s, 0.0, 1.0));
			s += clamp(d.x, 0.022, 0.5);
			steps += 1.0;
			if (s > far || sh < 0.01 || steps > 32.0) {
				job = 6.0;
				steps = 0.0;
				s = 0.035;
				p = hit + n * s;
			} else p = start + way * s;
		} else {
			ao += clamp(d.x / s, 0.0, 1.0) * 0.334;
			steps += 1.0;
			if (steps > 2.5) break;
			s *= 2.6;
			p = hit + n * s;
		}
	}

	vec3 col = vec3(0.015, 0.018, 0.028);
	vec3 lit = tone();
	vec3 pad = PAD + vec3(-0.02, 0.62, 0.0);
	if (job > 0.5) {
		float glow = 0.0;
		vec3 base = paint(id, hit, glow);
		sh = smoothstep(0.35, 1.0, sh);
		bool inside = hit.z < -2.05;
		vec3 l = normalize(key - hit);
		vec3 white = vec3(0.92, 0.96, 1.05) * 2.0 * smoothstep(6.8, 1.6, length(vec2(-0.7, 0.4) - hit.xz)) * (1.0 - 0.35 * u_door.w) * (1.0 - 0.72 * smoothstep(1.7, 3.9, length((hit.xy - MID.xy) * vec2(0.8, 1.0))));
		vec3 light = inside ? vec3(0.0) : white * sh * max(dot(n, l), 0.0);
		// the light behind the door
		vec3 c = LAMP - hit;
		float g = gold_at(hit + n * 0.02);
		vec3 warm = vec3(1.0, 0.60, 0.22) * 6.5 * g * (0.4 + 0.6 * smoothstep(0.0, 0.5, u_door.w)) / (0.9 + 0.55 * dot(c, c));
		light += warm * max(dot(n, normalize(c)) * 0.8 + 0.2, 0.0) * (0.3 + 0.7 * ao);
		if (inside) light += vec3(1.0, 0.56, 0.22) * (id > 10.5 ? 0.20 : 0.42) * ao * smoothstep(0.0, 0.3, u_door.w);
		// the pad
		c = pad - hit;
		light += lit * u_door.x * 0.075 / (0.05 + dot(c, c)) * max(dot(n, normalize(c)) * 0.7 + 0.3, 0.0) * ao;
		// the lamps around the door shine on the wall
		float r = length(hit.xy - MID.xy);
		light += lit * smoothstep(0.7, 1.0, u_door.y) * 0.5 * exp(-abs(r - 1.7) * 2.4) * exp(-max(hit.z + 1.95, 0.0) * 2.2) * (inside ? 0.0 : 1.0);
		// the room
		if (!inside) {
			light += vec3(0.16, 0.21, 0.35) * ao * (0.60 + 0.40 * n.y);
			light += vec3(0.50, 0.24, 0.10) * 0.60 * ao * max(dot(n, normalize(vec3(0.95, 0.15, 0.35))), 0.0);
			light += vec3(0.16, 0.32, 0.72) * 0.55 * ao * max(dot(n, normalize(vec3(-0.95, 0.25, -0.35))), 0.0);
		}
		float view = max(dot(n, -rd), 0.0);
		vec3 h = normalize(l - rd);
		vec3 mirror = reflect(rd, n);
		col = base * light;
		float hard = 0.04;
		float tight = 14.0;
		if (id < 1.5) { hard = 0.5; tight = 70.0; }
		if (id > 5.5 && id < 7.5) { hard = 0.55; tight = 60.0; }
		if (id > 7.5 && id < 8.5) { hard = 1.4; tight = 160.0; }
		if (id > 12.5 && id < 13.5) { hard = 0.12; tight = 16.0; }
		if (!inside) col += white * hard * sh * pow(max(dot(n, h), 0.0), tight);
		bool metal = (id > 2.5 && id < 5.5) || (id > 9.5 && id < 10.5);
		vec3 hg = normalize(normalize(LAMP - hit) - rd);
		col += vec3(1.0, 0.66, 0.30) * g * pow(max(dot(n, hg), 0.0), 40.0) * (metal ? 1.6 : hard) * 1.2;
		if (metal) {
			vec3 e = around(mirror);
			if (inside) {
				// gold needs light and dark to mirror: a bright ring above, the blue room in front, two lamps at the sides
				e = mix(vec3(0.50, 0.26, 0.09), vec3(1.6, 1.05, 0.48), smoothstep(-0.7, 0.6, mirror.y));
				e = mix(e, vec3(0.30, 0.20, 0.12), smoothstep(0.75, 1.0, mirror.z) * 0.6);
				e += vec3(3.6, 2.9, 1.9) * (smoothstep(0.86, 0.95, dot(normalize(mirror * vec3(1.0, 0.35, 1.0)), vec3(-0.60, 0.0, 0.80))) + 0.5 * smoothstep(0.93, 0.98, dot(normalize(mirror * vec3(1.0, 0.35, 1.0)), vec3(0.85, 0.0, 0.53))));
				e *= smoothstep(0.0, 0.3, u_door.w);
			}
			else e += vec3(1.0, 0.60, 0.22) * g * 0.8 * max(-mirror.z, 0.0);
			col = col * 0.42 + base * e * (0.30 + 0.70 * ao) * (id > 4.5 && id < 5.5 ? 1.5 : 1.15);
			col += white * sh * pow(max(dot(n, h), 0.0), 45.0) * base * 1.8 * (inside ? 0.0 : 1.0);
			col += lit * base * u_door.x * 0.25 * pow(max(dot(mirror, normalize(pad - hit)), 0.0), 14.0);
		}
		if (id < 1.5) {
			// the floor mirrors a little: the pad, the door's light
			float f = 0.10 + 0.55 * pow(1.0 - view, 4.0);
			c = LAMP - vec3(0.0, 0.4, 0.0) - hit;
			col += vec3(1.0, 0.58, 0.20) * f * g * 1.9 * pow(max(dot(mirror, normalize(c)), 0.0), 9.0);
			col += lit * f * u_door.x * 1.3 * pow(max(dot(mirror, normalize(pad - hit)), 0.0), 40.0);
			col += around(mirror) * f * 0.45 * ao;
		}
		if (id > 5.5 && id < 7.5) col += base * mix(vec3(0.5, 0.65, 1.0), vec3(1.0, 0.6, 0.25), g) * pow(1.0 - view, 3.0) * 0.7 * ao;
		if (id > 7.5 && id < 8.5) {
			// his face: two eyes and a mouth of light
			vec3 q = hit - vec3(-1.36 + u_bot.w, 0.055 * abs(sin(u_clock.x * 9.0)) * u_clock.z, 0.12);
			q.xz = turn(q.xz, -0.62);
			q.xz = vec2(q.z, q.x) * vec2(-1.0, 1.0);
			q.y -= 0.66;
			q.xz = turn(q.xz, u_bot.y);
			q.yz = turn(q.yz, u_bot.z);
			q.y -= 0.225;
			vec2 e = vec2(abs(q.x) - 0.088, q.y - 0.018);
			float eye = length(e * vec2(1.0, 0.72 + 1.8 * (1.0 - u_clock.y)));
			float happy = abs(length(e + vec2(0.0, 0.022)) - 0.040) + max(-(e.y + 0.012), 0.0) * 3.0;
			eye = mix(eye - 0.040, happy - 0.011, step(0.5, u_clock.z));
			vec2 m = vec2(q.x, q.y + 0.052);
			float smile = abs(length(m) - 0.034) - 0.0065 + max(m.y + 0.004, 0.0) * 4.0;
			float on = smoothstep(0.006, -0.004, min(eye, smile)) + 0.14 * exp(-max(min(eye, smile), 0.0) * 34.0);
			col += mix(vec3(0.30, 0.90, 1.0), vec3(0.45, 1.0, 0.60), u_clock.w * 0.6) * on * 1.5 * step(0.02, q.z);
			col += around(mirror) * (0.05 + 0.45 * pow(1.0 - view, 3.0));
		}
		if (id > 11.5 && id < 12.5) col = mix(vec3(0.30, 0.90, 1.0), lit, u_clock.w) * 1.6 * (0.5 + 0.5 * view);
		if (id > 15.8) col = base * (0.5 + 1.8 * pow(view, 2.0)) * smoothstep(0.0, 0.3, u_door.w) + vec3(1.0, 0.85, 0.65) * pow(max(dot(n, hg), 0.0), 20.0) + base * pow(1.0 - view, 2.0) * 1.5;
		if (id < 1.5 || (id > 8.5 && id < 9.5) || (id > 14.5 && id < 15.5)) col += lit * glow * 1.7;
		col = mix(col, vec3(0.020, 0.026, 0.045), 1.0 - exp(-max(t - 4.5, 0.0) * 0.05));
	} else t = 16.0;
	// light in the air: from behind the door, and over the pad
	if (u_door.w > 0.0) {
		float near = max((-2.0 - u_from.z) / rd.z, 0.0);
		float k = min(t, near + 0.4);
		float sum = 0.0;
		float jitter = hash1(gl_FragCoord.xy + fract(u_clock.x) * 61.0);
		for (int i = 0; i < 14; i++) {
			vec3 q = u_from + rd * k * (float(i) + jitter) / 14.0;
			vec3 c = q - LAMP;
			sum += gold_at(q) / (1.0 + 0.55 * dot(c, c));
		}
		col += vec3(1.0, 0.58, 0.22) * sum * k / 14.0 * 0.115;
	}
	vec3 c = pad - u_from;
	float a = dot(c, rd);
	float d = length(c - rd * a);
	if (a < t + 0.25) col += lit * u_door.x * 0.0032 / (0.012 + d * d);
	col = col * (2.51 * col + 0.03) / (col * (2.43 * col + 0.59) + 0.14);
	col = pow(clamp(col, 0.0, 1.0), vec3(0.4545));
	vec2 v = v_uv - 0.5;
	col *= 1.0 - 0.7 * dot(v, v);
	col += (hash1(gl_FragCoord.xy) - 0.5) / 160.0;
	gl_FragColor = vec4(col, 1.0);
}
