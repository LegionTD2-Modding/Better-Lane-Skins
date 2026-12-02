// What Hole and MagicHole share: the hole's opening over the lane's build grid, the ray each
// point of it casts down into the box under the grid (ProLeak's _LaneFromWorld gives u, v and
// height), and what the hole's walls show: the dirt they are cut through, darker with depth.
#ifndef HOLE_COMMON_INCLUDED
#define HOLE_COMMON_INCLUDED

#include "UnityCG.cginc"

sampler2D _Floor;
float4x4 _LaneFromWorld;
float _Depth, _Fog, _Margin, _Strata;
float4 _LightDir;
float4 _Soil;
float4 _Grid;
float4 _Block;

struct v2f
{
    float4 pos : SV_POSITION;
    // Where the point lies on the lane (u, v, height) and the camera's ray there.
    float3 lane : TEXCOORD0;
    float3 ray : TEXCOORD1;
};

v2f vert(appdata_base v)
{
    v2f o;
    float3 world = mul(unity_ObjectToWorld, v.vertex).xyz;
    o.pos = UnityWorldToClipPos(world);
    // An orthographic camera looks along its forward everywhere.
    float3 dir = unity_OrthoParams.w > 0.5 ? -UNITY_MATRIX_V[2].xyz : world - _WorldSpaceCameraPos;
    o.lane = mul(_LaneFromWorld, float4(world, 1.0)).xyz;
    o.ray = mul((float3x3)_LaneFromWorld, dir);
    return o;
}

float hash1(float n) { return frac(sin(n * 91.345) * 43758.5453); }

float noise1(float x)
{
    float i = floor(x);
    float f = frac(x);
    return lerp(hash1(i), hash1(i + 1.0), f * f * (3.0 - 2.0 * f));
}

// A hash of a lattice point, two values from 0 to 1, with no short period along either axis.
float2 hash22(float2 p)
{
    float3 p3 = frac(float3(p.x, p.y, p.x) * float3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return frac((p3.xx + p3.yz) * p3.zy);
}

float noise2(float2 p)
{
    float2 i = floor(p);
    float2 f = frac(p);
    float2 s = f * f * (3.0 - 2.0 * f);
    return lerp(lerp(hash22(i).x, hash22(i + float2(1, 0)).x, s.x), lerp(hash22(i + float2(0, 1)).x, hash22(i + float2(1, 1)).x, s.x), s.y);
}

// The dirt a wall is cut through at p (across the wall and down it, in blocks): clumps of it,
// some darker and damper, and a fine grain.
float3 dirt(float2 p)
{
    float clumps = noise2(p * 0.6) * 0.5 + noise2(p * 1.7 + 3.1) * 0.3 + noise2(p * 5.3 + 7.7) * 0.2;
    float grain = noise2(p * 19.0);
    float damp = smoothstep(0.55, 0.8, noise2(p * 0.9 + 11.0));
    return _Soil.rgb * (0.7 + 0.45 * clumps) * (0.92 + 0.16 * grain) * lerp(1.0, 0.75, damp);
}

// A wall of the hole (or of a pillar in it) at `depth` map units down and `along` blocks across
// it: the dirt it is cut through, in layers, lit as its face (`facing`, across the lane) faces
// the light, darker towards its corners (`corner`, blocks to the nearer one), under the rim's
// shadow and into the dark.
float3 wallColour(float along, float depth, float2 facing, float corner)
{
    float3 col = dirt(float2(along, depth));
    float band = noise1(depth * 2.3 + noise1(along * 0.35) * 1.5);
    col *= 1.0 + _Strata * (band - 0.5) * 2.0;
    float2 light = normalize(_LightDir.xy + 1e-5);
    col *= 0.55 + 0.45 * saturate(0.5 + 0.5 * dot(facing, light));
    col *= lerp(0.55, 1.0, smoothstep(0.0, 1.2, corner));
    col *= lerp(0.75, 1.0, smoothstep(0.0, 0.35, depth));
    col *= exp2(-depth / max(_Fog, 0.05));
    return col;
}

#endif
