"""Tint cursor families rendered in the active theme colors.

Ported from ahmed-zekry/tint-cursors (MIT License), keeping the shapes and
small-size pixel fitting while using Hexciri's palette and Xcursor renderer.
Full license text: TINT-LICENSE beside this file.
"""
from pathlib import Path

import tint_shapes as shapes
import tint_snap as snap

# Canonical family names used by theme.toml [cursors] and stock set labels.
FAMILIES = {"Tint": "", "Tint Arc": "Arc", "Tint Tail": "Tail"}

# Cursor names from Tint, primary file first, aliases after it.
NAMES = {
  "pointer": ("default", "left_ptr", "arrow", "top_left_arrow"),
  "link": ("pointer", "hand", "hand1", "hand2", "pointing_hand", "9d800788f1b08800ae810202380a0822",
           "e29285e634086352946a0e7090d73106"),
  "text": ("text", "xterm", "ibeam"),
  "wait": ("wait", "watch"),
  "progress": ("progress", "left_ptr_watch", "half-busy", "00000000000000020006000e7e9ffc3f",
               "08e8e1c95fe2fc01f976f1e063a24ccd", "3ecb610c1bf2410f44200f48c40d3599"),
  "crosshair": ("crosshair", "cross", "tcross", "cross_reverse", "diamond_cross", "target", "dotbox",
                "dot_box_mask", "draped_box", "icon"),
  "move": ("move", "fleur", "size_all", "all-resize", "4498f0e0c1937ffe01fd06f973665830",
           "9081237383d90e509aa00f00170e968f"),
  "resize-ew": ("ew-resize", "sb_h_double_arrow", "h_double_arrow", "size_hor", "size-hor",
                "028006030e0e7ebffc7f7070c0600140"),
  "resize-ns": ("ns-resize", "sb_v_double_arrow", "v_double_arrow", "double_arrow", "size_ver", "size-ver",
                "00008160000006810000408080010102"),
  "resize-nwse": ("nwse-resize", "bd_double_arrow", "size_fdiag", "c7088f0f3e6c8088236ef8e1e3e70000"),
  "resize-nesw": ("nesw-resize", "fd_double_arrow", "size_bdiag", "fcf1c3c7cd4491d801f1e1c78f100000"),
  "not-allowed": ("not-allowed", "forbidden", "crossed_circle", "circle", "03b6e0fcb3499374a867c041f52298f0"),
  "grab": ("grab", "openhand"),
  "grabbing": ("grabbing", "closedhand", "dnd-move", "dnd-none", "fcf21c00b30f7e3f83fe0dfd12e71cff"),
  "help": ("help", "question_arrow", "whats_this", "left_ptr_help", "dnd-ask",
           "5c6cd98b3f3ebcb1f9c7f1c204630408", "d9ce0ab605698f320427677b458ad60b"),
  "copy": ("copy", "dnd-copy", "1081e37283d90000800003c07f3ef6bf", "6407b0e94181790501fd1e167b474872",
           "b66166c04f8c3109214a4fbd64a50fc8"),
  "alias": ("alias", "link", "dnd-link", "3085a0e285430894940527032f8b26df",
            "640fb0e74195791501fd1ed57b41487f", "a2a266d0498c3104214a47bd64ab0fc8"),
  "context-menu": ("context-menu",),
  "no-drop": ("no-drop", "dnd-no-drop", "dnd_no_drop"),
  "zoom-in": ("zoom-in", "zoom_in"),
  "zoom-out": ("zoom-out", "zoom_out"),
  "vertical-text": ("vertical-text",),
  "cell": ("cell", "plus"),
  "resize-n": ("n-resize", "top_side"),
  "resize-e": ("e-resize", "right_side"),
  "resize-s": ("s-resize", "bottom_side"),
  "resize-w": ("w-resize", "left_side"),
  "resize-ne": ("ne-resize", "top_right_corner", "ur_angle"),
  "resize-nw": ("nw-resize", "top_left_corner", "ul_angle"),
  "resize-se": ("se-resize", "bottom_right_corner", "lr_angle"),
  "resize-sw": ("sw-resize", "bottom_left_corner", "ll_angle"),
  "col-resize": ("col-resize", "split_h", "14fef782d02440884392942c11205230"),
  "row-resize": ("row-resize", "split_v", "2870a09082c103050810ffdffffe0204"),
  "all-scroll": ("all-scroll",),
  "arrow-up": ("up-arrow", "sb_up_arrow", "center_ptr", "up_arrow"),
  "arrow-down": ("down-arrow", "sb_down_arrow"),
  "arrow-left": ("left-arrow", "sb_left_arrow"),
  "arrow-right": ("right-arrow", "sb_right_arrow"),
  "right-pointer": ("right_ptr", "draft_large", "draft_small"),
  "pencil": ("pencil", "draft"),
  "color-picker": ("color-picker",),
  "kill": ("X_cursor", "x-cursor", "pirate", "kill"),
}

# Small-size guidance from Tint's build script. The current renderer sizes are
# 24, 32, 48, 64 and 96; the 16/20 entries stay here if sizes are extended.
MINIMUM_OUTLINE = {16: .70, 20: .78, 24: .85}
FITTED = {
  24: ("crosshair", "move", "cell", "resize-ew", "resize-ns", "col-resize", "row-resize"),
  32: ("text", "vertical-text", "cell"),
}

# Preview shapes map to Tint's own shape keys.
PREVIEW = {
  "default": "pointer", "pointer": "link", "text": "text", "grab": "grab",
  "move": "move", "copy": "copy", "zoom-in": "zoom-in", "wait": "wait",
}


def colors(palette):
  """Map Hexciri's foreground/background/accent roles to Tint's three colors."""
  accent = palette.get("tint") or palette["accent"]
  return {
    "body": accent, "line": palette["edge"], "accent": palette["body"],
    "surface": palette["edge"], "text": palette["body"], "tint": accent,
  }


def frames(shape, palette, outline=1):
  steps = shapes.FRAMES if shapes.animated(shape) else 1
  return tuple(
    '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">'
    + shapes.draw(shape, palette, "a", angle=step * 360 / steps, outline=outline)
    + "</svg>"
    for step in range(steps)
  )


def widening(size):
  return max(1, MINIMUM_OUTLINE.get(size, 0) / (shapes.OUTLINE / 2 * size / 24))


def images(style, key, size, palette):
  """Hotspot, delay and SVG frames for one shape at one cursor size."""
  shape = shapes.STYLES[style][key]
  hot = [min(size - 1, round(value * size / 24)) for value in shape.hotspot]
  drawn = snap.fitted(shape, size) if key in FITTED.get(size, ()) else shape
  plain = drawn is shape and widening(size) == 1
  sources = frames(drawn, palette) if plain else frames(drawn, palette, widening(size))
  delay = shapes.DELAY if len(sources) > 1 else 0
  return hot, delay, sources


def preview_svg(style, key, palette):
  return frames(shapes.STYLES[style][key], colors(palette))[0]


def source_bytes():
  paths = (Path(__file__), Path(shapes.__file__), Path(snap.__file__))
  return b"".join(path.read_bytes() for path in paths)
