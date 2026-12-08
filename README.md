# Better lane skins

A [ProLeak](https://github.com/LegionTD2-Modding/ProLeak) plugin for Legion TD 2. It draws the
lanes with shaders that react to the game, laid over the lane's own skin (the game's, or yours),
which shows through, and under the build grid. Each covers the lane's build grid: the water
reaches the lane's walls, runs out onto a beach about a block and a half past the grid's ends and
fades out towards the ends of the lane's skin, in rounded corners; the others fade out over a block
above and below it. Flying and hovering units leave the water and the snow untouched, and so do
the Seedling, the Chloropixie, the Golden Buckler, the Royal Guard, Yozora, the Lord Of Death, the
Nightmare and the Ghost Knight. The Granddaddy, Maccabeus and the Legion King hover in the game but
walk on these skins.

- **Water**: a sandy beach at each end of the lane, shelving down to the deepest water in the
  middle. Sand covers the bed near the beaches and between the stones of the lane's skin, which
  show further out, bent by the ripples, bluer and blurrier the deeper they lie, with caustics
  over them. The surface reflects the sky and glints in the sun, and wind waves cross it, calmer
  in a build phase. At each end the swell rises as the water shallows and breaks into foam, then
  runs up the beach, each wave to its own height; the backwash leaves foam and wet sand that dries
  in a few seconds. The units stand in the water, wading deep in the middle of the lane and only
  paddling near the beaches, foam where it meets them.
  A walking unit pushes a bow wave ahead of it and sends rings out behind it, with foam round its
  feet and along its trail; a unit standing still only stirs the water. A
  unit that falls sheds a little blood where it fell, in its own colour: red for the living, oil
  for machines, green for plants, insects and slimes, violet for spirits, the undead and void
  creatures, blue for crabs, scorpions, snails, octopuses and water spirits, and dust for stone
  and fire. The waves sway the blood to and fro and every unit walking through it pushes it
  aside and pulls it along. Once the lane leaks, every attacker still walking on it drags the
  fallen defenders' blood in its path along with it, smearing it in its own colour on the way to
  the king, while the attackers' own blood fades out. The blood drifts and spreads in thick, dark
  clouds, and washes out once the lane is cleared or the fight is over. Oil floats as a dark film
  with bands of colour on it. The water is clearer when the lane holds.
- **Heatmap**: where each side's units stood and walked during the fight builds up heat, from
  blue to red, fading slowly. Each build phase clears it. Show both sides, only the attackers
  (waves and mercenaries), or only the lane's own fighters.
- **Snow**: a shallow layer of fresh snow on the lane, ending past the grid in an uneven edge.
  It takes the colour of the winter map's snow, with its whiter and bluer patches, a violet tint
  where it is trodden and a darker blue in the shade, with soft lumps (shaped after ambientCG's
  Snow010A, CC0). In a fight, every unit leaves a trail in it by the way it moves, with a low rim of
  snow along it. A unit on foot presses a shallow footprint each stride. Where many steps fall, as
  on a wave's way down the lane, the prints run together into grey, lumpy slush. A vehicle cuts a rut under each wheel: three for the Cursed Casket, the
  Cage Of Pain and the Iron Maiden (two in front and one centred at the back), four for the Big Wig,
  the Dwarf Banker and the Siege Ram. Scrappy, Super Scrappy, Pulsebot, APS, MPS, Millennium, the
  Doomsday Machine and the Drill Golem leave two tank tracks with tread bars across them. The
  snake-like units (Sea Serpent, Deepcoiler, Priestess Of The Abyss, Azeria, Aqua Spirit, Fire
  Elemental, Rogue Wave, Honeyflower, Deathcap, Slime Larva, Wileshroom, Banana Haven, Banana Bunk,
  Blob, Sludge, Kobra, Carapace, Killer Slug, Snail, Giant Snail and Mimic) leave one smooth trough
  as wide as their body, the Mimic's wider still. The Quadrapus and the Giant Quadrapus leave two
  smooth troughs side by side, where a tank's tracks would run. Grarl, Ocean Templar, King Claw,
  Hydra and Hydraling leave the prints of their two hands and the groove of the tail they drag. Holy
  Avenger, Sovereign, Chained Fist, Oathbreaker and Oathbreaker Final Form stand on a point and draw
  one thin groove. Maccabeus sets its two three-toed feet down under its sides, left and right in
  turn, and the Granddaddy walks on the tips of its six legs as an insect does, three at a time (the
  front and back legs of one side with the middle leg of the other), each leg landing by the print
  of the leg ahead of it. Steps fall a stride apart however fast a unit goes. Snow slowly falls back into the trails,
  and the lane is fresh again once the fight is over.
- **Hole**: the lane opens into a deep hole under the build grid, which stays drawn over it. Its
  walls show the dirt it is dug through, darker with depth, down to black. The camera sees into it
  from where it stands, so moving it shows the walls.
- **Magic hole**: the hole, with a pillar under each cell of the build grid that rises out of the
  dark to carry the units over it. The cells ahead of a walking unit rise before it reaches them,
  fast but in plain view, and sink back a moment after it has left; a white glow runs round a
  pillar's top while it moves. A pillar's top is its square of the lane as the game draws it,
  taken down with it, so with every pillar up the lane looks as it was, apart from the seams
  between them.

## Settings

| Setting | |
|---|---|
| Lane skin | Water, Heatmap, Snow, Hole, Magic hole, or Off. |
| Lanes | Your lane, your team's lanes, or every lane. |
| Heatmap shows | Both sides, the attackers, or the defenders. |
| Heatmap fading | How much heat fades each second, in %; 0 keeps the whole fight's. |

## Performance

Each skin costs graphics card time every frame, for each lane it draws, so the cost depends on the
Lanes setting. The table gives that time during a fight with 64 units on the lane, and the share
of a 60 FPS frame (16.7 ms) it takes. The "Your lane" columns are the cost with Lanes set to Your
lane, the "Every lane" columns with Lanes set to Every lane (all eight lanes). Your team's lanes
costs the "Your lane" time once for each lane of your team.

| Lane skin | Your lane | Your lane, share of a frame | Every lane | Every lane, share of a frame |
|---|---|---|---|---|
| Water | 0.21 ms | 1.3% | 1.65 ms | 9.9% |
| Snow | 0.037 ms | 0.2% | 0.30 ms | 1.8% |
| Heatmap | 0.011 ms | 0.07% | 0.09 ms | 0.5% |
| Hole | 0.012 ms | 0.07% | 0.10 ms | 0.6% |
| Magic hole | 0.025 ms | 0.15% | 0.20 ms | 1.2% |

With 16 units on the lane, Water takes 0.13 ms a lane and Snow 0.034 ms; Heatmap and Hole cost the
same. The times grow with a slower graphics card in proportion: on a card a fifth as fast, Water on
every lane takes about 8 ms of each frame.

The times were measured on an AMD Radeon RX 7900 XTX (Mesa radeonsi, Linux), with Unity
2022.3.62f2 drawing each shader through OpenGL at the size the game draws it; the game itself draws
through Direct3D 11.
