"""Regenerate the three original Challenge scenery assets with only stdlib.

Usage from checkout root: python3 ios/Art/generate_challenge_backgrounds.py
Output is native 160×344 RGB pixel art. No resampling or font is involved.
"""
import json
import math
import random
import struct
import zlib
from pathlib import Path

W, H = 160, 344


class Canvas:
    def __init__(self, seed, base):
        self.random = random.Random(seed)
        self.rows = [[base] * W for _ in range(H)]

    def box(self, x, y, w, h, color):
        xa, xb = max(0, x), min(W, x + w)
        if xa < xb:
            for row in self.rows[max(0, y):min(H, max(0, y + h))]:
                row[xa:xb] = [color] * (xb - xa)

    def stroke(self, x, y, end_x, end_y, color, width=1):
        steps = max(abs(end_x - x), abs(end_y - y), 1)
        for i in range(steps + 1):
            self.box(round(x + (end_x - x) * i / steps),
                     round(y + (end_y - y) * i / steps), width, width, color)

    def poly(self, points, color):
        for y in range(max(0, min(b for a, b in points)), min(H, max(b for a, b in points))):
            py = y + 0.5
            cuts = []
            for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
                if min(ay, by) <= py < max(ay, by):
                    cuts.append(ax + (bx - ax) * (py - ay) / (by - ay))
            cuts.sort()
            for lo, hi in zip(cuts[::2], cuts[1::2]):
                x = math.ceil(lo - 0.5)
                self.box(x, y, math.ceil(hi - 0.5) - x, 1, color)

    def land(self, points, color):
        self.poly(points + [(W, H), (0, H)], color)

    def disk(self, x, y, radius, color):
        for dy in range(-radius, radius + 1):
            extent = math.isqrt(radius * radius - dy * dy)
            self.box(x - extent, y + dy, 2 * extent + 1, 1, color)

    def texture(self, x0, y0, x1, y1, count, targets, colors, lengths):
        if x0 >= x1 or y0 >= y1:
            return
        for _ in range(count):
            x, y = self.random.randrange(x0, x1), self.random.randrange(y0, y1)
            tint, span = self.random.choice(colors), self.random.choice(lengths)
            for xx in range(x, min(W, x + span)):
                if self.rows[y][xx] in targets:
                    self.rows[y][xx] = tint

    def image(self, path):
        def chunk(tag, data):
            return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

        body = bytearray()
        for row in self.rows:
            body.append(0)
            for color in row:
                body.extend((color >> 16, (color >> 8) & 255, color & 255))
        png = b"\x89PNG\r\n\x1a\n"
        png += chunk(b"IHDR", struct.pack(">IIBBBBB", W, H, 8, 2, 0, 0, 0))
        png += chunk(b"IDAT", zlib.compress(body, 9))
        png += chunk(b"IEND", b"")
        path.write_bytes(png)


