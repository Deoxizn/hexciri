# Ported from ahmed-zekry/tint-cursors (MIT License).
# Copyright (c) 2026 Ahmed Zekry. Full license text: TINT-LICENSE beside this file.
"""Tint cursor shapes on a 24-unit grid.

Each shape is a silhouette, an accent that is clipped to it, and a hotspot. The accent sits on the
lower or trailing edge of a shape, on the edge a resize arrow pushes against, and fills a badge.

There are three families. They share most shapes and differ in the pointer, the hands and the text
beam: Crescent (the default) and Arc carry a curved band, Tail a level one on a classic arrow.
"""
from dataclasses import dataclass, replace
import math
import re

OUTLINE = 1.45
FRAMES, DELAY = 24, 40   # the busy ring: one turn in about a second
GAP = 22                 # degrees left open in the busy ring, so its turning shows at small sizes
MIRROR = "translate(24 0) scale(-1 1)"


@dataclass(frozen=True)
class Shape:
    silhouette: str = ""
    hotspot: tuple = (12, 12)
    accent: str = ""          # drawn accent area, in grid space
    rim: float = 0            # or: width of an automatic lower-right rim
    solid: bool = False       # or: the whole shape is accent
    spin: bool = False        # or: the shape turns, one step per frame, and a quarter of it is accent
    glyph: tuple = ()         # (path, stroke width or 0 to fill, colour role) drawn on top
    detail: str = ""          # thin inner lines in the outline colour
    join: str = "round"
    transform: str = ""       # applied to the whole shape
    turn: float = 0           # degrees about the centre; a drawn accent turns with the shape
    evenodd: bool = False     # the silhouette has holes
    handed: bool = False      # mirrored in the left-handed themes
    parts: tuple = ()         # (shape, x, y, scale) for a shape built from others


def circle(cx, cy, r):
    return f"M{cx - r} {cy}a{r} {r} 0 1 0 {2 * r} 0a{r} {r} 0 1 0 {-2 * r} 0Z"


def ring(cx, cy, outer, inner):
    return circle(cx, cy, outer) + circle(cx, cy, inner)


def rounded(path, radius=.42):
    """Soften the corners of a straight-edged path. Arrow tips, where two slanted edges meet, stay sharp."""
    out = []
    for points in _polygons(path):
        steps = []
        for index, corner in enumerate(points):
            before, after = points[index - 1], points[(index + 1) % len(points)]
            if all(abs(a - b) > 1e-6 for other in (before, after) for a, b in zip(other, corner)):
                steps.append("{:.3f} {:.3f}".format(*corner))
                continue

            def toward(other):
                length = math.dist(corner, other)
                share = min(radius, length / 2.2) / length
                return tuple(a + (b - a) * share for a, b in zip(corner, other))
            steps.append("{:.3f} {:.3f}Q{:.3f} {:.3f} {:.3f} {:.3f}".format(*toward(before), *corner, *toward(after)))
        out.append("M" + "L".join(steps) + "Z")
    return "".join(out)


def _polygons(path):
    """The corner points of each closed part of a path made only of M, L, H, V and Z."""
    done, points, x, y = [], [], 0, 0
    for command, numbers in re.findall(r"([MLHVZ])([^MLHVZ]*)", path):
        values = [float(number) for number in re.findall(r"-?\d*\.?\d+", numbers)]
        if command == "Z":
            done.append(points)
            points = []
        elif command == "H":
            for x in values:
                points.append((x, y))
        elif command == "V":
            for y in values:
                points.append((x, y))
        else:
            for x, y in zip(values[::2], values[1::2]):
                points.append((x, y))
    return done


def gapped(outer, inner, gap=GAP):
    """A ring with a gap that starts at the leading edge of its accent quarter, which points down."""
    angle = math.radians(90 + gap)
    ox, oy = 12 + outer * math.cos(angle), 12 + outer * math.sin(angle)
    ix, iy = 12 + inner * math.cos(angle), 12 + inner * math.sin(angle)
    return (f"M{ox:.3f} {oy:.3f}A{outer} {outer} 0 1 1 12 {12 + outer}L12 {12 + inner}"
            f"A{inner} {inner} 0 1 0 {ix:.3f} {iy:.3f}Z")


