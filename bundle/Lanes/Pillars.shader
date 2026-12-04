// The pillars of the magic hole (MagicHole.shader draws them), kept from frame to frame (feedback):
// one pillar a cell of the build grid, each pixel holding its cell's. r is how far up it stands, 0
// on the hole's floor to 1 level with the lane; g the seconds since a unit last needed it; b the
// seconds units have needed it without a break. A cell is needed while a unit on the ground is due
// on it within _Lead seconds, walking on as it walks now, so the cells ahead of a unit are up
// before it steps on them. A pillar starts rising once its cell has been needed for _Settle
// seconds, so a unit that only shows for a moment raises none; rising takes _Rise seconds. Once no
// unit needs it, it holds _Hold seconds, then sinks back over _Sink. Flying units need no pillar,
// and a unit faster than a walk has jumped there (placed, or warped): it needs only its own cell.
Shader "BetterLaneSkins/Pillars"
{
    Properties
    {
        _MainTex ("Last frame", 2D) = "black" {}
        _Lead ("Seconds ahead of a unit its pillars rise", Float) = 1
        _Rise ("Seconds a pillar takes to rise", Float) = 0.35
        _Settle ("Seconds a cell is needed before its pillar rises", Float) = 0.1
        _Hold ("Seconds a pillar stays up once left", Float) = 0.5
        _Sink ("Seconds a pillar takes to sink", Float) = 1.5
        _PillarSize ("Pillar width, in blocks", Float) = 1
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
            #include "Flight.cginc"

            #define MAX_UNITS 64

            sampler2D _MainTex;
            float _UnitCount, _Lead, _Rise, _Settle, _Hold, _Sink, _PillarSize;
            float4 _Units[MAX_UNITS];
            float4 _UnitsInfo[MAX_UNITS];
            float4 _Grid;
            float4 _Block;

            float4 frag(v2f_img i) : SV_Target
            {
                float2 b = max(_Block.xy, 1e-5);
                float size = max(_PillarSize, 0.1);
                // The cell's middle, and the units, in blocks from the grid's corner.
                float2 cell = (floor((i.uv - _Grid.xy) / (b * size)) + 0.5) * size;
                float halfSize = 0.5 * size;
                bool needed = false;
                int count = (int)_UnitCount;
                [loop] for (int k = 0; k < MAX_UNITS; k++)
                {
                    if (k >= count) { break; }
                    if (flies(_UnitsInfo[k])) { continue; }
                    float2 pos = (_Units[k].xy - _Grid.xy) / b;
                    float2 vel = _Units[k].zw / b;
                    // A unit faster than a walk has jumped there: its velocity says nothing.
                    if (dot(vel, vel) > 36.0) { vel = 0; }
                    float reach = max(_UnitsInfo[k].x / b.x, 0.25) * 0.8;
                    // The nearest the unit comes to the cell over the next _Lead seconds, past the
                    // cell's edge.
                    float2 ahead = vel * _Lead;
                    float along = saturate(dot(cell - pos, ahead) / max(dot(ahead, ahead), 1e-6));
                    float2 outside = max(abs(pos + ahead * along - cell) - halfSize, 0.0);
                    if (dot(outside, outside) <= reach * reach) { needed = true; break; }
                }
                float dt = min(unity_DeltaTime.x, 0.1);
                float3 last = tex2D(_MainTex, i.uv).rgb;
                float up = last.r;
                float held = last.g;
                float wanted = last.b;
                if (needed)
                {
                    held = 0.0;
                    wanted = min(wanted + dt, 60.0);
                    // A pillar on its way keeps going; one on the floor waits for the cell to settle.
                    if (up > 0.0 || wanted >= _Settle) { up = min(up + dt / max(_Rise, 0.01), 1.0); }
                }
                else
                {
                    wanted = 0.0;
                    held = min(held + dt, 60.0);
                    if (held > _Hold) { up = max(up - dt / max(_Sink, 0.01), 0.0); }
                }
                return float4(up, held, wanted, 1.0);
            }
            ENDCG
        }
    }
}
