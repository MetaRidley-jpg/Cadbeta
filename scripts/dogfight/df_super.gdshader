// SEGA "Super Scaler" style ground + sky (Mode-7 with roll).
// Every screen pixel casts a ray from the chase camera; below the horizon it hits the
// flat world (sea level) and samples the painted map in 4 m texels (nearest = chunky).
// Above the horizon: flat sky bands. Distance haze blends into the horizon color.
shader_type canvas_item;

uniform vec3 cam_pos = vec3(0.0, 50.0, 0.0);
uniform vec3 cam_right = vec3(1.0, 0.0, 0.0);
uniform vec3 cam_up = vec3(0.0, 1.0, 0.0);
uniform vec3 cam_fwd = vec3(0.0, 0.0, -1.0);
uniform float focal = 200.0;
uniform vec2 view_size = vec2(240.0, 346.0);
uniform sampler2D world_map : filter_nearest;
uniform vec2 map_origin = vec2(-1280.0, -1280.0);
uniform float map_m = 4.0;
uniform float map_px = 640.0;
uniform vec4 sea_deep : source_color = vec4(0.04, 0.24, 0.57, 1.0);
uniform vec4 sea : source_color = vec4(0.06, 0.44, 0.84, 1.0);
uniform vec4 sea_light : source_color = vec4(0.13, 0.71, 1.0, 1.0);
uniform vec4 sky_top : source_color = vec4(0.11, 0.44, 0.88, 1.0);
uniform vec4 sky_mid : source_color = vec4(0.31, 0.66, 1.0, 1.0);
uniform vec4 horizon : source_color = vec4(0.66, 0.86, 1.0, 1.0);
uniform vec4 fog : source_color = vec4(0.66, 0.86, 1.0, 0.55);
uniform float fog_end = 2400.0;
// daylight on the ground (weather preset "ambient"): land, sand and the shallows take it;
// the open sea already has per-weather colors; lava is light and ignores it
uniform vec4 ambient : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// a LINEAR SEGMENT level (DfSegment, off the map): 1 = a sea of cloud in 3 hard bands
uniform int seg_floor = 0;           // 0 world, 1 cloud, 2 cave, 3 city, 4 space
uniform float seg_ceil = 0.0;        // cave: the rock ceiling's height (0 = none)
uniform vec3 cave_hex = vec3(0.0);   // cave HEX tunnel: axis x, axis y, apothem (flat roof + floor)
uniform vec2 cave_z = vec2(0.0);     // tunnel from z (start) to z (the room's centre line)
uniform vec3 cave_room = vec3(0.0);  // the cylinder room: centre x, centre z, radius
uniform float cave_roof = 700.0;     // the room's (tall) roof
uniform vec4 seg_a : source_color = vec4(1.0, 0.82, 0.69, 1.0);
uniform vec4 seg_b : source_color = vec4(0.95, 0.92, 1.0, 1.0);
uniform vec4 seg_c : source_color = vec4(0.73, 0.65, 0.91, 1.0);

