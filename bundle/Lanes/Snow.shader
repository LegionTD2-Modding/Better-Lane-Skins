// The snow each unit clears from the lane during a fight, kept from frame to frame (feedback): r
// is how much is cleared, 0 to 1. A unit ploughs a ragged path from where it stood the frame before
// to where it stands, and leaves a footprint each stride, left and right in turn. Falling snow
// fills the paths back slowly (_Refill a second). Out of a fight (_Phase 0) the lane is fresh snow.
// Flying units leave no trace. g and b keep the shape of the wind-blown drifts SnowShow draws on
// top (their noise less 0.5, from -0.5 to 0.5: g rounded down to a 1024th, b the rest in 1024ths,
// so a half float keeps it), worked out on the first frame (a still 0) and kept since.
Shader "BetterLaneSkins/Snow"
{
    Properties
    {
        _MainTex ("Last frame", 2D) = "black" {}
        _Spread ("Path half width, footprints", Float) = 1.2
        _Furrow ("How deep a path is cleared, 0 to 1", Float) = 0.7
        _FootSize ("Footprint size in px", Float) = 2.2
        _Stride ("Stride in px", Float) = 7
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

            #define MAX_UNITS 64

            sampler2D _MainTex;
            float4 _MainTex_TexelSize;
            float _LaneTime, _Phase, _UnitCount, _Spread, _Furrow, _FootSize, _Stride, _Refill, _DriftScale;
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
                // The paths' ragged edge, 0.85 to 1.15 of their width, worked out once a unit is near.
                float ragged = 0.0;
                int count = (int)_UnitCount;
                [loop] for (int k = 0; k < MAX_UNITS; k++)
                {
                    if (k >= count) { break; }
                    if (_UnitsInfo[k].z > 0.5) { continue; }
                    float2 b = px(_Units[k].xy);
                    float2 v = _Units[k].zw * float2(1.0, -1.0) * size;
                    float speed = length(v);
                    float r0 = max(_UnitsInfo[k].x * size.x * _Spread, 2.0);
                    // Past the widest path from last frame's place, and past the farthest footprint,
                    // the unit leaves this point alone.
                    float2 off = p - b;
                    float far = max(r0 * 1.15 + speed * dt, r0 * 1.15 * 0.45 + _FootSize * 1.5);
                    if (dot(off, off) >= far * far) { continue; }
                    if (ragged == 0.0) { ragged = 1.0 + 0.2 * (vnoise(p * 0.12) - 0.5) + 0.1 * (vnoise(p * 0.45) - 0.5); }
                    float2 a = b - v * dt;
                    float r = r0 * ragged;
                    // The path from last frame's place to this one's.
                    float2 ab = b - a;
                    float along = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
                    float d = length(p - a - ab * along);
                    t = max(t, smoothstep(r, r * 0.5, d) * _Furrow);
                    // A footprint as a stride is crossed, to the left and right of the path in turn.
                    if (speed < 0.5) { continue; }
                    float rate = speed / max(_Stride, 1.0);
                    float phase = hash(float2(k, 3.7));
                    float now = _LaneTime * rate + phase;
                    float before = (_LaneTime - dt) * rate + phase;
                    if (floor(now) == floor(before)) { continue; }
                    float c = v.x / speed;
                    float s = v.y / speed;
                    float side = fmod(floor(now), 2.0) < 0.5 ? 1.0 : -1.0;
                    float2 foot = b + float2(-s, c) * side * r * 0.45;
                    float2 q = p - foot;
                    float2 l = float2(dot(q, float2(c, s)), dot(q, float2(-s, c)));
                    float e = length(l / float2(_FootSize * 1.5, _FootSize * 0.8));
                    t = max(t, smoothstep(1.0, 0.6, e));
                }
                return float4(t, drift, 1);
            }
            ENDCG
        }
    }
}
