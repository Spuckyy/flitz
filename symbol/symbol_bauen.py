"""Malt das App-Symbol und schreibt es als PNG und als .ytd (daraus macht vicerpf die Bildsammlung für GTA VI)."""
import struct, zlib, pathlib
from PIL import Image, ImageDraw
HIER = pathlib.Path(__file__).parent
S = 1024
GELB, DUNKEL, TINTE, WEISS = (247, 185, 30, 255), (222, 158, 8, 255), (27, 35, 51, 255), (255, 255, 255, 255)

def male():
    b = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(b)
    d.ellipse((4, 4, S - 4, S - 4), fill=DUNKEL)
    d.ellipse((26, 26, S - 26, S - 26), fill=GELB)
    # Auto von vorn, darüber das Dachschild
    d.rounded_rectangle((412, 236, 612, 318), 26, fill=TINTE)
    d.polygon([(338, 318), (686, 318), (762, 520), (262, 520)], fill=TINTE)
    d.rounded_rectangle((214, 478, 810, 706), 62, fill=TINTE)
    d.rounded_rectangle((250, 670, 360, 790), 30, fill=TINTE)
    d.rounded_rectangle((664, 670, 774, 790), 30, fill=TINTE)
    d.polygon([(376, 364), (648, 364), (694, 488), (330, 488)], fill=GELB)
    d.ellipse((264, 546, 366, 636), fill=GELB); d.ellipse((658, 546, 760, 636), fill=GELB)
    d.polygon([(536, 520), (446, 622), (508, 622), (484, 694), (580, 588), (516, 588)], fill=GELB)  # Blitz im Grill
    return b

def ytd(bild, name):
    pix, stufen, b = b"", 0, bild
    while True:
        r, g, bl, a = b.split(); pix += Image.merge("RGBA", (bl, g, r, a)).tobytes(); stufen += 1
        if b.width == 1: break
        b = b.resize((b.width // 2, b.height // 2), Image.LANCZOS)
    V, G = 0x50000000, 0x60000000
    h = 0
    for c in name.lower().encode():
        h = (h + c) & 0xFFFFFFFF; h = (h + (h << 10)) & 0xFFFFFFFF; h ^= h >> 6
    h = (h + (h << 3)) & 0xFFFFFFFF; h ^= h >> 11; h = (h + (h << 15)) & 0xFFFFFFFF
    s = bytearray(0x2000)
    # Sammlung bei 0, Seitenliste 0x40, Namen-Hash 0x60, Zeiger 0x70, Textur 0x80, Name 0x120
    struct.pack_into("<IIQIIII", s, 0, 0x40570FA8, 1, V + 0x40, 0, 0, 1, 0)
    struct.pack_into("<QHHI", s, 0x20, V + 0x60, 1, 1, 0)
    struct.pack_into("<QHHI", s, 0x30, V + 0x70, 1, 1, 0)
    s[0x48], s[0x49] = 1, 1
    struct.pack_into("<I", s, 0x60, h); struct.pack_into("<Q", s, 0x70, V + 0x80)
    t = 0x80
    struct.pack_into("<II", s, t, 0x40619638, 1)
    struct.pack_into("<QI", s, t + 0x28, V + 0x120, 0x800001)
    struct.pack_into("<HHHHIBBH", s, t + 0x50, bild.width, bild.height, 1, bild.width * 4, 21, 0, stufen, 0)
    struct.pack_into("<Q", s, t + 0x70, G)
    s[0x120:0x120 + len(name)] = name.encode()
    g = pix.ljust(16 * 0x2000, b"\0"); assert len(g) == 16 * 0x2000
    z = zlib.compressobj(9, zlib.DEFLATED, -15)
    return struct.pack("<4sIII", b"RSC7", 13, 1 << 27 | 4, 13 << 28 | 1 << 17 | 4) + z.compress(bytes(s) + g) + z.flush()

b = male().resize((128, 128), Image.LANCZOS)
b.save(HIER / "flitz.png")
(HIER / "flitz.ytd").write_bytes(ytd(b, "flitz_symbol"))
