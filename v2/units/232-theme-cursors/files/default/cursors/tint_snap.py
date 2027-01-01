# Ported from ahmed-zekry/tint-cursors (MIT License).
# Copyright (c) 2026 Ahmed Zekry. Full license text: TINT-LICENSE beside this file.
"""Fit a straight-edged shape to the pixels of one cursor size.

A vector shape drawn at a small size puts most of its edges between pixels, where they blur. Here the
straight edges of a shape are moved to the nearest whole pixel and everything between them follows.
A shape is only fitted when that leaves its thin parts and its outer size close to what was drawn.
"""
import itertools
import math
import re
from dataclasses import replace

TOKEN = re.compile(r"[A-Za-z]|-?\d*\.?\d+")
POINTS = {"M": 1, "L": 1, "Q": 2, "C": 3}
WEIGHT = .15        # the most a thin part may change in width
THIN = 7            # parts narrower than this many pixels count as thin
REACH = .51         # the most the outer edge may move, in pixels
TURNS = {0: lambda x, y: (x, y), 90: lambda x, y: (24 - y, x), -90: lambda x, y: (y, 24 - x),
         180: lambda x, y: (24 - x, 24 - y)}


def parse(path):
    """An absolute M L H V Q C Z path as (command, points); the last point of each command is on the outline."""
    tokens, index, out, current, start = TOKEN.findall(path), 0, [], (0, 0), (0, 0)
    while index < len(tokens):
        command = tokens[index]
        index += 1
        if command == "Z":
            out.append(("Z", []))
            current = start
            continue
        while index < len(tokens) and not tokens[index].isalpha():
            if command == "H":
                points, index = [(float(tokens[index]), current[1])], index + 1
            elif command == "V":
                points, index = [(current[0], float(tokens[index]))], index + 1
            else:
                count = POINTS[command]
                points = [(float(tokens[index + 2 * n]), float(tokens[index + 2 * n + 1])) for n in range(count)]
                index += 2 * count
            out.append(("L" if command in "HV" else command, points))
            current = points[-1]
            if command == "M":
                start, command = current, "L"
    return out


def edges(path):
    """Where the shape's vertical and horizontal edges lie, and its bounds: (xs, ys, (left, right, top, bottom))."""
    xs, ys, previous, start, corners = set(), set(), None, None, []
    for command, points in path:
        corner = start if command == "Z" else points[-1]
        corners.append(corner)
        if command == "M":
            start = corner
        elif previous and command in "LZ":
            if abs(previous[0] - corner[0]) < 1e-6 and abs(previous[1] - corner[1]) > .3:
                xs.add(corner[0])
            if abs(previous[1] - corner[1]) < 1e-6 and abs(previous[0] - corner[0]) > .3:
                ys.add(corner[1])
        previous = corner
    bounds = (min(x for x, _ in corners), max(x for x, _ in corners),
              min(y for _, y in corners), max(y for _, y in corners))
    return xs | set(bounds[:2]), ys | set(bounds[2:]), bounds


def fit(lines, low, high, size):
    """Fit one axis of a shape that mirrors about the centre. Returns the mapping for a coordinate, or None.

    Every edge is measured from the centre and rounded to a whole pixel. The centre sits either between two
    pixels, for parts an even number of pixels wide, or on the hotspot's pixel, for odd ones: whichever
    keeps the thin parts nearer the width they were drawn at.
    """
    scale = size / 24
    if abs(low + high - 24) > .05:
        return None
    distances = []
    for distance in sorted({round(abs(line - 12) * scale, 4) for line in lines if abs(line - 12) > 1e-6}):
        if not distances or distance - distances[-1] > .3:
            distances.append(distance)
    best = None
    for odd in (0, 1):
        for choice in itertools.product((0, 1), repeat=len(distances)):
            fitted = [math.floor(distance - odd / 2) + odd / 2 + up for distance, up in zip(distances, choice)]
            if fitted[0] <= 0 or any(later <= earlier for earlier, later in zip(fitted, fitted[1:])):
                continue
            parts = [(2 * distances[0], 2 * fitted[0])] + [
                (b - a, to_b - to_a) for a, b, to_a, to_b in zip(distances, distances[1:], fitted, fitted[1:])]
            thin = max((abs(new - old) / old for old, new in parts if old < THIN), default=0)
            wide = max(abs(new - old) for old, new in parts)
            reach = abs(fitted[-1] - distances[-1])
            if thin > WEIGHT or reach > REACH or wide > 1.01:
                continue
            cost = (thin + reach / 4 + wide / 20 + odd * .001, odd, fitted)
            if best is None or cost < best:
                best = cost
    if best is None:
        return None
    _, odd, fitted = best
    centre = 12 + odd / 2 / scale
    table = [(0.0, 0.0)] + [(distance / scale, to / scale) for distance, to in zip(distances, fitted)]

    def place(value):
        distance = abs(value - 12)
        if distance < 1e-9:
            return centre
        moved = table[-1][1] + distance - table[-1][0]
        for (a, to_a), (b, to_b) in zip(table, table[1:]):
            if a <= distance <= b:
                moved = to_a + (to_b - to_a) * (distance - a) / (b - a)
                break
        return centre + math.copysign(moved, value - 12)
    return place


def fitted(shape, size):
    """The shape with its edges on the pixels of one size, or the shape itself when it cannot be fitted well."""
    plain = not (shape.parts or shape.transform or shape.spin or shape.rim or shape.glyph or shape.detail)
    if not plain or shape.turn not in TURNS:
        return shape
    turn = TURNS[shape.turn]
    path = [(command, [turn(*point) for point in points]) for command, points in parse(shape.silhouette)]
    xs, ys, bounds = edges(path)
    across, down = fit(xs, bounds[0], bounds[1], size), fit(ys, bounds[2], bounds[3], size)
    if not across or not down:
        return shape

    def write(commands):
        return "".join(command if command == "Z" else command + " ".join(
            f"{across(x):.4f} {down(y):.4f}" for x, y in points) for command, points in commands)
    accent = shape.accent and write(
        [(command, [turn(*point) for point in points]) for command, points in parse(shape.accent)])
    return replace(shape, silhouette=write(path), accent=accent, turn=0)
