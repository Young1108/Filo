![Filo — a lightweight, native clipboard manager for macOS](docs/assets/readme-banner-en.png)

A lightweight native clipboard manager for macOS. Press **⇧⌘C** to pick a recent clip, type to search, or open a preview when you need more context.

**[Download Filo 1.2.0 for Mac (DMG)](https://github.com/Young1108/Filo/releases/download/v1.2.0/Filo-1.2.0-arm64.dmg)** · [Release notes](https://github.com/Young1108/Filo/releases/tag/v1.2.0)

Requires Apple silicon and macOS 26 or later. Open the DMG and drag Filo to Applications. The app is ad hoc signed and has no Apple notarization, so macOS may block first launch.

[简体中文](README.md) · [Build and migration guide in Chinese](docs/build-and-deploy.md)

![Filo showing a text preview above the card strip with sample clips](docs/assets/preview.png)

*Actual interface: cards keep the source app and copy time; Space opens a preview with pin, edit and delete actions.*

## Everyday use

Use ← and → to move between clips. Press Return to copy, Option–Return to paste, or Option–Shift–Return to paste plain text. These defaults change if you enable paste by default.

![Filo cards showing text, links, colors, images and code](docs/assets/overview.png)

Type directly into the strip to reveal search. Clear the query to collapse it. With an empty query, Space opens a preview. During a search, Space inserts a space and Control–Space toggles preview. You can remap that shortcut if it conflicts with input source switching.

Use Command–E to edit a text clip and Command–Return to save. Option–P pins or unpins a clip. Option–Delete removes it. Escape closes the preview, clears the search, then dismisses the panel one step at a time.

## Local search

| Query | Result |
| --- | --- |
| `@yesterday @image invoice` | Images copied yesterday with “invoice” in the recognized text |
| `@today @app:safari https` | Matches from Safari today |
| `@pin @text meeting` | Pinned text clips mentioning a meeting |
| `@file` | File references |

![Filo search filtering text cards for 设计](docs/assets/search.png)

Place filters before the search term. Dates use local time and the last copy date. The app filter accepts part of an app name or bundle identifier. Exact matching ignores case. Fuzzy, regular expression and mixed modes are also available in Settings.

Filo searches titles. Generated text titles use up to 1,000 characters. Vision recognizes text from images locally and refreshes active searches when results arrive. You can filter images without text by type, date or source. Visual similarity search and external agents are outside this version.

## Trash and recovery

Open Trash from the status-bar context menu or the card’s ellipsis menu. Restore any entry within 60 minutes; deleting a single card needs no confirmation.

![Filo Trash showing deletion deadlines and restore buttons](docs/assets/trash.png)

The 60-minute window survives quitting the app. Expired entries are removed on the next launch, and restoring into a full history moves the oldest unpinned entry to Trash.

## Install and build

To import a compatible database, quit both apps and run the [migration steps](docs/build-and-deploy.md#迁移历史) before first launch.

History stays in the app sandbox. The default limit is 200 unpinned entries. Exclude sensitive apps and content in Settings. Direct paste requires Accessibility permission. You can also copy with Return and paste manually in the destination app.

Build with full Xcode and the macOS 26 SDK or later. The first build fetches Swift packages.

```sh
./scripts/build-release.command
./scripts/package-dmg.sh
```

Find the DMG and SHA-256 file in `dist/`. See [verification notes](docs/architecture.md) for performance methodology and test coverage.

[MIT license](LICENSE)