def animated(shape):
    return shape.spin or any(animated(part[0]) for part in shape.parts)


def mirrored(shape):
    """The left-handed form: handed shapes flip, and a badge changes side without flipping."""
    if not shape.handed:
        return shape
    x, y = shape.hotspot
    parts = tuple((mirrored(part), 24 - x0 - 24 * scale, y0, scale) for part, x0, y0, scale in shape.parts)
    if parts:
        return replace(shape, hotspot=(24 - x, y), parts=parts)
    flipped = shape.transform.removeprefix(MIRROR).strip() if shape.transform.startswith(MIRROR) \
        else f"{MIRROR} {shape.transform}".strip()
    return replace(shape, hotspot=(24 - x, y), transform=flipped)


# Four arms round an open centre, so the pixel being aimed at stays visible.
CROSSHAIR = Shape(
    silhouette="M10.4 1.4H13.6V8.4H10.4ZM10.4 15.6H13.6V22.6H10.4ZM1.4 10.4H8.4V13.6H1.4ZM15.6 10.4H22.6V13.6H15.6Z",
    accent="M0 24V18.6C8 18.9 16 18.9 24 18.6V24Z")
CELL = Shape(
    silhouette=rounded("M9.35 2.5H14.65V9.35H21.5V14.65H14.65V21.5H9.35V14.65H2.5V9.35H9.35Z"),
    accent="M0 24V16.2C8 17.2 16 17.2 24 16.2V24Z")
KILL = Shape(
    silhouette="M10.1 1.4H13.9V10.1H22.6V13.9H13.9V22.6H10.1V13.9H1.4V10.1H10.1Z",
    accent="M30.4 0V30.4H0Z", turn=45)

# Shapes that point both ways carry the accent on the end that faces down or right. It is drawn on
# the level shape and turns with it.
FAR_END = "M15.4 0C17.3 8 17.3 16 15.4 24H24V0Z"
ARROWS = rounded("M1.4 12L6.6 6.8V10.3H17.4V6.8L22.6 12L17.4 17.2V13.7H6.6V17.2Z")
RESIZE_EW = Shape(silhouette=ARROWS, accent=FAR_END)
RESIZE_NS = Shape(silhouette=ARROWS, accent=FAR_END, turn=90)
RESIZE_NWSE = Shape(silhouette=ARROWS, accent=FAR_END, turn=45)
RESIZE_NESW = Shape(silhouette=ARROWS, accent=FAR_END, turn=135)

# One-way resize: an arrow pushing against the edge or the corner it moves, which is the accent.
EDGE = rounded("M1.6 10.3H10.4V6.8L15.6 12L10.4 17.2V13.7H1.6ZM19 4.4H22.4V19.6H19Z")
EDGE_BAR = "M17.6 0H24V24H17.6Z"
RESIZE_E, RESIZE_S, RESIZE_W, RESIZE_N = (Shape(silhouette=EDGE, accent=EDGE_BAR, turn=turn) for turn in (0, 90, 180, 270))
CORNER = ((Shape(silhouette=rounded("M.6 10.3H11.4V6.8L16.6 12L11.4 17.2V13.7H.6Z"), turn=45), 0, 0, 1),
          (Shape(silhouette=rounded("M19 7.6H22.4V22.4H7.6V19H19Z"), solid=True), 0, 0, 1))
RESIZE_SE, RESIZE_SW, RESIZE_NW, RESIZE_NE = (
    Shape(parts=CORNER, transform=f"rotate({turn} 12 12)") for turn in (0, 90, 180, 270))

# A divider with an arrow on each side.
SPLIT = rounded("M10.4 2.6H13.6V21.4H10.4ZM1 12L5.7 7.3V10.6H7.6V13.4H5.7V16.7Z"
                "M23 12L18.3 7.3V10.6H16.4V13.4H18.3V16.7Z")
SPLIT_END = "M15 0H24V24H15Z"
COL_RESIZE = Shape(silhouette=SPLIT, accent=SPLIT_END)
ROW_RESIZE = Shape(silhouette=SPLIT, accent=SPLIT_END, turn=90)

