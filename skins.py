"""The skins, their shaders and the choices offered."""
STYLES = ["Water", "Heatmap", "Snow", "Hole", "Magic hole", "Off"]

# Each skin's shader: its material, the one that colours a kept state (or None), whether it keeps
# its state from frame to frame, and the texture's size in px.
SHADERS = {
    "Water": ("assets/lanes/blood.mat", "assets/lanes/water.mat", True, (512, 1024)),
    "Heatmap": ("assets/lanes/heat.mat", "assets/lanes/heat_show.mat", True, (128, 256)),
    "Snow": ("assets/lanes/snow.mat", "assets/lanes/snow_show.mat", True, (192, 384)),
    "Hole": ("assets/lanes/hole.mat", None, False, (16, 16)),
    "Magic hole": ("assets/lanes/pillars.mat", "assets/lanes/magic_hole.mat", True, (64, 128)),
}
# Values each skin's shader gets at the start, over its material's defaults.
TUNING = {
    "Water": {"_Bleed": 1.6},   # blood a second from a walking attacker once the lane leaks
}
# A second shader some skins draw on the lane in the scene, raised over it and after the units
# (hiding what of them stands lower): its material and its greatest height in map units.
OVER = {
    "Water": ("assets/lanes/waterline.mat", 0.5),    # the water's surface round the units, mid-lane
}
# The skins drawn on the lane in the scene, seen by the camera: the last material draws there.
SURFACE = {"Hole", "Magic hole"}
LANES = ["My lane", "My team's lanes", "Every lane"]
# Whose units the heatmap counts, in the order its shader numbers them (_Who).
HEAT_WHO = ["Both sides", "Attackers", "Defenders"]


def start_values(style, fade, who):
    """The values a lane's shader starts with, over its material's defaults: the skin's own tuning,
    and for the heatmap how fast it fades (`fade`, % a second) and whose units it counts (`who`,
    one of HEAT_WHO)."""
    values = dict(TUNING.get(style, {}))
    if style == "Heatmap":
        values["_Decay"] = fade / 100
        values["_Who"] = HEAT_WHO.index(who)
    return values
