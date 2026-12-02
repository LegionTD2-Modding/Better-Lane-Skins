// The heat each side leaves on the lane during a fight, kept from frame to frame (feedback): red
// the attackers' (waves and mercenaries), green the lane's own fighters'. It builds up where units
// stand and walk and fades by _Decay a second. A build phase (_Phase 0) clears it, and nothing
// builds up until the next fight.
Shader "BetterLaneSkins/Heat"
{
    Properties
    {
        _MainTex ("Last frame", 2D) = "black" {}
        _Rate ("Heat a second under a unit", Float) = 0.6
        _Decay ("Share lost a second", Float) = 0.02
        _Spread ("Footprint scale", Float) = 1.5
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
            float _UnitCount, _Rate, _Decay, _Spread, _Phase;
            float4 _Units[MAX_UNITS];
            float4 _UnitsInfo[MAX_UNITS];

            float4 frag(v2f_img i) : SV_Target
            {
                if (_Phase < 0.5) { return float4(0, 0, 0, 1); }
                float2 size = _MainTex_TexelSize.zw;
                float2 heat = tex2D(_MainTex, i.uv).rg;
                float dt = min(unity_DeltaTime.x, 0.1);
                float2 p = i.uv * size;
                float2 add = 0;
                int count = (int)_UnitCount;
                [loop] for (int k = 0; k < MAX_UNITS; k++)
                {
                    if (k >= count) { break; }
                    float r = max(_UnitsInfo[k].x * size.x * _Spread, 1.5);
                    float2 d = p - _Units[k].xy * size;
                    float d2 = dot(d, d);
                    // Four footprints away a unit adds less heat than the half-float state keeps.
                    if (d2 > 16.0 * r * r) { continue; }
                    float w = exp(-d2 / (r * r));
                    if (_UnitsInfo[k].y < 0) { add.x += w; } else { add.y += w; }
                }
                heat = heat * saturate(1.0 - _Decay * dt) + add * _Rate * dt;
                return float4(heat, 0, 1);
            }
            ENDCG
        }
    }
}
