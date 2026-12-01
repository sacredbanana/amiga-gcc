#!/usr/bin/env python3
"""Write classic (OS 2.x/3.x, 4 colour) Amiga .info icons.

  mkicon.py project <out.info> --tool Installer [--tooltype APPNAME=GCC ...]
  mkicon.py drawer  <out.info>

The image is drawn here: a box labelled "GCC" (project) or a drawer with
"GCC" on its front.  Colours follow the default Workbench palette:
0 grey, 1 black, 2 white, 3 blue.
"""
import argparse
import struct

WBDISK, WBDRAWER, WBTOOL, WBPROJECT = 1, 2, 3, 4
NO_ICON_POSITION = 0x80000000

FONT = {  # 5x7
    "G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".###."],
    "C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
}


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.px = [[0] * w for _ in range(h)]

    def rect(self, x0, y0, x1, y1, c, fill=None):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                edge = y in (y0, y1) or x in (x0, x1)
                if edge:
                    self.px[y][x] = c
                elif fill is not None:
                    self.px[y][x] = fill

    def hline(self, x0, x1, y, c):
        for x in range(x0, x1 + 1):
            self.px[y][x] = c

    def text(self, x, y, s, c):
        for ch in s:
            for dy, row in enumerate(FONT[ch]):
                for dx, p in enumerate(row):
                    if p == "#":
                        self.px[y + dy][x + dx] = c
            x += 6

    def planes(self, depth=2):
        row_bytes = (self.w + 15) // 16 * 2
        out = bytearray()
        for plane in range(depth):
            for y in range(self.h):
                row = bytearray(row_bytes)
                for x in range(self.w):
                    if (self.px[y][x] >> plane) & 1:
                        row[x >> 3] |= 0x80 >> (x & 7)
                out += row
        return bytes(out)


def draw_project():
    c = Canvas(40, 22)
    c.rect(2, 1, 37, 20, 1, fill=2)       # sheet
    c.hline(3, 36, 2, 3)                  # blue title bar
    c.hline(3, 36, 3, 3)
    c.text(11, 8, "GCC", 1)
    c.hline(6, 33, 17, 3)
    return c


def draw_drawer():
    c = Canvas(48, 22)
    c.rect(1, 1, 46, 20, 1, fill=0)       # cabinet
    c.rect(4, 4, 43, 17, 1, fill=2)       # drawer front
    c.rect(19, 6, 28, 8, 1, fill=3)       # handle
    c.text(15, 10, "GCC", 3)
    return c


def string_block(s):
    b = s.encode("latin-1") + b"\0"
    return struct.pack(">L", len(b)) + b


def build(kind, tool=None, tooltypes=(), stack=0):
    canvas = draw_project() if kind == "project" else draw_drawer()
    dtype = WBPROJECT if kind == "project" else WBDRAWER
    w, h = canvas.w, canvas.h

    gadget = struct.pack(
        ">LhhhhHHHLLLLLHL",
        0, 0, 0, w, h + 1,
        0x0004,          # GADGIMAGE, highlight by complement
        0x0003,          # RELVERIFY | GADGIMMEDIATE
        0x0001,          # BOOLGADGET
        1, 0, 0, 0, 0,   # GadgetRender present, no SelectRender
        0,
        1,               # UserData: WB_DISKREVISION 1 (OS 2.x icon)
    )
    disk = struct.pack(">HH", 0xE310, 1) + gadget + struct.pack(
        ">BBLLllLLl",
        dtype, 0,
        1 if tool else 0,
        1 if tooltypes else 0,
        -0x80000000, -0x80000000,   # NO_ICON_POSITION
        1 if dtype == WBDRAWER else 0,
        0,
        stack,
    )
    assert len(disk) == 78, len(disk)

    out = bytearray(disk)
    if dtype == WBDRAWER:
        # OldDrawerData: NewWindow (48 bytes) + CurrentX/Y
        newwin = struct.pack(">hhhhBBLLLLLLLhhhhH",
                             50, 50, 400, 150, 0xFF, 0xFF, 0, 0, 0, 0, 0, 0, 0,
                             90, 40, -1, -1, 1)
        out += newwin + struct.pack(">ll", 0, 0)
    # Image
    out += struct.pack(">hhhhhLBBL", 0, 0, w, h, 2, 1, 3, 0, 0)
    out += canvas.planes(2)
    if tool:
        out += string_block(tool)
    if tooltypes:
        out += struct.pack(">L", (len(tooltypes) + 1) * 4)
        for t in tooltypes:
            out += string_block(t)
    if dtype == WBDRAWER:
        out += struct.pack(">LH", 0, 0)   # DrawerData2: flags, viewmodes
    return bytes(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("kind", choices=["project", "drawer"])
    ap.add_argument("out")
    ap.add_argument("--tool")
    ap.add_argument("--tooltype", action="append", default=[])
    ap.add_argument("--stack", type=int, default=0)
    a = ap.parse_args()
    with open(a.out, "wb") as f:
        f.write(build(a.kind, a.tool, a.tooltype, a.stack))


if __name__ == "__main__":
    main()
