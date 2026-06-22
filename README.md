# Something Ancient

A small 2D platformer built with [DragonRuby](https://dragonruby.org/). You play a
chicken, you stomp Lovecraftian monsters, you try not to die.

## How to play

- **← / →** to move, **Space** to jump.
- Hold **Space** in mid-air to **glide**.
- **Stomp** enemies from above to hurt them. Touch one from the side and *you* take the hit — you've got three hearts (with a moment of mercy after each one).
- The thorns are solid *and* they bite, so mind your landings.

Find the **Princess** and stomp her three times to win. She floats, and she keeps calling in dogs, so don't take your time. Beat her and press **Space** to go again.

## Running it

This is the `mygame/` folder of a DragonRuby project. Drop it into a DragonRuby engine folder (with the art in place — see below) and run `./dragonruby` from the engine root. The in-game console (backtick) takes `$gtk.reset` to restart the level.

## Getting the art

The sprite packs aren't included in this repo — their licenses don't allow
redistributing the raw assets, and that's fair. If you want to run the game with art,
grab the two packs from the links in the credits below and drop them into
`mygame/sprites/` (and `mygame/Slimes/`) matching the paths the code expects. The code
itself is all here.

## Art credits

Almost none of the art here is mine. This game only exists because some genuinely
talented people put their work out into the world for others to build on. Thank you.

### Maaot — [Mossy Cavern](https://maaot.itch.io/mossy-cavern)

The backbone of the whole look:

- the mossy tileset the levels are built from
- the thorn hazards
- the slime

Used under the pack's license (free and commercial use, modification allowed).

### Doppelmulti — [Silly Lovecraft Monsters Pack](https://doppelmulti.itch.io)

The chibi cthulhu enemies — the tentacle, cthuling, cthulhu princess, and cthulhu dog.

Credited here as required by the pack's license.

### The chicken

The player is a Cucco, lifted straight from *The Legend of Zelda: A Link to the Past*.
That's Nintendo's character, not mine — a fond homage rather than an original asset.
Thank you to **Shigeru Miyamoto** and **Takashi Tezuka**, who gave the world the
chicken you do not want to mess with.

### Other

- The `misc/` sprites (dragon, ship, explosion, stars) are the sample assets that
  ship with DragonRuby and aren't used in the game.
