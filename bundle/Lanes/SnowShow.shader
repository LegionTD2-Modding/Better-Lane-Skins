// Draws the snow over the lane's own skin from what Snow cleared (_MainTex r): a shallow height
// field with low rims along the paths, wind-shaped drifts (their shape in _MainTex g and b) and
// small lumps (_Lumps, a height map tiled over the lane), shaded top-down with relief and cast
// shadows. The snow is the blue of the winter map's snowy rocks, trodden snow a little more violet
// and the shade a darker blue. The lumps make the edges ragged: of the cleared paths, where the
// lane's skin shows through once the snow is pressed deep, and of the layer, which lies over the
// lane's build grid and thins out to nothing over a block above and below it.
Shader "BetterLaneSkins/SnowShow"
{
    Properties
    {
        _MainTex ("Cleared", 2D) = "black" {}
        _SnowDepth ("Snow depth in px", Float) = 4
        _BermStrength ("Berm strength", Float) = 0.3
        _BermWidth ("Berm width in px", Float) = 6
        _DriftAmount ("Drift amount", Float) = 0.35
        _SunAzimuth ("Sun azimuth (rad, from the top left)", Float) = 3.93
        _SunElevation ("Sun elevation (rad)", Float) = 0.61
        _NormalStrength ("Normal strength", Float) = 1
        _Shadow ("Shadow", Float) = 0.8
        _Occlusion ("Occlusion", Float) = 0.35
        _Lumps ("Snow lumps, a height map", 2D) = "gray" {}
        _LumpTile ("Lumps tile in map units", Float) = 6
        _LumpHeight ("Lump height in px", Float) = 0.5
        _SnowColor ("Fresh snow", Color) = (0.42, 0.53, 0.735, 1)
        _PackedColor ("Trodden snow", Color) = (0.407, 0.453, 0.715, 1)
        _Mottle ("Lump tops lighter by", Float) = 0.08
        _ShadeColor ("Snow in the shade, over fresh snow", Color) = (0.682, 0.755, 0.871, 1)
        _Ambient ("Light left in the shade", Float) = 0.6
        _Ragged ("Edges ragged with the lumps", Float) = 0.4
        _Ground ("How much of the skin a cleared path shows", Float) = 0.85
        _Brightness ("Brightness", Float) = 1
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

            sampler2D _MainTex, _Lumps;
            float4 _MainTex_TexelSize;
            float _SnowDepth, _BermStrength, _BermWidth, _DriftAmount;
            float _SunAzimuth, _SunElevation, _NormalStrength, _Shadow, _Occlusion, _Ground, _Brightness;
            float _Ambient, _LumpTile, _LumpHeight, _Mottle, _Ragged;
            float4 _SnowColor, _PackedColor, _ShadeColor;
            float4 _Grid;
            float4 _Block;

            // 1 over the lane's build grid, down to 0 a block above and below it.
            float onGrid(float v)
            {
                float b = max(_Block.y, 1e-3);
                return smoothstep(_Grid.y - b, _Grid.y, v) * (1.0 - smoothstep(_Grid.w, _Grid.w + b, v));
            }

            float2 uvOf(float2 p) { return float2(p.x, _MainTex_TexelSize.w - p.y) * _MainTex_TexelSize.xy; }

            // The lumps' height at a texture point, 0 to 1 about 0.5.
            float lump(float2 uv) { return tex2Dlod(_Lumps, float4(uv / max(_Block.xy * _LumpTile, 1e-4), 0.0, 0.0)).r; }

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
                float lumps = _LumpHeight * (lump(uv) - 0.5) * 2.0 * (1.0 - cleared);
                return (_SnowDepth * ((1.0 - cleared) * drift + berm) + lumps) * onGrid(uv.y);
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

                float2 ld = float2(cos(_SunAzimuth), sin(_SunAzimuth));
                float ce = cos(_SunElevation);
                float se = sin(_SunElevation);
                float3 L = float3(ld * ce, se);
                float diff = max(dot(n, L), 0.0);

                // Cast shadows: a march toward the sun over the height field. It ends once the ray
                // climbs above the tallest snow there can be: deep, drifted and piled in a berm.
                float slope = se / max(ce, 0.05);
                float reach = clamp(_SnowDepth * 2.0 / slope, 3.0, 40.0);
                float tallest = _SnowDepth * (1.0 + abs(_DriftAmount) + max(_BermStrength, 0.0)) + abs(_LumpHeight);
                float occ = 0.0;
                [loop] for (int k = 1; k <= 8; k++)
                {
                    float t = reach * k / 8.0;
                    float ray = h0 + t * slope;
                    if (ray >= tallest) { break; }
                    occ = max(occ, smoothstep(0.0, 2.0, H(p + ld * t) - ray));
                }
                // 1 where flat snow faces the sun as the lane does; the scene adds its own light.
                float lit = diff * (1.0 - _Shadow * occ) / max(se, 0.25);
                float ao = 1.0 - _Occlusion * saturate(T * (1.0 - 0.5 * B) * 1.2);

                // The lumps here, and how far they stray from their mean (about -1 to 1), to ragged
                // the edges by.
                float here = lump(uvOf(p));
                float blotch = (here - 0.5) * 6.0;
                float trodden = saturate(T + _Ragged * blotch * T * (1.0 - T));

                float3 albedo = lerp(_SnowColor.rgb, _PackedColor.rgb, trodden * 0.85) * (1.0 + _Mottle * (here - 0.5) * 2.0);
                float shade = saturate(1.0 - lit);
                float3 light = lerp(float3(1.0, 1.0, 1.0), _ShadeColor.rgb, shade) * (_Ambient + (1.0 - _Ambient) * lit);
                float3 col = albedo * light * ao;

                float layer = onGrid(i.uv.y);
                layer = saturate(layer + _Ragged * 0.6 * blotch * layer * (1.0 - layer));
                // The skin shows only where the snow is pressed past half its depth.
                return float4(min(col * _Brightness, 1.0), saturate(1.0 - _Ground * smoothstep(0.45, 1.0, trodden)) * smoothstep(0.0, 0.6, layer));
            }
            ENDCG
        }
    }
}
