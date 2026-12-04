// Whether a unit flies over the lane, from what a lane shader reads of it (_UnitsInfo): the plugin
// gives each unit type it knows a value, below 0 for a flier; a type it gave none (0) flies when
// the game marks it as flying.
bool flies(float4 info)
{
    return info.w < 0.0 || (info.w == 0.0 && info.z > 0.5);
}
