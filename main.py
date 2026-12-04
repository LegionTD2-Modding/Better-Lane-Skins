"""Draws the lanes' skins with shaders that react to the game: water the units wade in, deep
mid-lane and shallow by the beaches, with ripples round every unit that walks through it, blood in
each unit's colour where one falls, and the fallen defenders' blood the attackers that leak drag
down the lane; a heatmap of where each side's units stood and walked during the fight, cleared
each build phase; snow the fight's units plough paths and footprints through, roll ruts in or
slither troughs through, each by how it moves, fresh again once the fight is over; or a deep hole
under the build grid, its walls showing as the camera moves. The lane's own skin shows under each."""
from proleak import assets, data, game, on, settings, world

from . import blood, gaits
from .skins import HEAT_WHO, LANES, OVER, SHADERS, STYLES, SURFACE, start_values

STYLE = settings.add("style", STYLES[0], type="choice", choices=STYLES, label="Lane skin")
WHICH = settings.add("lanes", LANES[0], type="choice", choices=LANES, label="Lanes")
WHO = settings.add("heat_who", HEAT_WHO[0], type="choice", choices=HEAT_WHO,
                   label="Heatmap shows", subtitle="Heatmap only")
FADE = settings.add("heat_fade", 2.0, min=0, max=20, label="Heatmap fading", subtitle="Heatmap only, % a second",
                    help="How much of the heat fades away each second. 0 keeps a whole fight's.")

bundle = assets.load_bundle("plugin.bundle")
drawn = {}
raised = []


def lanes(me):
    """The players whose lanes get the skin: me, my team or everyone."""
    if WHICH.value == "My lane":
        return [me]
    if WHICH.value == "My team's lanes":
        return world.allies()
    return world.players()


def unit_values(style):
    """What a skin's shaders read of each unit type: the colour it bleeds into the water, how it
    meets the snow, or for the other skins whether it flies."""
    units = data.units()
    if style == "Water":
        return blood.values(units, gaits.flying(units))
    if style == "Snow":
        return gaits.snow_values(units)
    return gaits.flight_values(units)


@game.on_start
def start():
    """Draws the chosen skin on the chosen lanes, in place of any drawn before."""
    stop()
    me = world.me()
    if STYLE.value == "Off" or me is None:
        return
    material, display, feedback, size = SHADERS[STYLE.value]
    per_unit = unit_values(STYLE.value)
    for lane in [p.slot for p in lanes(me)]:
        shader = assets.lane_shader(lane, bundle.model(material), feedback=feedback, size=size,
                                    display=None if display is None else bundle.model(display),
                                    surface=STYLE.value in SURFACE,
                                    values=start_values(STYLE.value, FADE.value, WHO.value))
        shader.unit_values(per_unit)
        if STYLE.value in OVER:
            line, lift = OVER[STYLE.value]
            raised.append(assets.lane_shader(lane, bundle.model(line), surface=True, lift=lift))
            raised[-1].unit_values(per_unit)
        drawn[lane] = shader


@game.on_end
def stop():
    for shader in [*drawn.values(), *raised]:
        shader.remove()
    drawn.clear()
    raised.clear()


@on("wave.started")
def wave(ev):
    for shader in drawn.values():
        shader.set("_Leak", 0)
        shader.set("_Cleared", 0)


@on("player.leaked")
def leaked(ev):
    """The lane's shader learns how much of the wave leaked, 0 meaning the lane was cleared."""
    if ev.player.slot in drawn:
        drawn[ev.player.slot].set("_Leak", ev.percent / 100)
        drawn[ev.player.slot].set("_Cleared", 1 if ev.percent == 0 else 0)


@STYLE.on_change
@WHICH.on_change
@WHO.on_change
@FADE.on_change
def changed(value):
    if world.in_game():
        start()
