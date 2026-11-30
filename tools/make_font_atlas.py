#!/usr/bin/env python3
"""Convert dhepper/font8x8 (public domain) C headers into a 128x128 RGBA PNG atlas:
16x16 cells of 8x8 pixels, cell index = Latin-1 code point. White glyphs, alpha = coverage."""
import re, struct, sys, zlib

def glyphs(path):
    return [[int(b, 16) for b in re.findall(r"0x([0-9A-Fa-f]{2})", line)]
            for line in open(path) if line.strip().startswith("{")]

def png(w, h, rgba):
    raw = b"".join(b"\0" + rgba[y * w * 4:(y + 1) * w * 4] for y in range(h))
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + \
        chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")

basic, ext = glyphs(sys.argv[1]), glyphs(sys.argv[2])
table = basic[:128] + [[0] * 8] * 32 + ext[:96]
pix = bytearray(128 * 128 * 4)
for cp, rows in enumerate(table):
    cx, cy = cp % 16 * 8, cp // 16 * 8
    for y, bits in enumerate(rows):
        for x in range(8):
            if bits >> x & 1:
                o = ((cy + y) * 128 + cx + x) * 4
                pix[o:o + 4] = b"\xff\xff\xff\xff"
open(sys.argv[3], "wb").write(png(128, 128, bytes(pix)))