MOVE = Shape(
    silhouette=rounded("M12 1.2L15.8 5.2H13.5V10.5H18.8V8.2L22.8 12L18.8 15.8V13.5H13.5V18.8H15.8L12 22.8L8.2 18.8"
                       "H10.5V13.5H5.2V15.8L1.2 12L5.2 8.2V10.5H10.5V5.2H8.2Z"),
    accent="M0 24V16.6C8 18.4 16 18.4 24 16.6V24Z")
ALL_SCROLL = Shape(
    silhouette=rounded("M12 1.6L16.2 6.6H7.8ZM12 22.4L7.8 17.4H16.2ZM1.6 12L6.6 7.8V16.2ZM22.4 12L17.4 16.2V7.8Z")
    + circle(12, 12, 2.7),
    accent="M0 16H24V24H0Z")

# A single arrow carries the accent on its tail, like the pointer. The hotspot is the tip.
ARROW = rounded("M1.6 10.3H16V6.8L22.6 12L16 17.2V13.7H1.6Z")
ARROW_TAIL = "M0 0H7.2C8.6 8 8.6 16 7.2 24H0Z"
ARROW_RIGHT = Shape(silhouette=ARROW, accent=ARROW_TAIL, hotspot=(22, 12))
ARROW_DOWN = Shape(silhouette=ARROW, accent=ARROW_TAIL, hotspot=(12, 22), turn=90)
ARROW_LEFT = Shape(silhouette=ARROW, accent=ARROW_TAIL, hotspot=(1, 12), turn=180)
ARROW_UP = Shape(silhouette=ARROW, accent=ARROW_TAIL, hotspot=(12, 1), turn=270)

# A ring crossed by a bar, drawn level and then turned to run from the upper left to the lower right.
NOT_ALLOWED = Shape(
    silhouette="M2.4 12a9.6 9.6 0 1 0 19.2 0a9.6 9.6 0 1 0 -19.2 0Z"
               "M6.26 10.3A6 6 0 0 1 17.74 10.3ZM6.26 13.7A6 6 0 0 0 17.74 13.7Z",
    accent="M14.2 0C17.4 8 17.4 16 14.2 24H24V0Z", turn=45, evenodd=True)

WAIT = Shape(silhouette=gapped(9.6, 5.2), spin=True)

# A filled lens with its sign in the outline colour; the handle is the accent.
LENS = ("M16.729 14.325L21.95 19.546A1.7 1.7 0 0 1 19.546 21.95L14.325 16.729A8 8 0 1 1 16.729 14.325Z")
HANDLE = "M8 24Q15.5 15.5 24 8V24Z"
ZOOM_IN = Shape(silhouette=LENS, accent=HANDLE, glyph=("M10 6.4V13.6M6.4 10H13.6", 2.3, "line"), hotspot=(10, 10), handed=True)
ZOOM_OUT = Shape(silhouette=LENS, accent=HANDLE, glyph=("M6.4 10H13.6", 2.3, "line"), hotspot=(10, 10), handed=True)

# Both tools are drawn level, pointing left, then turned so the tip sits at the lower left.
PENCIL = Shape(
    silhouette="M-2.5 12L3.4 9.2H23.6A1.4 1.4 0 0 1 25 10.6V13.4A1.4 1.4 0 0 1 23.6 14.8H3.4Z",
    accent="M19.6 0H30V24H19.6Z", detail="M3.4 9.2V14.8", turn=-45, hotspot=(1, 22), handed=True)
COLOR_PICKER = Shape(
    silhouette="M-2.4 12L-.4 10.4H13.4V7.8H16.6V9.2H22.8A2.2 2.2 0 0 1 25 11.4V12.6A2.2 2.2 0 0 1 22.8 14.8H16.6V16.2"
               "H13.4V13.6H-.4Z",
    accent="M16.6 0H30V24H16.6Z", turn=-45, hotspot=(1, 22), handed=True)

# The open and the closed hand share a palm, so the cursor does not jump when a drag starts.
PALM = "V15.4C19.2 19.6 16.3 22.4 13 22.4H12.4Q9.9 22.4 7.7 19.8"
DISC = circle(12, 12, 9.6)
BADGE_AT = (11.2, 11.2, .52)


