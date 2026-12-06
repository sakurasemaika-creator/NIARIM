"""The sample work shown in the store listing: a windmill on a green hill
under a balloon, clouds and birds, eight frames that loop.

Writes, for each frame, three SVG layers in the canvas's own pixels
(1080x1350): the line art, the flat colours and the shading, plus a preview
of the three on the paper (the sky). Render them with `render_svg.cjs`.

    python3 tool/store_listing/art.py <out-dir>

The sky is the work's paper colour, not a layer, so the onion skin shows the
other frames over it. The sails turn a quarter turn in eight frames; with
four sails the ninth frame is the first again.

The shapes are cubic Bezier chains. Fills use them as they are; the lines
sample them and draw each stroke as a filled outline that tapers at its ends,
like a pen line.
"""

from __future__ import annotations

import itertools
import math
import sys
from pathlib import Path

W, H = 1080, 1350
FRAMES = 8
LINE = "#3A3047"

DAY = {
    "sky": "#CDE8F6",
    "sun": "#FFD66E",
    "halo": "#FFF1C2",
    "cloud": "#FFFFFF",
    "mount": "#A9C3E0",
    "hill_back": "#A8DB8E",
    "hill": "#86C970",
    "meadow": "#9ED47E",
    "path": "#F4E4B9",
    "tower": "#FFF4E1",
    "cap": "#E8766B",
    "door": "#A06B4E",
    "window": "#8FC9EC",
    "sail": "#FFFDF7",
    "spar": "#9C6B53",
    "balloon": "#FF8C7C",
    "stripe": "#FFD36E",
    "basket": "#B7804F",
    "crown": "#5FAE5C",
    "trunk": "#8A5A3C",
    "flowers": ("#FFFFFF", "#FF9FB4", "#FFD36E", "#C7B3FF"),
    "tint": ("#3E3170", 0.2),
    "sun_at": (880, 210, 72),
    "rays": True,
    "moon": False,
    "shade_side": -1,
}

SUNSET = {
    **DAY,
    "sky": "#F7C49E",
    "sun": "#FF9F5E",
    "halo": "#FFD9B0",
    "cloud": "#FFE3D6",
    "mount": "#C79AB6",
    "hill_back": "#B7C27A",
    "hill": "#94AE62",
    "meadow": "#A8BC6C",
    "path": "#F6D8B0",
    "tower": "#FFE9D6",
    "window": "#FFC77A",
    "tint": ("#5A2D5E", 0.22),
    "sun_at": (430, 690, 88),
    "rays": False,
    "shade_side": 1,
}

NIGHT = {
    **DAY,
    "sky": "#27315C",
    "sun": "#FFF2C4",
    "halo": "#36457A",
    "cloud": "#6B78A8",
    "mount": "#40507F",
    "hill_back": "#355E54",
    "hill": "#2F6F57",
    "meadow": "#3B7A5D",
    "path": "#B9AE96",
    "tower": "#D9D4E6",
    "cap": "#B8546A",
    "window": "#FFD36B",
    "sail": "#E8E4F2",
    "balloon": "#D86A72",
    "stripe": "#E8C46A",
    "crown": "#2F6B4E",
    "flowers": ("#E8E4F2", "#E89AB0", "#E8C46A", "#B9A8F0"),
    "tint": ("#0C0E2A", 0.3),
    "sun_at": (870, 210, 62),
    "rays": False,
    "moon": True,
    "shade_side": -1,
}

Point = tuple[float, float]
Seg = tuple[Point, Point, Point, Point]


def lerp(a: Point, b: Point, t: float) -> Point:
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def cubic(seg: Seg, t: float) -> Point:
    p0, c1, c2, p3 = seg
    u = 1 - t
    return (
        u * u * u * p0[0]
        + 3 * u * u * t * c1[0]
        + 3 * u * t * t * c2[0]
        + t * t * t * p3[0],
        u * u * u * p0[1]
        + 3 * u * u * t * c1[1]
        + 3 * u * t * t * c2[1]
        + t * t * t * p3[1],
    )


