// The blood in the water skin's lane, kept from frame to frame (feedback) in two layers side by
// side: the attackers' blood in the texture's left half, the defenders' in its right half, each
// over the whole lane. Each pixel holds how much there is (a) and that amount times its colour
// (rgb), so bloods of two colours mix as they meet. A unit that falls on the lane sheds a little
// round where it fell, in its kind's colour, into its side's layer (_Fallen and _FallenInfo: its
// type's value from the plugin, red, oil, green, purple, blue or dust, negative for a flier). A
// flier stirs no blood. Once the lane leaks (_Leak), each attacker still walking on it drags the
// blood of the lane's fallen defenders in its path along with it, and smears more of it round its
// feet, in the colour of the blood it walks through (never its own), more the more of the wave
// leaked: the leak smears the lane on its way to the king. The attackers' own blood fades out
// meanwhile. The water moves the blood all fight long: it sloshes to and fro with the waves, drifts
// on slow swirls and spreads, and every unit walking through it pushes it aside and pulls it along
// in its wake. It stays a while in a fight and washes out within seconds once the lane is cleared
// (_Cleared) or the fight is over (_Phase). The water skin (Water.shader) draws both layers. Each
// lane's _Lane moves its swirls and waves. Lengths are in blocks.
Shader "BetterLaneSkins/Blood"
{
    Properties
    {
        _MainTex ("Last frame", 2D) = "black" {}
        _Bleed ("Blood a second from a walking attacker", Float) = 1
        _Splash ("Blood a falling unit sheds", Float) = 1.4
        _Drag ("Share of a leaking attacker's speed the blood under it takes", Float) = 0.8
        _Stir ("Share of any walking unit's speed the blood round it takes", Float) = 0.35
        _Slosh ("How far the waves move the blood to and fro (blocks)", Float) = 0.12
        _Swirl ("Swirl speed (blocks/s)", Float) = 0.35
        _Spread ("Spread (blocks^2/s)", Float) = 0.01
        _Linger ("Share of the defenders' blood kept a second while leaked", Float) = 0.997
        _Fade ("Share of the attackers' blood kept a second while leaked", Float) = 0.55
        _Stay ("Share kept a second in a fight", Float) = 0.985
        _Leak ("Leak, 0 to 1", Float) = 0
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
            #define MAX_FALLEN 16
            // How long a fall sheds its blood, in seconds.
            #define SHED 0.35

            sampler2D _MainTex;
            float4 _MainTex_TexelSize;
            float _UnitCount, _FallenCount, _LaneTime, _Phase, _Lane;
            float4 _Units[MAX_UNITS];
            float4 _UnitsInfo[MAX_UNITS];
            float4 _Fallen[MAX_FALLEN];
            float4 _FallenInfo[MAX_FALLEN];
            float _Bleed, _Splash, _Drag, _Stir, _Slosh, _Swirl, _Spread, _Linger, _Fade, _Stay, _Leak, _Cleared;
            float4 _Grid;
            float4 _Block;

            float hash1(float n) { return frac(sin(n * 91.345) * 43758.5453); }

            struct v2f
            {
                float4 pos : SV_POSITION;
                float2 uv : TEXCOORD0;
                // What depends on the lane alone, the same for every pixel: where its swirls start,
                // and the direction of each of its three waves.
                nointerpolation float2 swirlAt : TEXCOORD1;
                nointerpolation float4 waves01 : TEXCOORD2;
                nointerpolation float2 wave2 : TEXCOORD3;
            };

            float2 waveDir(int n)
            {
                float angle = 0.3 + 0.9 * sin(n * 2.39 + _Lane);
                return float2(sin(angle), cos(angle));
            }

            v2f vert(appdata_img v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.uv = v.texcoord;
                o.swirlAt = float2(hash1(_Lane + 0.37), hash1(_Lane + 1.91)) * 97.0;
                o.waves01 = float4(waveDir(0), waveDir(1));
                o.wave2 = waveDir(2);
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

            // The colour each kind of blood tints the water, by the value the plugin gave the unit's
            // type: 1 red, 2 oil, 3 green, 4 purple, 5 blue, 6 dust; any other value bleeds red.
            float3 kindColour(float kind)
            {
                float nearest = floor(kind + 0.5);
                int k = (int)nearest;
                if (k == 2) { return float3(0.1, 0.085, 0.06); }
                if (k == 3) { return float3(0.16, 0.34, 0.05); }
                if (k == 4) { return float3(0.22, 0.06, 0.32); }
                if (k == 5) { return float3(0.06, 0.16, 0.42); }
                if (k == 6) { return float3(0.42, 0.34, 0.22); }
                return float3(0.36, 0.045, 0.04);
            }

            // A point of the lane (its texture's u and v) in one layer (0 the attackers', 1 the
            // defenders'): what the layer holds there, never reading across into the other half.
            float4 layerAt(float2 lane, float layer)
            {
                float edge = _MainTex_TexelSize.x;
                return tex2Dlod(_MainTex, float4((clamp(lane.x, edge, 1.0 - edge) + layer) * 0.5, lane.y, 0.0, 0.0));
            }

            // A lane point in blocks (y down the lane), and an offset in blocks back on the lane.
            float2 toBlocks(float2 uv) { return float2(uv.x, 1.0 - uv.y) / max(_Block.xy, 1e-4); }
            float2 toUv(float2 offset) { return float2(offset.x, -offset.y) * max(_Block.xy, 1e-4); }

            // The water's slow swirls: the curl of a drifting noise, so they neither gather the blood
            // nor thin it.
            float2 swirl(float2 q, float t, float2 start)
            {
                float2 at = q * 0.45 + start + float2(t * 0.03, -t * 0.02);
                float e = 0.05;
                float dx = noise(at + float2(e, 0.0)) - noise(at - float2(e, 0.0));
                float dy = noise(at + float2(0.0, e)) - noise(at - float2(0.0, e));
                return float2(dy, -dx) / (2.0 * e) * _Swirl;
            }

            // The waves' to and fro: the speed at which a few long crests carry the water back and
            // forth, its mean nothing.
            float2 slosh(float2 q, float t, v2f i)
            {
                float2 v = 0;
                [unroll] for (int n = 0; n < 3; n++)
                {
                    float2 dir = n == 0 ? i.waves01.xy : (n == 1 ? i.waves01.zw : i.wave2);
                    float k = 6.2831853 / (2.4 * pow(1.6, n));
                    float w = sqrt(1.8 * k);
                    v += dir * cos(dot(dir, q) * k - w * t + n * 1.71) * w;
                }
                return v * _Slosh / 3.0;
            }

            // A unit in blocks: where it stands and its footprint; then its velocity and how much it
            // walks (0 standing, 1 at a walk; a unit that jumped there walks none).
            void unitAt(int k, out float2 pos, out float r)
            {
                float2 b = max(_Block.xy, 1e-4);
                pos = float2(_Units[k].x, 1.0 - _Units[k].y) / b;
                r = max(_UnitsInfo[k].x / b.x, 0.15);
            }

            void unitMoves(int k, out float2 vel, out float walk)
            {
                float2 b = max(_Block.xy, 1e-4);
                vel = float2(_Units[k].z, -_Units[k].w) / b;
                float speed = length(vel);
                walk = smoothstep(0.15, 0.8, speed) * step(speed, 6.0);
            }

            float4 frag(v2f i) : SV_Target
            {
                float dt = min(unity_DeltaTime.x, 0.1);
                float layer = i.uv.x < 0.5 ? 0.0 : 1.0;
                bool attackers = layer < 0.5;
                float2 lane = float2(i.uv.x * 2.0 - layer, i.uv.y);
                float2 q = toBlocks(lane);
                bool leaked = _Leak > 0.0;
                bool dragging = leaked && !attackers;

                // Every unit walking through the water pulls the blood round it along and pushes it
                // aside at its bow; once leaked, the walking attackers drag the defenders' blood
                // under and round them along.
                float2 stir = 0;
                float2 drag = 0;
                float stirred = 0.0;
                float dragged = 0.0;
                int count = (int)_UnitCount;
                [loop] for (int k = 0; k < MAX_UNITS; k++)
                {
                    if (k >= count) { break; }
                    if (flies(_UnitsInfo[k])) { continue; }
                    float2 pos, vel;
                    float r, walk;
                    unitAt(k, pos, r);
                    float2 d = q - pos;
                    float reach = r * 1.6;
                    // Four reaches away a unit stirs the water less than the half-float state keeps.
                    if (dot(d, d) > 16.0 * reach * reach) { continue; }
                    unitMoves(k, vel, walk);
                    if (walk <= 0.0) { continue; }
                    float w = walk * exp(-dot(d, d) / (reach * reach));
                    float2 dir = vel / max(length(vel), 1e-3);
                    float2 aside = d - dir * dot(d, dir);
                    stir += w * (vel + aside / max(length(aside), 1e-3) * saturate(dot(d, dir) / reach + 0.5) * length(vel) * 0.5);
                    stirred += w;
                    if (_UnitsInfo[k].y < 0.0)
                    {
                        drag += w * vel;
                        dragged += w;
                    }
                }
                stir *= _Stir / max(stirred, 1.0);
                drag = dragging ? drag * _Drag / max(dragged, 1.0) : float2(0.0, 0.0);

                // Last frame's blood, carried along the waves, the swirls, the units' wakes and the
                // drag and spread to its neighbours (a texel of the layer is two of the texture across).
                float2 from = lane - toUv((slosh(q, _LaneTime, i) + swirl(q, _LaneTime, i.swirlAt) + stir + drag) * dt);
                float2 texel = float2(2.0, 1.0) * _MainTex_TexelSize.xy;
                float4 here = layerAt(from, layer);
                float4 round4 = 0.25 * (layerAt(from + float2(texel.x, 0.0), layer) + layerAt(from - float2(texel.x, 0.0), layer)
                                      + layerAt(from + float2(0.0, texel.y), layer) + layerAt(from - float2(0.0, texel.y), layer));
                float h = texel.x / max(_Block.x, 1e-4);
                float4 blood = lerp(here, round4, saturate(4.0 * _Spread * (dragging ? 2.0 : 1.0) * dt / (h * h)));

                // It washes out once the lane is cleared or the fight is over. While the lane is
                // leaked the defenders' blood lingers and the attackers' fades; in a fight both stay
                // a while.
                bool washing = _Cleared > 0.0 || _Phase < 0.5;
                float kept = leaked ? (attackers ? _Fade : _Linger) : _Stay;
                blood *= washing ? exp(-1.2 * dt) : pow(saturate(kept), dt);

                // Each unit of this layer's side that fell sheds its blood round where it fell, over
                // its first moments.
                float2 b = max(_Block.xy, 1e-4);
                int fell = (int)_FallenCount;
                [loop] for (int f = 0; f < MAX_FALLEN; f++)
                {
                    if (f >= fell) { break; }
                    if (_Fallen[f].z > SHED || (_FallenInfo[f].y > 0.0) == attackers) { continue; }
                    float2 d = q - float2(_Fallen[f].x, 1.0 - _Fallen[f].y) / b;
                    float d2 = dot(d, d);
                    // Its splash is 0.45 to 0.7 blocks wide, ragged, and reaches three times that.
                    if (d2 > 9.0 * 0.7 * 0.7) { continue; }
                    float r = 0.45 + 0.25 * noise(q * 3.0 + f * 7.3);
                    if (d2 > 9.0 * r * r) { continue; }
                    float add = _Splash * exp(-d2 / (r * r)) * dt / SHED;
                    blood += add * float4(kindColour(abs(_Fallen[f].w)), 1.0);
                }

                // Each attacker still walking smears round its feet, and a little in its wake, the
                // blood it walks through: its colour, as much as there is of it.
                if (dragging)
                {
                    [loop] for (int j = 0; j < MAX_UNITS; j++)
                    {
                        if (j >= count) { break; }
                        if (_UnitsInfo[j].y > 0.0 || flies(_UnitsInfo[j])) { continue; }
                        float2 pos, vel;
                        float r, walk;
                        unitAt(j, pos, r);
                        unitMoves(j, vel, walk);
                        if (walk <= 0.0) { continue; }
                        r *= 0.9;
                        float2 d = q - (pos - vel / max(length(vel), 1e-3) * r * 0.6);
                        float d2 = dot(d, d);
                        if (d2 > 9.0 * r * r) { continue; }
                        float4 under = 0.2 * (layerAt(_Units[j].xy, 1.0)
                                     + layerAt(_Units[j].xy + toUv(float2(r, 0.0)), 1.0) + layerAt(_Units[j].xy - toUv(float2(r, 0.0)), 1.0)
                                     + layerAt(_Units[j].xy + toUv(float2(0.0, r)), 1.0) + layerAt(_Units[j].xy - toUv(float2(0.0, r)), 1.0));
                        if (under.a < 1e-3) { continue; }
                        float add = walk * exp(-d2 / (r * r)) * _Bleed * (0.5 + saturate(_Leak)) * dt * saturate(under.a * 2.0);
                        blood += add * float4(under.rgb / under.a, 1.0);
                    }
                }
                // At most 6 deep, its colour kept.
                return blood * min(1.0, 6.0 / max(blood.a, 1e-4));
            }
            ENDCG
        }
    }
}