def family(pointer, link, beam, beam_band, palm_band, badge_at=BADGE_AT):
    """Every shape of one family, from the parts that give it its character."""
    def badged(shape):
        # A smaller pointer with a badge at its lower right.
        return Shape(hotspot=(0, 0), handed=True, parts=((pointer, 0, 0, .74), (shape, *badge_at)))

    def badge(sign, width, silhouette=DISC):
        # The badge is accent and its sign the outline colour, as in the zoom cursors: the sign
        # stays readable at 24 px, where the body colour is often too close to the accent.
        return badged(Shape(silhouette=silhouette, solid=True, glyph=(sign, width, "line")))

    grab = Shape(
        silhouette="M7.6 13.4V4.65a1.45 1.45 0 0 1 2.9 0V3.45a1.45 1.45 0 0 1 2.9 0V4.45a1.45 1.45 0 0 1 2.9 0"
                   "V6.65a1.45 1.45 0 0 1 2.9 0" + PALM + "L3.5 14.9C2 13.1 4 11 5.8 12.2Z",
        accent=palm_band, detail="M10.5 4.65V11M13.4 4.45V11M16.3 6.65V11", hotspot=(12, 11), handed=True)
    grabbing = Shape(
        # A fist: a row of knuckles with notches between them, and the thumb curled over the palm.
        silhouette="M7.6 15.6V12.25a1.45 1.45 0 0 1 2.9 0V11.85a1.45 1.45 0 0 1 2.9 0V12.05a1.45 1.45 0 0 1 2.9 0"
                   "V12.85a1.45 1.45 0 0 1 2.9 0" + PALM + "L6.5 18.4C5.2 16.9 6 15.2 7.6 15.6Z",
        accent=palm_band,
        detail="M10.5 12.25V13.7M13.4 12.05V13.7M16.3 12.85V14.1M7.9 16.2C9.9 15.5 11.7 16.3 12.3 18.1",
        hotspot=(12, 11), handed=True)
    return {
        "pointer": pointer, "link": link, "text": Shape(silhouette=beam, accent=beam_band), "wait": WAIT,
        "progress": badged(Shape(silhouette=gapped(9.6, 4.6), spin=True)),
        "crosshair": CROSSHAIR, "move": MOVE, "resize-ew": RESIZE_EW, "resize-ns": RESIZE_NS,
        "resize-nwse": RESIZE_NWSE, "resize-nesw": RESIZE_NESW, "not-allowed": NOT_ALLOWED,
        "grab": grab, "grabbing": grabbing,
        "help": badge("M8.5 9.5a3.5 3.5 0 1 1 5.4 2.9c-1.3.8-1.9 1.5-1.9 2.6M12 18.4h.01", 3),
        "copy": badge("M12 6.6V17.4M6.6 12H17.4", 3.4),
        "alias": badge("M7.4 17c0-4.6 2.8-7.2 7.6-7.2M12.4 6.2l3.6 3.6-3.6 3.6", 2.8),
        "context-menu": badge("M7.2 8h9.6M7.2 12h9.6M7.2 16h9.6", 2.4,
                              "M5.4 2.6h13.2a2.8 2.8 0 0 1 2.8 2.8v13.2a2.8 2.8 0 0 1-2.8 2.8H5.4"
                              "a2.8 2.8 0 0 1-2.8-2.8V5.4a2.8 2.8 0 0 1 2.8-2.8Z"),
        "no-drop": badge("M7.8 7.8L16.2 16.2", 3.4),
        "zoom-in": ZOOM_IN, "zoom-out": ZOOM_OUT,
        "vertical-text": Shape(silhouette=beam, accent=beam_band, turn=-90), "cell": CELL,
        "resize-n": RESIZE_N, "resize-e": RESIZE_E, "resize-s": RESIZE_S, "resize-w": RESIZE_W,
        "resize-ne": RESIZE_NE, "resize-nw": RESIZE_NW, "resize-se": RESIZE_SE, "resize-sw": RESIZE_SW,
        "col-resize": COL_RESIZE, "row-resize": ROW_RESIZE, "all-scroll": ALL_SCROLL,
        "arrow-up": ARROW_UP, "arrow-down": ARROW_DOWN, "arrow-left": ARROW_LEFT, "arrow-right": ARROW_RIGHT,
        "right-pointer": mirrored(pointer), "pencil": PENCIL, "color-picker": COLOR_PICKER, "kill": KILL,
    }


