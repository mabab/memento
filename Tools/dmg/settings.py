# dmgbuild settings for the Memento disk image: the app on the left, Applications on the right.
# Used by ./build.sh --release; run by hand as
#   uvx dmgbuild@2.0.0 -s Tools/dmg/settings.py -D app=build/Memento.app Memento build/Memento.dmg
import os.path

application = defines.get("app", "build/Memento.app")  # noqa: F821

format = "UDZO"
files = [application]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(application, "Contents", "Resources", "AppIcon.icns")

# Paths are relative to the repository root; dmgbuild picks up the @2x file next to it.
background = "Tools/dmg/dmg-background.png"
window_rect = ((200, 120), (640, 400))
default_view = "icon-view"
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
show_icon_preview = False

icon_size = 112
text_size = 13
icon_locations = {
    os.path.basename(application): (170, 190),
    "Applications": (470, 190),
}
