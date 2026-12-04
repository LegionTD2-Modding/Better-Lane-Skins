// Shallow water over the lane, out to its walls, running out onto a narrow sandy beach past each
// end of the build grid; towards the edges of the lane's skin both fade out, in rounded corners.
// The bed shelves from both beaches down to the deepest water mid-lane. Sand covers it near the
// shores and between the stones of the lane's own skin (_Floor), which come out of it further
// down. Seen through the water the bed is bent by the ripples, loses its reds and blurs with
// depth, and carries the caustics the sun focuses through the surface, sharp in the shallows and
// broad in the deep. The surface reflects the sky and glints in the sun; wind waves run over it,
// calmer in a build phase. At each end the swell bunches up as the water shallows, breaks into
// foam and runs up the beach, each wave to its own height; the backwash leaves lacy foam and wet
// sand that dries over a few seconds. Each walking unit pushes a bow wave, leaves a trough behind
// it, sends rings out from where it stepped and churns foam round its feet and in its trail; a
// unit standing still only stirs the water. The blood shed on the lane (_MainTex, kept by
// Blood.shader: the attackers' in its left half, the defenders' in its right, each its amount and
// its colour times the amount) hangs in the water in thick dark clouds, bent by the ripples and
// thinning to a murk of its colour at their edges; oil floats as a dark film with bands of colour
// on it. The water is clearer when the lane holds (_Cleared).
// Flying units leave it still. Each lane's _Lane moves its waves, caustics, bed, surf, foam and
// blood, so that no two lanes ripple alike. Lengths are in blocks.
Shader "BetterLaneSkins/Water"
{
    Properties
    {
        _MainTex ("Blood (Blood.shader's state)", 2D) = "black" {}
        _Floor ("The lane's skin (ProLeak sets it)", 2D) = "black" {}
        _Depth ("Depth in the middle", Float) = 1.4
        _Clarity ("Clarity", Float) = 1
        _Waves ("Wind waves", Float) = 1
        _RingSpeed ("Ring speed (blocks/s)", Float) = 1.3
        _RingLife ("Ring life (s)", Float) = 1.7
        _RippleAmp ("Ripple amplitude", Float) = 1
        _Refraction ("Refraction (blocks)", Float) = 2.5
        _CausticScale ("Caustic cell (blocks)", Float) = 3
        _CausticIntensity ("Caustic intensity", Float) = 2
        _CausticSpeed ("Caustic speed", Float) = 0.5
        _Foam ("Foam", Float) = 1
        _Surf ("Surf", Float) = 1
        _Cleared ("Cleared, 0 or 1", Float) = 0
        _Grid ("The build grid on the texture (ProLeak sets it)", Vector) = (0, 0, 1, 1)
        _Block ("One block on the texture (ProLeak sets it)", Vector) = (0.04, 0.04, 0, 0)
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.5
            #include "UnityCG.cginc"
            #include "Flight.cginc"

            #define MAX_UNITS 64
            #define RINGS 6
            #define WAVES 7
            #define TAU 6.2831853

            sampler2D _MainTex;
            sampler2D _Floor;
            float4 _MainTex_TexelSize;
            float _LaneTime, _Phase, _UnitCount, _Lane;
            float4 _Units[MAX_UNITS];
            float4 _UnitsInfo[MAX_UNITS];
            float _Depth, _Clarity, _Waves, _RingSpeed, _RingLife, _RippleAmp, _Refraction;
            float _CausticScale, _CausticIntensity, _CausticSpeed, _Foam, _Surf, _Cleared;
            float4 _Grid;
            float4 _Block;

            // Light absorbed per unit of depth, red first, and the colour the water scatters back.
            static const float3 ABSORB = float3(0.9, 0.28, 0.2);
            static const float3 SCATTER = float3(0.003, 0.03, 0.04);
            // Blood where it is thick: this share of the murk a thin cloud of it makes of the water.
            static const float THICK = 0.125;
            // The oil's colour (Blood.shader's), whose film shows a sheen.
            static const float3 OIL = float3(0.1, 0.085, 0.06);
            static const float3 SAND_DRY = float3(0.4, 0.31, 0.18);
            static const float3 SAND_WET = float3(0.2, 0.15, 0.085);
            static const float3 LIP = float3(0.03, 0.11, 0.1);
            static const float3 FOAM = float3(0.82, 0.86, 0.86);
            // The sky the surface reflects: brighter towards the sun.
            static const float3 SKY = float3(0.08, 0.13, 0.21);
            static const float3 SKY_SUN = float3(0.32, 0.35, 0.38);
            static const float3 SUN = float3(1.0, 0.95, 0.85);
            // Towards the camera and towards the sun, x across the lane, y down it, z up.
            static const float3 VIEW = float3(0.0, 0.5, 0.866);
            static const float3 LIGHT = float3(-0.38, -0.42, 0.824);
            // Wind waves' gravity, in blocks per s^2: a wave twice as long runs 1.4 times as fast.
            static const float GRAVITY = 1.8;
            // The surf: the mean waterline this far past the grid's ends, a wave every period (s),
            // running up the beach this far at most, over this part of its period.
            static const float SHORE = 0.5;
            static const float SURF_PERIOD = 5.0;
            static const float RUNUP = 0.8;
            static const float SURF_RISE = 0.3;
            // How round the beach's outer corners are, in blocks.
            static const float BEACH_CORNER = 1.8;
            // How much further in from the sides the beach fades, at its far edge.
            static const float BEACH_TAPER = 0.5;

            float hash1(float n) { return frac(sin(n * 91.345) * 43758.5453); }

            struct v2f
            {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                // What depends on the lane alone, the same for every pixel: where its random
                // patterns start, and how far its caustics are moved in space and time.
                nointerpolation float4 seeds : TEXCOORD1;
            };

            v2f vert(appdata_img v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = v.texcoord;
                o.seeds = float4(float2(hash1(_Lane + 0.37), hash1(_Lane + 1.91)) * 97.0,
                                 hash1(_Lane + 2.53) * 19.0, hash1(_Lane + 3.17) * 300.0);
                return o;
            }

            // A hash of a lattice point with no short period along either axis.
            float hash21(float2 p)
            {
                float3 p3 = frac(float3(p.x, p.y, p.x) * 0.1031);
                p3 += dot(p3, p3.yzx + 33.33);
                return frac((p3.x + p3.y) * p3.z);
            }

            float noise(float2 p)
            {
                float2 i = floor(p);
                float2 f = frac(p);
                float2 s = f * f * (3.0 - 2.0 * f);
                return lerp(lerp(hash21(i), hash21(i + float2(1, 0)), s.x),
                            lerp(hash21(i + float2(0, 1)), hash21(i + float2(1, 1)), s.x), s.y);
            }

            // A texture point in blocks (y down the lane), and back.
            float2 toBlocks(float2 uv) { return float2(uv.x, 1.0 - uv.y) / max(_Block.xy, 1e-4); }
            float2 toUv(float2 offset) { return float2(offset.x, -offset.y) * max(_Block.xy, 1e-4); }

            // Wind waves: their height and its slope (x, y), each a peaked crest running with the
            // speed its length gives it in deep water.
            float3 windWaves(float2 q, float t)
            {
                float3 sum = 0;
                float wavelength = 2.4;
                float steep = 0.05;
                for (int i = 0; i < WAVES; i++)
                {
                    float angle = 0.3 + 0.9 * sin(i * 2.39);
                    float2 dir = float2(sin(angle), cos(angle));
                    float k = TAU / wavelength;
                    float theta = dot(dir, q) * k - sqrt(GRAVITY * k) * t + i * 1.71;
                    float crest = exp(sin(theta) - 1.0);
                    float a = steep / k;
                    sum += a * crest * float3(1.0, cos(theta) * k * dir);
                    wavelength *= 0.71;
                    steep *= 0.86;
                }
                return sum;
            }

            // The network of light the surface focuses on the bed.
            float caustic(float2 p, float t)
            {
                float2 i = p;
                float c = 1.0;
                for (int n = 0; n < 5; n++)
                {
                    float s = t * (1.0 - 3.5 / (n + 1.0));
                    i = p + float2(cos(s - i.x) + sin(s + i.y), sin(s - i.y) + cos(s + i.x));
                    c += 1.0 / length(float2(p.x / sin(i.x + s), p.y / cos(i.y + s)) * 0.005);
                }
                c = 1.17 - pow(c / 5.0, 1.4);
                return pow(abs(c), 8.0);
            }

            // A unit in blocks: where it stands, its velocity, its footprint.
            void unitAt(int i, out float2 pos, out float2 vel, out float radius)
            {
                float2 b = max(_Block.xy, 1e-4);
                pos = float2(_Units[i].x, 1.0 - _Units[i].y) / b;
                vel = float2(_Units[i].z, -_Units[i].w) / b;
                // A unit just placed has jumped there: its velocity says nothing.
                float speed = length(vel);
                vel *= speed > 6.0 ? 6.0 / speed : 1.0;
                radius = max(_UnitsInfo[i].x / b.x, 0.15);
            }

            // An elliptic mound of height a at c, sa long along dir and sc across: its height and slope.
            float3 mound(float2 rel, float2 dir, float a, float sa, float sc)
            {
                float2 perp = float2(-dir.y, dir.x);
                float al = dot(rel, dir) / sa;
                float ac = dot(rel, perp) / sc;
                float g = a * exp(-(al * al + ac * ac));
                return g * float3(1.0, -2.0 * (al / sa * dir + ac / sc * perp));
            }

            // What the units do to the water at q: its height and slope, and the foam they churn.
            float4 unitWater(float2 q, float t)
            {
                float3 sum = 0;
                float foam = 0;
                float life = max(_RingLife, 0.05);
                float cycle = t / life;
                int count = (int)_UnitCount;
                [loop] for (int i = 0; i < MAX_UNITS; i++)
                {
                    if (i >= count) { break; }
                    if (flies(_UnitsInfo[i])) { continue; }
                    float2 pos, vel;
                    float radius;
                    unitAt(i, pos, vel, radius);
                    float2 rel = q - pos;
                    float speed = length(vel);
                    float reach = radius + (_RingSpeed + speed) * life + 0.5;
                    if (dot(rel, rel) > reach * reach) { continue; }
                    float walk = saturate(speed / 1.5);
                    float seed = hash1(i + 1.0 + _Lane * 17.0);
                    float amp = 0.02 * _RippleAmp * (0.15 + 0.85 * walk);
                    [loop] for (int j = 0; j < RINGS; j++)
                    {
                        float phase = frac(cycle + (j + seed) / RINGS);
                        float age = phase * life;
                        // Each ring spreads from where the unit stepped 'age' seconds ago, its
                        // waves longer and its front wider as it goes.
                        float2 rc = q - (pos - vel * age);
                        float r = radius * 0.8 + _RingSpeed * age;
                        float wide = 0.16 + 0.4 * age;
                        // Four widths off its front a ring moves the water by nothing a pixel shows.
                        float outer = r + 4.0 * wide;
                        float inner = max(r - 4.0 * wide, 0.0);
                        float d2 = dot(rc, rc);
                        if (d2 > outer * outer || d2 < inner * inner) { continue; }
                        float dist = sqrt(d2);
                        float d = dist - r;
                        float w2 = wide * wide;
                        float k = TAU / (0.18 + 0.22 * age);
                        float env = amp * smoothstep(0.0, 0.08, phase) * (1.0 - phase) * (1.0 - phase) * rsqrt(1.0 + r / radius);
                        float g = env * exp(-d * d / w2);
                        float cs = cos(k * d);
                        float sn = sin(k * d);
                        sum += float3(g * cs, g * (-k * sn - 2.0 * d / w2 * cs) * rc / max(dist, 1e-3));
                    }
                    // Past seven footprints and the trail it walked, its bow wave, trough and foam add
                    // nothing; only its rings reach further.
                    if (dot(rel, rel) > pow(7.3 * radius + 0.7 * speed + 0.7, 2.0)) { continue; }
                    // The water piled up ahead of it, and the trough it leaves behind.
                    float2 dir = speed > 1e-3 ? vel / speed : float2(0.0, 1.0);
                    float push = 0.05 * _RippleAmp * walk * radius;
                    sum += mound(rel - dir * radius * 0.75, dir, push, radius * 0.55, radius);
                    sum += mound(rel + dir * radius * 1.3, dir, -0.6 * push, radius * 1.5, radius * 0.7);

                    // Foam: a collar round its feet, thrown up in front as it walks, and the churned
                    // water of the trail it left over the last second.
                    float dist0 = length(rel);
                    float band = (dist0 - radius * 0.9) / (0.05 + 0.12 * walk);
                    float front = saturate(dot(rel / max(dist0, 1e-3), dir)) * walk;
                    foam += exp(-band * band) * (0.3 + 0.7 * front);
                    float2 trail = vel * 0.7;
                    float s = saturate(dot(-rel, trail) / max(dot(trail, trail), 1e-4));
                    float2 off = rel + trail * s;
                    float tw = radius * (0.35 + 0.5 * s);
                    foam += 0.6 * walk * (1.0 - s) * (1.0 - s) * exp(-dot(off, off) / (tw * tw));
                }
                return float4(sum, foam);
            }

            // How far up the beach wave n runs at a point along the shore: each wave to its own
            // height, in lobes along the shore.
            float runup(float n, float along, float end)
            {
                float wave = 0.65 + 0.7 * hash1(n * 1.37 + end * 11.0 + _Lane * 7.0);
                float lobes = 0.6 + 0.55 * noise(float2(along * 0.8, n * 3.1 + end * 7.0 + _Lane))
                            + 0.25 * noise(float2(along * 2.6, n * 1.7 + end * 3.0 + _Lane));
                return RUNUP * wave * lobes;
            }

            // The surf at one end of the lane (end, -1 or 1), x blocks from the mean waterline out
            // into the water: where the water's edge has run up to (xw, below 0 up the beach), the
            // slope along x of the wave coming in and how much its lip lets the light through, the
            // foam the surf throws, and how wet the sand is.
            void surf(float x, float along, float end, float t, out float xw, out float slope, out float lip, out float foam, out float wet)
            {
                float strength = max(_Surf, 0.0) * lerp(0.6, 1.0, _Phase);
                float clock = t / SURF_PERIOD + 0.12 * sin(along * 0.45) + 0.3 * noise(float2(along * 0.22, end * 5.0 + _Lane));
                float n = floor(clock);
                float p = clock - n;
                // The swash: up the beach fast, then back down, slowly at first; its edge ragged.
                float run = runup(n, along, end) * strength;
                float u = saturate((p - SURF_RISE) / (1.0 - SURF_RISE));
                float s = p < SURF_RISE ? sin(1.5708 * p / SURF_RISE) : 1.0 - u * u;
                xw = -run * s + 0.06 * s * (noise(float2(along * 4.0, clock * 2.0)) - 0.5);

                // How long ago a backwash left this point of the beach: this wave's once it has
                // turned, the last one's while this one still runs up.
                bool rising = p < SURF_RISE;
                float last = run;
                [branch] if (rising) { last = runup(n - 1.0, along, end) * strength; }
                float reach = saturate(-x / max(last, 1e-3));
                float left = SURF_RISE + sqrt(1.0 - reach) * (1.0 - SURF_RISE);
                float since = (rising ? p + 1.0 - left : max(p - left, 0.0)) * SURF_PERIOD;
                float reached = smoothstep(-last - 0.05, -last + 0.05, x) * step(x, xw);
                wet = max(reached * exp(-since / 2.5), 0.4 * smoothstep(-1.4 * RUNUP * strength, 0.0, x));

                // The wave coming in slows and steepens as the water shallows, so its crests bunch up
                // towards the shore; it rises, breaks into a foaming bore, and reaches the shore as
                // the swash begins. phi runs from its crest's steep face (0) back to the next one.
                float xp = max(x, 0.02);
                float phi = frac(clock + 0.5 * sqrt(xp / 1.6));
                float height = 0.045 * strength * smoothstep(5.0, 1.0, x) * smoothstep(0.0, 0.5, x);
                float uf = saturate(phi / 0.06);
                float face = uf * uf * (3.0 - 2.0 * uf);
                float back = pow(1.0 - phi, 4.0);
                float dphi = 0.25 / sqrt(1.6 * xp);
                slope = height * (6.0 * uf * (1.0 - uf) / 0.06 * back - face * 4.0 * pow(1.0 - phi, 3.0)) * dphi;
                lip = height / 0.045 * face * pow(1.0 - phi, 12.0) * smoothstep(0.2, 0.9, x);

                // Foam where the crest breaks (here sooner, there later) and in the bore behind it,
                // at the swash's front, thinning out behind it, and in lace the backwash leaves on
                // the sand.
                float breaking = smoothstep(1.5, 0.4, x) * smoothstep(-0.3, 0.1, x) * (0.4 + 0.8 * noise(float2(along * 1.5, clock * 3.0)));
                foam = breaking * (2.2 * exp(-phi * 12.0) * face + 0.5 * exp(-phi * 3.0));
                float behind = x - xw;
                float front = behind / 0.1;
                float sheet = step(0.0, behind) * step(x, 0.4);
                foam += exp(-front * front) * (rising ? 1.1 : 0.55) + sheet * 0.45 * exp(-behind / 0.25);
                foam += step(x, xw) * reached * 0.6 * exp(-since / 1.2);
                foam *= strength;
            }

            // How much of a layer's blood is oil: 1 where its colour is the oil's, less as other
            // bloods mix in.
            float oilShare(float4 layer)
            {
                float3 colour = layer.a > 1e-4 ? layer.rgb / layer.a : float3(0.0, 0.0, 0.0);
                return saturate(1.0 - length(colour - OIL) * 5.0);
            }

            float4 frag(v2f i) : SV_Target
            {
                float t = _LaneTime;
                float2 q = toBlocks(i.uv);
                // Where this lane's random patterns start: far apart for any two lanes.
                float2 qs = q + i.seeds.xy;
                float clear = saturate(_Cleared);
                // Blocks in from the skin's ends, ragged: everything fades out before them.
                float inset = min(i.uv.y, 1.0 - i.uv.y) / max(_Block.y, 1e-4) + 0.35 * (noise(qs * 1.3 + 7.1) - 0.5);
                if (inset < 0.1) { return float4(0.0, 0.0, 0.0, 0.0); }

                // Along the lane: x blocks from the nearer end's mean waterline out into the water
                // (negative up the beach); end tells the two ends apart, and which way x runs on the
                // texture. The sand thins out a little past the highest the waves run up.
                float top = i.uv.y - _Grid.y;
                float bottom = _Grid.w - i.uv.y;
                float end = top < bottom ? -1.0 : 1.0;
                float x = min(top, bottom) / max(_Block.y, 1e-4) + SHORE;
                float middle = 0.5 * (_Grid.w - _Grid.y) / max(_Block.y, 1e-4) + SHORE;
                float rim = -(1.1 * RUNUP * max(_Surf, 0.0) + 0.25) + 0.35 * (noise(qs * 1.3) - 0.5);
                // Across the lane: blocks in from the skin's nearer side, where the lane's walls
                // stand, a little ragged.
                float side = min(i.uv.x, 1.0 - i.uv.x) / max(_Block.x, 1e-4) - 0.7 + 0.2 * (noise(qs * 1.3 + 3.7) - 0.5);
                // Towards the beach's far edge the sides draw in, so its corners melt away.
                side -= BEACH_TAPER * (1.0 - smoothstep(rim - 0.4, 1.0, x));
                if (x < rim - 0.4 || side < -1.0) { return float4(0.0, 0.0, 0.0, 0.0); }

                float xw, surfSlope, lip, surfFoam, wet;
                surf(x, qs.x, end, t, xw, surfSlope, lip, surfFoam, wet);
                float covered = smoothstep(xw - 0.01, xw + 0.04, x);

                // The bed: a beach shelving off from both ends to the deepest water mid-lane, higher
                // on the stones. Up the beach only the swash's thin sheet covers it.
                float stoneBed = tex2Dlod(_Floor, float4(i.uv, 0.0, 3.0)).a;
                float shelf = 1.0 - pow(1.0 - saturate(x / middle), 2.2);
                float bedDepth = _Depth * shelf * (0.85 + 0.3 * noise(qs * 0.3)) * (1.0 - 0.35 * stoneBed);
                float depth = covered * (bedDepth + 0.05 * saturate((x - xw) * 3.0));

                // The surface: wind waves out in the deep, the surf near the shore, the units' wakes.
                // Up the beach past the swash there is no water to move.
                float4 units = 0;
                float3 wind = 0;
                [branch] if (covered > 0.0)
                {
                    units = unitWater(q, t);
                    wind = windWaves(qs, t) * _Waves * lerp(0.4, 1.0, _Phase) * smoothstep(0.0, 3.0, x);
                }
                float2 slope = (wind.yz + units.yz) * covered;
                slope.y += end * surfSlope;
                float3 n = normalize(float3(-slope, 1.0));

                // The bed as the ripples bend it, blurred by the water over it.
                float2 bend = -n.xy * depth * _Refraction;
                float4 skin = tex2Dlod(_Floor, float4(i.uv + toUv(bend), 0.0, depth * 1.5));
                float stone = skin.a * saturate(dot(skin.rgb, float3(1.0, 1.0, 1.0)) * 40.0);

                // Sand: it buries the stones near the shore and fills the ground between them; its
                // grains, and the ripple marks the surf combs into it, fade into the deep.
                float bare = smoothstep(0.8, 2.6, x + 1.2 * (noise(qs * 0.45) - 0.5));
                float grain = 0.9 + 0.13 * noise(qs * 13.0) + 0.07 * noise(qs * 27.0 + 5.3);
                // The marks' crests wander across the lane and come in patches.
                float crest = x * 12.0 + 7.0 * noise(qs * 0.28) + 2.5 * noise(qs * 1.3 + 9.1)
                            + 1.4 * sin(qs.x * 1.9 + 6.0 * noise(qs * 0.4 + 3.3));
                float patches = smoothstep(0.3, 0.75, noise(qs * 0.7 + 1.7));
                float marks = sin(crest) * patches * smoothstep(0.1, 0.8, x) * exp(-depth * 1.2);
                float3 sand = lerp(SAND_DRY, SAND_WET, max(wet, covered)) * grain * (1.0 + 0.11 * marks);
                float3 bed = lerp(sand, skin.rgb, stone * bare);

                // The sun's light on the bed, gathered into caustics: sharp and bright in the
                // shallows, softer and fainter in the deep. Their strength depends on how far from 0
                // they are drawn, so the seed moves them only a few cells, and on in time.
                // The blood under the surface, in billows, hanging in the water: the ripples and
                // waves sway it as they bend the bed. Up the beach no water holds it.
                float4 theirs = 0;
                float4 ours = 0;
                float billows = 0.0;
                [branch] if (covered > 0.0)
                {
                    float2 seen = i.uv + toUv(bend * 0.9 + (wind.yz + units.yz) * 1.6);
                    float edge = _MainTex_TexelSize.x;
                    float across = clamp(seen.x, edge, 1.0 - edge) * 0.5;
                    theirs = tex2Dlod(_MainTex, float4(across, seen.y, 0.0, 0.0));
                    ours = tex2Dlod(_MainTex, float4(across + 0.5, seen.y, 0.0, 0.0));
                    [branch] if (theirs.a + ours.a > 0.0)
                    {
                        float2 curl = float2(noise(qs * 0.9 + t * 0.02), noise(qs * 0.9 + 4.7 - t * 0.02)) * 1.5;
                        billows = noise((qs + curl) * 1.6) * 0.55 + noise((qs + curl) * 3.9 + 2.3) * 0.3 + noise(qs * 9.0 - t * 0.04) * 0.15;
                    }
                }
                float4 shed = theirs + ours;
                float3 murk = shed.a > 1e-4 ? saturate(shed.rgb / shed.a) : float3(0.36, 0.045, 0.04);
                float blood = shed.a * (0.15 + 1.7 * billows * billows) * covered;
                float cloud = 1.0 - exp(-blood * 1.1);
                // How much of it is oil: each side's share, 1 where its colour is the oil's.
                float oily = (theirs.a * oilShare(theirs) + ours.a * oilShare(ours)) / max(shed.a, 1e-4);

                // The sun's light on the bed, gathered into caustics: sharp and bright in the
                // shallows, softer and fainter in the deep, none where no water covers the sand.
                // Their strength depends on how far from 0 they are drawn, so the lane moves them
                // only a few cells, and on in time.
                float3 light = 1.0;
                [branch] if (depth > 0.0)
                {
                    float2 warp = float2(noise(qs * 0.35), noise(qs * 0.35 + 5.2)) * 1.6;
                    float2 cp = (q + warp + bend * 2.0) / max(_CausticScale, 0.1) * TAU - 250.0 + i.seeds.z;
                    float ct = t * _CausticSpeed + 23.0 + i.seeds.w;
                    float3 caus = float3(caustic(cp, ct), caustic(cp + 0.04, ct), caustic(cp + 0.08, ct));
                    caus = lerp(caus, float3(0.15, 0.15, 0.15), saturate(depth * 0.45));
                    float focus = _CausticIntensity * smoothstep(0.0, 0.1, depth) * exp(-depth * 0.9)
                                * (1.0 + 0.5 * clear) * (1.0 - cloud);
                    light = 1.0 + (caus - 0.15) * focus;
                }

                // Down to the bed and back up: what reaches the eye, and what the water adds.
                float3 absorb = ABSORB * (1.0 - 0.4 * clear) / max(_Clarity, 0.05);
                float3 through = exp(-absorb * depth * 1.6);
                float3 colour = bed * light * through + SCATTER * (1.0 - through);
                colour *= lerp(float3(1.0, 1.0, 1.0), murk, saturate(cloud * 1.6));
                colour = lerp(colour, murk * THICK * (0.6 + 0.8 * billows), smoothstep(0.25, 0.85, cloud));

                // The sky the water reflects, and wet sand a little; the sun glinting on the water.
                float fresnel = 0.03 + 0.97 * pow(1.0 - saturate(dot(n, VIEW)), 5.0);
                float3 mirror = reflect(-VIEW, n);
                float3 sky = lerp(SKY, SKY_SUN, saturate(0.5 + 2.5 * dot(mirror.xy, normalize(LIGHT.xy))));
                colour = lerp(colour, sky, fresnel * covered + 0.06 * wet * (1.0 - covered));
                float facing = saturate(dot(n, normalize(LIGHT + VIEW)));
                colour += SUN * 2.5 * pow(facing, 900.0) * covered;
                // Oil's film on the surface: bands of colour that shift with the ripples and its
                // thickness, brightest where it thins out.
                [branch] if (oily > 0.0 && cloud > 0.03 && covered > 0.0)
                {
                    float film = (shed.a * 0.7 + dot(n.xy, float2(3.0, 5.0)) + 1.5 * noise(qs * 0.8 + t * 0.05)) * TAU;
                    float3 sheen = 0.5 + 0.5 * cos(film + float3(0.0, 2.1, 4.2));
                    colour += sheen * 0.16 * oily * smoothstep(0.03, 0.3, cloud) * (1.0 - 0.7 * smoothstep(0.45, 0.9, cloud)) * covered;
                }
                // The light through a breaking wave's thin lip.
                colour += LIP * lip * (1.0 - cloud);

                // Foam, broken into bubbles: only where the churn, at its most bubbly, can froth.
                [branch] if ((units.w * covered + surfFoam) * _Foam * 1.4 > 0.45)
                {
                    float bubbles = noise(qs * 7.0 + float2(0.0, t * 0.15)) * 0.6 + noise(qs * 17.0 - t * 0.3) * 0.4;
                    float lace = smoothstep(0.3, 0.7, noise(qs * 9.0 + t * 0.2) * 0.6 + noise(qs * 23.0 - t * 0.1) * 0.4);
                    float churn = (units.w * covered + surfFoam * (0.5 + 0.5 * lace)) * _Foam;
                    float froth = smoothstep(0.45, 0.9, churn * (0.3 + 1.1 * bubbles)) * 0.9;
                    colour = lerp(colour, FOAM, froth);
                }

                // The beach's far edge and the sides meet in rounded corners.
                float2 fromEdges = float2(x - (rim - 0.4), side + 1.0);
                float rounded = BEACH_CORNER - length(max(BEACH_CORNER - fromEdges, 0.0));
                return float4(saturate(colour), smoothstep(0.0, 0.5, rounded) * smoothstep(-1.0, -0.4, side) * smoothstep(0.1, 1.1, inset));
            }
            ENDCG
        }
    }
}
