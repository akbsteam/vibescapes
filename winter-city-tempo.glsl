// A fast, swooping, barrel-rolling winter night flight, as fast as the tempo, that turns down side streets through a snowbound megacity: window walls, neon signs, eye billboards, spinners, gas flares and a ziggurat on the horizon.
// reacts to: neon signs and tower strips from the spectrum, windows and haze heat from level and bass, flares and crown from the beat, snowfall thickness from treble
const float CELL = 4.0;
const float LOOP = 512.0; // the world repeats every LOOP units so z never loses float precision
const float TAU = 6.2831853;
const float FOG = 0.0365; // fog density; higher is thicker

const float TURN = 7.0; // half the distance a corner takes
const float UNITS_PER_BEAT = 3.0; // flight speed is this times the tempo; 1024 beats is a whole number of 4 lap rounds, so the beat counter's wrap is seamless
const float ROUTE = 192.0; // route length per lap; each lap moves 128 units toward the ziggurat

// streets: the main avenue, one parallel avenue each side, and a cross street every 8 rows
bool street(vec2 id){ return abs(id.x) < 0.5 || abs(abs(id.x) - 4.0) < 0.5 || abs(mod(id.y, 8.0) - 3.0) < 0.5; }

// position along one lap: left, ahead, back to the avenue, ahead, then the same to the right
vec2 route(float m){
    vec2 pos = vec2(0.0, m);
    for (int k = 0; k < 8; k++) {
        float fk = float(k);
        float u = m - (12.0 + 48.0*floor(fk*0.5) + 16.0*mod(fk, 2.0));
        float x = clamp((u + TURN)/(2.0*TURN), 0.0, 1.0);
        float ramp = u >= TURN ? u : 2.0*TURN*x*x*x*(1.0 - 0.5*x); // eased corner, no jolt in heading
        float dz = mod(fk, 2.0)*2.0 - 1.0;
        float dx = (k >= 2 && k < 6) ? -dz : dz;
        pos += vec2(dx, dz)*ramp;
    }
    return pos;
}

float headingAt(float m){ vec2 d = route(m + 0.1) - route(m - 0.1); return atan(d.x, d.y); }

vec3 traffic(float across, float along, float t, float dist){
    float a = abs(abs(across) - 0.7);
    float zz = along - sign(across)*mod(t*6.0, LOOP);
    float car = step(0.65, hash21(vec2(mod(floor(zz*0.5), LOOP*0.5), step(0.0, across))));
    float flow = mix(car*sin(fract(zz*0.5)*PI), 0.2, smoothstep(40.0, 90.0, dist));
    return mix(vec3(1.0,0.1,0.05), vec3(0.8,0.9,1.0), step(0.0, across))*exp(-a*a*22.0)*(0.15 + 2.2*flow);
}

const vec3 SNOW = vec3(0.31, 0.40, 0.52); // moonlit snow, before lamps and neon

// value noise that repeats every `per` units in y, so the ground is seamless at the world loop
float loopNoise(vec2 p, float per){
    vec2 i = floor(p), f = fract(p); f = f*f*(3.0 - 2.0*f);
    float y0 = mod(i.y, per), y1 = mod(i.y + 1.0, per);
    return mix(mix(hash21(vec2(i.x, y0)), hash21(vec2(i.x + 1.0, y0)), f.x),
               mix(hash21(vec2(i.x, y1)), hash21(vec2(i.x + 1.0, y1)), f.x), f.y);
}

// a pair of tyre ruts in each lane
float ruts(float across, float blur){
    float a = abs(abs(abs(across) - 0.7) - 0.22);
    return exp(-a*a/(0.004 + blur*blur));
}

float meter(float x){ return clamp(sqrt(bandAt(x))*1.6, 0.0, 1.0); }

vec3 neonCol(float h){
    if (h < 0.3) return vec3(1.0, 0.12, 0.55);
    if (h < 0.6) return vec3(0.08, 0.85, 1.0);
    if (h < 0.8) return vec3(1.0, 0.16, 0.06);
    return vec3(1.0, 0.65, 0.15);
}

float boxHit(vec3 ro, vec3 ird, vec3 c, vec3 hs, out vec3 n){
    vec3 a = (c - hs - ro)*ird, b = (c + hs - ro)*ird;
    vec3 tn = min(a, b), tf = max(a, b);
    float en = max(max(tn.x, tn.y), tn.z);
    float ex = min(min(tf.x, tf.y), tf.z);
    n = step(vec3(en - 0.0001), tn);
    return (en > ex || en < 0.0) ? 1e5 : en;
}

