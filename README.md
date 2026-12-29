# Windows 3.1 screen savers for macOS

Swift ports of the savers in the Windows 3.1 source (`source/win31/win31/core/shell/scrnsave`), as native `.saver` bundles for Apple silicon, macOS 14 or later.

    ./build.sh            # makes the savers in build/
    ./build.sh install    # and puts them in ~/Library/Screen Savers
    swift test --parallel

Then choose one in System Settings > Wallpaper > Screen Saver…, under **Other** (Show All). **Options** opens its setup dialog.

Options is a small app inside each saver (`Sources/Setup`, `SetupApp.swift`), because macOS 27 often loses a saver's own dialog.
It keeps the settings in `~/Library/Application Support/Windows 3.1 Screen Savers`.

| Saver | Original | Settings |
|---|---|---|
| Starfield Simulation | `stars/STARS.C` | warp speed, number of stars |
| Flying Windows | `flywin/FLYWIN.C` | warp speed, number of windows |
| Mystify | `mystify/MYSTIFY.C` | for each of two shapes: on or off, lines, colors |
| Marquee | `marquee/MARQUEE.C` | text, position, speed, font, colors |
| Blank Screen | `default/SCRNSAVE.C` | none, as in the original |

- `Sources/Savers/Engines.swift`: the animations. `SaverView.swift`: the macOS side. `Sheets.swift`: the setup dialogs.
- `Tests/oracle.py` compiles the original C animation code against a tiny stand-in for Windows. The tests check that the port
  draws the same pixels from the same random seed. They compare every tenth frame of 2,000, at 640 by 480 with default settings.
  Flying Windows is compared in its squares mode, so the logo itself is checked only by eye.
- `.build/release/Preview check build` loads the built bundles, runs them, and saves pictures of each and its options window in `build/obj`.

## How it looks

The picture is about 480 lines high, enlarged by a whole number, so stars and lines are as big as they were on a VGA screen.
Motion is 18.2 frames a second, the fastest a Windows 3.1 timer could go.

## Differences from the original

- No password options: macOS has its own lock screen setting. No Help button.
- Mystify always clears the screen first. Drawing over your open windows would need permission to record the screen.
- Starfield and Flying Windows keep the original share of stars in view on screens wider than 4:3.
- Marquee's Format Text dialog is part of the main one, and has Mac fonts as well as the Windows System font.

## What isn't here

Two things are Microsoft's copyright, so they aren't in this repository:

- The Windows 3.1 source. Put this folder next to its `source` folder to run the pixel comparisons; without it those tests are skipped.
- `VGASYS.FNT`, the System font that Marquee uses. `build.sh` copies it from that source into `Resources`. Without it, Marquee uses a Mac font.
  Don't distribute a Marquee saver that was built with it.
