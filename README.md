# XDR Boost

A tiny menu bar app that makes the whole screen brighter on Macs with an XDR
display (MacBook Pro 14"/16" M1 Pro and later, Pro Display XDR). It works the
same way as BrightIntosh, Vivid and similar apps.

Menu (Liquid Glass, macOS 26+): **on/off toggle**, **boost presets 1× / 2× (default) / 4× (max)**,
**only when plugged in** (pauses on battery), **launch at login**.

A preset is capped at the headroom macOS currently allows; the menu shows
"limited by brightness" when that happens.

## Build and install

```bash
./build.sh
cp -R "build/XDR Boost.app" /Applications/
open "/Applications/XDR Boost.app"
```

Requires macOS 26 or later.

Launch at login only works reliably when the app is in `/Applications`.

## How it works

1. **Turn on EDR.** macOS caps normal (SDR) content at about 500 nits and saves
   the rest of the panel's range (up to 1000 nits sustained, 1600 nits peak) for
   HDR content. The app shows a 1×1-point, click-through window in the
   bottom-left corner, hidden by the rounded display corner. Inside it is a Metal
   layer with `wantsExtendedDynamicRangeContent` drawing a colour brighter than
   1.0. macOS sees HDR content and turns on EDR headroom.
2. **Scale everything into the headroom.** The display's gamma table is
   multiplied by the boost factor (`CGSetDisplayTransferByTable`). While EDR is
   on, values above 1.0 show brighter than normal SDR white.
3. **Keep it working.** Every 0.5 s the app caps the factor at the current
   headroom (`maximumExtendedDynamicRangeColorComponentValue`, which changes with
   the brightness keys) and reapplies it if macOS reset the table after
   sleep/wake, a display change or Night Shift.
4. **Clean up.** Turning it off or quitting restores the ColorSync settings.

It does not turn anything into real HDR. It just makes SDR content brighter.
Expect more battery use, more heat, and some mini-LED blooming. The panel's
firmware still enforces its own brightness limits.

## Debugging

```bash
XDRBOOST_DEBUG=1 "build/XDR Boost.app/Contents/MacOS/XDRBoost"
```
