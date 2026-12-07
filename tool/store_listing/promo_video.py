"""Finishes the Google Play listing assets made by compose.cjs.

    python3 tool/store_listing/promo_video.py flatten <out-dir>
    python3 tool/store_listing/promo_video.py video <stills-dir> <out.mp4>

``flatten`` rewrites the screenshots of every device type and the feature
graphics under <out-dir> as 24-bit PNGs (Google Play takes no alpha channel)
and checks Google Play's 8 MB limit for each image.

``video`` puts the stills of one language (video-stills/<lang>) together
into the promo video: 1920×1080, 30 fps, H.264, no sound. Google Play takes
the video as a YouTube link, so the file is uploaded to YouTube.
"""

import subprocess
import sys
from pathlib import Path

from PIL import Image

FPS = 30
SIZE = (1920, 1080)
FADE = 0.35
LISTING_FOLDERS = ("phone", "tablet-7", "tablet-10", "chromebook", "feature-graphic")
MAX_BYTES = 8 * 1024 * 1024


def flatten(out_dir: Path) -> None:
    too_big = []
    for folder in LISTING_FOLDERS:
        for file in sorted((out_dir / folder).rglob("*.png")):
            image = Image.open(file)
            if image.mode != "RGB":
                paper = Image.new("RGB", image.size, "#FFFFFF")
                paper.paste(image.convert("RGBA"), mask=image.convert("RGBA"))
                paper.save(file, optimize=True)
                print("flattened", file.relative_to(out_dir))
            if file.stat().st_size > MAX_BYTES:
                too_big.append(file.relative_to(out_dir))
    if too_big:
        sys.exit("over 8 MB: " + ", ".join(map(str, too_big)))


def _still(stills: Path, name: str) -> Image.Image:
    image = Image.open(stills / f"{name}.png").convert("RGBA")
    paper = Image.new("RGB", image.size, "#FFFFFF")
    paper.paste(image, mask=image)
    if paper.size != SIZE:
        paper = paper.resize(SIZE, Image.LANCZOS)
    return paper


def _scenes(stills: Path) -> list[list[tuple[Image.Image, float]]]:
    """The scenes of the video, each a list of (still, seconds)."""

    def run(names: list[str], each: float, hold_last: float = 0.0):
        shots = [(_still(stills, n), each) for n in names]
        if hold_last:
            last, seconds = shots[-1]
            shots[-1] = (last, seconds + hold_last)
        return shots

    loop = [f"title{i}" for i in range(8)]
    move = [f"move{i}" for i in range(8)]
    frames = [f"v_frame{i}" for i in range(8)]
    timeline = [f"v_timeline{i}" for i in range(8)]
    draw = [f"v_draw{k:02d}" for k in range(15)]
    return [
        run(loop * 3, 1 / 8),
        run(draw, 0.2, hold_last=0.8),
        run(["v_colour"], 1.4) + run(["v_shade"], 1.4),
        run(frames, 0.3) + run(["v_onion"], 1.8),
        run(move * 3, 1 / 8),
        run(timeline * 2, 1 / 8, hold_last=0.6),
        run(["v_export"], 2.2),
        run(loop * 4, 1 / 8),
    ]


def video(stills: Path, out: Path) -> None:
    scenes = _scenes(stills)
    fade = round(FADE * FPS)
    out.parent.mkdir(parents=True, exist_ok=True)
    encoder = subprocess.Popen(
        [
            "ffmpeg",
            "-y",
            "-loglevel",
            "error",
            "-f",
            "rawvideo",
            "-pix_fmt",
            "rgb24",
            "-s",
            f"{SIZE[0]}x{SIZE[1]}",
            "-r",
            str(FPS),
            "-i",
            "-",
            "-c:v",
            "libx264",
            "-preset",
            "slow",
            "-crf",
            "18",
            "-pix_fmt",
            "yuv420p",
            "-movflags",
            "+faststart",
            str(out),
        ],
        stdin=subprocess.PIPE,
    )
    assert encoder.stdin is not None
    written = 0
    previous: Image.Image | None = None
    for scene in scenes:
        clock = 0.0
        shown = 0
        for image, seconds in scene:
            clock += seconds
            until = round(clock * FPS)
            while shown < until:
                frame = image
                if previous is not None and shown < fade:
                    frame = Image.blend(previous, image, (shown + 1) / (fade + 1))
                encoder.stdin.write(frame.tobytes())
                shown += 1
                written += 1
        previous = scene[-1][0]
    encoder.stdin.close()
    if encoder.wait() != 0:
        sys.exit("ffmpeg failed")
    print(f"wrote {out} ({written / FPS:.1f} s)")


def main() -> None:
    if len(sys.argv) == 3 and sys.argv[1] == "flatten":
        flatten(Path(sys.argv[2]))
    elif len(sys.argv) == 4 and sys.argv[1] == "video":
        video(Path(sys.argv[2]), Path(sys.argv[3]))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
