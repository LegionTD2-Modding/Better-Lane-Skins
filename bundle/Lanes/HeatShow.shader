// Draws the heat over the lane's own skin, which shows through where it is cold: then blue,
// green, yellow, red as it builds up. It lies over the lane's build grid and fades out over a block
// above and below it. _Who picks what shows: 0 both sides, 1 the attackers, 2 the lane's own fighters.
Shader "BetterLaneSkins/HeatShow"
{
    Properties
    {
        _MainTex ("Heat", 2D) = "black" {}
        _Who ("Who: 0 both, 1 attackers, 2 defenders", Float) = 0
        _Full ("Heat drawn fully red", Float) = 4
        _Opacity ("Opacity", Float) = 0.75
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
            #include "UnityCG.cginc"

            sampler2D _MainTex;
            sampler2D _Floor;
            float _Who, _Full, _Opacity;
            float4 _Grid;
            float4 _Block;

            // 1 over the lane's build grid, down to 0 a block above and below it.
            float onGrid(float v)
            {
                float b = max(_Block.y, 1e-3);
                return smoothstep(_Grid.y - b, _Grid.y, v) * (1.0 - smoothstep(_Grid.w, _Grid.w + b, v));
            }

            float3 ramp(float h)
            {
                float3 c = lerp(float3(0.1, 0.2, 0.9), float3(0.1, 0.85, 0.3), saturate(h * 3.0));
                c = lerp(c, float3(1.0, 0.9, 0.1), saturate(h * 3.0 - 1.0));
                return lerp(c, float3(0.95, 0.15, 0.1), saturate(h * 3.0 - 2.0));
            }

            float4 frag(v2f_img i) : SV_Target
            {
                float2 heat = tex2D(_MainTex, i.uv).rg;
                float h = _Who < 0.5 ? heat.x + heat.y : (_Who < 1.5 ? heat.x : heat.y);
                h = saturate(h / max(_Full, 0.001));
                return float4(ramp(h), saturate(h * 4.0) * _Opacity * onGrid(i.uv.y));
            }
            ENDCG
        }
    }
}
