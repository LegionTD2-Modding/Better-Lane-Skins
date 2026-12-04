// The water's surface where the units stand in it: drawn on the lane in the scene, over the water
// skin (Water.shader) and after the units, so the part of each unit below the surface shows
// through the water, tinted and dimmed. The surface follows the water's depth: _Lift (map units)
// over the lane in its deep middle, shelving as the bed does towards each end, down into the sand
// where the surf runs up the beach, so a unit wades deep mid-lane and only paddles near the
// beaches. Round each unit on the ground it shows what lies below the surface as seen through
// water, most at its feet and thinning out to nothing: the scene behind (GrabPass) bent by the
// ripples, dimmed and turned blue-green, with the sun's caustics playing over it, so the unit's
// legs look under water and the water skin, and the blood in it, still show. It adds a band of
// foam where the surface meets the unit and rings that run out from it, faster and fuller as it
// walks; less of each where the water is shallow. The foam is lit by the scene's sun and sky.
// Everywhere else it is clear. Lengths are in blocks.
Shader "BetterLaneSkins/Waterline"
{
    Properties
    {
        _Tint ("What the water lets through of each colour, at a unit's feet", Color) = (0.5, 0.74, 0.72, 1)
        _Bend ("How far the ripples bend what is under water (screen share)", Float) = 0.006
        _Caustics ("Caustic light on what is under water", Float) = 0.35
        _Lift ("Depth of the surface in the middle, in map units (ProLeak sets the layer's lift)", Float) = 0.5
        _Veil ("How much the water tints at a unit's feet", Float) = 0.8
        _Reach ("Water round a unit, in its footprints", Float) = 0.9
        _Line ("Foam band at the waterline, in its footprints", Float) = 0.5
        _Foam ("Foam", Float) = 1
        _Grid ("The build grid on the texture (ProLeak sets it)", Vector) = (0, 0, 1, 1)
        _Block ("One block on the texture (ProLeak sets it)", Vector) = (0.04, 0.04, 0, 0)
    }
    SubShader
    {
        Tags { "Queue" = "Transparent" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Cull Off ZWrite Off ZTest LEqual
        CGINCLUDE
        #include "UnityCG.cginc"
        #include "Flight.cginc"
        #include "UnityLightingCommon.cginc"

        #define MAX_UNITS 64
        #define TAU 6.2831853

        float4x4 _LaneFromWorld;
        float _LaneTime, _Phase, _UnitCount;
        float4 _Units[MAX_UNITS];
        float4 _UnitsInfo[MAX_UNITS];
        float4 _Tint;
        float _Veil, _Reach, _Line, _Foam, _Lane, _Lift, _Bend, _Caustics;
        sampler2D _UnderWater;
        float4 _Grid;
        float4 _Block;

        static const float3 FOAM = float3(0.82, 0.86, 0.86);
        // Water.shader's: its mean waterline this far past the grid's ends, in blocks.
        static const float SHORE = 0.5;

        struct v2f
        {
            float4 pos : SV_POSITION;
            float2 lane : TEXCOORD0;
            float4 grab : TEXCOORD1;
        };

        // How deep the water is at a point of the lane, 0 at the mean waterline past each end
        // of the grid (below 0 up the beach) to 1 in the middle: Water.shader's shelf.
        float depthAt(float2 lane)
        {
            float2 b = max(_Block.xy, 1e-4);
            float x = min(lane.y - _Grid.y, _Grid.w - lane.y) / b.y + SHORE;
            float middle = 0.5 * (_Grid.w - _Grid.y) / b.y + SHORE;
            return x < 0.0 ? x : 1.0 - pow(1.0 - saturate(x / middle), 2.2);
        }

        v2f vert(appdata_base v)
        {
            v2f o;
            float3 world = mul(unity_ObjectToWorld, v.vertex).xyz;
            o.lane = mul(_LaneFromWorld, float4(world, 1.0)).xy;
            // The layer stands _Lift over the lane: down to the water's own depth here, and into
            // the sand up the beach.
            world.y -= _Lift * (1.0 - max(depthAt(o.lane), -0.2));
            o.pos = UnityWorldToClipPos(world);
            o.grab = ComputeGrabScreenPos(o.pos);
            return o;
        }

        float hash1(float n) { return frac(sin(n * 91.345) * 43758.5453); }

        // A hash of a lattice point with no short period along either axis, and its smooth noise.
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

        // A point of the surface in blocks.
        float2 blocksAt(v2f i) { return float2(i.lane.x, 1.0 - i.lane.y) / max(_Block.xy, 1e-4); }

        // How much the units' water tints what lies below the surface here: most at each one's
        // feet, out to its reach.
        float veilAt(v2f i, float deep)
        {
            float2 b = max(_Block.xy, 1e-4);
            float2 q = blocksAt(i);
            float veil = 0.0;
            int count = (int)_UnitCount;
            [loop] for (int k = 0; k < MAX_UNITS; k++)
            {
                if (k >= count) { break; }
                if (flies(_UnitsInfo[k])) { continue; }
                float2 pos = float2(_Units[k].x, 1.0 - _Units[k].y) / b;
                float r = max(_UnitsInfo[k].x / b.x, 0.15);
                float d = length(q - pos);
                float reach = r * _Reach;
                if (d >= reach) { continue; }
                veil = max(veil, _Veil * smoothstep(reach, reach * 0.3, d));
            }
            return veil * saturate(deep * 1.5);
        }

        // The foam the units make here: where the surface meets each one, thrown up in front as it
        // walks, the band wavering round it, and the rings running out from it.
        float foamAt(v2f i, float deep)
        {
            float2 b = max(_Block.xy, 1e-4);
            float2 q = blocksAt(i);
            float t = _LaneTime;
            float foam = 0.0;
            int count = (int)_UnitCount;
            [loop] for (int k = 0; k < MAX_UNITS; k++)
            {
                if (k >= count) { break; }
                if (flies(_UnitsInfo[k])) { continue; }
                float2 pos = float2(_Units[k].x, 1.0 - _Units[k].y) / b;
                float r = max(_UnitsInfo[k].x / b.x, 0.15);
                float2 rel = q - pos;
                float d = length(rel);
                float reach = r * _Reach;
                if (d > reach * 1.6) { continue; }
                float2 vel = float2(_Units[k].z, -_Units[k].w) / b;
                float speed = length(vel);
                float walk = smoothstep(0.15, 0.8, speed) * step(speed, 6.0);
                float seed = hash1(k + 1.0 + _Lane * 17.0);
                float2 dir = speed > 1e-3 ? vel / speed : float2(0.0, 1.0);
                float front = saturate(dot(rel / max(d, 1e-3), dir)) * walk;
                float edge = r * _Line * (1.0 + 0.08 * sin(atan2(rel.y, rel.x) * 5.0 + t * 3.0 + seed * TAU));
                float band = (d - edge) / (0.03 + 0.05 * walk);
                foam += exp(-band * band) * (0.45 + 0.55 * front);
                float ring = frac(t * (0.9 + 0.8 * walk) + seed - d * 2.2);
                foam += 0.25 * smoothstep(0.85, 1.0, ring) * smoothstep(reach * 1.5, edge, d) * step(edge, d);
            }
            return saturate(foam * _Foam * smoothstep(0.0, 0.15, deep));
        }
        ENDCG

        // What lies behind the surface, as the camera sees it before the water draws.
        GrabPass { "_UnderWater" }

        // That scene again where the water stands over it: bent by the ripples, dimmed and turned
        // blue-green, the sun's caustics playing over it.
        Pass
        {
            Blend SrcAlpha OneMinusSrcAlpha
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment under
            #pragma target 3.5
            float4 under(v2f i) : SV_Target
            {
                float deep = saturate(depthAt(i.lane));
                if (deep <= 0.0) { return float4(0.0, 0.0, 0.0, 0.0); }
                float veil = veilAt(i, deep);
                if (veil <= 0.0) { return float4(0.0, 0.0, 0.0, 0.0); }
                float2 q = blocksAt(i);
                float t = _LaneTime;
                float2 wobble = float2(noise(q * 6.0 + float2(t * 1.3, 0.0)), noise(q * 6.0 + float2(5.1, -t * 1.1))) - 0.5;
                float4 at = i.grab;
                at.xy += wobble * _Bend * veil * at.w;
                float3 seen = tex2Dproj(_UnderWater, at).rgb;
                seen *= lerp(float3(1.0, 1.0, 1.0), _Tint.rgb, veil);
                // The caustics: thin bright lines where two drifting ripple patterns meet.
                float c = noise(q * 4.0 + float2(t * 0.6, t * 0.4)) + noise(q * 5.3 - float2(t * 0.5, -t * 0.7));
                float lines = pow(saturate(1.0 - abs(c - 1.0) * 6.0), 3.0);
                seen += seen * lines * _Caustics * veil;
                return float4(seen, smoothstep(0.0, 0.25, veil));
            }
            ENDCG
        }

        // The foam on the surface, lit as a level surface by the scene's sun and sky.
        Pass
        {
            Tags { "LightMode" = "ForwardBase" }
            Blend SrcAlpha OneMinusSrcAlpha
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment froth
            #pragma target 3.5
            float4 froth(v2f i) : SV_Target
            {
                float deep = saturate(depthAt(i.lane));
                if (deep <= 0.0) { return float4(0.0, 0.0, 0.0, 0.0); }
                float foam = foamAt(i, deep);
                if (foam <= 0.0) { return float4(0.0, 0.0, 0.0, 0.0); }
                float3 light = _LightColor0.rgb * saturate(_WorldSpaceLightPos0.y) + ShadeSH9(float4(0.0, 1.0, 0.0, 1.0));
                return float4(FOAM * light, foam * 0.85);
            }
            ENDCG
        }
    }
}
