<p align="center">
  <img src="App/AppIcon.png" width="120" alt="Plink icon">
</p>

<h1 align="center">Plink</h1>

<p align="center">A tiny macOS menu bar app that converts HEIC/HEIF photos to JPG.<br>Drag them in. JPGs <em>plink</em> next to the originals.</p>

<p align="center">
  <a href="https://justplink.com"><b>Website</b></a> ·
  <a href="https://github.com/nicklafferty/plink/releases/latest"><b>Download</b></a> ·
  <a href="https://github.com/nicklafferty/plink/releases"><b>Releases</b></a>
</p>

<p align="center">
  <img src="https://img.shields.io/github/v/release/nicklafferty/plink?color=2b2b2e" alt="Latest release">
  <img src="https://img.shields.io/badge/platform-macOS%2012%2B-2b2b2e" alt="macOS 12+">
  <img src="https://img.shields.io/github/license/nicklafferty/plink?color=2b2b2e" alt="MIT License">
</p>

---

## Download

Grab the latest **signed & notarized** build from **[justplink.com](https://justplink.com)** or the
[releases page](https://github.com/nicklafferty/plink/releases/latest) — unzip and drag
`Plink.app` into your Applications folder. It opens with a normal double-click, no Gatekeeper
warnings. Prefer to compile it yourself? See [Build](#build).

## Features

- 🪶 **Tiny & native** — a single Swift file, no dependencies, pure system frameworks (AppKit + ImageIO).
- 🎯 **Drag & drop** — drop `.heic`/`.heif` onto the popover, or drag files over the menu bar droplet to open it automatically.
- 🗂 **Finder Quick Action** — right-click HEIC files → **Quick Actions → Convert HEIC to JPG**.
- ⚡️ **Batch + progress** — converts multiple files at once with a live progress bar.
- 🖼 **Quality preserved** — keeps orientation metadata, exports at 92% JPEG quality.
- 📂 JPGs are saved **next to their originals** by default; choose a custom destination any time.
- 🔄 **Quiet update checks** — Plink checks GitHub releases once a day and shows a small menu bar dot when a new version is ready.

## Requirements

- macOS 12 (Monterey) or later
- Xcode command line tools (`xcode-select --install`) to build from source

## Build

```sh
./build.sh
```

Produces the app bundle at `dist/Plink.app`.

## Install

```sh
./install.sh
```

The installer:

- copies the app to `/Applications/Plink.app`
- launches it and sets it to open at login
- installs the Finder Quick Action at `~/Library/Services/Convert HEIC to JPG.workflow`
- registers a fallback Finder service from the app bundle

## Usage

Click the droplet in the menu bar, then drop `.heic` or `.heif` files onto the popover (or click the drop zone to choose files). You can also drag HEIC files straight over the menu bar droplet; Plink opens the popover only while you are dragging supported files. Converted JPGs land beside their original files by default. Files from temporary, hidden, or unwritable folders fall back to your Desktop. Right-click the menu bar icon to quit.

You can also right-click HEIC files in Finder and choose **Quick Actions → Convert HEIC to JPG**. Conversion runs without opening the Plink popover or taking focus. Launching an updated Plink also repairs Quick Actions installed by older versions. The converted JPG is saved in the same Finder folder as the original when that folder is writable; otherwise it falls back to your Desktop.

Finder sends all selected HEIC and HEIF files to one process. Each batch converts up to two photos at a time. You can drop more photos into the menu bar app while it works. Plink queues them and shows a combined result when it finishes.

Plink checks the image format before decoding and accepts photos up to 64 megapixels. If the JPG name is taken, Plink saves a numbered copy without overwriting the existing file.

Plink checks for new GitHub releases quietly in the background once a day. If an update is available, the menu bar droplet gets a small dot; click Plink and use the update button, or right-click the droplet and choose **Download Plink**. You can also check manually from the update button any time.

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## Installing a release

Prebuilt `Plink.zip` downloads from [Releases](../../releases) are **Developer ID
signed and notarized by Apple**, so they open with a normal double-click — just
unzip and drag `Plink.app` to `/Applications`.

Builds you make yourself with `./build.sh` are ad-hoc signed (no warning when run
locally). See [RELEASING.md](RELEASING.md) for how signed/notarized releases are
produced.

## Uninstall

```sh
rm -rf "/Applications/Plink.app"
rm -rf "$HOME/Library/Services/Convert HEIC to JPG.workflow"
```

Then remove **Plink** from **System Settings → General → Login Items** if you enabled launch-at-login.

## License

[MIT](LICENSE) © [Nick Lafferty](https://www.linkedin.com/in/nicklafferty)

---

<p align="center">
  <a href="https://justplink.com">justplink.com</a> ·
  <a href="https://github.com/nicklafferty/plink/releases">Releases</a> ·
  <a href="https://www.linkedin.com/in/nicklafferty">LinkedIn</a>
</p>
