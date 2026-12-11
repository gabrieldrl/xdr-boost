<p align="center">
  <img src="assets/hero.png" alt="XDR Boost" width="800">
</p>

A tiny menu bar app that makes your Mac's XDR display brighter, so it's easier to see in sunlight or bright rooms.

macOS limits everyday content to about 500 nits and keeps the rest of the display's range for HDR video. XDR Boost unlocks that reserve for everything on screen.

## Features

- **One switch** to turn the boost on or off from the menu bar
- **Boost presets:** 1.5×, 2× (default) and 4× (max)
- **Only when plugged in:** pauses the boost on battery and resumes it when you plug in
- **Launch at login**
- A native Liquid Glass menu

## Requirements

- macOS 26 or later
- A Mac with an XDR or HDR display:
  - MacBook Pro 14" or 16" (M1 Pro or later)
  - Pro Display XDR
  - HDR external displays may also work

On a display without HDR headroom, the app has nothing to unlock, so it makes no difference.

## Install

1. Download `XDR-Boost-v0.1.zip` from the [latest release](https://github.com/gabrieldrl/xdr-boost/releases/latest).
2. Unzip it and move **XDR Boost.app** to your Applications folder.
3. Open it. A sun icon appears in the menu bar.

The app isn't notarized yet, so macOS blocks it the first time. Right-click the app and choose **Open**, or run:

```bash
xattr -dr com.apple.quarantine "/Applications/XDR Boost.app"
```

## Build from source

You need Xcode 26 or later.

```bash
git clone https://github.com/gabrieldrl/xdr-boost.git
cd xdr-boost
./build.sh
```

The app is built into `build/XDR Boost.app`.

## How it works

1. **It switches on HDR mode.** The app shows a 1×1-point window in the screen's bottom-left corner, hidden behind the rounded corner of the display. The window draws a colour brighter than normal white, so macOS thinks HDR content is on screen. It turns the backlight up and makes the extra brightness available.
2. **It pushes everything into that extra brightness.** The app multiplies the display's gamma table, the last colour adjustment macOS applies to every pixel, by the boost factor. Normal white becomes up to 2× or 4× brighter.
3. **It keeps the boost working.** Twice a second, the app reapplies the boost if macOS reset it (after sleep, display changes or Night Shift). It also caps the boost at the brightness macOS currently allows, which changes with the brightness keys. When the cap applies, the menu shows "limited by brightness".
4. **It cleans up.** Turning the boost off or quitting restores your normal colour settings.

XDR Boost doesn't turn anything into real HDR. It makes normal content brighter. HDR videos will look less striking while it's on, because their extra brightness is already in use.

## Is it safe for my display?

Yes, with a few trade-offs to know about:

- **No lasting changes to your Mac.** The boost isn't saved anywhere. It goes away when you quit, restart or the app closes.
- **No burn-in.** XDR displays are LCDs with a mini-LED backlight, not OLED.
- **It stays within the display's limits.** The display's own firmware still controls heat and brightness, and dims itself if needed.
- **More battery use and heat.** A brighter backlight uses noticeably more power. Over time, extra charge cycles and heat wear the battery more than the display.
- **Slightly faster backlight aging.** Running near full brightness all day ages the LEDs a little faster over the years.

For everyday use, 2× or lower is a good balance. Turn on **Only when plugged in** to save battery.

## Troubleshooting

- **The screen doesn't get brighter.** Check that the boost is on and that your display supports HDR. At maximum system brightness, the headroom is smaller, so a preset may be capped. The menu shows "limited by brightness" when that happens.
- **Launch at login won't stay on.** Make sure the app is in `/Applications`.
- **Debug output.** Run the app from Terminal with logging on:

  ```bash
  XDRBOOST_DEBUG=1 "/Applications/XDR Boost.app/Contents/MacOS/XDRBoost"
  ```

## License

[MIT](LICENSE)