def harbor():
    c = Canvas(9408, 0x121D33)
    c.disk(123, 54, 17, 0x424959)
    c.disk(123, 53, 13, 0x879884)
    c.disk(119, 50, 11, 0xA9AB8C)
    for x, y in ((14, 18), (45, 28), (54, 68), (82, 29), (100, 19), (143, 32),
                 (28, 50), (72, 90), (9, 75), (141, 94), (23, 115), (110, 93)):
        c.box(x, y, 1, 1, 0x69788B)
    for x, y, w in ((5, 78, 51), (103, 64, 48), (99, 106, 61), (12, 130, 39)):
        c.poly([(x, y + 2), (x + 7, y + 2), (x + 11, y), (x + w - 16, y),
                (x + w - 9, y + 2), (x + w, y + 2), (x + w - 5, y + 4), (x + 2, y + 4)],
               0x26364C)
    # The port skyline and crane silhouettes bracket an open sky.
    c.box(0, 208, W, 136, 0x172B40)
    c.box(0, 235, W, 109, 0x1A3144)
    c.box(0, 271, W, 73, 0x1C3848)
    for x, y, w in ((0, 193, 11), (10, 197, 9), (15, 181, 7), (22, 188, 19), (36, 197, 16),
                    (50, 200, 18), (67, 203, 21), (86, 201, 17), (100, 198, 13),
                    (110, 188, 11), (121, 192, 8), (130, 181, 12), (142, 190, 18)):
        c.box(x, y, w, 209 - y, 0x1D2B3E)
        for xx in range(x + 2, min(W, x + w - 1), 4):
            c.box(xx, y + 3, 1, 2, 0x405263)
    for dock_x, base_y, height, direct in ((18, 246, 104, 1), (143, 249, 123, -1),
                                            (5, 228, 65, 1), (156, 228, 72, -1)):
        head = base_y - height
        color = 0x263B52 if height < 80 else 0x2D4960
        light = 0x405969 if height < 80 else 0x57777D
        c.box(dock_x - 2, head, 4, height, color)
        c.box(dock_x + 4, head + 11, 2, height - 11, color)
        c.stroke(dock_x - 4, base_y - 4, dock_x + 5, head + 11, color)
        boom_length = 35 if height >= 80 else 22
        tip = dock_x + boom_length * direct
        c.stroke(dock_x, head + 12, tip, head + 12, color, 2)
        c.stroke(dock_x, head, tip, head + 12, color)
        c.stroke(dock_x, head, dock_x, base_y, light)
        c.stroke(tip, head + 13, tip, head + 31, light)
        c.box(tip - 2, head + 31, 4, 2, color)
        c.box(tip, head + 12, 2, 2, 0xB47855)
        c.box(dock_x - 4, base_y - 2, 12, 3, 0x243A50)
    c.texture(0, 207, W, 343, 1550, {0x172B40, 0x1A3144, 0x1C3848},
              (0x223F4F, 0x284858, 0x1B3342), (3, 5, 8, 12))
    for x, y, w in ((0, 250, 34), (119, 247, 41), (0, 259, 23), (130, 256, 31)):
        c.box(x, y, w, 4, 0x1D3242)
        c.box(x + 1, y, w, 1, 0x4A6362)
        for xx in range(x + 3, min(W, x + w), 6):
            c.box(xx, y - 3, 1, 3, 0x3B5158)
            c.box(xx - 1, y - 3, 3, 1, 0xA78051)
            c.box(xx + (xx % 3) - 2, y + 6, 4, 1, 0x776650)
            c.box(xx - 1, y + 9, 3, 1, 0x485958)
    # Two small cargo hulls, with warm windows reflected in the water.
    c.poly([(98, 291), (148, 291), (144, 298), (107, 299), (101, 296)], 0x1B2938)
    c.box(109, 284, 27, 7, 0x3B515B)
    c.box(115, 279, 12, 5, 0x506062)
    for x in (110, 114, 120, 125, 131, 134):
        c.box(x, 288, 2, 2, 0xD2A269)
        c.box(x + 1, 301 + x % 4, 3, 1, 0x7B7055)
    c.poly([(5, 305), (37, 305), (33, 310), (10, 310)], 0x142633)
    c.box(13, 301, 11, 4, 0x2B4553)
    c.box(15, 302, 2, 1, 0xC39968)
    return c


