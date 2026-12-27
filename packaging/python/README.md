# Vendored DMG builder

This directory contains the pure-Python packages needed by
`packaging/dmg-settings.py` and `scripts/package-dmg.sh`:

| Package | Version | License | Source |
|---|---|---|---|
| dmgbuild | 1.5.2 | MIT | https://github.com/dmgbuild/dmgbuild |
| ds_store | 1.3.4 | MIT | https://github.com/al45tair/ds_store |
| mac_alias | 2.2.4 | MIT | https://github.com/al45tair/mac_alias |

They are vendored so packaging does not require Homebrew, a virtual environment,
or Finder AppleScript automation. dmgbuild writes the `.DS_Store` layout
directly. Version 1.5.2 is used because it still supports the system Python 3.9
shipped with macOS.

Full license texts are in `LICENSES/`.