vec3 sky(vec3 rd, float E, float bass, float kick, float t){
    float y = max(rd.y, 0.0);
    vec3 low = mix(vec3(0.16,0.20,0.28), vec3(0.40,0.24,0.24), E);
    vec3 top = mix(vec3(0.018,0.028,0.058), vec3(0.06,0.035,0.095), E);
    vec3 c = mix(low, top, smoothstep(0.0, 0.42, y));
    c *= 0.7 + 0.65*fbm(vec2(atan(rd.x, rd.z)*2.5, rd.y*7.0) + vec2(t*0.02, 0.0));
    if (rd.z > 0.2) {
        vec2 s = rd.xy / rd.z;
        // gas flares on the horizon
        for (int i = 0; i < 2; i++) {
            float side = float(i)*2.0 - 1.0;
            vec2 f = s - vec2(side*(0.30 + 0.07*float(i)), 0.03);
            float n = fbm(f*vec2(22.0, 11.0) - vec2(0.0, t*1.7));
            float h = 0.06 + 0.16*bass + 0.08*kick;
            float plume = exp(-f.x*f.x*700.0/(0.5 + 6.0*max(f.y,0.0))) * smoothstep(h, 0.0, f.y + 0.09*(0.5-n)) * step(-0.03, f.y);
            c += vec3(1.0,0.42,0.08)*plume*(0.4 + 1.3*bass + 0.6*kick);
            c += vec3(1.0,0.35,0.08)*exp(-dot(f,f)*40.0)*(0.04 + 0.28*bass + 0.18*kick);
        }
        // searchlights, 32 and 64 beat sweeps so the beat counter wrap is seamless
        for (int i = 0; i < 2; i++) {
            float side = float(i)*2.0 - 1.0;
            vec2 f = s - vec2(side*0.17, -0.02);
            float ang = atan(f.x, f.y) - 0.55*sin(uBeats*TAU/(32.0*float(i+1)) + float(i)*2.0);
            float beam = exp(-ang*ang*600.0) * smoothstep(0.8, 0.05, length(f)) * step(0.0, f.y);
            c += vec3(0.55,0.75,1.0)*beam*(0.06 + 0.28*E);
        }
        // the ziggurat
        float yy = floor(s.y*45.0)/45.0;
        float w = 0.46 - yy*1.55;
        if (s.y < 0.27 && abs(s.x) < w) {
            vec3 z = vec3(0.022,0.018,0.024) + low*0.2;
            vec2 g = s*vec2(190.0, 220.0);
            float lit = step(0.74 - 0.22*E, hash21(floor(g))) * step(0.35, fract(g.y));
            z += vec3(1.0,0.62,0.25)*lit*0.42;
            z += vec3(1.0,0.5,0.15)*exp(-abs(abs(s.x) - w*0.45)*110.0)*(0.08 + 0.35*bass);
            z += vec3(1.0,0.5,0.15)*exp(-abs(s.x)*90.0)*(0.15 + 0.55*bass);
            z += vec3(1.0,0.45,0.15)*exp(-(w - abs(s.x))*170.0)*(0.22 + 0.3*E);
            c = z;
        }
        vec2 cr = s - vec2(0.0, 0.273);
        c += vec3(1.0,0.75,0.4)*exp(-dot(cr,cr*vec2(0.3,6.0))*2000.0)*(0.3 + 1.0*kick + 0.5*E);
    }
    return c;
}