def desert():
    c = Canvas(4375, 0x35253A)
    c.disk(35, 68, 25, 0x78444B)
    c.disk(35, 68, 21, 0xCB775A)
    c.box(14, 77, 42, 2, 0xA45F53)
    c.box(15, 83, 38, 2, 0xA45F53)
    c.box(19, 87, 32, 2, 0xA45F53)
    for x, y, w in ((3, 110, 44), (103, 64, 48), (116, 98, 51), (76, 34, 62)):
        c.poly([(x, y+3), (x+8, y+3), (x+12, y), (x+w-13,y), (x+w-8,y+2),
                (x+w,y+2), (x+w-1,y+4), (x,y+5)], 0x593743)
    c.land([(0, 201), (16, 178), (30, 191), (43, 202), (55, 196), (73, 211), (89, 201),
            (110, 208), (123, 184), (140, 181), (160, 189)], 0x513646)
    c.land([(0, 236), (21, 212), (53, 216), (74, 238), (101, 214), (135, 202), (160, 208)], 0x65404A)
    c.land([(0, 260), (36, 243), (52, 255), (64, 268), (84, 256), (105, 260),
            (121, 234), (149, 228), (160, 238)], 0x82534B)
    # Mesa cliffs. Each top is an erosion shelf with interrupted strata.
    left = [(0, 126), (18, 126), (18, 134), (34, 134), (34, 148), (46, 148),
            (46, 159), (39, 159), (39, 176), (34, 176), (34, 191), (25, 191),
            (25, 211), (19, 211), (19, 240), (28, 264), (58, 292), (0, 307)]
    c.poly(left, 0x9C5548)
    c.poly([(0,126), (18,126), (18,134), (34,134), (34,148), (46,148),
            (46,156), (21,154), (17,161), (0,162)], 0xCB7A56)
    c.poly([(0, 158), (17, 158), (16, 195), (11, 205), (10, 237), (2, 258), (0, 261)], 0x653948)
    for x, y, w, tint in ((0,165,35,0xC97550), (0,173,39,0x7A4141), (5,182,28,0xBD6C51),
                            (0,192,25,0x754448), (0,205,22,0xBD6C51), (0,216,19,0x754448),
                            (0,229,19,0xC6634A), (5,238,15,0x995548), (0,244,19,0x70434A)):
        c.box(x, y, w, 2 + y % 3, tint)
    right = [(108, 146), (115, 146), (115, 134), (129, 134), (129, 114), (141, 114),
             (141, 104), (160, 104), (160, 307), (118, 298), (137, 264), (132, 242),
             (133, 218), (126, 207), (127, 188), (119, 177), (117, 158), (108, 158)]
    c.poly(right, 0xB16650)
    c.poly([(129,114), (141,114), (141,104), (160,104), (160,131), (154,132),
            (153,145), (115,151), (115,134), (129,134)], 0xCD805D)
    c.poly([(151,123), (160,122), (160,297), (133,286), (144,254), (137,229),
            (143,181), (138,172)], 0x894847)
    for x, y, w, tint in ((110,153,50,0xD4835C), (119,164,41,0x915148), (118,174,42,0xD18158),
                            (128,190,32,0x7C4545), (126,200,34,0xC47653), (134,220,26,0xCB7651),
                            (133,233,27,0x77484B), (137,249,23,0xB4654C), (134,274,26,0xBA6A4D)):
        c.box(x, y, w, 2 + (y % 4), tint)
    # A meandering valley floor is visible below the overlaid game surface.
    c.land([(0, 270), (26, 266), (47, 272), (71, 289), (82, 271), (109, 277),
            (140, 266), (160, 272)], 0x9B614E)
    c.poly([(81, 266), (84, 269), (81, 280), (91, 284), (103, 287), (110, 293),
            (105, 299), (91, 303), (76, 308), (85, 317), (111, 326), (129, 334),
            (137, 344), (103, 344), (94, 336), (70, 328), (61, 318), (59, 310),
            (72, 302), (94, 296), (96, 292), (77, 286), (75, 280)], 0xC48E60)
    c.land([(0, 289), (14, 291), (27, 298), (45, 315), (65, 321), (83, 334), (89, 344), (0, 344)], 0x62404A)
    c.land([(112, 344), (130, 328), (144, 325), (160, 309)], 0x69444B)
    c.texture(0, 258, W, 343, 1500, {0x62404A, 0x69444B, 0x9B614E, 0xC48E60},
              (0x9A6D58, 0x805044, 0xAC7354), (1, 1, 2, 3))
    for x, y, tone in ((9,292,0x4D3D3D),(23,316,0x4B3538),(29,306,0x4D3D3D),
                       (151,316,0x4B3538),(142,340,0x543A40),(146,278,0x564345)):
        c.box(x, y - 15, 3, 15, tone)
        c.box(x - 5, y - 8, 7, 2, tone)
        c.box(x - 5, y - 11, 2, 5, tone)
        c.box(x + 2, y - 9, 5, 2, tone)
        c.box(x + 6, y - 13, 2, 5, tone)
    return c