const vec3 FOAM = vec3(0.902, 0.984, 1.0);
// beach v2 (T's reference: a tropical cove): white sand, lush jungle, mossy dark rock
const vec3 SAND_WET = vec3(0.84, 0.83, 0.75);
const vec3 SAND = vec3(0.97, 0.95, 0.87);
const vec3 GRASS_L = vec3(0.30, 0.70, 0.27);
const vec3 GRASS = vec3(0.16, 0.52, 0.21);
const vec3 GRASS_D = vec3(0.09, 0.36, 0.17);
const vec3 ROCK = vec3(0.29, 0.36, 0.30);
// shallows, shore -> deep: sand under clear water, bright emerald, emerald, teal
const vec3 SH_0 = vec3(0.62, 0.97, 0.86);
const vec3 SH_1 = vec3(0.22, 0.88, 0.66);
const vec3 SH_2 = vec3(0.07, 0.72, 0.55);
const vec3 SH_3 = vec3(0.04, 0.55, 0.60);
const vec3 REEF = vec3(0.05, 0.30, 0.26);
const vec3 CAUSTIC = vec3(0.88, 1.0, 0.95);
const vec3 VOLC = vec3(0.231, 0.153, 0.278);
// slice 16v: alien hive creep (zone 1), flat chunky bands + sparse pink veins
const vec3 CREEP_EDGE = vec3(0.30, 0.25, 0.33);
const vec3 CREEP_L = vec3(0.42, 0.20, 0.45);
const vec3 CREEP = vec3(0.31, 0.13, 0.35);
const vec3 CREEP_D = vec3(0.21, 0.08, 0.26);
const vec3 HIVE_ROCK = vec3(0.16, 0.11, 0.19);
const vec3 VEIN = vec3(0.98, 0.32, 0.62);
const vec3 SCORCH = vec3(0.235, 0.137, 0.161);
const vec3 LAVA = vec3(1.0, 0.302, 0.0);
const vec3 LAVA_HOT = vec3(1.0, 0.78, 0.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// CAVE rock: chunky slabs (2 sizes of hash) + thin hot veins; u, v = metres on the surface
vec3 cave_rock(vec2 uv, float shade) {
	vec2 q = floor(uv / 8.0);
	float n = hash(floor(q / 3.0)) + 0.3 * hash(q);
	vec3 c = n < 0.55 ? seg_a.rgb : (n < 1.05 ? seg_b.rgb : mix(seg_b.rgb, horizon.rgb, 0.6));
	float vein = abs(sin(uv.x * 0.031 + sin(uv.y * 0.05) * 2.0) + sin(uv.y * 0.023));
	if (vein < 0.035) { c = mix(seg_c.rgb, vec3(1.0, 0.85, 0.3), step(0.5, hash(q + floor(TIME * 3.0)))); }
	return c * shade;
}
bool in_room(vec2 xz) { return cave_room.z > 0.0 && length(xz - cave_room.xy) < cave_room.z; }

vec4 texel(vec2 m) {
	return texelFetch(world_map, ivec2(clamp(m, vec2(0.0), vec2(map_px - 1.0))), 0);
}

void fragment() {
	vec2 pix = floor(UV * view_size) + 0.5;
	vec2 s = pix - view_size * 0.5;
	vec3 dir = normalize(cam_fwd * focal + cam_right * s.x - cam_up * s.y);
	if (seg_floor == 4) {
		// DEEP SPACE: no floor; the void, a nebula band, hard pixel stars
		vec2 sp = floor(vec2(atan(dir.z, dir.x), asin(clamp(dir.y, -1.0, 1.0))) * 260.0);
		float h = hash(sp);
		float neb = sin(dir.x * 3.1 + dir.y * 5.3) + sin(dir.z * 4.7 - dir.y * 2.2);
		vec3 c = neb > 1.1 ? seg_b.rgb : seg_a.rgb;
		if (h > 0.996) { c = seg_c.rgb; } else if (h > 0.990) { c = mix(c, seg_c.rgb, 0.45); }
		COLOR = vec4(c, 1.0);
	} else if (seg_floor == 5) {
		// THE WARP (T: "swirling effects far off backgrounds that move slowly mixed with blurry things
		// close by" + "look at sonic heroes special stages"): NO tube walls here (the track is geometry
		// in DfRender). The whole sky is a VORTEX round the warp's mean heading (-z): two spiral
		// layers turning slowly against each other, in stepped + Bayer-dithered pixel bands (no smooth
		// gradient), a hot core, and warp stars streaming out of it (the speed read).
		vec2 pd = vec2(dir.x, dir.y);
		float th = acos(clamp(-dir.z, -1.0, 1.0));          // 0 = the vortex core
		float phi = atan(pd.y, pd.x);
		float lr = log(th + 0.04);
		float a1 = fract(phi / TAU * 2.0 + lr * 1.15 - TIME * 0.03);   // the big arms (slow)
		float a2 = fract(phi / TAU * 5.0 - lr * 0.7 + TIME * 0.05);    // the fine counter-swirl
		float v = 0.55 + 0.32 * sin(a1 * TAU) + 0.16 * sin(a2 * TAU) - th * 0.22;
		int bx = int(mod(pix.x, 4.0));
		int by = int(mod(pix.y, 4.0));
		int bi = bx + by * 4;
		float bay = float(bi == 0 ? 0 : bi == 1 ? 8 : bi == 2 ? 2 : bi == 3 ? 10 : bi == 4 ? 12 : bi == 5 ? 4 : bi == 6 ? 14 : bi == 7 ? 6 : bi == 8 ? 3 : bi == 9 ? 11 : bi == 10 ? 1 : bi == 11 ? 9 : bi == 12 ? 15 : bi == 13 ? 7 : bi == 14 ? 13 : 5) / 16.0;
		float q = clamp(floor(v * 5.0 + bay - 0.5), 0.0, 4.0);
		vec3 c5 = q < 0.5 ? seg_a.rgb * 0.55 : (q < 1.5 ? seg_a.rgb : (q < 2.5 ? sky_top.rgb : (q < 3.5 ? sky_mid.rgb : horizon.rgb)));
		// a hue drift along the arms (stepped): the swirl is not one colour
		float hz = floor(fract(a1 + phi / TAU) * 3.0);
		if (q > 2.5 && hz == 1.0) { c5 = seg_b.rgb; }
		// the core: hard rings, white-hot in the middle
		if (th < 0.05) { c5 = vec3(1.0, 0.97, 0.9); } else if (th < 0.085) { c5 = seg_c.rgb; } else if (th < 0.11 && bay > 0.4) { c5 = seg_c.rgb; }
		// warp stars: cells round the core, streaming OUT (log radius scrolls), each a short dash
		float sc = floor(phi / TAU * 220.0);
		float su = lr * 6.0 - TIME * 2.4;
		float sh = hash(vec2(sc, floor(su)));
		if (sh > 0.955 && fract(su) < 0.35 * (th + 0.2)) { c5 = mix(c5, vec3(1.0), sh > 0.985 ? 1.0 : 0.6); }
		COLOR = vec4(c5, 1.0);
	} else if (seg_floor == 2) {
		// CAVE (T: "tighter hexagon tunnel" + "a tall cylindrical room"): a HEX tunnel (6 planes
		// round its axis, flat roof + floor) into a tall cylinder room. The nearest surface wins.
		float best = 1e9;
		vec3 col = fog.rgb;
		vec2 o2 = vec2(cam_pos.x - cave_hex.x, cam_pos.y - cave_hex.y);
		vec2 d2 = vec2(dir.x, dir.y);
		float th = 1e9;
		int face = -1;
		float inside = -1e9;
		for (int k = 0; k < 6; k++) {
			float a = radians(90.0 + 60.0 * float(k));
			vec2 n = vec2(cos(a), sin(a));
			inside = max(inside, dot(o2, n));
			float dn = dot(d2, n);
			if (dn > 0.00001) {
				float tk = (cave_hex.z - dot(o2, n)) / dn;
				if (tk < th) { th = tk; face = k; }
			}
		}
		if (face >= 0 && inside < cave_hex.z) {
			vec3 h = cam_pos + dir * th;
			if (h.z <= cave_z.x && h.z >= cave_z.y - 5.0 && !in_room(h.xz)) {
				best = th;
				float a = radians(90.0 + 60.0 * float(face));
				vec2 tg = vec2(-sin(a), cos(a));
				float v = dot(vec2(h.x - cave_hex.x, h.y - cave_hex.y), tg);
				float shade = face == 0 ? 0.5 : (face == 3 ? 1.0 : ((face == 1 || face == 5) ? 0.62 : 0.8));
				col = cave_rock(vec2(h.z, v * 1.3), shade);
			}
		}
		if (cave_room.z > 0.0) {
			if (dir.y < 0.0) {
				float tf = -cam_pos.y / dir.y;
				vec3 h = cam_pos + dir * tf;
				if (tf < best && in_room(h.xz)) { best = tf; col = cave_rock(h.xz, 1.0); }
			} else if (dir.y > 0.0) {
				float tr2 = (cave_roof - cam_pos.y) / dir.y;
				vec3 h = cam_pos + dir * tr2;
				if (tr2 < best && in_room(h.xz)) { best = tr2; col = cave_rock(h.xz * 1.3, 0.5); }
			}
			vec2 o = cam_pos.xz - cave_room.xy;
			vec2 dd = dir.xz;
			float a2 = dot(dd, dd);
			float b2 = dot(o, dd);
			float c2 = dot(o, o) - cave_room.z * cave_room.z;
			float disc = b2 * b2 - a2 * c2;
			if (a2 > 0.000001 && disc > 0.0) {
				float tr = (-b2 + sqrt(disc)) / a2;               // the far side: the wall you see from inside
				vec3 h = cam_pos + dir * tr;
				float hin = -1e9;
				for (int k = 0; k < 6; k++) {
					float a = radians(90.0 + 60.0 * float(k));
					hin = max(hin, dot(vec2(h.x - cave_hex.x, h.y - cave_hex.y), vec2(cos(a), sin(a))));
				}
				bool mouth = hin < cave_hex.z && h.z > cave_room.y;   // the tunnel's mouth: no wall there
				if (tr > 0.0 && tr < best && h.y >= 0.0 && h.y <= cave_roof && !mouth) {
					best = tr;
					float ang = atan(h.z - cave_room.y, h.x - cave_room.x) * cave_room.z;
					col = cave_rock(vec2(ang, h.y * 1.4), 0.7);
				}
			}
		}
		float ck = clamp(best / fog_end, 0.0, 1.0);
		col = mix(col, fog.rgb, fog.a * ck);
		COLOR = vec4(col, 1.0);
	} else if (dir.y > -0.002 && seg_ceil > 0.0) {
		// CAVE: a rock ceiling (the floor's bands, darker), fogged to the cave dark
		float tc = (seg_ceil - cam_pos.y) / max(dir.y, 0.0005);
		vec3 hc = cam_pos + dir * tc;
		vec2 cq = floor(hc.xz / 9.0);
		float n = hash(floor(cq / 3.0)) + 0.35 * hash(cq);
		vec3 cc = n < 0.55 ? sky_top.rgb : (n < 1.0 ? sky_mid.rgb : horizon.rgb);
		float ck = clamp(tc / fog_end, 0.0, 1.0);
		cc = mix(cc, fog.rgb, fog.a * ck);
		COLOR = vec4(cc, 1.0);
	} else if (dir.y > -0.002) {
		// sky: flat bands, no gradients
		float e = dir.y;
		vec3 c = e < 0.05 ? horizon.rgb : (e < 0.22 ? sky_mid.rgb : sky_top.rgb);
		COLOR = vec4(c, 1.0);
	} else {
		float t = cam_pos.y / -dir.y;
		vec3 hit = cam_pos + dir * t;
		if (seg_floor == 2) {
			// CAVE floor: basalt slabs, warm rock, glowing lava cracks that pulse
			vec2 cq = floor(hit.xz / 7.0);
			float n = hash(floor(cq / 4.0)) + 0.3 * hash(cq);
			vec3 cc = n < 0.7 ? seg_a.rgb : seg_b.rgb;
			float crack = abs(sin(hit.x * 0.021 + sin(hit.z * 0.013) * 2.0) + sin(hit.z * 0.017));
			if (crack < 0.06) { cc = mix(seg_c.rgb, vec3(1.0, 0.85, 0.3), step(0.5, hash(cq + floor(TIME * 4.0)))); }
			float ck = clamp(t / fog_end, 0.0, 1.0);
			cc = mix(cc, fog.rgb, fog.a * ck);
			COLOR = vec4(cc, 1.0);
		} else if (seg_floor == 3) {
			// CITY streets: a block grid, road paint dashes, dark lots
			vec2 g = mod(hit.xz, 140.0);
			bool road = g.x < 22.0 || g.y < 22.0;
			vec3 cc = road ? seg_a.rgb : seg_b.rgb;
			if (road && ((g.x > 10.0 && g.x < 12.0 && mod(hit.z, 14.0) < 7.0) || (g.y > 10.0 && g.y < 12.0 && mod(hit.x, 14.0) < 7.0))) { cc = seg_c.rgb; }
			if (!road && hash(floor(hit.xz / 140.0)) > 0.6 && mod(g.x, 12.0) < 2.0) { cc = mix(cc, seg_a.rgb, 0.5); }
			float ck = clamp(t / fog_end, 0.0, 1.0);
			cc = mix(cc, fog.rgb, fog.a * ck * ck);
			cc = mix(cc, horizon.rgb, smoothstep(0.75, 1.0, ck));
			COLOR = vec4(cc, 1.0);
		} else if (seg_floor == 1) {
			vec2 cq = floor(hit.xz / 6.0);
			float n = sin(cq.x * 0.045 + TIME * 0.25) + sin(cq.y * 0.031 + cq.x * 0.01 + TIME * 0.6) + 0.5 * sin((cq.x - cq.y) * 0.08 + TIME * 0.7);
			vec3 cc = n < -0.9 ? seg_c.rgb : (n < 0.7 ? seg_b.rgb : seg_a.rgb);
			float ck = clamp(t / fog_end, 0.0, 1.0);
			cc = mix(cc, fog.rgb, fog.a * ck * ck);
			cc = mix(cc, horizon.rgb, smoothstep(0.7, 1.0, ck));
			COLOR = vec4(cc, 1.0);
		} else {
		vec2 m = floor((hit.xz - map_origin) / map_m);
		vec3 col;
		float band = -1.0;
		if (m.x >= 0.0 && m.y >= 0.0 && m.x < map_px && m.y < map_px) {
			vec4 d = texel(m);
			band = floor(d.r * 255.0 + 0.5);
			float g = floor(d.g * 255.0 + 0.5);
			if (band < 0.5) {
				band = 0.0;
			} else if (g > 1.5) {
				col = mix(LAVA, LAVA_HOT, step(0.6, hash(m + floor(TIME * 5.0))));
			} else if (g > 0.5) {
				col = SCORCH;
			} else if (band < 1.5) { col = SAND_WET; }
			else if (band < 2.5) { col = SAND; }
			else if (band < 3.5) { col = GRASS_L; }
			else if (band < 4.5) { col = GRASS; }
			else if (band < 5.5) { col = GRASS_D; }
			else if (band < 6.5) { col = ROCK; }
			else { col = VOLC; }
			if (d.b > 0.9 && g < 0.5) {      // alien creep (zone 1)
				col = band < 1.5 ? CREEP_EDGE : (band < 3.5 ? CREEP_L : (band < 4.5 ? CREEP : (band < 5.5 ? CREEP_D : HIVE_ROCK)));
				if (band > 1.5 && hash(m * 0.37 + 3.1) > 0.965) { col = VEIN; }
			}
			if (g < 1.5) { col *= ambient.rgb; }
			// speed texture: two-tone checker on land, like the old arcade floors
			if (band > 0.5 && g < 0.5 && hash(m) > 0.72) { col *= band < 2.5 ? 0.94 : 0.86; }
		} else {
			band = 0.0;
		}
		if (band < 0.5) {
			vec2 q = floor(hit.xz / map_m) * map_m;
			float big = sin(q.x * 0.004 + TIME * 0.2) + sin(q.y * 0.005 - TIME * 0.15);
			col = big < -1.3 ? sea_deep.rgb : sea.rgb;
			float swell = q.y * 0.03 + sin(q.x * 0.013 + TIME * 0.9) * 2.0 + TIME * 2.0;
			float crest = step(0.93, fract(swell / 6.2832)) * step(0.4, fract(q.x * 0.009 + floor(swell / 6.2832) * 0.37));
			// depth near islands (B channel): clear emerald shallows over white sand
			float depth = 1.0;
			if (m.x >= 0.0 && m.y >= 0.0 && m.x < map_px && m.y < map_px) {
				float bd = floor(texel(m).b * 255.0 + 0.5);
				if (bd > 0.5) { depth = (bd - 1.0) / 254.0; }
			}
			float day = clamp(dot(ambient.rgb, vec3(0.333)), 0.0, 1.0);
			if (depth < 1.0) {
				float dd = depth + (hash(m * 1.7) - 0.5) * 0.05;          // dithered band edges
				vec3 sh = dd < 0.07 ? SH_0 : (dd < 0.2 ? SH_1 : (dd < 0.38 ? SH_2 : (dd < 0.62 ? SH_3 : col)));
				// weather: the clear-water colors need daylight. In storm / at night they sink
				// toward this weather's own sea color, so the shallows never glow against it.
				if (dd < 0.62) { sh = mix(col, sh * ambient.rgb, 0.3 + 0.7 * day * day); }
				// reef / rock patches on the bottom in the mid shallows
				float rn = sin(q.x * 0.021 + 1.3) * sin(q.y * 0.017 - 0.4) + sin((q.x + q.y) * 0.011);
				if (dd > 0.12 && dd < 0.55 && rn > 0.95) { sh = mix(sh, REEF, 0.55); }
				col = sh;
				// caustics: a moving net of light on the bottom, chunky 2 m cells
				if (dd < 0.6) {
					vec2 cq = floor(hit.xz / 2.0) * 2.0 * 0.07;
					float ca = sin(cq.x * 1.3 + TIME * 1.1 + sin(cq.y * 0.9 + TIME * 0.7) * 1.6);
					float cb = sin(cq.y * 1.1 - TIME * 0.9 + sin(cq.x * 0.8 - TIME * 0.6) * 1.6);
					float net = 1.0 - abs(ca + cb) * 0.5;
					float lit = step(0.86, net) * (1.0 - dd / 0.6) * day * day;   // no sun, no caustics
					col = mix(col, CAUSTIC, lit * 0.75);
				}
				crest *= smoothstep(0.35, 0.8, dd);                         // no open-sea swell lines in the shallows
			}
			col = mix(col, sea_light.rgb, crest);
			// shore foam: any land in the 4 neighbours; it laps in and out
			if (m.x > 0.0 && m.y > 0.0 && m.x < map_px - 1.0 && m.y < map_px - 1.0) {
				float land = texel(m + vec2(1.0, 0.0)).r + texel(m - vec2(1.0, 0.0)).r + texel(m + vec2(0.0, 1.0)).r + texel(m - vec2(0.0, 1.0)).r;
				if (land > 0.001) {
					vec3 foam_c = mix(sea_light.rgb, FOAM * ambient.rgb, 0.4 + 0.6 * day);
					col = fract(TIME * 0.35 + hash(floor(m / 3.0)) * 0.5) < 0.7 ? foam_c : mix(col, SH_0 * ambient.rgb, day);
				}
			}
		}
		// distance haze into the horizon band
		float k = clamp(t / fog_end, 0.0, 1.0);
		col = mix(col, fog.rgb, fog.a * k * k);
		col = mix(col, horizon.rgb, smoothstep(0.7, 1.0, k));
		COLOR = vec4(col, 1.0);
		}
	}
}
