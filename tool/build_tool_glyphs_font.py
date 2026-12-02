#!/usr/bin/env python3
"""ツールバーの印に使う3つの字形（消しゴム・塗り・図形）だけの書体を作る。

キャンバスのツールバー・クイックツール・ヘルプ・使い方の消しゴム・バケツ塗り・
図形の印は、Font Awesome Free 7 の Solid（Font-Awesome-7-Free-Solid-900.otf、
SIL Open Font License 1.1。印の絵は CC BY 4.0）の字形を使っている。以前は
font_awesome_flutter のパッケージを入れていて、使っていない Brands（590字形、
215KB）と Regular（209字形、87KB）の書体もアプリに入っていた（使う字形を
数えて小さくする仕組みは、1字も使わない書体を小さくしない）。

ここでは Solid から次の3字だけを残した書体（assets/fonts/NiarimToolGlyphs.otf）を
作る。字形の輪郭（CFF）・字の幅・行の高さの値（head・hhea・OS/2）は元のまま
なので、描かれる印は前と同じになる。

    U+F12D eraser（消しゴム）
    U+F576 fill-drip（バケツ塗り）
    U+F61F shapes（図形）

字形の名前（name 表）は、改変版であることが分かるよう NiarimToolGlyphs に
変える（著作権表示はそのまま）。

作った後、残した3字の輪郭の命令列・字の幅と、行の高さの値が元と同じことを
確かめ、違えば書き出さずに止まる。

使い方：
    pip install fonttools
    python3 tool/build_tool_glyphs_font.py \\
        <font_awesome_flutter 11.0.0>/lib/fonts/Font-Awesome-7-Free-Solid-900.otf
元の書体は pub.dev の font_awesome_flutter 11.0.0 に入っている
（SHA-256 は ORIGINAL_SHA256）。
"""

import argparse
import hashlib
import io
import pathlib
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

ORIGINAL_SHA256 = "c1091147299a846195bbca8b26528de6c9af842f236e7db44a1c2e8c9df52372"
CODEPOINTS = [0xF12D, 0xF576, 0xF61F]
FAMILY = "NiarimToolGlyphs"
OUTPUT = pathlib.Path(__file__).resolve().parent.parent / (
    "assets/fonts/NiarimToolGlyphs.otf"
)


def _charstring_program(font: TTFont, glyph: str):
    cff = font["CFF "].cff
    top = cff.topDictIndex[0]
    charstring = top.CharStrings[glyph]
    charstring.decompile()
    # Expand subroutine calls so that the programs compare as drawn.
    from fontTools.pens.recordingPen import RecordingPen

    pen = RecordingPen()
    charstring.draw(pen)
    return pen.value, charstring.width


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=pathlib.Path)
    args = parser.parse_args()
    data = args.source.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    if digest != ORIGINAL_SHA256:
        print(f"unexpected source (SHA-256 {digest})", file=sys.stderr)
        return 1

    original = TTFont(io.BytesIO(data))
    options = subset.Options()
    options.name_IDs = ["*"]
    options.name_languages = ["*"]
    options.name_legacy = True
    options.notdef_outline = True
    options.recalc_bounds = False
    options.recalc_timestamp = False
    options.hinting = True
    options.desubroutinize = True
    options.layout_features = []
    subsetter = subset.Subsetter(options)
    subsetter.populate(unicodes=CODEPOINTS)
    font = TTFont(io.BytesIO(data), recalcBBoxes=False, recalcTimestamp=False)
    subsetter.subset(font)

    names = font["name"]
    for record in names.names:
        if record.nameID in (1, 4, 6, 16):
            record.string = FAMILY
        elif record.nameID == 3:
            record.string = f"{FAMILY}-7.2.0"
    font["CFF "].cff.fontNames = [FAMILY]

    out = io.BytesIO()
    font.save(out)
    built = TTFont(io.BytesIO(out.getvalue()))

    original_cmap = original.getBestCmap()
    built_cmap = built.getBestCmap()
    if sorted(built_cmap) != sorted(CODEPOINTS):
        print("unexpected codepoints", sorted(built_cmap), file=sys.stderr)
        return 1
    for cp in CODEPOINTS:
        a = _charstring_program(original, original_cmap[cp])
        b = _charstring_program(built, built_cmap[cp])
        if a != b:
            print(f"outline of U+{cp:04X} differs", file=sys.stderr)
            return 1
        if original["hmtx"][original_cmap[cp]] != built["hmtx"][built_cmap[cp]]:
            print(f"metrics of U+{cp:04X} differ", file=sys.stderr)
            return 1
    for table, fields in {
        "head": ["unitsPerEm", "xMin", "yMin", "xMax", "yMax"],
        "hhea": ["ascent", "descent", "lineGap"],
        "OS/2": [
            "sTypoAscender",
            "sTypoDescender",
            "sTypoLineGap",
            "usWinAscent",
            "usWinDescent",
            "usWeightClass",
            "fsSelection",
        ],
    }.items():
        for field in fields:
            if getattr(original[table], field) != getattr(built[table], field):
                print(f"{table}.{field} differs", file=sys.stderr)
                return 1

    OUTPUT.write_bytes(out.getvalue())
    print(
        f"wrote {OUTPUT} ({len(out.getvalue())} bytes, "
        f"{built['maxp'].numGlyphs} glyphs)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
