"""Malt das App-Symbol und schreibt es als PNG und als .ytd (daraus macht vicerpf die Bildsammlung für GTA VI)."""
import struct, zlib, pathlib
from PIL import Image
HIER = pathlib.Path(__file__).parent
from logo_bauen import kachel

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

b = kachel()
b.save(HIER / "flitz.png")
(HIER / "flitz.ytd").write_bytes(ytd(b, "flitz_symbol"))
