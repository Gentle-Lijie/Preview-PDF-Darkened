# Preview-PDF-Darkened

[中文说明](README_CN.md)

A lightweight [Ammonia](https://github.com/CoreBedtime/ammonia) tweak for macOS **Preview.app** (tested on macOS 15 Sequoia) that brings native-sharpness Dark Mode to PDF reading—without installing a third-party PDF reader.

## Features

- **100% Native 2x Retina Sharpness**: Avoids `NSView.contentFilters` (which forces 1x offscreen Core Image rasterization in AppKit). Uses a two-layer GPU compositor blend directly on top of `PDFView`.
- **Custom Dark Paper + Pure White Text**: Defaults to `#181917` dark paper with `#FFFFFF` crisp text via `CIDifferenceBlendMode` + `CIScreenBlendMode`, keeping font anti-aliasing smooth.
- **Follow System Appearance**: Automatically observes `NSApp.effectiveAppearance` via KVO and switches all open PDF windows in real time when macOS toggles Light/Dark mode.
- **Quick Toggle Shortcut**: Adds **Dark Mode for PDF** (`⌘⇧D`) and **Follow System Appearance** to Preview's **View** menu.
- **Zero Interaction Interference**: Click-through Auto Layout overlays (`hitTest:` returns `nil`) keep text selection, annotations, links, scrolling, sidebar toggles, and window resizing completely responsive.
- **Scoped Injection**: Ships with an Ammonia `.whitelist` targeting only `/Preview.app/Contents/MacOS/Preview`.

## Requirements

- macOS with **SIP disabled** (`csrutil disable` in Recovery Mode)
- [Ammonia](https://github.com/CoreBedtime/ammonia) tweak loader installed (`/var/ammonia/core/tweaks/`)
- **Apple Silicon**: `arm64e` ABI enabled (reboot required after setting):
  ```bash
  sudo nvram boot-args="-arm64e_preview_abi"
  ```
- Xcode Command Line Tools (`xcode-select --install`)

## Quick Install

```bash
git clone https://github.com/Gentle-Lijie/Preview-PDF-Darkened.git
cd Preview-PDF-Darkened
make install
```

Reopen **Preview.app** and open any PDF (you can test with the included `dark_mode_pdf_test_suite.pdf`).

## Usage

- **Automatic**: Enabled by default (`View → Follow System Appearance`). Switching macOS between Light and Dark mode updates open PDFs immediately.
- **Manual Toggle**: Press **`⌘ + ⇧ + D`** (or click `View → Dark Mode for PDF`) to toggle on/off at any time—handy for already-dark slides or photos.

## Customization

To change the dark background color (default `#181917`), edit `tintOverlay.fillColor` in `PreviewDarkPDF.m` and run `make install`:

```objc
tintOverlay.fillColor = [NSColor colorWithSRGBRed:(0x18 / 255.0)
                                            green:(0x19 / 255.0)
                                             blue:(0x17 / 255.0)
                                            alpha:1.0];
```

## How It Works

1. Hooks `-[PDFView viewDidMoveToWindow]` and `-[PDFView setDocument:]` inside `com.apple.Preview`.
2. Pins two click-through `DarkPDFOverlayView` layers to `PDFView` using Auto Layout constraints:
   - **Layer 1 (`zPosition = 100`)**: Pure white `#FFFFFF` with `CIDifferenceBlendMode` (maps `#FFFFFF → #000000` and `#000000 → #FFFFFF` at full Retina resolution).
   - **Layer 2 (`zPosition = 101`)**: `#181917` with `CIScreenBlendMode` (maps `#000000 → #181917` while keeping `#FFFFFF` pure white).

## Known Limitations

- Because inversion happens at the GPU compositing layer, embedded raster photos and already-dark slides will also invert. Press `⌘⇧D` to temporarily view original colors.
- macOS 26 (Tahoe) added a built-in **View → Use Dark Appearance for PDF** option; this tweak is primarily aimed at macOS 15 Sequoia and earlier.

## Uninstall

```bash
make uninstall
```

## License

MIT
