"""Draws the TruckNav app icon (1024x1024 PNG) with no image libraries.
A truck under a bridge, on a dark-blue background. Run: python tools/make_icon.py OUT.png"""
import struct, sys, zlib

N = 1024
BG, BRIDGE, TRUCK, CAB, ROAD, GAP = (14, 28, 48), (255, 149, 0), (245, 245, 245), (52, 199, 89), (60, 72, 92), (255, 214, 10)
px = [[BG] * N for _ in range(N)]

def rect(x0, y0, x1, y1, c):
    for y in range(max(0, y0), min(N, y1)):
        row = px[y]
        for x in range(max(0, x0), min(N, x1)):
            row[x] = c

def circle(cx, cy, r, c):
    for y in range(cy - r, cy + r):
        for x in range(cx - r, cx + r):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r and 0 <= x < N and 0 <= y < N:
                px[y][x] = c

rect(0, 820, N, 1024, ROAD)                       # road
rect(90, 170, 934, 270, BRIDGE)                   # bridge deck
rect(90, 270, 190, 820, BRIDGE)                   # left pier
rect(834, 270, 934, 820, BRIDGE)                  # right pier
rect(250, 330, 640, 740, TRUCK)                   # trailer
rect(650, 470, 800, 740, CAB)                     # cab
rect(690, 500, 780, 590, BG)                      # windshield
for x in (330, 560, 730):
    circle(x, 760, 52, (30, 30, 30)); circle(x, 760, 22, (150, 150, 150))
rect(470, 290, 490, 320, GAP); rect(440, 285, 520, 295, GAP); rect(440, 315, 520, 325, GAP)  # clearance marker

raw = b"".join(b"\x00" + bytes(v for p in row for v in p) for row in px)
def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
open(sys.argv[1], "wb").write(png)
