"""Baut aus logo_vorlage.png die Kachel (rund, 128) und den Schriftzug für den Kopf der App (durchsichtig, 768 breit)."""
import pathlib, numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
HIER = pathlib.Path(__file__).parent
VORLAGE = Image.open(HIER / "logo_vorlage.png").convert("RGB")

def kachel():
    g = 2048; m = Image.new("L", (g, g), 0); ImageDraw.Draw(m).ellipse((8, 8, g - 8, g - 8), fill=255)
    b = VORLAGE.resize((g, g), Image.LANCZOS).convert("RGBA"); b.putalpha(m)
    return b.resize((128, 128), Image.LANCZOS)

def frei(kasten):
    """Schneidet Auto oder Schrift aus: alles Gelbe und Orange, das von außen erreichbar ist, wird durchsichtig."""
    a = np.asarray(VORLAGE.crop(kasten)).astype(float); warm = a[..., 0] - a[..., 2]
    l, _ = ndimage.label(warm > 60); rand = set(np.unique(np.concatenate([l[0], l[-1], l[:, 0], l[:, -1]]))) - {0}
    aussen = np.isin(l, list(rand)); nah = ndimage.binary_dilation(aussen, iterations=2)
    alpha = np.where(aussen | nah, np.clip(1 - warm / 170, 0, 1), 1.0); alpha[aussen & (warm > 120)] = 0
    a[nah] = (27, 35, 51)
    l, n = ndimage.label(alpha > .3)  # kleine Reste weg
    for i, g in enumerate(ndimage.sum(np.ones_like(l), l, range(1, n + 1)), 1):
        if g < 3000: alpha[l == i] = 0
    b = Image.fromarray(np.dstack([a, alpha * 255]).astype("uint8"), "RGBA")
    return b.crop(b.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox())

def schriftzug():
    auto, wort = frei((60, 545, 985, 870)), frei((100, 170, 920, 500))
    wort = wort.resize((round(wort.width * 230 / wort.height), 230), Image.LANCZOS)
    b = Image.new("RGBA", (auto.width + 50 + wort.width, auto.height), (27, 35, 51, 0))
    b.paste(auto, (0, 0)); b.paste(wort, (auto.width + 50, auto.height - 230 - 14))
    return b.resize((768, round(768 * b.height / b.width)), Image.LANCZOS)

if __name__ == "__main__":
    s = schriftzug(); s.save(HIER.parent / "mod" / "logo.png"); print("Schriftzug", s.size, "Seitenverhältnis %.3f" % (s.width / s.height))
