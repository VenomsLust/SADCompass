# SAD Compass

A *Stranded: Alien Dawn* mod that adds a compass strip to the HUD, under the time
controls (top left, flush with the screen edge). N, NE, E, SE, S, SW, W and NW
slide past a fixed gold marker as the camera turns.

## Orientation

+X is East and −Y is North (so +Y is South). The game's own code uses the same
convention: `Building.lua` treats `forward_dir` 0 as East, 90° as South (+y) and
270° as North (−y). The heading is `CalcOrientation(camera eye, look-at) + 90°`.

The map's own `mapdata.MapOrientation` (used only to place the sun) is ignored.

## Install

Copy `mod/Compass` into the game's Mods folder, then enable **Compass** in the
in-game Mod Manager:

```powershell
Copy-Item -Recurse -Force "mod\Compass" "$env:APPDATA\Stranded - Alien Dawn\Mods\Compass"
```

The Workshop preview is `mod/Compass/Images/Preview.jpg` (1024×1024, under Steam's
1 MB limit). Its full-size source is `art/preview-source.png`, which is not shipped.

## How it works

`Code/Compass.lua` listens for `InGameInterfaceCreated` and adds stock
`XWindow`/`XText` controls to the HUD's `idTopLeft` column. A real-time thread
repositions the marks every 33 ms when the heading changes. The code uses no
custom classes, no `math` library (the mod sandbox has none) and only integer
arithmetic (`MulDivRound`).