vec3 render(vec2 p, float t)
{
    float eL = smoothstep(0.05, 0.10, uLevelSmooth);
    float eB = smoothstep(0.04, 0.22, uBassSmooth);
    float E = clamp(0.35*eL + 0.65*eB, 0.0, 1.0); E = 1.0 - (1.0-E)*(1.0-E);
    float kick = clamp(uBeatStrength*1.6, 0.0, 1.0);
    float bass = clamp(uBassSmooth*2.8, 0.0, 1.0);
    float hi = smoothstep(0.004, 0.02, 0.25*(bandAt(0.5)+bandAt(0.6)+bandAt(0.7)+bandAt(0.8)));

    float dist = mod(uBeats*UNITS_PER_BEAT, ROUTE*4.0); // four laps = one world LOOP
    float wv = TAU/LOOP;
    float wd = TAU/(ROUTE*4.0);
    // the odd barrel roll: one per 64 beats, at a random point, either way (64 divides the 1024 beat wrap)
    float cyc = floor(uBeats/64.0);
    float rs = 8.0 + 42.0*hash21(vec2(cyc, 7.0));
    float roll = TAU*smoothstep(rs, rs + 6.0, mod(uBeats, 64.0)) * (hash21(vec2(cyc, 3.0)) > 0.5 ? 1.0 : -1.0);
    // swoops between street level and the rooftops
    float alt = 8.5 + 5.5*sin(dist*wd*9.0) + 1.5*sin(dist*wd*17.0);
    float climb = wd*(49.5*cos(dist*wd*9.0) + 25.5*cos(dist*wd*17.0));
    float lap = floor(dist/ROUTE), m = dist - lap*ROUTE;
    vec2 at = route(m) + vec2(0.0, lap*128.0);
    float yaw = headingAt(m + 2.0); // look into the corner slightly early
    float turn = headingAt(m + 5.0) - headingAt(m - 1.0);
    vec2 right = vec2(cos(yaw), -sin(yaw));
    float sway = 0.3*sin(dist*wd*11.0) + 0.5*sin(roll);
    vec3 ro = vec3(at.x + right.x*sway, alt + 0.7*(1.0 - cos(roll)), at.y + right.y*sway);
    vec3 fw = normalize(vec3(sin(yaw), 0.6*climb - 0.014*(alt - 6.0), cos(yaw)));
    vec3 rt = normalize(cross(vec3(0.0,1.0,0.0), fw));
    vec3 up = cross(fw, rt);
    vec2 q = p*rot(-0.35*turn + roll); // bank into the corners
    vec3 rd = normalize(fw + rt*q.x*1.25 + up*q.y*1.25);
    vec3 ird = 1.0/(rd + vec3(1e-6));

    // walk the city grid cell by cell; every building sits inside its cell, so the first hit is the nearest
    vec2 g = ro.xz/CELL + 0.5;
    vec2 id = floor(g);
    vec2 stp = sign(rd.xz + vec2(1e-6));
    vec2 dt = abs(CELL*ird.xz);
    vec2 sd = (step(0.0, rd.xz) - (g - id))*CELL*ird.xz;
    float th = 1e5; vec3 nor = vec3(0.0); vec2 hid = vec2(0.0); vec3 hs = vec3(1.0); float roofY = 0.0;
    for (int i = 0; i < 56; i++) {
        if (!street(id)) {
            vec2 k = vec2(id.x, mod(id.y, LOOP/CELL));
            float h = hash21(k), h2 = hash21(k + 17.3);
            float tall = 1.5 + 8.0*h*h + 15.0*step(0.86, h2) + 3.0*step(abs(id.x), 1.5);
            vec3 b = vec3(1.0 + 0.75*hash21(k + 4.1), tall*0.5, 1.0 + 0.75*hash21(k + 9.7));
            vec3 c = vec3(id.x*CELL, b.y, id.y*CELL);
            vec3 n; float d = boxHit(ro, ird, c, b, n);
            if (d < th) { th = d; nor = n; hid = k; hs = b; roofY = tall; }
            if (h2 > 0.55) { // set-back crown
                vec3 b2 = vec3(b.x*0.55, tall*0.2, b.z*0.55);
                d = boxHit(ro, ird, vec3(c.x, tall + b2.y, c.z), b2, n);
                if (d < th) { th = d; nor = n; hid = k; hs = b2; roofY = tall + 2.0*b2.y; }
            }
            if (th < 1e4) break;
        }
        float en;
        if (sd.x < sd.y) { en = sd.x; sd.x += dt.x; id.x += stp.x; }
        else             { en = sd.y; sd.y += dt.y; id.y += stp.y; }
        if (en > 150.0 || (rd.y > 0.0 && ro.y + rd.y*en > 36.0)) break;
    }

    vec3 haze = mix(vec3(0.14,0.18,0.25), vec3(0.33,0.21,0.22), E)
              + vec3(0.30,0.13,0.04)*exp(-dot(rd.xy, rd.xy*vec2(5.0, 22.0)))*(0.25 + 0.75*bass);
    vec3 col = sky(rd, E, bass, kick, t);
    col = mix(col, haze, 0.33*exp(-max(rd.y, 0.0)*6.0));
    float tg = rd.y < -0.001 ? -ro.y/rd.y : 1e5;

    if (th < tg && th < 1e4) {
        vec3 pos = ro + rd*th;
        float side = step(0.5, nor.x);
        float u = mix(pos.x - hid.x*CELL, mod(pos.z + CELL*0.5, CELL) - CELL*0.5, side);
        float half_ = mix(hs.x, hs.z, side);
        float v = pos.y;
        float pix = th*0.0019/max(abs(dot(nor, rd)), 0.25);
        float seed = hash21(hid + 3.7);
        vec3 base = vec3(0.012,0.018,0.028)*(0.6 + 0.8*side) + vec3(0.20,0.07,0.025)*exp(-v*0.55)*(0.3 + E);
        vec3 emit = vec3(0.0);
        if (nor.y < 0.5) {
            vec2 wf = vec2(4.5, 3.2);
            vec2 wg = vec2(u, v)*wf;
            vec2 wc = floor(wg);
            vec2 f = abs(fract(wg) - 0.5);
            vec2 aa = pix*wf;
            float shape = (1.0 - smoothstep(0.30 - aa.x, 0.30 + aa.x, f.x)) * (1.0 - smoothstep(0.22 - aa.y, 0.22 + aa.y, f.y));
            float r = hash21(wc + hid*13.1 + side*5.0);
            float floorOn = step(0.9, hash21(vec2(wc.y, seed*91.0)));
            float lit = max(smoothstep(0.0, 0.06, r - (0.84 - 0.28*E)), floorOn*0.7);
            vec3 wcol = mix(vec3(1.0,0.66,0.28), vec3(0.45,0.82,1.0), step(0.72, hash21(hid + 8.8)));
            float far = smoothstep(0.35, 1.0, max(aa.x, aa.y));
            emit += wcol * mix(shape*lit*(0.35 + 0.65*fract(r*7.0)), 0.06 + 0.11*E, far) * (0.70 + 0.25*E);
            emit *= step(abs(u), half_ - 0.08);
            base += vec3(0.016,0.022,0.034)*(1.0 - far)*smoothstep(0.38, 0.48, f.y); // floor ledges

            float ledge = step(fract(wg.y), 0.10)*step(0.45, hash21(vec2(wc.y, seed*37.0)))*(1.0 - far);
            base = mix(base, SNOW*0.75, ledge*(0.55 + 0.45*vnoise(vec2(u*5.0, wc.y))));
            // corner strips fill upward with this tower's frequency band
            float lvl = meter(0.02 + 0.55*seed);
            vec3 nc = neonCol(hash21(hid + 1.9));
            if (seed > 0.35) {
                float d = abs(abs(u) - (half_ - 0.04));
                float hgt = v/(hs.y*2.0);
                float on = smoothstep(lvl + 0.03, lvl - 0.03, hgt);
                float seg = mix(step(0.25, fract(v*3.0)), 0.75, smoothstep(0.2, 0.5, pix*3.0));
                emit += nc*(exp(-d*d/(0.0015 + pix*pix)) + 0.18*exp(-d*9.0))*(0.08 + 1.6*on*seg);
            }
            float near_ = min(abs(abs(hid.x) - 4.0), abs(mod(hid.y + 1.0, 8.0) - 4.0));
            // vertical signs of invented glyphs
            if ((abs(hid.x) < 2.5 || near_ < 1.5) && hash21(hid + side*2.3 + 6.1) > 0.28) {
                float sw = 0.44;
                float su = u - (hash21(hid + 12.0) - 0.5)*half_*0.9;
                float y0 = 1.2 + 4.0*hash21(hid + 21.0);
                float len = 2.6 + 2.8*hash21(hid + 31.0);
                float sv = v - y0;
                vec3 sc = neonCol(hash21(hid + side + 2.2));
                float slv = meter(0.04 + 0.5*hash21(hid + side + 44.0));
                float box = sdBox(vec2(su, sv - len*0.5), vec2(sw, len*0.5));
                if (box < 0.0) {
                    vec2 gc = vec2(su/(2.0*sw) + 0.5, sv/(2.0*sw));
                    vec2 gq = fract(gc);
                    float dg = 1.0;
                    for (int j = 0; j < 6; j++) { // three horizontal and three vertical strokes, each random
                        float fj = float(j);
                        vec2 key = vec2(fj, floor(gc.y)*7.0) + hid*3.0;
                        vec2 sq = j < 3 ? gq : gq.yx;
                        float at = 0.24 + 0.26*mod(fj, 3.0);
                        vec2 ends = vec2(0.18, 0.52) + 0.30*step(0.5, vec2(hash21(key), hash21(key + 9.0)));
                        if (hash21(key + 4.0) > 0.22) dg = min(dg, sdSeg(sq, vec2(ends.x, at), vec2(ends.y, at)));
                    }
                    float gaa = pix/(2.0*sw);
                    float on = (1.0 - smoothstep(0.055 - gaa, 0.055 + gaa, dg)) * step(abs(su), sw*0.8);
                    on = mix(on, 0.35, smoothstep(0.08, 0.3, gaa));
                    float fillLv = smoothstep(slv + 0.08, slv - 0.08, sv/len);
                    float frame = 1.0 - smoothstep(0.02, 0.05 + pix, -box);
                    emit = sc*(0.06 + on*(0.25 + 1.6*fillLv + 0.35*kick) + frame*(0.3 + 0.8*slv));
                }
                emit += sc*exp(-max(box, 0.0)*4.0)*step(0.0, box)*(0.06 + 0.5*slv);
            }
            // giant billboards: an eye whose pupil opens with the bass
            if (hs.y > 5.0 && (abs(hid.x) < 3.5 || near_ < 1.5) && hash21(hid + 55.0) > 0.74) {
                vec2 b = vec2(u, v - hs.y*1.25);
                vec2 bs = vec2(half_*0.85, half_*0.55);
                if (sdBox(b, bs) < 0.0) {
                    vec2 e = b/bs.x;
                    float lid = 0.42*(1.0 - e.x*e.x*1.35) - abs(e.y);
                    float r = length(e);
                    float pup = 0.07 + 0.16*bass;
                    float ang = atan(e.y, e.x);
                    vec3 iris = mix(vec3(0.05,0.75,0.8), vec3(1.0,0.55,0.1), smoothstep(pup, 0.32, r));
                    iris *= 0.55 + 0.7*vnoise(vec2(ang*9.0, r*8.0));
                    vec3 eye = mix(vec3(0.55,0.35,0.30), iris, smoothstep(0.34, 0.31, r));
                    eye *= smoothstep(pup - 0.01, pup + 0.02, r);
                    eye += vec3(1.0)*exp(-dot(e - vec2(0.08,0.09), e - vec2(0.08,0.09))*900.0);
                    vec3 scr = mix(neonCol(hash21(hid + 66.0))*0.28, eye, smoothstep(0.0, 0.03, lid));
                    scr *= 0.82 + 0.18*sin(b.y*55.0)*(1.0 - smoothstep(0.05, 0.12, pix));
                    emit = scr*(0.7 + 0.55*E);
                }
            }
        } else {
            float drift = loopNoise(pos.xz*2.0, LOOP*2.0);
            base = SNOW*(0.75 + 0.45*mix(drift, 0.5, smoothstep(0.1, 0.4, pix)));
            float rim = max(abs(pos.x - hid.x*CELL) - hs.x + 0.12, 0.0);
            emit += vec3(1.0,0.2,0.08)*step(0.01, rim)*0.22;
        }
        if (nor.y < 0.5) {
            float cap = smoothstep(0.10 + pix, 0.10 - pix, roofY - v - 0.10*vnoise(vec2(u*4.0, seed*50.0)));
            base = mix(base, SNOW*1.25, cap); emit *= 1.0 - cap;
        }
        float murk = th*(1.0 + 0.45*exp(-v*0.3));
        float fog = 1.0 - exp(-murk*FOG);
        col = mix(base, haze, fog) + emit*exp(-murk*FOG*0.7);
    } else if (tg < 150.0) {
        vec3 pos = ro + rd*tg;
        float lane = abs(fract(pos.x/CELL) - 0.5)*CELL;   // north-south streets
        float cross_ = abs(fract(pos.z/CELL) - 0.5)*CELL;
        float blur = tg*0.0019/max(-rd.y, 0.1);
        float soft = smoothstep(0.1, 0.6, blur);
        float drift = 0.65*loopNoise(pos.xz, LOOP) + 0.35*loopNoise(pos.xz*4.0, LOOP*4.0);
        vec3 gc = SNOW*(0.65 + 0.65*mix(drift, 0.5, soft));
        float ax = pos.x - clamp(floor(pos.x/16.0 + 0.5), -1.0, 1.0)*16.0;
        float az = mod(pos.z + 4.0, 32.0) - 16.0;
        float rut = max(ruts(ax, blur)*step(abs(ax), 1.4), ruts(az, blur)*step(abs(az), 1.4));
        gc *= 1.0 - rut*(0.55 - 0.3*soft)*(0.7 + 0.5*loopNoise(pos.xz*3.0, LOOP*3.0));
        gc += vec3(1.0,0.45,0.12)*(exp(-lane*lane*3.0) + exp(-cross_*cross_*3.0))*(0.07 + 0.24*E);
        gc += neonCol(loopNoise(pos.xz*0.25, LOOP*0.25))*pow(loopNoise(pos.xz*0.5, LOOP*0.5), 3.0)*(0.04 + 0.30*E);
        gc += (traffic(ax, pos.z, t, tg) + traffic(az, pos.x, t, tg))*0.6;
        // glints on the crystals, flashing on the beat
        float glint = step(0.985, hash21(vec2(floor(pos.x*14.0), mod(floor(pos.z*14.0), LOOP*14.0))));
        gc += vec3(0.8,0.9,1.0)*glint*(1.0 - smoothstep(0.02, 0.07, blur))*(0.12 + 0.7*kick);
        float fog = 1.0 - exp(-tg*1.25*FOG);
        col = mix(gc, haze, fog);
    }

    float bank = fbm(q*vec2(2.2, 4.5) + vec2(t*0.04, -t*0.015));
    col = mix(col, haze*1.15, smoothstep(0.3, 0.75, bank)*0.33*(1.0 - exp(-min(min(th, tg), 150.0)*FOG)));

    // spinners cruising the avenue
    float depth = min(th, tg);
    for (int i = 0; i < 4; i++) {
        float fi = float(i);
        float dir = mod(fi, 2.0)*2.0 - 1.0;
        float ahead = mod(fi*23.0 + dir*t*(2.5 + fi), 64.0);
        vec3 sp = vec3((hash21(vec2(fi, 3.0)) - 0.5)*3.2, 3.0 + fi*3.5, ro.z + ahead);
        for (int j = 0; j < 2; j++) {
            vec3 v = sp + vec3(float(j)*0.7 - 0.35, 0.0, 0.0) - ro;
            float s = dot(v, rd);
            if (s > 0.0 && s < depth) {
                vec3 off = v - rd*s;
                float d = length(off*vec3(1.0, 2.0, 1.0));
                vec3 lc = dir > 0.0 ? vec3(1.0,0.15,0.08) : vec3(0.7,0.88,1.0);
                float fade = smoothstep(64.0, 48.0, ahead)*smoothstep(0.0, 5.0, ahead);
                float flare = exp(-abs(off.y)*30.0 - length(off.xz)*2.5);
                col += lc*(1.3*exp(-d*d*90.0) + 0.16*exp(-d*5.0) + 0.5*flare)*fade;
            }
        }
    }

    // snow
    for (int i = 0; i < 7; i++) {
        float fi = float(i);
        float phase = fi/7.0 + mod(t*0.17, 64.0);
        float near_ = fract(phase);
        float sc = mix(30.0, 3.5, sqrt(near_));
        vec2 r = q*sc + vec2(0.35*sin(t*0.6 + fi*2.1), mod(t*(0.9 + 0.12*fi), 64.0));
        vec2 c = floor(r);
        vec2 key = vec2(c.x, mod(c.y, 64.0)) + vec2(fi*31.0, mod(floor(phase), 64.0)*17.0);
        vec2 at = 0.3 + 0.4*vec2(hash21(key + 1.3), hash21(key + 7.9));
        at.x += 0.08*sin(t*1.7 + 6.0*hash21(key));
        float size = 0.05 + 0.07*hash21(key + 3.1);
        float d = length(fract(r) - at);
        float flake = smoothstep(size, size*(0.1 + 0.5*(1.0 - near_)), d)*step(0.62 - 0.32*hi, hash21(key + 5.5));
        float fade = smoothstep(0.0, 0.2, near_)*smoothstep(1.0, 0.75, near_);
        col = mix(col, vec3(0.78,0.85,0.96), flake*fade*(0.75 - 0.35*near_));
    }

    col *= 1.0 - 0.35*dot(p, p);
    col = col/(1.0 + 0.18*col)*1.12;
    return clamp(col, 0.0, 1.0) * (0.2 + 0.8*uActive);
}
