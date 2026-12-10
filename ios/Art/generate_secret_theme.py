#!/usr/bin/env python3
"""Draw the original SecretStation background with only the Python standard library."""

from pathlib import Path
import json
import random
import struct
import zlib


WIDTH, HEIGHT = 160, 344
pixels = bytearray(WIDTH * HEIGHT * 3)


def box(x, y, w, h, rgb):
    left, right = max(0, x), min(WIDTH, x + w)
    if left >= right:
        return
    color = bytes.fromhex(rgb)
    row = color * (right - left)
    for yy in range(max(0, y), min(HEIGHT, y + h)):
        pos = (yy * WIDTH + left) * 3
        pixels[pos : pos + len(row)] = row


def line(x0, y0, x1, y1, rgb):
    dx, dy = x1 - x0, y1 - y0
    steps = max(abs(dx), abs(dy), 1)
    for i in range(steps + 1):
        box(round(x0 + dx * i / steps), round(y0 + dy * i / steps), 1, 1, rgb)


def stencil(x, y, rows, rgb):
    for iy, row in enumerate(rows):
        for ix, value in enumerate(row):
            if value == "#":
                box(x + ix, y + iy, 1, 1, rgb)


def paint():
    # Deep blue tilework with a plum cast from the platform's night lighting.
    box(0, 0, WIDTH, HEIGHT, "121321")
    box(0, 0, WIDTH, 51, "10101c")
    box(0, 49, WIDTH, 157, "1a1b2a")
    box(27, 66, 106, 135, "161726")
    box(27, 66, 106, 1, "212134")
    box(27, 200, 106, 1, "242437")
    for y in range(76, 197, 12):
        box(0, y, 25, 1, "222437")
        box(135, y, 25, 1, "222437")
        box(27, y, 106, 1, "191a2a")
        for x in range(31 + (y // 12 % 2) * 12, 132, 24):
            box(x, y + 1, 1, 11, "191a2a")

    # Ceiling beams, hanging directional sign, and alternating fluorescent tubes.
    for x in (0, 20, 54, 106, 140, 159):
        line(80, 43, x, 0, "1c1b2d")
    for y, color in [(12, "151525"), (30, "1e1e31"), (42, "29273b"), (46, "201f34"), (50, "0d101b")]:
        box(0, y, WIDTH, 1, color)
    for x, color in [(8, "708797"), (117, "786b9c")]:
        box(x - 2, 29, 37, 7, "101221")
        box(x, 30, 33, 3, "343049")
        box(x + 1, 31, 31, 1, color)
        box(x + 4, 35, 25, 1, "20243a")
    box(65, 28, 30, 1, "36394f")
    box(67, 29, 2, 10, "36394f")
    box(91, 29, 2, 10, "36394f")
    box(57, 39, 46, 17, "0d111d")
    box(58, 40, 44, 1, "46415d")
    box(58, 54, 44, 1, "352e47")
    box(61, 43, 13, 9, "465e70")
    stencil(63, 45, [".###...###", ".#.#.....#", ".#.#...###", ".#.#...#..", ".###...###"], "afc2bd")
    stencil(88, 44, ["....#..", ".....#.", "#######", ".....#.", "....#.."], "8099a4")
    box(78, 45, 6, 1, "34394d")
    box(78, 49, 8, 1, "34394d")

    # Structural columns leave the board center quiet. An inset route map and
    # red/green signals give the station a readable silhouette at phone scale.
    for x in (17, 135):
        box(x - 2, 48, 12, 164, "111321")
        box(x, 49, 7, 159, "27273a")
        box(x, 49, 1, 159, "414158")
        box(x + 5, 49, 2, 159, "1b1c2c")
        box(x - 1, 52, 9, 3, "333249")
        box(x - 1, 199, 9, 3, "3a354b")
    box(1, 89, 14, 25, "141421")
    box(2, 90, 12, 21, "404057")
    box(3, 91, 10, 19, "232c3f")
    line(4, 104, 8, 100, "6a687b")
    line(8, 100, 11, 100, "6a687b")
    box(5, 102, 2, 2, "829a8e")
    box(9, 99, 2, 2, "9c8776")
    box(145, 91, 14, 24, "111320")
    box(146, 92, 12, 1, "353247")
    box(150, 95, 4, 4, "8a4b57")
    box(151, 96, 2, 2, "b86465")
    box(150, 105, 4, 4, "345c60")
    box(151, 106, 2, 2, "688d7c")

    # Platform lip and vanishing rails, with only narrow muted highlights.
    box(0, 207, WIDTH, 49, "222334")
    box(0, 207, WIDTH, 2, "2d2c40")
    for x in range(-60, 241, 26):
        line(80 + round((x - 80) * 0.5), 208, x, 255, "292a3a")
    for y in (216, 229, 245):
        box(0, y, WIDTH, 1, "2b2b3a")
    box(0, 250, WIDTH, 4, "605146")
    box(0, 250, WIDTH, 1, "766352")
    for x in range(0, WIDTH, 5):
        box(x, 251, 2, 2, "433c39")
    box(0, 254, WIDTH, 4, "161827")
    box(0, 258, WIDTH, 2, "373746")
    box(0, 261, WIDTH, 83, "10111e")
    for x0, x1 in ((19, 6), (58, 47), (103, 114), (140, 153)):
        line(x0, 261, x1, HEIGHT - 1, "333547")
        line(x0 + 1, 261, x1 + 1, HEIGHT - 1, "26283b")
    for y in (267, 274, 283, 294, 308, 326, 343):
        box(0, y, WIDTH, 2, "1a1b2b")
    rng = random.Random(28)
    for _ in range(110):
        x, y = rng.randrange(WIDTH), rng.randrange(264, HEIGHT)
        box(x, y, rng.choice((1, 2, 3)), 1, rng.choice(("161826", "18192a", "1b1c2b")))


def png_chunk(kind, payload):
    chunk = kind + payload
    return struct.pack(">I", len(payload)) + chunk + struct.pack(">I", zlib.crc32(chunk) & 0xffffffff)


def write_asset():
    paint()
    row_bytes = WIDTH * 3
    rows = b"".join(b"\x00" + pixels[y:y + row_bytes] for y in range(0, len(pixels), row_bytes))
    image = b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", struct.pack(">IIBBBBB", WIDTH, HEIGHT, 8, 2, 0, 0, 0))
    image += png_chunk(b"IDAT", zlib.compress(rows, 9)) + png_chunk(b"IEND", b"")
    folder = Path(__file__).resolve().parent.parent / "Assets.xcassets" / "SecretStation.imageset"
    folder.mkdir(exist_ok=True)
    (folder / "secret-station.png").write_bytes(image)
    info = {"images": [{"filename": "secret-station.png", "idiom": "universal"}],
            "info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(info, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    write_asset()
