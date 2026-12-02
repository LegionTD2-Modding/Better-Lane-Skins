// Draws the snow over the lane's own skin from what Snow cleared (_MainTex r): a height field with
// the cleared snow piled in berms along the paths and wind-shaped drifts on top (their shape in
// _MainTex g and b), shaded top-down
// with relief, cast shadows, a blue sky fill in the shade and the trenches, packed paths and
// sparkles. Where the snow is cleared the lane's skin shows through. The layer lies over the lane's
// build grid and thins out to nothing over a block above and below it.
Shader "BetterLaneSkins/SnowShow"
{
    Properties
    {
        _MainTex ("Cleared", 2D) = "black" {}
        _SnowDepth ("Snow depth in px", Float) = 6
        _BermStrength ("Berm strength", Float) = 0.8
        _BermWidth ("Berm width in px", Float) = 6
        _DriftAmount ("Drift amount", Float) = 0.35
        _SunAzimuth ("Sun azimuth (rad, from the top left)", Float) = 3.93
        _SunElevation ("Sun elevation (rad)", Float) = 0.61
        _NormalStrength ("Normal strength", Float) = 1
        _Shadow ("Shadow", Float) = 0.8
        _Occlusion ("Occlusion", Float) = 0.35
        _BlueTint ("Blue tint", Float) = 0.5
        _Sparkle ("Sparkle", Float) = 0.6
        _Ground ("How much of the skin a cleared path shows", Float) = 0.85
        _Brightness ("Brightness", Float) = 0.88
        _Grid ("The build grid on the texture (ProLeak sets it)", Vector) = (0, 0, 1, 1)
        _Block ("One block on the texture (ProLeak sets it)", Vector) = (0.04, 0.04, 0, 0)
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

            sampler2D _MainTex;
            float4 _MainTex_TexelSize;
            float _LaneTime, _SnowDepth, _BermStrength, _BermWidth, _DriftAmount;
            float _SunAzimuth, _SunElevation, _NormalStrength, _Shadow, _Occlusion, _BlueTint, _Sparkle, _Ground, _Brightness;
            float4 _Grid;
            float4 _Block;

            // 1 over the lane's build grid, down to 0 a block above and below it.
            float onGrid(float v)
            {
                float b = max(_Block.y, 1e-3);
                return smoothstep(_Grid.y - b, _Grid.y, v) * (1.0 - smoothstep(_Grid.w, _Grid.w + b, v));
            }

            float hash(float2 p) { return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }

            float2 uvOf(float2 p) { return float2(p.x, _MainTex_TexelSize.w - p.y) * _MainTex_TexelSize.xy; }

            // How much is cleared around a point, the snow pushed there from the path beside it.
            float around(float2 uv)
            {
                float2 texel = _MainTex_TexelSize.xy;
                float b = 0.0;
                for (int i = 0; i < 8; i++)
                {
                    float a = i * 0.785398;
                    float2 d = float2(cos(a), sin(a));
                    float2 d2 = float2(d.x * 0.924 - d.y * 0.383, d.x * 0.383 + d.y * 0.924);
                    b += tex2Dlod(_MainTex, float4(uv + d * _BermWidth * texel, 0.0, 0.0)).r;
                    b += tex2Dlod(_MainTex, float4(uv + d2 * _BermWidth * 0.5 * texel, 0.0, 0.0)).r;
                }
                return b / 16.0;
            }

            // The snow's height in px at a point (y down): the cleared paths, their berms, the drifts.
            float height(float2 p, out float cleared, out float near)
            {
                float2 uv = uvOf(p);
                float3 state = tex2Dlod(_MainTex, float4(uv, 0.0, 0.0)).rgb;
                cleared = state.r;
                near = around(uv);
                float drift = 1.0 + _DriftAmount * (state.g + state.b / 1024.0) * 2.0;
                float berm = max(near - cleared, 0.0) * _BermStrength;
                return _SnowDepth * ((1.0 - cleared) * drift + berm) * onGrid(uv.y);
            }

            float H(float2 p)
            {
                float c, n;
                return height(p, c, n);
            }

            float4 frag(v2f_img i) : SV_Target
            {
                float2 p = float2(i.uv.x, 1.0 - i.uv.y) * _MainTex_TexelSize.zw;
                float T, B;
                float h0 = height(p, T, B);

                float dx = (H(p + float2(1.0, 0.0)) - H(p - float2(1.0, 0.0))) * 0.5;
                float dy = (H(p + float2(0.0, 1.0)) - H(p - float2(0.0, 1.0))) * 0.5;
                float3 n = normalize(float3(-dx * _NormalStrength, -dy * _NormalStrength, 1.0));
                float2 g = float2(hash(floor(p)), hash(floor(p) + 17.3)) - 0.5;
                n = normalize(n + float3(g * 0.12 * (1.0 - 0.7 * T), 0.0));

                float2 ld = float2(cos(_SunAzimuth), sin(_SunAzimuth));
                float ce = cos(_SunElevation);
                float se = sin(_SunElevation);
                float3 L = float3(ld * ce, se);
                float diff = max(dot(n, L), 0.0);

                // Cast shadows: a march toward the sun over the height field. It ends once the ray
                // climbs above the tallest snow there can be: deep, drifted and piled in a berm.
                float slope = se / max(ce, 0.05);
                float reach = clamp(_SnowDepth * 2.0 / slope, 3.0, 40.0);
                float tallest = _SnowDepth * (1.0 + abs(_DriftAmount) + max(_BermStrength, 0.0));
                float occ = 0.0;
                [loop] for (int k = 1; k <= 8; k++)
                {
                    float t = reach * k / 8.0;
                    float ray = h0 + t * slope;
                    if (ray >= tallest) { break; }
                    occ = max(occ, smoothstep(0.0, 2.0, H(p + ld * t) - ray));
                }
                float lit = diff * (1.0 - _Shadow * occ) / max(se, 0.25);
                float ao = 1.0 - _Occlusion * saturate(T * (1.0 - 0.5 * B) * 1.2);

                float3 sun = float3(1.0, 0.97, 0.92);
                float3 sky = lerp(float3(0.84, 0.87, 0.92), float3(0.62, 0.76, 1.05), _BlueTint);
                float3 albedo = lerp(float3(0.98, 0.985, 1.0), float3(0.90, 0.93, 0.98), T * 0.85);
                albedo *= 0.975 + 0.05 * hash(floor(p * 0.5) + 3.1);
                float3 col = albedo * (sun * lit * 0.38 + sky * ao * 0.72);

                // Packed snow gets a faint sheen.
                float sheen = pow(max(reflect(-L, n).z, 0.0), 30.0);
                col += sheen * T * 0.12 * (1.0 - occ);

                // One grain in thirty-odd sparkles.
                float hs = hash(floor(p / 1.5) * 1.31 + 7.7);
                if (hs >= 0.97)
                {
                    float tw = pow(max(sin(_LaneTime * (1.5 + hs * 4.0) + hs * 80.0), 0.0), 24.0);
                    col += tw * _Sparkle * lit * (1.0 - 0.8 * T) * 1.5;
                }

                float layer = onGrid(i.uv.y);
                return float4(min(col * _Brightness, 1.0), saturate(1.0 - _Ground * T) * smoothstep(0.0, 0.6, layer));
            }
            ENDCG
        }
    }
}
