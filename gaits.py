"""How each unit meets the lane: on foot, rolling on wheels or tracks, slithering, or not at all
because it flies. The snow reads it to draw each unit's trail, the water and the magic hole to
leave the flying units alone."""
# The gaits, as the snow shader numbers them. A flying unit touches nothing.
FLYING = -1
FEET = 1
# Rolling: three wheels (two in front, one centred at the back), a tank's two tracks, and a
# cart's four wheels.
TRIKE, TRACKS, CART = 2, 3, 4
# Slithering: a snake's single trail, a crawler's two hands in front and its tail dragged
# behind, a body standing on one spike, and two smooth trails side by side where a tank's tracks
# would run.
SNAKE, CLAWS, SPIKE, TWIN = 5, 6, 7, 8
# Stepping, for big bodies: two feet set down wide of the body, and six feet, three at a time.
WIDE_FEET, SIX_FEET = 9, 10

ROLLING = {
    TRIKE: ["cursed_casket_unit_id", "cage_of_pain_unit_id", "iron_maiden_unit_id"],
    TRACKS: [
        "scrappy_unit_id", "heroic_scrappy_unit_id", "pulsebot_unit_id", "aps_unit_id", "mps_unit_id",
        "millennium_unit_id", "doomsday_machine_unit_id", "drill_golem_unit_id",
    ],
    CART: ["big_wig_unit_id", "dwarf_banker_unit_id", "siege_ram_unit_id"],
}
SLITHERING = {
    SNAKE: [
        "sea_serpent_unit_id", "deepcoiler_unit_id", "priestess_of_the_abyss_unit_id", "azeria_unit_id",
        "aqua_spirit_unit_id", "fire_elemental_unit_id", "rogue_wave_unit_id",
        "honeyflower_unit_id", "deathcap_unit_id", "slime_larva_unit_id", "wileshroom_unit_id",
        "banana_haven_unit_id", "banana_bunk_unit_id", "blob_unit_id", "sludge_unit_id", "kobra_unit_id",
        "carapace_unit_id", "killer_slug_unit_id", "snail_unit_id", "giant_snail_unit_id", "mimic_unit_id",
    ],
    CLAWS: ["grarl_unit_id", "ocean_templar_unit_id", "king_claw_unit_id", "hydra_unit_id", "hydraling_unit_id"],
    SPIKE: [
        "holy_avenger_unit_id", "sovereign_unit_id", "chained_fist_unit_id", "oathbreaker_unit_id",
        "oathbreaker_final_form_unit_id",
    ],
    TWIN: ["octopus_unit_id", "giant_quadrapus_unit_id"],
}
# How many times wider than its selection circle a unit's trail runs.
WIDER = {"mimic_unit_id": 1.6}
# Units that walk although the game hovers them.
STEPPING = {
    FEET: ["legion_king_unit_id"],
    WIDE_FEET: ["maccabeus_unit_id"],
    SIX_FEET: ["granddaddy_unit_id"],
}
# Units that float over the lane although the game walks them on foot. The game's own fliers and
# hovering units (its move types `move_fly` and `move_hover`) fly too.
FLOATING = [
    "samurai_soul_unit_id", "eternal_wanderer_unit_id", "seedling_unit_id", "chloropixie_unit_id",
    "golden_buckler_unit_id", "royal_guard_unit_id", "yozora_unit_id", "lord_of_death_unit_id",
    "nightmare_unit_id", "ghost_knight_unit_id",
]
FLYING_MOVES = {"move_fly", "move_hover"}

NAMED = {unit: gait for kinds in (ROLLING, SLITHERING, STEPPING) for gait, units in kinds.items() for unit in units}

# The radius in map units of a unit's selection circle, by its type's selection scale, as the
# game's Size class sets it (Natives, aag.Natives.Lib.Primitives.Size.SelectionRadius); the game
# takes a small one for a type that names none.
BODY = {"size_tiny": 0.24, "size_small": 0.32, "size_medium": 0.44, "size_large": 0.52, "size_building": 0.96}


def gait_of(unit_type, move_type=""):
    """How a unit of this type meets the lane. A gait named above wins over the game's move type,
    so a flier drawn standing on a spike still touches the ground."""
    if unit_type in NAMED:
        return NAMED[unit_type]
    if unit_type in FLOATING or move_type in FLYING_MOVES:
        return FLYING
    return FEET


def flying(units):
    """The ids of the `units` (the game's unit types) that fly over the lane."""
    return {u.id for u in units if gait_of(u.id, u.move_type) == FLYING}


def snow_values(units):
    """What the snow shader reads of each of `units` (the game's unit types, each with its `id`,
    `move_type` and `selection_scale`): its gait, plus its body's radius in map units as the
    fraction (below 1); FLYING alone for a flier."""
    values = {}
    for u in units:
        gait = gait_of(u.id, u.move_type)
        body = min(BODY.get(u.selection_scale, BODY["size_small"]) * WIDER.get(u.id, 1), 0.99)
        values[u.id] = gait if gait == FLYING else gait + body
    return values


def flight_values(units):
    """What a shader that only asks whether a unit flies reads of each of `units`: -1 for a flier,
    1 for the others."""
    fliers = flying(units)
    return {u.id: -1 if u.id in fliers else 1 for u in units}