def chain(*pts: Point) -> list[Seg]:
    """Segments from p0 c1 c2 p1 c1 c2 p2 ... (3n+1 points)."""
    assert (len(pts) - 1) % 3 == 0, len(pts)
    return [tuple(pts[i : i + 4]) for i in range(0, len(pts) - 1, 3)]  # type: ignore[misc]


def S(*pts: tuple, closed: bool = True, k: float = 1.0) -> list[Seg]:
    """A smooth curve through the anchor points (Catmull-Rom). An anchor
    written (x, y, 1) is a sharp corner."""
    P = [(float(p[0]), float(p[1])) for p in pts]
    sharp = [len(p) > 2 and bool(p[2]) for p in pts]
    n = len(P)
    if closed and P[0] == P[-1]:
        P, sharp, n = P[:-1], sharp[:-1], n - 1

    def tangent(j: int) -> Point:
        if sharp[j]:
            return (0.0, 0.0)
        if closed:
            a, b = P[(j - 1) % n], P[(j + 1) % n]
        else:
            a, b = P[max(0, j - 1)], P[min(n - 1, j + 1)]
        return ((b[0] - a[0]) / 2 * k, (b[1] - a[1]) / 2 * k)

    T = [tangent(j) for j in range(n)]
    segs: list[Seg] = []
    count = n if closed else n - 1
    for j in range(count):
        a, b = P[j], P[(j + 1) % n]
        ta, tb = T[j], T[(j + 1) % n]
        segs.append(
            (
                a,
                (a[0] + ta[0] / 3, a[1] + ta[1] / 3),
                (b[0] - tb[0] / 3, b[1] - tb[1] / 3),
                b,
            )
        )
    return segs


def d_of(segs: list[Seg], close: bool = True) -> str:
    out = [f"M{segs[0][0][0]:.1f},{segs[0][0][1]:.1f}"]
    for _, c1, c2, p in segs:
        out.append(
            f"C{c1[0]:.1f},{c1[1]:.1f} {c2[0]:.1f},{c2[1]:.1f} {p[0]:.1f},{p[1]:.1f}"
        )
    if close:
        out.append("Z")
    return " ".join(out)


def sample(segs: list[Seg], per: int = 40) -> list[Point]:
    pts: list[Point] = []
    for seg in segs:
        for i in range(per):
            pts.append(cubic(seg, i / per))
    pts.append(segs[-1][3])
    return pts


def shoulder(p: float) -> float:
    """The app's taper curve: as sharp as a straight taper at the tip, level
    with the full width where the taper ends."""
    p = max(0.0, min(1.0, p))
    return p + p * p * (1 - p)