def snow():
    c = Canvas(7341, 0x1C2B45)
    c.disk(119, 59, 12, 0x4D667C)
    c.disk(119, 59, 9, 0x9AAFC1)
    for x, y, w in ((0, 66, 83), (93, 84, 62), (25, 107, 71), (0, 121, 43)):
        c.poly([(x,y+3), (x+9,y+2), (x+18,y), (x+w-12,y), (x+w-5,y+2), (x+w,y+3),
                (x+w-9,y+4), (x+11,y+5)], 0x30475D)
    for i in range(145):
        x, y = c.random.randrange(W), c.random.randrange(25, 239)
        if 45 < x < 115 and c.random.randrange(4):
            continue
        c.box(x, y, 1 + (i % 19 == 0), 1, (0x394E65, 0x597083, 0x728498)[i % 3])
    c.land([(0, 183), (12, 161), (26, 129), (39, 151), (49, 146), (65, 178),
            (76, 183), (96, 164), (120, 121), (128, 139), (138, 145), (160, 182)], 0x465B77)
    c.poly([(9, 167), (26, 129), (39, 151), (49, 146), (61, 171), (51, 166),
            (45, 159), (39, 164), (29, 149), (24, 155), (19, 154)], 0x6F889D)
    c.poly([(95, 168), (120, 121), (128, 139), (138, 145), (150, 164), (140, 160),
            (130, 150), (121, 145), (117, 153), (111, 149), (105, 157)], 0x9BAFBD)
    c.poly([(26,130), (29,145), (24,142), (20,150), (17,149)], 0xBBC6CC)
    c.poly([(111,143), (120,121), (128,139), (123,134), (119,137), (116,134)], 0xC8D3D8)
    c.land([(0, 226), (17, 204), (32, 216), (44, 206), (62, 223), (81, 211),
            (108, 207), (124, 196), (151, 207), (160, 199)], 0x354D67)
    c.land([(0, 264), (28, 245), (48, 249), (66, 264), (79, 260), (102, 242),
            (126, 255), (152, 246), (160, 254)], 0x506A82)
    # A frozen stream or path leads through blue drifts.
    c.poly([(81,257), (87,257), (91,264), (84,275), (84,281), (95,287), (106,297),
            (101,303), (81,312), (67,328), (71,344), (46,344), (51,326), (66,309),
            (84,300), (91,294), (79,286), (75,278), (80,267)], 0x7E99AE)
    c.land([(0, 276), (14, 273), (28, 281), (43, 291), (51, 312), (58, 344), (0, 344)], 0x617D96)
    c.land([(115,344), (110,323), (122,312), (129,290), (150,279), (160,280)], 0x6D8599)
    c.texture(0, 240, W, 343, 2200, {0x506A82, 0x617D96, 0x7E99AE, 0x6D8599},
              (0x6A819B, 0x7593A7, 0x9DADB6), (1, 1, 2, 4))

    def pine(x, y, h, branch, sparkle):
        top = y - h
        c.box(x, y - 9, 2, 11, 0x263F52)
        for i in range(4):
            section = max(6, round(h * (0.33 + i * 0.045)))
            midpoint = top + h * i // 5
            width = max(2, round(h * (0.12 + i * 0.035)))
            c.poly([(x, midpoint), (x-width, midpoint+section-1),
                    (x-width, midpoint+section+1), (x+width+1, midpoint+section+1),
                    (x+width+1, midpoint+section-1)], branch)
            c.poly([(x,midpoint+2), (x-width + 1,midpoint+section-1), (x-1,midpoint+section-2),
                    (x+2,midpoint+section), (x+width-2,midpoint+section),
                    (x+2,midpoint+9 if section > 11 else midpoint+4)], sparkle)

    for x, y, h in ((5,235,33), (17,230,26), (29,233,20), (133,229,28), (144,226,28), (155,231,35),
                    (20,252,37), (7,255,42), (149,252,40), (139,250,35)):
        pine(x, y, h, 0x29435A, 0x506D85)
    for x, y, h in ((0,294,58), (14,302,51), (30,319,57), (155,302,64), (145,319,51), (128,332,37)):
        pine(x, y, h, 0x244358, 0x99AFBA)
    # A tiny isolated cabin gives the snow scene a warm point of contrast.
    c.poly([(111,294), (124,283), (140,294)], 0xDADEDC)
    c.box(116, 294, 18, 10, 0x465463)
    c.box(119, 296, 4, 3, 0xBC855C)
    c.box(127, 295, 4, 7, 0x334656)
    c.box(115, 304, 21, 2, 0x889BA9)
    return c


def main():
    assets = Path(__file__).resolve().parent.parent / "Assets.xcassets"
    for name, build in (("Harbor", harbor), ("Desert", desert), ("Snow", snow)):
        scene = "Challenge" + name
        filename = "challenge-" + name.lower() + ".png"
        imageset = assets / (scene + ".imageset")
        imageset.mkdir(parents=True, exist_ok=True)
        build().image(imageset / filename)
        config = {"images": [{"filename": filename, "idiom": "universal"}],
                  "info": {"author": "xcode", "version": 1}}
        (imageset / "Contents.json").write_text(json.dumps(config, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
