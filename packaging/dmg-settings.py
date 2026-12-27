# dmgbuild settings for Filo.
#
# This file is executed by dmgbuild. Absolute paths and version labels are
# injected with -D so the Python source stays free of machine-specific paths.

import os

app_path = defines["app"]
app_name = os.path.basename(app_path)
index_marker = defines["index_marker"]
background_path = defines["background"]
volume_icon = defines.get("volume_icon", None)

if not os.path.isdir(app_path):
    raise ValueError("app bundle not found: %s" % app_path)
if not os.path.isfile(background_path):
    raise ValueError("DMG background not found: %s" % background_path)

files = [app_path, index_marker]
symlinks = {"Applications": "/Applications"}
icon_locations = {
    app_name: (180, 219),
    "Applications": (460, 219),
}

# Do not add `hide_extensions` here. dmgbuild implements it with
# `SetFile -a E`, which writes com.apple.FinderInfo onto the app and makes
# `codesign --verify --deep --strict` fail on the mounted bundle. Showing
# "Filo.app" is a small cosmetic cost for a valid signature.

background = background_path
icon = volume_icon
window_rect = ((190, 140), (640, 400))
default_view = "icon-view"
icon_size = 112
text_size = 12
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
format = "UDZO"
filesystem = "HFS+"
