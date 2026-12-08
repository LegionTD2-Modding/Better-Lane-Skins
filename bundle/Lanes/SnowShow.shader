// Draws the snow over the lane's own skin from what Snow pressed (_MainTex r): a shallow height
// field with low rims round the prints, wind-shaped drifts (their shape in _MainTex g and b) and
// small lumps (_Lumps, a height map tiled over the lane), shaded top-down with relief and cast
// shadows. The snow is the winter map's: its blue, with the map snow's whiter and bluer blotches a
// few map units across. Trodden snow is a little more violet, and snow trodden again and again
// turns to grey, lumpy slush. The shade is a darker blue. The lumps make the edges ragged: of the
// prints, and of the layer, which lies over the lane's build grid and ends past it in an uneven
// edge, in bays and tongues, with round corners and clumps of snow along it.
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
        _SnowColor ("Fresh snow", Color) = (0.57, 0.715, 1, 1)
        _PackedColor ("Trodden snow", Color) = (0.55, 0.615, 0.966, 1)
        _SlushColor ("Slush", Color) = (0.47, 0.525, 0.8, 1)
        _SlushFrom ("Pressed from which it turns to slush", Float) = 0.6
        _SlushHeight ("Slush lump height in px", Float) = 0.8
        _MushFrom ("Pressed round about from which prints run together", Float) = 0.25
        _Mottle ("Lump tops lighter by", Float) = 0.08
        _Blotch ("Blotches, how far the colour strays", Float) = 0.09
        _BlotchScale ("Blotch size in map units", Float) = 2.5
        _ShadeColor ("Snow in the shade, over fresh snow", Color) = (0.682, 0.755, 0.871, 1)
        _Ambient ("Light left in the shade", Float) = 0.6
        _Ragged ("Edges ragged with the lumps", Float) = 0.4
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
            float _SunAzimuth, _SunElevation, _NormalStrength, _Shadow, _Occlusion, _Brightness;
            float _Ambient, _LumpTile, _LumpHeight, _Mottle, _Ragged, _SlushFrom, _SlushHeight, _MushFrom, _Blotch, _BlotchScale;
            float4 _SnowColor, _PackedColor, _SlushColor, _ShadeColor;
            float4 _Grid;
            float4 _Block;

            float hash(float2 p) { return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }

            float vnoise(float2 p)
            {
                float2 i = floor(p);
                float2 f = frac(p);
                float2 u = f * f * (3.0 - 2.0 * f);
                return lerp(lerp(hash(i), hash(i + float2(1, 0)), u.x), lerp(hash(i + float2(0, 1)), hash(i + float2(1, 1)), u.x), u.y);
            }

            // Noise from 0 to 1 over three scales, the widest one unit of q across.
            float fbm3(float2 q)
            {
                return (0.55 * vnoise(q) + 0.3 * vnoise(q * 2.7 + 3.1) + 0.15 * vnoise(q * 7.3 + 9.4));
            }

            // 1 over the lane's build grid, down to 0 past its ends. Each end of the layer wanders
            // from a third of a block inside the grid to a block out of it, in bays and tongues a few
            // blocks across, and draws in from the lane's sides past the grid, so its corners are
            // round. Near the edge the snow breaks up into clumps and bare patches.
            float onGrid(float2 uv)
            {
                float2 b = max(_Block.xy, 1e-3);
                float2 q = float2(uv.x / b.x, uv.y / b.y);
                // How far past each end, in blocks (below 0: over the grid).
                float pastTop = (_Grid.y - uv.y) / b.y;
                float pastBottom = (uv.y - _Grid.w) / b.y;
                float reachTop = clamp(0.3 + 3.0 * (fbm3(float2(q.x * 0.5, 1.7)) - 0.5), -0.35, 1.0);
                float reachBottom = clamp(0.3 + 3.0 * (fbm3(float2(q.x * 0.5, 8.3)) - 0.5), -0.35, 1.0);
                float past = max(pastTop - reachTop, pastBottom - reachBottom);
                // Past the grid the lane's walls end: the snow draws in from the texture's sides.
                float side = min(uv.x, 1.0 - uv.x) / b.x;
                float beyond = max(max(pastTop, pastBottom), 0.0);
                float corner = beyond * saturate(1.0 - side / 2.5) * 3.0;
                float inside = -(past + corner);
                float clumps = 1.1 * (fbm3(q * 1.4 + 4.2) - 0.5) + 0.35 * (vnoise(q * 4.7 + 1.3) - 0.5);
                return smoothstep(-0.08, 0.08, inside + clumps * saturate(1.0 - abs(inside) * 0.8));
            }

            float2 uvOf(float2 p) { return float2(p.x, _MainTex_TexelSize.w - p.y) * _MainTex_TexelSize.xy; }

            // The lumps' height at a texture point, 0 to 1 about 0.5.
            float lump(float2 uv) { return tex2Dlod(_Lumps, float4(uv / max(_Block.xy * _LumpTile, 1e-4), 0.0, 0.0)).r; }

            // The blotches at a texture point, 0 (bluer) to 1 (whiter).
            float blotch(float2 uv)
            {
                float2 q = uv / max(_Block.xy * _BlotchScale, 1e-4);
                return saturate(0.5 + 1.2 * (0.65 * vnoise(q) + 0.35 * vnoise(q * 2.3 + 7.1) - 0.5));
            }

            // How far the snow is trodden to slush, 0 to 1, from how much it is pressed.
            float slush(float pressed) { return smoothstep(_SlushFrom, min(_SlushFrom + 0.3, 1.0), pressed); }

            // How much is pressed around a point, the snow pushed there from the path beside it.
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

            // The snow's height in px at a point (y down): the prints, their rims, the drifts, the
            // lumps of fresh snow and of slush.
            float height(float2 p, out float cleared, out float near)
            {
                float2 uv = uvOf(p);
                float3 state = tex2Dlod(_MainTex, float4(uv, 0.0, 0.0)).rgb;
                near = around(uv);
                // Where the snow round about is trodden to slush, the prints in it run together.
                float mush = smoothstep(_MushFrom, _MushFrom * 2.0, near);
                cleared = lerp(state.r, near, mush);
                float drift = 1.0 + _DriftAmount * (state.g + state.b / 1024.0) * 2.0;
                float berm = max(near - cleared, 0.0) * _BermStrength;
                float lumps = _LumpHeight * (lump(uv) - 0.5) * 2.0 * (1.0 - cleared) + _SlushHeight * (lump(uv * 2.7) - 0.5) * 2.0 * max(mush, slush(cleared));
                return (_SnowDepth * ((1.0 - cleared) * drift + berm) + lumps) * onGrid(uv);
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
                float tallest = _SnowDepth * (1.0 + abs(_DriftAmount) + max(_BermStrength, 0.0)) + abs(_LumpHeight) + abs(_SlushHeight);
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
                float stray = (here - 0.5) * 6.0;
                float trodden = saturate(T + _Ragged * stray * T * (1.0 - T));

                float patch = blotch(uvOf(p));
                float3 tint = lerp(1.0 - _Blotch * float3(1.05, 0.95, 0.0), 1.0 + _Blotch * float3(0.9, 0.8, 0.0), patch);
                float3 albedo = lerp(lerp(_SnowColor.rgb * tint, _PackedColor.rgb, saturate(trodden * 1.6)), _SlushColor.rgb, slush(trodden));
                albedo *= 1.0 + _Mottle * (here - 0.5) * 2.0;
                float shade = saturate(1.0 - lit);
                float3 light = lerp(float3(1.0, 1.0, 1.0), _ShadeColor.rgb, shade) * (_Ambient + (1.0 - _Ambient) * lit);
                float3 col = albedo * light * ao;

                float layer = onGrid(i.uv);
                layer = saturate(layer + _Ragged * 0.3 * stray * layer * (1.0 - layer));
                return float4(min(col * _Brightness, 1.0), smoothstep(0.1, 0.9, layer));
            }
            ENDCG
        }
    }
}
