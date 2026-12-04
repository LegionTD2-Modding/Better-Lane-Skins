"""The colour each unit bleeds into the water skin: by what the unit is, else by what the game says
its body is made of (its skin type)."""
# The values the water's blood shader reads for each colour.
RED, OIL, GREEN, PURPLE, BLUE, DUST = 1, 2, 3, 4, 5, 6

# What a unit not named below bleeds, by its skin type; any other skin bleeds red.
BY_SKIN = {
    "skin_flesh": RED,
    "skin_metal": OIL,
    "skin_stone": DUST,
    "skin_carapace": BLUE,
    "skin_ethereal": PURPLE,
}

KINDS = {
    # Machines leak oil: the Mech legion's robots and war machines, the mercenaries' and
    # Mastermind's contraptions, turrets and toys.
    OIL: [
        "peewee_unit_id", "veteran_unit_id", "bazooka_unit_id", "zeus_unit_id", "pyro_unit_id",
        "aps_unit_id", "mps_unit_id", "tempest_unit_id", "leviathan_unit_id", "berserker_unit_id",
        "fatalizer_unit_id", "millennium_unit_id", "doomsday_machine_unit_id", "reactor_unit_id",
        "carapace_unit_id", "drill_golem_unit_id", "skyfish_unit_id", "siege_ram_unit_id", "robo_unit_id",
        "pulsebot_unit_id", "skybot_unit_id", "goblin_copter_unit_id", "whirlybird_unit_id",
        "crawling_catapult_unit_id", "wandering_trebuchet_unit_id", "mr_brewpot_unit_id",
        "heroic_mr_brewpot_unit_id", "gatling_gun_unit_id", "vulcan_cannon_unit_id", "annihilator_unit_id",
        "giga_annihilator_unit_id", "scrappy_unit_id", "heroic_scrappy_unit_id",
    ],
    # Plants bleed sap, insects and slimes green ichor.
    GREEN: [
        "buzz_unit_id", "consort_unit_id", "wileshroom_unit_id", "canopie_unit_id", "honeyflower_unit_id",
        "deathcap_unit_id", "seedling_unit_id", "chloropixie_unit_id", "sakura_unit_id", "treant_unit_id",
        "tree_of_life_unit_id", "tree_of_knowledge_unit_id", "mantis_unit_id", "cardinal_unit_id",
        "killer_slug_unit_id", "sludge_unit_id", "blob_unit_id", "slime_larva_unit_id", "slime_siren_unit_id",
        "mini_slime_unit_id", "eggsack_unit_id", "hydra_unit_id", "hydraling_unit_id",
    ],
    # Spirits, the undead, demons of the void and things of magic bleed a dark violet essence.
    PURPLE: [
        "proton_unit_id", "atom_unit_id", "nucleus_unit_id", "windhawk_unit_id", "violet_unit_id",
        "fenix_unit_id", "bone_warrior_unit_id", "bone_crusher_unit_id", "fire_archer_unit_id",
        "nightmare_unit_id", "doppelganger_unit_id", "lord_of_death_unit_id", "hades_unit_id",
        "undead_dragon_unit_id", "thanatos_unit_id", "ghost_knight_unit_id", "pirate_skeleton_unit_id",
        "spectral_scallywag_unit_id", "eternal_wanderer_unit_id", "samurai_soul_unit_id",
        "masked_spirit_unit_id", "false_maiden_unit_id", "soul_gate_unit_id", "hell_gate_unit_id",
        "legion_lord_unit_id", "legion_king_unit_id", "void_manta_unit_id", "warp_wing_unit_id",
        "shadow_dancer_unit_id", "shadow_dancer_clone_unit_id", "dread_knight_unit_id",
        "dread_knight_clone_unit_id", "cursed_casket_unit_id", "radiant_halo_unit_id", "arc_of_justice_unit_id",
    ],
    # Crustaceans, scorpions, snails and octopuses have blue, copper-based blood; water and
    # ice spirits bleed their own blue.
    BLUE: [
        "crab_unit_id", "granddaddy_unit_id", "scorpion_unit_id", "scorpion_king_unit_id", "king_claw_unit_id",
        "crabling_unit_id", "pincer_unit_id", "crab_warlock_unit_id", "crabomancer_unit_id", "octopus_unit_id",
        "giant_quadrapus_unit_id", "kraken_unit_id", "snail_unit_id", "giant_snail_unit_id", "hermit_unit_id",
        "devilfish_unit_id", "bounty_hunter_unit_id", "kingpin_unit_id", "grarl_unit_id", "ocean_templar_unit_id",
        "aqua_spirit_unit_id", "rogue_wave_unit_id", "priestess_of_the_abyss_unit_id", "azeria_unit_id",
        "yozora_unit_id", "arctaire_unit_id",
    ],
    # Stone, mud and fire crumble into dust and ash.
    DUST: [
        "mudman_unit_id", "golem_unit_id", "rocko_unit_id", "maccabeus_unit_id", "gargoyle_unit_id",
        "fire_elemental_unit_id", "fire_lord_unit_id", "punching_bag_unit_id", "mythium_dummy_unit_id",
    ],
    # Fish and other living things the game calls something else bleed red.
    RED: [
        "angler_unit_id",
    ],
}
NAMED = {unit: kind for kind, units in KINDS.items() for unit in units}


def kind_of(unit_type, skin_type=""):
    """The colour a unit of this type bleeds."""
    return NAMED.get(unit_type) or BY_SKIN.get(skin_type, RED)


def values(units, flying=()):
    """The colour each of `units` (the game's unit types, each with its `id` and `skin_type`)
    bleeds, for the shader: negative for the ids in `flying`, which leave the water alone."""
    return {u.id: (-1 if u.id in flying else 1) * kind_of(u.id, u.skin_type) for u in units}