def taper(
    segs: list[Seg],
    width: float,
    tin: float = 40,
    tout: float = 60,
    tip: float = 0.18,
) -> str:
    """The outline of a pen stroke along [segs], [width] wide, thinning over
    [tin] and [tout] pixels at its ends to [tip] of the width."""
    pts = sample(segs)
    # Arc length.
    acc = [0.0]
    for a, b in itertools.pairwise(pts):
        acc.append(acc[-1] + math.dist(a, b))
    total = acc[-1] or 1.0
    left: list[Point] = []
    right: list[Point] = []
    for i, p in enumerate(pts):
        a = pts[max(0, i - 1)]
        b = pts[min(len(pts) - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        n = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / n, dx / n
        s = acc[i]
        k = 1.0
        if tin > 0:
            k = min(k, tip + (1 - tip) * shoulder(s / tin))
        if tout > 0:
            k = min(k, tip + (1 - tip) * shoulder((total - s) / tout))
        r = width * k / 2
        left.append((p[0] + nx * r, p[1] + ny * r))
        right.append((p[0] - nx * r, p[1] - ny * r))
    poly = left + right[::-1]
    return "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in poly) + " Z"


def rot(p: Point, c: Point, deg: float) -> Point:
    a = math.radians(deg)
    x, y = p[0] - c[0], p[1] - c[1]
    return (
        c[0] + x * math.cos(a) - y * math.sin(a),
        c[1] + x * math.sin(a) + y * math.cos(a),
    )


def move(segs: list[Seg], dx: float, dy: float) -> list[Seg]:
    return [tuple((x + dx, y + dy) for x, y in s) for s in segs]  # type: ignore[misc]


def turn(segs: list[Seg], c: Point, deg: float) -> list[Seg]:
    return [tuple(rot(p, c, deg) for p in s) for s in segs]  # type: ignore[misc]


def mirror(segs: list[Seg], cx: float = 540) -> list[Seg]:
    return [tuple((2 * cx - x, y) for x, y in s) for s in segs]  # type: ignore[misc]


def reverse(segs: list[Seg]) -> list[Seg]:
    return [(s[3], s[2], s[1], s[0]) for s in reversed(segs)]


class Layer:
    def __init__(self) -> None:
        self.parts: list[str] = []
        self.defs: list[str] = []

    def fill(self, d: str, color: str, extra: str = "") -> None:
        self.parts.append(f'<path d="{d}" fill="{color}" {extra}/>')

    def raw(self, s: str) -> None:
        self.parts.append(s)

    def svg(self, paper: str | None = None) -> str:
        bg = f'<rect width="{W}" height="{H}" fill="{paper}"/>' if paper else ""
        defs = f"<defs>{''.join(self.defs)}</defs>" if self.defs else ""
        return (
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" '
            f'viewBox="0 0 {W} {H}">{defs}{bg}{"".join(self.parts)}</svg>'
        )


def circle_d(cx: float, cy: float, r: float) -> str:
    return (
        f"M{cx - r:.1f},{cy:.1f} a{r:.1f},{r:.1f} 0 1,0 {2 * r:.1f},0 "
        f"a{r:.1f},{r:.1f} 0 1,0 {-2 * r:.1f},0 Z"
    )


def circles_d(circles: list[tuple[float, float, float]], grow: float = 0) -> str:
    """The union of the circles (they wind the same way), each [grow] larger."""
    return " ".join(circle_d(x, y, r + grow) for x, y, r in circles if r + grow > 0)


def poly_d(points: list[Point]) -> str:
    return "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in points) + " Z"


def polyline(points: list[Point]) -> list[Seg]:
    """Straight segments through the points, for a tapered stroke."""
    return [(a, a, b, b) for a, b in itertools.pairwise(points)]


def frame(
    i: int, pal: dict, line_limit: int | None = None
) -> tuple[Layer, Layer, Layer]:
    """The line art, colours and shading of frame [i] in the palette [pal].
    [line_limit] keeps only the first strokes, as while drawing."""
    p = 2 * math.pi * i / FRAMES
    tint, tint_alpha = pal["tint"]
    shade_side = pal["shade_side"]

    def away(points: list[Point], cx: float) -> list[Point]:
        """[points] drawn for a shade on the right of [cx], moved to the side
        away from the light."""
        if shade_side > 0:
            return points
        return [(2 * cx - x, y) for x, y in points]

    lines, colours, shade = Layer(), Layer(), Layer()
    # Back to front: what each layer draws, and the solid shapes that hide
    # the lines and shading of the shapes behind them.
    ops: list[tuple[str, str, str]] = []

    def stroke(
        segs: list[Seg], w: float = 8, tin: float = 30, tout: float = 30
    ) -> None:
        ops.append(("line", taper(segs, w, tin, tout), ""))

    def outline(d: str, w: float = 7) -> None:
        ops.append(
            (
                "rawline",
                (
                    f'<path d="{d}" fill="none" stroke="{LINE}" stroke-width="{w}" '
                    'stroke-linejoin="round" stroke-linecap="round"/>'
                ),
                "",
            )
        )

    def cover(d: str) -> None:
        ops.append(("cover", d, ""))

    def solid(segs: list[Seg], color: str, w: float | None = 8) -> str:
        d = d_of(segs)
        colours.fill(d, color)
        cover(d)
        if w:
            stroke(segs, w, 0, 0)
        return d

    def shadow(d: str, within: str, alpha: float = 1.0, mask: str = "") -> None:
        cid = f"s{i}_{len(ops)}"
        shade.defs.append(f'<clipPath id="{cid}"><path d="{within}"/></clipPath>')
        ops.append(
            (
                "shade",
                d,
                (
                    f'fill="{tint}" fill-opacity="{tint_alpha * alpha:.3f}" '
                    f'clip-path="url(#{cid})" {mask}'
                ),
            )
        )

    def edge_band(d: str, dx: float, dy: float, alpha: float) -> None:
        """Shade along the edge of [d] that faces away from the light: the
        shape minus itself moved toward the light by (dx, dy)."""
        mid = f"b{i}_{len(ops)}"
        shade.defs.append(
            f'<mask id="{mid}" maskUnits="userSpaceOnUse" x="0" y="0" width="{W}" '
            f'height="{H}"><rect width="{W}" height="{H}" fill="#fff"/><path d="{d}" '
            f'fill="#000" transform="translate({dx},{dy})"/></mask>'
        )
        shadow(f"M0,0 H{W} V{H} H0 Z", d, alpha, f'mask="url(#{mid})"')

    def blob(
        circles: list[tuple[float, float, float]], color: str, w: float = 7
    ) -> str:
        """A shape made of overlapping circles, outlined round its edge."""
        d = circles_d(circles)
        colours.fill(d, color)
        cover(d)
        n = len(ops)
        lines.defs.append(
            f'<mask id="ring{i}_{n}" maskUnits="userSpaceOnUse" x="0" y="0" '
            f'width="{W}" height="{H}"><path d="{circles_d(circles, w / 2)}" '
            f'fill="#fff"/><path d="{circles_d(circles, -w / 2)}" fill="#000"/>'
            "</mask>"
        )
        ops.append(
            (
                "rawline",
                f'<rect width="{W}" height="{H}" fill="{LINE}" mask="url(#ring{i}_{n})"/>',
                "",
            )
        )
        return d

    # ---- the sun or the moon, and the stars --------------------------------
    sx, sy, sr = pal["sun_at"]
    colours.raw(
        f'<circle cx="{sx}" cy="{sy}" r="{sr * 1.45:.1f}" fill="{pal["halo"]}"/>'
    )
    if pal["moon"]:
        for j, (x, y) in enumerate(
            [
                (120, 120),
                (300, 80),
                (460, 150),
                (620, 70),
                (700, 250),
                (980, 380),
                (560, 330),
                (90, 420),
                (380, 470),
                (1010, 110),
                (760, 120),
                (240, 250),
            ]
        ):
            s = 9 * (0.75 + 0.25 * math.sin(p * 2 + j * 1.7))
            star = []
            for k in range(8):
                ang = k * math.pi / 4
                r = s if k % 2 == 0 else s * 0.32
                star.append((x + r * math.cos(ang), y + r * math.sin(ang)))
            colours.fill(poly_d(star), "#FFF2C4")
    moon = blob([(sx, sy, sr)], pal["sun"], 7)
    if pal["moon"]:
        for cx, cy, r in (
            (sx - 20, sy - 14, 14),
            (sx + 18, sy + 20, 10),
            (sx + 22, sy - 26, 7),
        ):
            shadow(circle_d(cx, cy, r), moon, 1.2)
    if pal["rays"]:
        for k in range(8):
            ang = math.radians(k * 45 + i * 45 / FRAMES)
            a = (sx + (sr + 26) * math.cos(ang), sy + (sr + 26) * math.sin(ang))
            b = (sx + (sr + 58) * math.cos(ang), sy + (sr + 58) * math.sin(ang))
            stroke(polyline([a, b]), 8, 6, 10)

    # ---- clouds ---------------------------------------------------------------
    def cloud(cx: float, cy: float, scale: float) -> None:
        parts = [
            (-110, 14, 46),
            (-58, -16, 62),
            (14, -36, 74),
            (86, -6, 56),
            (128, 22, 38),
            (0, 22, 56),
            (-140, 30, 30),
            (62, 26, 50),
        ]
        circles = [(cx + x * scale, cy + y * scale, r * scale) for x, y, r in parts]
        d = blob(circles, pal["cloud"], 7)
        shadow(
            f"M{cx - 200 * scale:.1f},{cy + 18 * scale:.1f} "
            f"Q{cx:.1f},{cy - 6 * scale:.1f} {cx + 200 * scale:.1f},{cy + 18 * scale:.1f} "
            f"L{cx + 200 * scale:.1f},{cy + 120 * scale:.1f} "
            f"L{cx - 200 * scale:.1f},{cy + 120 * scale:.1f} Z",
            d,
            0.7,
        )

    cloud(560 + 14 * math.sin(p), 196, 1.0)
    cloud(185 - 10 * math.sin(p), 600, 0.72)
    cloud(975 + 8 * math.sin(p + 1), 470, 0.58)

    # ---- the hot-air balloon ---------------------------------------------------
    bx = 236 + 6 * math.sin(p + 1)
    by = 330 + 12 * math.sin(p)
    half = [(-130, 0), (-110, 70), (-45, 108), (25, 100), (85, 62), (118, 24)]

    def gore(f: float) -> list[Seg]:
        return S(*[(bx + f * w, by + y) for y, w in half], closed=False)

    env_pts = [(bx + w, by + y) for y, w in half] + [
        (bx - w, by + y) for y, w in reversed(half[1:])
    ]
    env_pts[5] = (env_pts[5][0], env_pts[5][1], 1)  # type: ignore[assignment]
    env_pts[6] = (env_pts[6][0], env_pts[6][1], 1)  # type: ignore[assignment]
    envelope = S(*env_pts)
    env_d = d_of(envelope)
    # The ropes and the basket hang behind the envelope's lower edge.
    for f in (-0.9, -0.33, 0.33, 0.9):
        stroke(polyline([(bx + f * 24, by + 116), (bx + f * 20, by + 152)]), 5, 0, 0)
    basket = S(
        (bx - 24, by + 150, 1),
        (bx + 24, by + 150, 1),
        (bx + 20, by + 186, 1),
        (bx - 20, by + 186, 1),
    )
    solid(basket, pal["basket"], 7)
    shadow(
        poly_d(
            away(
                [
                    (bx + 4, by + 140),
                    (bx + 40, by + 140),
                    (bx + 40, by + 200),
                    (bx + 4, by + 200),
                ],
                bx,
            )
        ),
        d_of(basket),
        0.8,
    )
    stroke(polyline([(bx - 22, by + 163), (bx + 22, by + 163)]), 5, 0, 0)
    colours.fill(env_d, pal["balloon"])
    cover(env_d)
    cid = f"env{i}"
    colours.defs.append(f'<clipPath id="{cid}"><path d="{env_d}"/></clipPath>')
    for f0, f1 in ((-0.62, -0.22), (0.22, 0.62)):
        stripe = gore(f0) + reverse(gore(f1))
        colours.fill(d_of(stripe), pal["stripe"], f'clip-path="url(#{cid})"')
    shadow(
        poly_d(
            away(
                [
                    (bx + 200, by - 200),
                    (bx + 200, by + 200),
                    (bx + 40, by + 200),
                    (bx + 70, by + 40),
                    (bx + 52, by - 80),
                    (bx + 10, by - 160),
                ],
                bx,
            )
        ),
        env_d,
        0.9,
    )
    stroke(envelope, 8, 0, 0)
    for f in (-0.62, -0.22, 0.22, 0.62):
        stroke(gore(f), 5, 8, 8)

    # ---- birds ------------------------------------------------------------------
    for j, (x0, y0) in enumerate(((410, 330), (488, 296), (470, 384))):
        flap = math.cos(2 * p + j * 1.3)
        x = x0 + 10 * math.sin(p + j)
        y = y0 + 6 * math.cos(p + j)
        h = 9 + 9 * flap
        for side in (-1, 1):
            wing = S(
                (x + side * 30, y - h * 0.35),
                (x + side * 16, y - h),
                (x + side * 5, y - h * 0.45),
                (x, y + 3),
                closed=False,
            )
            stroke(wing, 6, 12, 0)

    # ---- far mountains ------------------------------------------------------------
    ridge = S(
        (-30, 760),
        (100, 668),
        (190, 712),
        (330, 612),
        (470, 700),
        (600, 650),
        (720, 700),
        (860, 628),
        (990, 690),
        (1110, 660),
        closed=False,
    )
    mount_d = d_of(ridge, close=False) + " L1110,1000 L-30,1000 Z"
    colours.fill(mount_d, pal["mount"])
    cover(mount_d)
    for (px, py), (vx, vy) in (
        ((100, 668), (190, 712)),
        ((330, 612), (470, 700)),
        ((600, 650), (720, 700)),
        ((860, 628), (990, 690)),
    ):
        shadow(
            poly_d(
                away(
                    [
                        (px, py - 4),
                        (vx + 30, vy - 10),
                        (vx + 10, 1000),
                        (px + 40, 1000),
                    ],
                    px,
                )
            ),
            mount_d,
            0.8,
        )
    stroke(ridge, 7, 0, 0)

    # ---- the hill at the back, with trees ------------------------------------------
    back = S(
        (-30, 860),
        (160, 800),
        (380, 835),
        (600, 870),
        (850, 815),
        (1110, 850),
        closed=False,
    )
    back_d = d_of(back, close=False) + " L1110,1360 L-30,1360 Z"
    colours.fill(back_d, pal["hill_back"])
    cover(back_d)
    edge_band(back_d, -shade_side * 60, 26, 0.45)
    stroke(back, 7, 0, 0)

    def tree(x: float, base: float, size: float, j: int) -> None:
        lean = 4 * math.sin(p + j)
        trunk = S(
            (x - size * 0.09, base, 1),
            (x + size * 0.09, base, 1),
            (x + size * 0.07 + lean * 0.3, base - size * 0.55, 1),
            (x - size * 0.07 + lean * 0.3, base - size * 0.55, 1),
        )
        solid(trunk, pal["trunk"], 6)
        cx, cy = x + lean, base - size * 0.78
        crown = blob(
            [
                (cx, cy - size * 0.18, size * 0.36),
                (cx - size * 0.26, cy + size * 0.06, size * 0.3),
                (cx + size * 0.27, cy + size * 0.04, size * 0.3),
                (cx, cy + size * 0.12, size * 0.32),
            ],
            pal["crown"],
            6,
        )
        shadow(
            circle_d(cx + shade_side * size * 0.24, cy + size * 0.3, size * 0.45),
            crown,
            0.9,
        )

    tree(110, 820, 150, 0)
    tree(214, 806, 118, 1)
    tree(492, 858, 104, 2)

    # ---- the windmill's hill ---------------------------------------------------------
    hill = S(
        (250, 1360),
        (420, 1060),
        (600, 930),
        (720, 905),
        (860, 925),
        (1000, 980),
        (1120, 1020),
        closed=False,
    )
    hill_d = d_of(hill, close=False) + " L1120,1360 Z"
    colours.fill(hill_d, pal["hill"])
    cover(hill_d)
    edge_band(hill_d, -shade_side * 90, 34, 0.6)
    gx = 720 + shade_side * 50
    shadow(
        f"M{gx - 110:.1f},918 a110,16 0 1,0 220,0 a110,16 0 1,0 -220,0 Z", hill_d, 1.0
    )
    stroke(hill, 7, 0, 0)
    tree(930, 960, 130, 3)

    # ---- the meadow in front ---------------------------------------------------------
    meadow = S(
        (-30, 1140), (170, 1100), (360, 1140), (520, 1230), (600, 1360), closed=False
    )
    meadow_d = d_of(meadow, close=False) + " L-30,1360 Z"
    colours.fill(meadow_d, pal["meadow"])
    cover(meadow_d)
    edge_band(meadow_d, -shade_side * 60, 30, 0.45)
    stroke(meadow, 7, 0, 0)

    # Grass.
    for x, y in (
        (470, 1060),
        (560, 990),
        (850, 1010),
        (980, 1110),
        (300, 1010),
        (120, 1180),
        (400, 1230),
        (900, 1250),
        (650, 960),
    ):
        for dx, ex, ey in ((-9, -14, -16), (0, 0, -24), (9, 14, -15)):
            stroke(polyline([(x + dx, y), (x + ex, y + ey)]), 5, 0, 10)

    # ---- the path up to the door -----------------------------------------------------
    centre = sample(
        S((640, 1380), (700, 1250), (650, 1140), (690, 1030), (720, 914), closed=False),
        12,
    )
    left_edge: list[Point] = []
    right_edge: list[Point] = []
    for k, c in enumerate(centre):
        a = centre[max(0, k - 1)]
        b = centre[min(len(centre) - 1, k + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        n = math.hypot(dx, dy) or 1.0
        t = k / (len(centre) - 1)
        half_w = (170 + (28 - 170) * t) / 2
        left_edge.append((c[0] - dy / n * half_w, c[1] + dx / n * half_w))
        right_edge.append((c[0] + dy / n * half_w, c[1] - dx / n * half_w))
    path_d = poly_d(left_edge + right_edge[::-1])
    colours.fill(path_d, pal["path"])
    cover(path_d)
    stroke(polyline(left_edge), 6, 0, 30)
    stroke(polyline(right_edge), 6, 0, 30)
    for k in (8, 20, 33):
        c = centre[k]
        stroke(polyline([(c[0] - 10, c[1]), (c[0] + 6, c[1] - 3)]), 4, 4, 4)

    # ---- flowers ---------------------------------------------------------------------
    for j, (x, y) in enumerate(
        (
            (70, 1230),
            (170, 1190),
            (262, 1268),
            (392, 1236),
            (130, 1312),
            (330, 1322),
            (470, 1306),
            (880, 1150),
            (1010, 1230),
            (850, 1300),
            (1000, 1080),
        )
    ):
        sway = 4 * math.sin(p + j * 0.9)
        top = (x + sway, y - 30)
        stroke(S((x, y), (x + sway * 0.4, y - 16), top, closed=False), 5, 0, 0)
        petals = [
            (top[0] + 11 * math.cos(a), top[1] + 11 * math.sin(a), 9)
            for a in (k * 2 * math.pi / 5 - math.pi / 2 for k in range(5))
        ]
        colours.fill(circles_d(petals), pal["flowers"][j % len(pal["flowers"])])
        colours.raw(
            f'<circle cx="{top[0]:.1f}" cy="{top[1]:.1f}" r="6" fill="#FFB84D"/>'
        )

    # ---- the windmill ----------------------------------------------------------------
    tower = S(
        (652, 914, 1),
        (670, 790),
        (682, 664, 1),
        (758, 664, 1),
        (770, 790),
        (788, 914, 1),
    )
    tower_d = solid(tower, pal["tower"], 8)
    shadow(
        poly_d(away([(732, 640), (800, 640), (800, 930), (752, 930)], 720)),
        tower_d,
        0.75,
    )
    door = S((704, 916, 1), (704, 878), (720, 862), (736, 878), (736, 916, 1))
    solid(door, pal["door"], 6)
    win = blob([(720, 770, 17)], pal["window"], 6)
    shadow(circle_d(712, 762, 17), win, 0.6)
    stroke(polyline([(703, 770), (737, 770)]), 4, 0, 0)
    stroke(polyline([(720, 753), (720, 787)]), 4, 0, 0)
    cap = S(
        (668, 670, 1),
        (676, 634),
        (700, 607),
        (720, 599),
        (740, 607),
        (764, 634),
        (772, 670, 1),
    )
    cap_d = solid(cap, pal["cap"], 8)
    shadow(
        poly_d(away([(728, 590), (790, 590), (790, 680), (736, 680)], 720)), cap_d, 0.8
    )

    hub = (720, 640)
    for k in range(4):
        ang = 18 + k * 90 + i * 90 / FRAMES

        def at(r: float, off: float, ang: float = ang) -> Point:
            a = math.radians(ang)
            return (
                hub[0] + r * math.cos(a) - off * math.sin(a),
                hub[1] + r * math.sin(a) + off * math.cos(a),
            )

        sail = [at(58, 7), at(244, 7), at(244, 52), at(58, 52)]
        sail_d = poly_d(sail)
        colours.fill(sail_d, pal["sail"])
        cover(sail_d)
        shadow(poly_d([at(58, 34), at(244, 34), at(244, 52), at(58, 52)]), sail_d, 0.55)
        outline(sail_d, 6)
        for j in range(1, 5):
            r = 58 + (244 - 58) * j / 5
            stroke(polyline([at(r, 7), at(r, 52)]), 4, 0, 0)
        stroke(polyline([at(58, 30), at(244, 30)]), 4, 0, 0)
        spar = [at(0, -6), at(256, -6), at(256, 6), at(0, 6)]
        spar_d = poly_d(spar)
        colours.fill(spar_d, pal["spar"])
        cover(spar_d)
        outline(spar_d, 5)
    blob([(hub[0], hub[1], 15)], pal["spar"], 6)

    line_g, shade_g = "", ""
    drawn = 0
    for n, (kind, d, extra) in enumerate(ops):
        if kind in ("line", "rawline"):
            drawn += 1
            if line_limit is not None and drawn > line_limit:
                continue
        if kind == "line":
            line_g += f'<path d="{d}" fill="{LINE}"/>'
        elif kind == "rawline":
            line_g += d
        elif kind == "shade":
            shade_g += f'<path d="{d}" {extra}/>'
        else:
            mask = (
                f'<mask id="c{i}_{n}" maskUnits="userSpaceOnUse" x="0" y="0" '
                f'width="{W}" height="{H}"><rect width="{W}" height="{H}" '
                f'fill="#fff"/><path d="{d}" fill="#000"/></mask>'
            )
            lines.defs.append(mask)
            shade.defs.append(mask)
            if line_g:
                line_g = f'<g mask="url(#c{i}_{n})">{line_g}</g>'
            if shade_g:
                shade_g = f'<g mask="url(#c{i}_{n})">{shade_g}</g>'
    lines.raw(line_g)
    shade.raw(shade_g)
    lines.count = drawn  # type: ignore[attr-defined]
    return lines, colours, shade


def flat(*layers: Layer, paper: str | None = None) -> str:
    """Layers drawn one over another, on the paper or transparent."""
    defs: list[str] = []
    body = ""
    for layer in layers:
        defs += layer.defs
        body += "".join(layer.parts)
    bg = f'<rect width="{W}" height="{H}" fill="{paper}"/>' if paper else ""
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" '
        f'viewBox="0 0 {W} {H}"><defs>{"".join(dict.fromkeys(defs))}</defs>'
        f"{bg}{body}</svg>"
    )


# The other works in the project list: the same hill at sunset and at night.
VARIANTS = {"sunset": SUNSET, "night": NIGHT}


def main() -> None:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "build/store-art")
    out.mkdir(parents=True, exist_ok=True)
    for i in range(FRAMES):
        lines, colours, shade = frame(i, DAY)
        (out / f"f{i}_lines.svg").write_text(lines.svg())
        (out / f"f{i}_colours.svg").write_text(colours.svg())
        (out / f"f{i}_shade.svg").write_text(shade.svg())
        (out / f"f{i}_preview.svg").write_text(
            flat(colours, shade, lines, paper=DAY["sky"])
        )
        (out / f"f{i}_art.svg").write_text(flat(colours, shade, lines))
    # Drawing frame 0: the lines stroke by stroke, then the colours, then the
    # shading.
    total = frame(0, DAY)[0].count  # type: ignore[attr-defined]
    steps = 14
    for s in range(1, steps + 1):
        lines, _, _ = frame(0, DAY, line_limit=round(total * s / steps))
        (out / f"draw{s:02d}_lines.svg").write_text(lines.svg())
    for name, pal in VARIANTS.items():
        lines, colours, shade = frame(0, pal)
        (out / f"var_{name}.svg").write_text(flat(colours, shade, lines))
        (out / f"var_{name}_preview.svg").write_text(
            flat(colours, shade, lines, paper=pal["sky"])
        )
    lines, _, _ = frame(0, DAY)
    (out / "var_lines.svg").write_text(flat(lines))


if __name__ == "__main__":
    main()
