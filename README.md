# DCT-FloorTiles: a raised floor for DataCenter Tycoon

Real datacenters hide their cables under a raised floor. Now yours can too.

Buy the raised floor once for your Datacenter hall. Your power and network cables and your water and drain lines can then run below the tiles, in
yellow cable trays. Lift a tile to see them, choose per cable whether it runs on the floor or below it, and choose where
it goes into the floor.

> Co-op hasn't been played with a second player yet. Please report problems in
> [Issues](https://github.com/EvilGnome93/DCT-FloorTiles/issues).

## What it does

* **One purchase for the whole Datacenter hall**, on the Locations page of the Company menu: $750,000 (a setting)
* **Floor tiles** with a steel frame below them. Look at a tile and press **T** to lift it or put it back
* **Power and network cables, water and drain lines run below the floor**, in yellow trays. They follow by themselves when you move or
  sell a cable
* **Your choice per cable:** a cable you lay stays on the floor. Look at it and press **Shift+T** to put it below the
  floor or back on top. Short cables, like a switch right next to a rack, can go below too
* **Where it goes into the floor:** look at a spot on a cable and press **Ctrl+T**. Each end has its own spot. A cable
  that lies on the floor goes below with it
* **A hint shows the keys:** look at a tile or a cable and a small box below the middle of the screen tells you which
  key does what there
* **Rubber rings** where a cable goes through a closed tile
* **Four looks:** Light, Grey, Dark (like the hall) and Blue-grey. Once you own the floor, the button on its card
  switches between them
* **Fewer cable problems:** nobody trips over cables, cables don't interfere with each other, and every cable counts as
  tidy. That's hard to test in a running company, so it should work. If it doesn't, please make a report

<img src="images/tile-looks.png" width="720" alt="The four tile looks: Light, Grey, Dark and Blue-grey, each with one lifted tile">

The picture of the four looks is drawn from the mod's own tile data. In the game, light and shadow make them look a
little different.

## Requirements

* DataCenter Tycoon (Steam, Windows)
* [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) 4.0.0
* [DCT ModKit](https://github.com/ModworksDCT/DCTModKit) 0.8.5 or newer
* **Co-op: every player needs this mod**, in the same version

## Installing

The easy way: install **Floor Tiles** with the [ModRack Launcher](https://github.com/ModworksDCT/DCT-Launcher).
It also installs UE4SS and the DCT ModKit, and keeps the mod up to date.

By hand: download `FloorTiles-v<version>.zip` from [Releases](https://github.com/EvilGnome93/DCT-FloorTiles/releases)
and unpack it so you get `DataCenter Tycoon\DCTMods\FloorTiles\mod.json`. Start the game and load a save.

Back up your saves first, as with any mod: `%LOCALAPPDATA%\AITycoon\Saved\SaveGames`.

## Settings

In the mod's settings in the game, or in `config.json`. A new key works from the next game start.

| Setting | Default | What it does |
|---------|---------|--------------|
| `price` | 750000 | What the raised floor costs, in dollars |
| `key` | T | Lifts or lays a tile. With Shift it moves a cable, with Ctrl it picks where a cable goes into the floor |
| `hints` | on | The box with the keys when you look at a tile or a cable |
| `cables` | floor | Where cables run unless you chose otherwise for one: `floor` or `below` |
| `look` | light | The look of a new floor: `light`, `grey`, `dark` or `blue`. Change it later with the button on the card |

## Good to know

* Only the Datacenter hall. Power and network cables, water and drain lines can go below; air ducts and high voltage lines stay on
  the floor. Extra inputs of a cooling tower or a CDU (its power and drain) stay on the floor too.
* The floor stays solid above an open tile: you, your staff and your machines don't fall in. You lay cables with the
  game's own tools, as always.
* The mod never changes your cables. Their corners stay on the floor in your save. The mod only hides how the game draws
  them and draws them below the floor itself.
* Open tiles, your choices per cable and the look of the tiles are kept per save, in `DCTMods\_saves\FloorTiles`.
  In co-op every player has their own.
* The rules against tripping and interference are the game's own settings. They count for all cables, so hoses and
  cables upstairs profit too.
* A cable on the floor hangs in the air where it crosses an open tile.

## Other mods

Played together with [Area Extension](https://github.com/ModworksDCT/DCT-AreaExtension) 0.7.3,
[Second Floor](https://github.com/TheBeepBoop/DCT-Second-Floor) 1.2.0,
[Ceiling Shelf](https://github.com/EvilGnome93/DCT-CeilingShelf) 1.0.1 and
[Wall Shelves+](https://github.com/EvilGnome93/DCT-WallShelvesPlus) 1.0.4.

* Area Extension replaces the hall's walls with its own. Without it, Floor Tiles does that itself.
* Cables upstairs and on ceiling or wall shelves stay as the game draws them.

## Problems?

Press **Ctrl+Shift+F8** in the game: the mod writes what it sees to the log, `DataCenter Tycoon\AITycoon\Binaries\Win64\ue4ss\UE4SS.log`,
in lines with `[FloorTiles]`. Add those lines to your report.

## Removing

Delete the `FloorTiles` folder. Your cables are back as the game draws them. The purchase stays in your save: if you
install the mod again, the floor is yours again without paying.

## Credits

Made by EvilGnome93 for the Casual Chaos Collective.
The copy of the hall's walls (`shell.lua`) and the card on the Locations page (`card.lua`) come from
[Area Extension](https://github.com/ModworksDCT/DCT-AreaExtension) by MajinBarx (MIT). The way of adding that card
follows [The Office](https://github.com/p0st21/DCT-TheOffice) by p0st21 (MIT).
Thanks to MajinBarx for fixing the ModKit within the hour when testing this mod found a crash.

## License

All rights reserved, see [LICENSE](LICENSE). You're free to play with this mod and show it in videos and streams. Want to
use its code, models or pictures, or upload it somewhere else? Just ask me first.
The parts from Area Extension and The Office stay under their own MIT licenses:
[LICENSE-AreaExtension.txt](LICENSE-AreaExtension.txt) and [LICENSE-TheOffice.txt](LICENSE-TheOffice.txt).
Versions up to and including 0.9.1 were released under the MIT License and stay under it.

This mod uses the DCT ModKit API; it changes no game files.