# The mitred outline of each pointer carries its tip to the grid corner, which is the hotspot.
CRESCENT_POINTER = Shape(
    # A slim tailless arrow with a curved back. The band is a crescent along the back: thin at the
    # bottom-left tip, fullest in the middle and thin again at the right tip.
    silhouette="M0.92 1.48 L15.42 14.53 C15.79 14.86 15.58 15.42 15.1 15.44 C10.28 15.57 6.47 17.21 3.74 21.6 C3.44 22.07 2.75 21.9 2.7 21.35 Z",
    accent="M2.67 21.01 C4.18 14.09 10.01 11.96 15.59 15.06 L20.56 14.57 L20.56 23.51 L1.79 23.51 Z",
    hotspot=(0, 0), join="miter", handed=True)
ARC_POINTER = Shape(
    # A notch in the back, and the straight-edged facet below it is the accent.
    silhouette="M0.92 1.48 L16.56 12.93 C17.1 13.34 16.94 14.15 16.25 14.3 L9.09 15.2 L4.86 21.6 C4.41 22.3 3.38 22 3.24 21.15 Z",
    accent="M-0.81 11.7 L9.09 15.2 L3.69 24 L-0.81 24 Z",
    hotspot=(0, 0), join="miter", handed=True)
TAIL_POINTER = Shape(
    # The classic arrow, and the whole tail is the accent.
    silhouette="M0.65 1.369L14.705 12.836Q15.31 13.33 14.529 13.338L8.805 13.397Q8.656 13.399 8.718 13.534"
               "L11.671 19.953Q11.861 20.367 11.447 20.557L8.159 22.07Q7.745 22.26 7.555 21.846L4.602 15.427"
               "Q4.54 15.292 4.428 15.39L1.24 18.158Q0.65 18.67 0.65 17.889Z",
    accent="M4.5 15.4L8.75 13.45L14 21L8 25Z",
    hotspot=(0, 0), join="miter", handed=True)

BAND_LINK = Shape(
    silhouette="M8.97 13.54 7.59 3.86C7.18 1 11.02.43 11.43 3.28L12.32 9.59C12.03 7.2 15.12 6.76 15.45 9.14"
               "L15.62 10.36C15.36 8.02 18.26 7.69 18.55 10.02L18.7 11.27C18.66 9.3 21.41 9.45 21.5 11.87"
               "L21.64 15.25C21.83 19.74 18.45 22.36 14.5 22.36H13.87Q10.79 22.36 8.39 19.76L3.31 14.22"
               "C1.75 12.41 3.85 10.37 5.77 11.56Z",
    accent="M8.39 19.76C14.43 20.34 19.64 17.64 21.57 12.89L24 12V24H4Z",
    hotspot=(10, 1), handed=True,
    # The source drawing leans left; this brings the finger closer to upright.
    transform="rotate(4.5 12 13)")
TAIL_LINK = Shape(
    silhouette="M8.15 13.18V3.5a1.82 1.82 0 0 1 3.64 0V9.61a1.71 1.71 0 0 1 3.42 0V10.6a1.61 1.61 0 0 1 3.22 0V11.78"
               "a1.48 1.48 0 0 1 2.96 0V15.36C21.39 18 20.23 18.39 19.68 21.32Q19.47 22.65 18.23 22.65H11.95"
               "Q10.9 22.65 10.5 21.49C9.8 19.67 8.7 19.29 7.01 17.29L3.19 12.64C1.8 10.95 4.03 8.77 5.84 10.69Z",
    accent="M0 18.9H24V24H0Z", hotspot=(10, 1), handed=True)

# A beam with flared feet, and a band that rises from both feet to a level line in the stem.
BAND_BEAM = ("M8 1.25H16V3.75C14.1 3.75 13.4 5.1 13.4 6.8V17.2C13.4 18.9 14.1 20.25 16 20.25V22.75H8V20.25"
             "C9.9 20.25 10.6 18.9 10.6 17.2V6.8C10.6 5.1 9.9 3.75 8 3.75Z")
