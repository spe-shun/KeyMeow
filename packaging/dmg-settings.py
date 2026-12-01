"""Finder presentation for the KeyMeow drag-to-install disk image."""

format = "UDZO"
filesystem = "HFS+"
files = [(defines["app"], "KeyMeow.app")]
symlinks = {"Applications": "/Applications"}
icon = defines["volume_icon"]
background = defines["background"]

default_view = "icon-view"
# Finder counts the title bar and the user's optional path bar in the window bounds.
window_rect = ((140, 110), (780, 492))
show_toolbar = False
show_status_bar = False
show_pathbar = False
show_sidebar = False
show_tab_view = False
arrange_by = None
label_pos = "bottom"
icon_size = 68
text_size = 13
icon_locations = {"KeyMeow.app": (205, 69), "Applications": (575, 69)}
