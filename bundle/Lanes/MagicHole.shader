// The magic hole: the Hole (Hole.shader), with a pillar under each cell of the build grid that
// rises out of the dark to carry the units over it (_MainTex: Pillars.shader's state, r how far up
// each cell's pillar stands). A pillar stands a little in from its cell's edges, so the hole shows
// between pillars side by side. Its top is its square of the lane as the game draws it (ProLeak's
// _LaneLook), taken down with it and darker the deeper it lies; over its last stretch up it gives
// way to the lane itself, so a pillar level with the lane shows the lane as it was, the seams
// round it aside. Its sides show the dirt it is made of, as the hole's walls do; while it moves, a
// glow runs round its top, fading as it arrives. The ray from the camera walks the cells it
// crosses, from where it goes into the hole, and stops at the first pillar it meets; past them it
// meets the hole's walls or floor as in the Hole.
Shader "BetterLaneSkins/MagicHole"
{
    Properties
    {
        _MainTex ("Pillars (Pillars.shader's state)", 2D) = "black" {}
        _LaneLook ("The lane as the game draws it (ProLeak sets it)", 2D) = "black" {}
        _Depth ("Depth, in map units", Float) = 30
        _Fog ("Depth the light halves over, in map units", Float) = 2.2
        _Margin ("Blocks the hole reaches past the grid", Float) = 0
        _LightDir ("Light across the lane, (u, v)", Vector) = (0.45, 0.9, 0, 0)
        _Soil ("Soil tint, deeper down", Color) = (0.36, 0.27, 0.19, 1)
        _Strata ("Strata strength", Float) = 0.12
        _PillarSize ("Pillar width, in blocks", Float) = 1
        _Gap ("Gap between pillars, in blocks", Float) = 0.06
        _Glow ("Glow round a pillar's top", Color) = (1, 1, 1, 1)
        _GlowStrength ("Glow strength", Float) = 0.8
        _Grid ("The build grid on the texture (ProLeak sets it)", Vector) = (0, 0, 1, 1)
        _Block ("One block on the texture (ProLeak sets it)", Vector) = (0.04, 0.04, 0, 0)
    }
    SubShader
    {
        Tags { "Queue" = "Transparent" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Cull Off ZWrite Off ZTest LEqual
        Blend SrcAlpha OneMinusSrcAlpha
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 3.5
            #include "HoleCommon.cginc"

            // The most cells a ray crosses before the hole's walls or floor stop it.
            #define MAX_CELLS 48

            sampler2D _MainTex;
            sampler2D _LaneLook;
            float4x4 _LaneLookFromLane;
            float _PillarSize, _Gap, _GlowStrength;
            float4 _Glow;

            // How far up the pillar of a cell stands: 0 on the floor, 1 level with the lane, eased
            // so that it shoots up and slows as it arrives.
            float pillarUp(float2 cell, float2 size)
            {
                float up = tex2Dlod(_MainTex, float4(_Grid.xy + (cell + 0.5) * size, 0.0, 0.0)).r;
                float down = 1.0 - saturate(up);
                return 1.0 - down * down * down;
            }

            float4 frag(v2f i) : SV_Target
            {
                float2 block = max(_Block.xy, 1e-5);
                float4 r = _Grid + float4(-block, block) * _Margin;
                float2 s = i.lane.xy;
                // The opening, with a pixel's soft edge.
                float inside = min(min(s.x - r.x, r.z - s.x), min(s.y - r.y, r.w - s.y));
                float edge = max(length(fwidth(s)), 1e-6);
                float open = saturate(inside / edge + 0.5);
                if (open <= 0.0) { return float4(0.0, 0.0, 0.0, 0.0); }

                float3 d = i.ray;
                // A camera level with the lane, or under it, sees only the dark.
                if (d.z > -1e-6) { return float4(0.0, 0.0, 0.0, open); }
                float tu = abs(d.x) < 1e-9 ? 1e9 : ((d.x > 0.0 ? r.z : r.x) - s.x) / d.x;
                float tv = abs(d.y) < 1e-9 ? 1e9 : ((d.y > 0.0 ? r.w : r.y) - s.y) / d.y;
                float tf = (-_Depth - i.lane.z) / d.z;
                float tEnd = max(min(min(tu, tv), tf), 0.0);

                // The cells the ray crosses, in cell units from the grid's corner.
                float2 size = block * max(_PillarSize, 0.1);
                float2 cp = (s - _Grid.xy) / size;
                float2 cd = d.xy / size;
                float2 safe = float2(abs(cd.x) < 1e-9 ? 1e-9 : cd.x, abs(cd.y) < 1e-9 ? 1e-9 : cd.y);
                float2 cell = floor(cp);
                float2 stepTo = float2(cd.x > 0.0 ? 1.0 : -1.0, cd.y > 0.0 ? 1.0 : -1.0);
                float2 tNext = (cell + max(stepTo, 0.0) - cp) / safe;
                float2 tCell = abs(1.0 / safe);
                float2 cells = ceil((_Grid.zw - _Grid.xy) / size - 1e-4);
                float inset = saturate(_Gap / max(_PillarSize, 0.1) * 0.5);

                float hitT = -1.0;
                bool onTop = false;
                float2 facing = 0;
                float2 hitCell = 0;
                float hitUp = 0.0;
                float t0 = 0.0;
                [loop] for (int k = 0; k < MAX_CELLS; k++)
                {
                    if (t0 >= tEnd) { break; }
                    float t1 = min(min(tNext.x, tNext.y), tEnd);
                    if (all(cell >= 0.0) && all(cell < cells))
                    {
                        float up = pillarUp(cell, size);
                        if (up > 1e-3)
                        {
                            float top = -_Depth * (1.0 - up);
                            // Where the ray is over the pillar, inside its cell, in from the gap.
                            float2 ta = (cell + inset - cp) / safe;
                            float2 tb = (cell + 1.0 - inset - cp) / safe;
                            float2 tIn = min(ta, tb);
                            float2 tOut = max(ta, tb);
                            float b0 = max(max(tIn.x, tIn.y), t0);
                            float b1 = min(min(tOut.x, tOut.y), t1);
                            if (b0 < b1)
                            {
                                float z0 = i.lane.z + d.z * b0;
                                float z1 = i.lane.z + d.z * b1;
                                // A ray that starts over the pillar (the lane's surface is height
                                // 0, a raised pillar's top too) can only meet its top.
                                bool over = max(tIn.x, tIn.y) <= t0;
                                if (z0 <= top && !over)
                                {
                                    hitT = b0;
                                    facing = tIn.x > tIn.y ? float2(-stepTo.x, 0.0) : float2(0.0, -stepTo.y);
                                }
                                else if (z1 <= top)
                                {
                                    hitT = max((top - i.lane.z) / d.z, b0);
                                    onTop = true;
                                }
                                if (hitT >= 0.0)
                                {
                                    hitCell = cell;
                                    hitUp = up;
                                    break;
                                }
                            }
                        }
                    }
                    if (tNext.x < tNext.y)
                    {
                        t0 = tNext.x;
                        tNext.x += tCell.x;
                        cell.x += stepTo.x;
                    }
                    else
                    {
                        t0 = tNext.y;
                        tNext.y += tCell.y;
                        cell.y += stepTo.y;
                    }
                }

                if (hitT >= 0.0)
                {
                    float3 h = i.lane + d * hitT;
                    float depth = max(-h.z, 0.0);
                    // Where the hit lies in its pillar, 0 to 1 across each way.
                    float2 inCell = saturate(((h.xy - _Grid.xy) / size - hitCell - inset) / max(1.0 - 2.0 * inset, 1e-3));
                    float moving = 1.0 - hitUp;
                    float3 col;
                    float glow;
                    float shown = 1.0;
                    if (onTop)
                    {
                        // The top: its square of the lane as the game draws it, darker the deeper
                        // it lies.
                        float2 seen = mul(_LaneLookFromLane, float4(h.xy, 0.0, 1.0)).xy;
                        col = tex2Dlod(_LaneLook, float4(seen, 0.0, 0.0)).rgb * exp2(-depth / max(_Fog, 0.05));
                        float rim = min(min(inCell.x, 1.0 - inCell.x), min(inCell.y, 1.0 - inCell.y));
                        glow = smoothstep(0.08, 0.0, rim);
                        // Its last quarter map unit up, the lane's own skin shows through.
                        shown = smoothstep(0.0, 0.25, depth);
                    }
                    else
                    {
                        // A side: the dirt the pillar is made of.
                        bool across = facing.x != 0.0;
                        float along = across ? h.y / block.y : h.x / block.x;
                        float spot = across ? inCell.y : inCell.x;
                        float corner = min(spot, 1.0 - spot) * max(_PillarSize, 0.1);
                        float top = -_Depth * (1.0 - hitUp);
                        // Measured down from the pillar's own top, so its stones rise with it.
                        col = wallColour(along, top - h.z, facing, corner);
                        col *= exp2(-(depth - (top - h.z)) / max(_Fog, 0.05));
                        glow = smoothstep(0.35, 0.0, top - h.z) * 0.6;
                    }
                    // The magic in it, while the pillar moves: gone once it stands.
                    col += _Glow.rgb * glow * _GlowStrength * moving;
                    return float4(col, open * shown);
                }

                // Past the pillars, the hole as the Hole draws it.
                float3 h = i.lane + d * tEnd;
                float depth = max(-h.z, 0.0);
                if (tf <= min(tu, tv)) { return float4(0.0, 0.0, 0.0, open); }
                bool across = tu < tv;
                float2 inward = across ? float2(d.x > 0.0 ? -1.0 : 1.0, 0.0) : float2(0.0, d.y > 0.0 ? -1.0 : 1.0);
                float along = across ? h.y / block.y : h.x / block.x;
                float2 corner = across ? float2(h.y - r.y, r.w - h.y) / block.y : float2(h.x - r.x, r.z - h.x) / block.x;
                return float4(wallColour(along, depth, inward, min(corner.x, corner.y)), open);
            }
            ENDCG
        }
    }
}
