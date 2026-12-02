// The lane's build grid opened into a deep hole, drawn on the lane in the scene: each camera looks
// down into it from its own place, so its walls show as it moves. A ray from the camera through
// the lane goes down into a box under the grid (ProLeak's _LaneFromWorld gives u, v and height),
// meets a wall or the floor far down: the walls show the dirt the hole is cut through, darker
// with depth until the hole ends in black. Outside the grid the lane's skin
// shows through, and the build grid stays drawn over the hole.
Shader "BetterLaneSkins/Hole"
{
    Properties
    {
        _MainTex ("Skin", 2D) = "white" {}
        _Depth ("Depth, in map units", Float) = 30
        _Fog ("Depth the light halves over, in map units", Float) = 2.2
        _Margin ("Blocks the hole reaches past the grid", Float) = 0
        _LightDir ("Light across the lane, (u, v)", Vector) = (0.45, 0.9, 0, 0)
        _Soil ("Soil tint, deeper down", Color) = (0.36, 0.27, 0.19, 1)
        _Strata ("Strata strength", Float) = 0.12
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
                float t = max(min(min(tu, tv), tf), 0.0);
                float3 h = i.lane + d * t;
                float depth = max(-h.z, 0.0);
                if (tf <= min(tu, tv)) { return float4(0.0, 0.0, 0.0, open); }

                // The wall met: the dirt the hole is cut through.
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
