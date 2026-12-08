// The snow each unit presses on the lane during a fight, kept from frame to frame (feedback): r
// is how much is pressed, 0 to 1. Each unit presses it by its gait, from where it stood the frame
// before to where it stands (_UnitsInfo w: the gait, with its body's radius in map units as the
// fraction, from the plugin's gaits.py; a unit of a type given none walks). The snow is shallow:
// a unit on foot presses a footprint each stride, left and right of its way in turn, and the snow
// round it a little. Prints add up: where many steps fall, the snow is trodden to slush. A rolling unit cuts a rut under each
// wheel (three wheels, two in front and one centred at the back, or a cart's four) or a tank's two
// tracks, tread bars across them. A slithering unit leaves a smooth trough as wide as its body (a
// snake), its two hands' prints each stride and the groove of the tail it drags behind (a
// crawler), one thin groove (a body standing on a spike), or two smooth troughs where a tank's
// tracks would run. A big body steps: two three-toed feet under its sides, left and right in
// turn, or six legs reaching out from it in two tripods (the front and back legs of one side with
// the middle leg of the other, then the other three), whose prints gather in threes along each
// side. Steps fall a stride apart along the way a unit
// walks, however its speed changes. A rolling or slithering unit standing still faces down the
// lane.
// Falling snow fills the trails back slowly (_Refill a second). Out of a fight (_Phase 0) the lane
// is fresh snow. Flying units leave no trace. g and b keep the shape of the wind-blown drifts
// SnowShow draws on top (their noise less 0.5, from -0.5 to 0.5: g rounded down to a 1024th, b the
// rest in 1024ths, so a half float keeps it), worked out on the first frame (a still 0) and kept
// since.
Shader "BetterLaneSkins/Snow"
{
    Properties
    {
        _MainTex ("Last frame", 2D) = "black" {}
        _Spread ("Footprints' spread either side of the way, in body radii", Float) = 0.4
        _Print ("How deep a footprint presses, 0 to 1", Float) = 0.5
        _Trample ("How deep a step presses the snow round it, 0 to 1", Float) = 0.1
        _TrampleSize ("Half width of the snow a step presses round it, in footprints", Float) = 3
        _FootSize ("Footprint size in px", Float) = 2.2
        _Stride ("Stride in px", Float) = 7
        _Rut ("How deep a wheel or a track clears, 0 to 1", Float) = 0.95
        _WheelWidth ("Wheel rut half width, in body radii", Float) = 0.16
        _TrackWidth ("Track half width, in body radii", Float) = 0.3
        _Tread ("Tread bar spacing in px", Float) = 3.5
        _Slither ("How deep a slithering body clears, 0 to 1", Float) = 0.85
        _SnakeWidth ("Snake trail half width, in body radii", Float) = 0.7
        _TailWidth ("Tail groove half width, in body radii", Float) = 0.22
        _SpikeWidth ("Spike groove half width, in body radii", Float) = 0.14
        _Still ("Speed in px a second under which a unit stands still", Float) = 3
        _Refill ("Snow falling back, a second", Float) = 0.01
        _DriftScale ("Drift scale in px", Float) = 120
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 3.5
            #include "UnityCG.cginc"
            #include "Flight.cginc"

            #define MAX_UNITS 64
            // The gaits, as the plugin numbers them (gaits.py).
            #define FEET 1
            #define TRIKE 2
            #define TRACKS 3
            #define CART 4
            #define SNAKE 5
            #define CLAWS 6
            #define SPIKE 7
            #define TWIN 8
            #define WIDE_FEET 9
            #define SIX_FEET 10

            sampler2D _MainTex;
            float4 _MainTex_TexelSize;
            float _Phase, _UnitCount, _Spread, _Print, _Trample, _TrampleSize, _FootSize, _Stride, _Refill, _DriftScale;
            float _Rut, _WheelWidth, _TrackWidth, _Tread, _Slither, _SnakeWidth, _TailWidth, _SpikeWidth, _Still;
            float4 _Units[MAX_UNITS];
            float4 _UnitsInfo[MAX_UNITS];

            float hash(float2 p) { return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }

            float vnoise(float2 p)
            {
                float2 i = floor(p);
                float2 f = frac(p);
                float2 u = f * f * (3.0 - 2.0 * f);
                return lerp(lerp(hash(i), hash(i + float2(1, 0)), u.x), lerp(hash(i + float2(0, 1)), hash(i + float2(1, 1)), u.x), u.y);
            }

            float fbm(float2 p)
            {
                float s = 0.0;
                float a = 0.5;
                for (int i = 0; i < 4; i++)
                {
                    s += a * vnoise(p);
                    p = float2(1.6 * p.x - 1.2 * p.y, 1.2 * p.x + 1.6 * p.y);
                    a *= 0.5;
                }
                return s / 0.9375;
            }

            // A unit's place in px, y down as the texture is read.
            float2 px(float2 uv) { return float2(uv.x, 1.0 - uv.y) * _MainTex_TexelSize.zw; }

            // The drifts at a point in px: wind-shaped ridges across the lane.
            float drifts(float2 p)
            {
                float2 q = float2(0.8 * p.x - 0.6 * p.y, 0.6 * p.x + 0.8 * p.y) / max(_DriftScale, 1.0);
                q.y *= 2.2;
                return fbm(q) - 0.5;
            }

            // How far p lies from the segment a to b, in px.
            float segment(float2 p, float2 a, float2 b)
            {
                float2 ab = b - a;
                float along = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
                return length(p - a - ab * along);
            }

            // The step unit k takes going from a to b (px), one each `stride` px, counted from the
            // lane's edge; -1 when it takes none. The strides are counted along the lane, or across
            // it for a unit going more across than along, so the steps keep their spacing at any
            // speed.
            float stepOf(int k, float2 a, float2 b, float stride)
            {
                bool across = abs(b.x - a.x) > abs(b.y - a.y);
                float phase = hash(float2(k, 3.7));
                float now = (across ? b.x : b.y) / stride + phase;
                float before = (across ? a.x : a.y) / stride + phase;
                if (floor(now) == floor(before)) { return -1.0; }
                return floor(max(now, before));
            }

            // Whether unit k sets a foot down going from a to b: 1 and -1 in turn, else 0.
            float stepped(int k, float2 a, float2 b, float stride)
            {
                float n = stepOf(k, a, b, stride);
                if (n < 0.0) { return 0.0; }
                return fmod(n, 2.0) < 0.5 ? 1.0 : -1.0;
            }

            // A print at `at`, its half length along f and half width across in `size`.
            float stamp(float2 p, float2 at, float2 f, float2 size)
            {
                float2 q = p - at;
                float2 l = float2(dot(q, f), dot(q, float2(-f.y, f.x)));
                return smoothstep(1.0, 0.6, length(l / size));
            }

            // A toe from a to b, w0 px in half width at a, tapering to w1 at its tip.
            float toe(float2 p, float2 a, float2 b, float w0, float w1)
            {
                float2 ab = b - a;
                float along = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
                float w = lerp(w0, w1, along);
                return smoothstep(w, w * 0.5, length(p - a - ab * along));
            }

            // A three-toed foot whose heel is at `at`, facing f, for a body R px in radius: a broad
            // pad and three long toes, thick where they leave it and tapering to a point, the middle
            // one straight ahead and the others 35 degrees out, shorter.
            float clawed(float2 p, float2 at, float2 f, float R)
            {
                float2 s = float2(-f.y, f.x);
                float cut = stamp(p, at, f, max(float2(0.24, 0.28) * R, float2(_FootSize, _FootSize)));
                float w0 = max(0.22 * R, 1.6);
                float w1 = max(0.035 * R, 0.5);
                cut = max(cut, toe(p, at, at + f * 0.75 * R, w0, w1));
                [unroll] for (int c = -1; c <= 1; c += 2)
                {
                    float2 dir = f * 0.819 + s * (0.574 * c);
                    cut = max(cut, toe(p, at, at + dir * 0.6 * R, w0, w1));
                }
                return cut;
            }

            // A print laid on the snow already pressed: prints add up.
            float press(float t, float print) { return 1.0 - (1.0 - t) * (1.0 - print); }

            // The rut a wheel `w` px wide cuts at `at` in the unit's frame (along f, then across to
            // its left, s), rolled from a to b.
            float rut(float2 p, float2 a, float2 b, float2 f, float2 s, float2 at, float w)
            {
                float2 o = f * at.x + s * at.y;
                return smoothstep(w, w * 0.6, segment(p, a + o, b + o));
            }

            // What a rolling, slithering or stepping unit presses at p, from a to b along f (its left
            // s), its body R px in radius, on snow pressed t already.
            float rolled(float t, float gait, int k, float2 p, float2 a, float2 b, float2 f, float2 s, float R, float speed)
            {
                float w = max(R * _WheelWidth, 1.0);
                float cut = 0.0;
                if (gait == TRIKE)
                {
                    cut = max(rut(p, a, b, f, s, float2(0.45, 0.62) * R, w), rut(p, a, b, f, s, float2(0.45, -0.62) * R, w));
                    cut = max(cut, rut(p, a, b, f, s, float2(-0.55, 0.0) * R, w));
                    return max(t, cut * _Rut);
                }
                if (gait == CART)
                {
                    [unroll] for (int side = -1; side <= 1; side += 2)
                    {
                        cut = max(cut, rut(p, a, b, f, s, float2(0.5, 0.6 * side) * R, w));
                        cut = max(cut, rut(p, a, b, f, s, float2(-0.5, 0.6 * side) * R, w));
                    }
                    return max(t, cut * _Rut);
                }
                if (gait == TRACKS)
                {
                    // Each track lies along the body, from 0.6 of its radius behind its centre to 0.6
                    // ahead. A moving unit presses the strip its tracks leave behind them, and a tread
                    // bar across each track whenever it has gone one bar's spacing. A unit standing
                    // still presses its whole tracks.
                    float tw = max(R * _TrackWidth, 1.2);
                    float2 reach = f * R * 0.6;
                    bool moving = speed >= _Still;
                    bool bar = moving && stepped(k, a, b, max(_Tread, 1.0)) != 0.0;
                    [unroll] for (int side = -1; side <= 1; side += 2)
                    {
                        float2 o = s * (0.55 * R * side);
                        float2 back = b + o - reach;
                        float d = moving ? segment(p, a + o - reach, back) : segment(p, back, b + o + reach);
                        cut = max(cut, smoothstep(tw, tw * 0.7, d) * 0.55);
                        if (bar)
                        {
                            float2 q = p - back;
                            cut = max(cut, smoothstep(0.9, 0.4, abs(dot(q, f))) * smoothstep(tw, tw * 0.7, abs(dot(q, s))));
                        }
                    }
                    return max(t, cut * _Rut);
                }
                if (gait == SNAKE)
                {
                    // One trough as wide as the body, deepest along its middle, the body laid out
                    // behind its centre and a little ahead.
                    float sw = max(R * _SnakeWidth, 1.5);
                    float d = segment(p, a - f * R * 0.7, b + f * R * 0.4) / sw;
                    return max(t, smoothstep(1.0, 0.15, d) * _Slither);
                }
                if (gait == CLAWS)
                {
                    // The tail dragged behind the body, and both hands set down in front each stride.
                    float tail = max(R * _TailWidth, 1.0);
                    t = max(t, smoothstep(tail, tail * 0.5, segment(p, a - f * R * 1.0, b - f * R * 0.35)) * _Slither);
                    if (speed >= _Still && stepped(k, a, b, max(_Stride, 1.0)) != 0.0)
                    {
                        float2 hand = max(float2(0.34, 0.3) * R, float2(_FootSize * 0.9, _FootSize * 0.8));
                        cut = max(stamp(p, b + f * 0.55 * R + s * 0.6 * R, f, hand), stamp(p, b + f * 0.55 * R - s * 0.6 * R, f, hand));
                        t = press(t, cut * _Print);
                    }
                    return t;
                }
                if (gait == TWIN)
                {
                    // Two smooth troughs, one each side where a tank's tracks would run, the body
                    // laid out over 0.6 of its radius behind its centre and ahead.
                    float tw = max(R * _TrackWidth, 1.2);
                    float2 reach = f * R * 0.6;
                    [unroll] for (int side = -1; side <= 1; side += 2)
                    {
                        float2 o = s * (0.55 * R * side);
                        cut = max(cut, smoothstep(1.0, 0.15, segment(p, a + o - reach, b + o + reach) / tw));
                    }
                    return max(t, cut * _Slither);
                }
                if (gait == WIDE_FEET)
                {
                    // Two three-toed feet under the body's sides, 0.6 radii out, their heels 0.35
                    // radii behind its centre, step each body radius gone.
                    if (speed < _Still) { return t; }
                    float side = stepped(k, a, b, max(_Stride, R));
                    if (side == 0.0) { return t; }
                    return press(t, clawed(p, b - f * 0.35 * R + s * side * 0.6 * R, f, R) * _Print);
                }
                if (gait == SIX_FEET)
                {
                    // Six legs in two tripods, one set down each step L (1.2 radii): the front and
                    // back legs of one side, 0.57 L ahead and behind and 0.8 radii out, with the
                    // middle leg of the other side, 0.9 radii out. Along each side the prints fall
                    // in threes, the back leg's of one tripod, the middle leg's of the other and
                    // the front leg's of the next, a little off their lines as real legs land.
                    if (speed < _Still) { return t; }
                    float L = 1.2 * R;
                    float n = stepOf(k, a, b, max(_Stride, L));
                    if (n < 0.0) { return t; }
                    float2 l = s * (fmod(n, 2.0) < 0.5 ? 1.0 : -1.0);
                    float2 tip = max(float2(0.11, 0.08) * R, float2(_FootSize * 0.8, _FootSize * 0.6));
                    float2 legs[3] = { f * 0.57 * L + l * 0.8 * R, -f * 0.57 * L + l * 0.8 * R, -l * 0.9 * R };
                    [unroll] for (int leg = 0; leg < 3; leg++)
                    {
                        float2 off = float2(hash(float2(n, leg + 0.5)), hash(float2(leg + 7.1, n))) - 0.5;
                        float2 at = b + legs[leg] + f * off.x * 0.16 * R + s * off.y * 0.16 * R;
                        cut = max(cut, stamp(p, at, f, tip));
                    }
                    return press(t, cut * _Print);
                }
                // SPIKE: one thin groove.
                float sp = max(R * _SpikeWidth, 0.9);
                return max(t, smoothstep(sp, sp * 0.5, segment(p, a, b)) * _Rut);
            }

            float4 frag(v2f_img i) : SV_Target
            {
                float2 p = px(i.uv);
                float4 last = tex2D(_MainTex, i.uv);
                float2 drift = last.gb;
                if (last.a < 0.5)
                {
                    float d = drifts(p);
                    drift.x = floor(d * 1024.0) / 1024.0;
                    drift.y = (d - drift.x) * 1024.0;
                }
                if (_Phase < 0.5) { return float4(0, drift, 1); }
                float dt = min(unity_DeltaTime.x, 0.1);
                float2 size = _MainTex_TexelSize.zw;
                float t = max(last.r - _Refill * dt, 0.0);
                int count = (int)_UnitCount;
                [loop] for (int k = 0; k < MAX_UNITS; k++)
                {
                    if (k >= count) { break; }
                    float4 info = _UnitsInfo[k];
                    if (flies(info)) { continue; }
                    float gait = info.w > 0.0 ? floor(info.w) : FEET;
                    float2 b = px(_Units[k].xy);
                    float2 v = _Units[k].zw * float2(1.0, -1.0) * size;
                    float speed = length(v);
                    float2 off = p - b;
                    [branch] if (gait != FEET)
                    {
                        // The body's radius in px: the fraction of w in map units, ProLeak's
                        // radius (x) being half a map unit; half a map unit when the plugin gave none.
                        float body = frac(info.w);
                        float R = max((body > 0.0 ? body : 0.5) * 2.0 * info.x * size.x, 2.0);
                        // Every gait's trail lies within 1.8 body radii of the path.
                        float reach = R * 1.8 + speed * dt + 1.0;
                        if (dot(off, off) >= reach * reach) { continue; }
                        float2 f = speed >= _Still ? v / speed : float2(0.0, 1.0);
                        t = rolled(t, gait, k, p, b - v * dt, b, f, float2(-f.y, f.x), R, speed);
                        continue;
                    }
                    // A footprint as a stride is crossed, to the left and right of the way in turn.
                    float spread = max(info.x * size.x * _Spread, 1.0);
                    float far = spread + _FootSize * 1.5 * max(_TrampleSize, 1.0) + 1.0;
                    if (speed < 0.5 || dot(off, off) >= far * far) { continue; }
                    float side = stepped(k, b - v * dt, b, max(_Stride, 1.0));
                    if (side == 0.0) { continue; }
                    float2 f = v / speed;
                    float2 foot = b + float2(-f.y, f.x) * side * spread;
                    float2 sole = float2(_FootSize * 1.5, _FootSize * 0.8);
                    t = press(t, stamp(p, foot, f, sole) * _Print);
                    t = press(t, smoothstep(1.0, 0.0, length(p - foot) / (sole.x * _TrampleSize)) * _Trample);
                }
                return float4(t, drift, 1);
            }
            ENDCG
        }
    }
}