BAND_BEAM_FOOT = "M0 24V20.25H9C11.4 19.8 12.8 18.2 13.6 15.4H24V24Z"
# A slab beam, and its foot is the accent.
TAIL_BEAM = "M8.35 1.35H15.65V4.65H13.35V19.35H15.65V22.65H8.35V19.35H10.65V4.65H8.35Z"
TAIL_BEAM_FOOT = "M0 17.2H24V24H0Z"

BAND_PALM = "M7.7 19.8C13.2 20.4 17.6 18 19.2 13.4L24 12V24H4Z"
TAIL_PALM = "M0 18.9H24V24H0Z"

# The key is the part of a theme's name that follows "Tint"; the default family has none.
STYLES = {
    # The two tailless arrows are narrow, so their badges sit closer in.
    "": family(CRESCENT_POINTER, BAND_LINK, BAND_BEAM, BAND_BEAM_FOOT, BAND_PALM, (9.3, 10.7, .52)),
    "Arc": family(ARC_POINTER, BAND_LINK, BAND_BEAM, BAND_BEAM_FOOT, BAND_PALM, (10.0, 10.8, .52)),
    "Tail": family(TAIL_POINTER, TAIL_LINK, TAIL_BEAM, TAIL_BEAM_FOOT, TAIL_PALM),
}
SHAPES = STYLES[""]
QUARTER = "M12 12L32 12A20 20 0 0 1 12 32Z"


def draw(shape, colors, uid, weight=OUTLINE, angle=0, outline=1):
    """Return the SVG fragment for one shape in one colourway, drawn on the 24-unit grid.

    angle is how far a spinning shape has turned, in degrees. outline widens the outline alone, for the
    small sizes at which it would otherwise be too thin to see.
    """
    group = f'<g transform="{shape.transform}">' if shape.transform else "<g>"
    if shape.parts:
        return group + "".join(
            f'<g transform="translate({x} {y}) scale({scale})">{draw(part, colors, f"{uid}-{index}", weight / scale, angle, outline)}</g>'
            for index, (part, x, y, scale) in enumerate(shape.parts)) + "</g>"
    degrees = angle if shape.spin else shape.turn
    turn = f' transform="rotate({degrees} 12 12)"' if degrees else ""
    rule = ' fill-rule="evenodd" clip-rule="evenodd"' if shape.evenodd else ""
    path = f'd="{shape.silhouette}"{rule}'
    body = colors["accent"] if shape.solid else colors["body"]
    clip = f'<clipPath id="{uid}"><path {path}{turn}/></clipPath>'
    if shape.rim:
        accent = (f'<mask id="{uid}"><path {path}{turn} fill="#fff"/>'
                  f'<g transform="translate({-shape.rim} {-shape.rim})"><path {path}{turn} fill="#000"/></g></mask>'
                  f'<path {path}{turn} fill="{colors["accent"]}" mask="url(#{uid})"/>')
    elif shape.spin:
        accent = f'{clip}<g clip-path="url(#{uid})"><path d="{QUARTER}"{turn} fill="{colors["accent"]}"/></g>'
    elif shape.accent:
        accent = f'{clip}<g clip-path="url(#{uid})"><path d="{shape.accent}"{turn} fill="{colors["accent"]}"/></g>'
    else:
        accent = ""
    lines = ""
    if shape.detail:
        lines += (f'<path d="{shape.detail}"{turn} fill="none" stroke="{colors["line"]}" stroke-width="{weight * .62}" '
                  f'stroke-linecap="round"/>')
    if shape.glyph:
        sign, width, role = shape.glyph
        paint = f'fill="none" stroke="{colors[role]}" stroke-width="{width}" stroke-linecap="round" stroke-linejoin="round"'
        lines += f'<path d="{sign}"{turn} {paint}/>'
    # The outline is drawn first and the fill over it, so the fill keeps the full drawn shape and only
    # the outer half of the outline shows. The outline is the background colour: were it drawn on top,
    # it would eat into the shape wherever it blends with the surface behind.
    return (f'{group}<path {path}{turn} fill="none" stroke="{colors["line"]}" stroke-width="{weight * outline if outline != 1 else weight}" '
            f'stroke-linejoin="{shape.join}" stroke-linecap="round" stroke-miterlimit="8"/>'
            f'<path {path}{turn} fill="{body}"/>{accent}{lines}</g>')
