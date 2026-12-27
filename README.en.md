<div align="center">

<img src="https://raw.githubusercontent.com/Young1108/Filo/v1.2.0/docs/assets/filo.png" width="84" height="84" alt="">

# Filo

**A lightweight native clipboard manager for macOS with local search**

Press <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>C</kbd> to open your history. Start typing to find text in clips and screenshots.

**[Download Filo 1.2.0](https://github.com/Young1108/Filo/releases/download/v1.2.0/Filo-1.2.0-arm64.dmg)** · [Install with an agent](#ask-an-agent-to-install-filo) · [Quick demo](#search-and-quick-paste) · [Releases](https://github.com/Young1108/Filo/releases) · [简体中文](README.md)

Apple silicon · macOS 26+ · MIT

</div>

[![Filo clipboard cards](https://raw.githubusercontent.com/Young1108/Filo/v1.2.0/docs/assets/overview.png)](docs/assets/overview.png)

<p align="center">
  <a href="docs/assets/overview.png">Card view</a> ·
  <a href="docs/assets/preview.png">Text preview</a> ·
  <a href="docs/assets/search.png">Search view</a>
</p>

## Installation

Open the DMG and drag Filo to Applications. The app is ad hoc signed and has not been notarized by Apple. macOS may block first launch. [SHA-256](https://github.com/Young1108/Filo/releases/download/v1.2.0/Filo-1.2.0-arm64.dmg.sha256)

## Ask an agent to install Filo

<details>
<summary>Show installation prompt</summary>

Copy this prompt into an agent that can operate your Mac.

```text
Install Filo on this Mac and verify that it launches.

1. Check the chip, macOS version and any installed copy of Filo.
   If Filo is already up to date, just verify that it launches.
2. Check the latest stable release at https://github.com/Young1108/Filo/releases/latest
   and download the compatible DMG and its matching .sha256 file.
3. Verify the DMG’s SHA-256. Stop and explain if the Mac is incompatible,
   the checksum file is missing or verification fails.
4. Install Filo.app in Applications and eject the disk image.
   Ask before replacing an existing copy. Preserve settings and history.
   Do not read clipboard contents.
5. Launch Filo, report the version, path and launch result, and tell me how to open the panel.
   If macOS blocks launch or requests permission, guide me through the manual steps.
   Do not bypass system security checks.
```

</details>

## Search and quick paste

Place the cursor in the destination app. Press <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>C</kbd> to open Filo, then release the keys.

| Goal | Try it |
| --- | --- |
| Paste the second clip | Hold <kbd>⌘</kbd> to see numbers and press <kbd>2</kbd>. Filo closes and pastes at the cursor. |
| Search first | Start typing or press <kbd>⌘</kbd> <kbd>F</kbd>. Matches are renumbered. Press <kbd>⌘</kbd> <kbd>1</kbd> to paste the first numbered result. |
| Edit a query | Delete removes a character. Press Esc to dismiss a search opened with ⌘F. |

**⌘ + 1–9** always pastes directly and requires Accessibility permission. It targets the first nine unpinned results in either layout. Pins keep their own shortcuts. You can type digits and Shift symbols such as `@` in search.

**Practice with samples** in General → Quick start and permissions. Press ⌘2, type `apple`, then press ⌘1. The same card, `developer.apple.com`, moves from second to first. Practice leaves your clipboard and document untouched.

The bottom card layout scrolls horizontally with a mouse wheel. When cards overflow, a slim position bar appears in the existing bottom padding and can be dragged to jump through history. It hides when every card fits and never adds height. Horizontal trackpad gestures keep native momentum.

## Everyday use

Use ← and → to move between clips. Press Return to copy, Option–Return to paste, or Option–Shift–Return to paste plain text. These defaults change if you enable paste by default.

Type directly into the strip to reveal search. Clear the query to collapse it. With an empty query, Space opens a preview. During a search, Space inserts a space and Control–Space toggles preview. You can remap that shortcut if it conflicts with input source switching.

Use Command–E to edit a text clip and Command–Return to save. Option–P pins or unpins a clip. Option–Delete removes it. Escape closes the preview, clears the search, then dismisses the panel one step at a time.

## Local search

| Query | Result |
| --- | --- |
| `@yesterday @image invoice` | Images copied yesterday with “invoice” in the recognized text |
| `@today @app:safari https` | Matches from Safari today |
| `@pin @text meeting` | Pinned text clips mentioning a meeting |
| `@file` | File references |

![Search results](https://raw.githubusercontent.com/Young1108/Filo/v1.2.0/docs/assets/search.png)

Place filters before the search term. Dates use local time and the last copy date. The app filter accepts part of an app name or bundle identifier. Exact matching ignores case. Fuzzy, regular expression and mixed modes are also available in Settings.

Filo searches titles. Generated text titles use up to 1,000 characters. Vision recognizes text from images locally and refreshes active searches when results arrive. You can filter images without text by type, date or source. Visual similarity search and external agents are outside this version.

## Trash and recovery

Open Trash from the status-bar context menu or the card’s ellipsis menu. Restore any entry within 60 minutes; deleting a single card needs no confirmation.

[View the Trash window](docs/assets/trash.png)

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
