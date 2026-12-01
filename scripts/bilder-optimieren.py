#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
bilder-optimieren.py: Bildoptimierung für WERKSTATT24 (nur Python 3 und Pillow)

Was das Skript macht
  1. Liest die Originalbilder aus bilder-original/ (nur lesend, nie schreibend).
  2. Startseitenbild: entfernt lokal einen eingeprägten Herstellerschriftzug (kleine
     Patch-Retusche), dreht um 90 Grad und verkleinert auf 1500 x 1000 (3:2).
  3. Produktbilder: bleiben in 1448 x 1086 (4:3), nur Umwandlung.
  4. Speichert alle Bilder als WebP in website/bilder/ (höchstens 300.000 Byte je Datei,
     möglichst hohe Qualität).
  5. Bei KI-Bildern wird ein minimaler, UNSIGNIERTER XMP-Hinweis zur KI-Herkunft eingebettet.
     Er ersetzt den ursprünglichen C2PA-Herkunftsnachweis der Originale nicht.
  6. Prüft danach: Prüfsummen der Originale, Maße, Dateigröße, Metadaten (XMP) und dass
     die Retusche nur innerhalb der Maske etwas verändert hat.

Aufruf (im Projektordner):
    python3 scripts/bilder-optimieren.py
    python3 scripts/bilder-optimieren.py --hilfe

Alle Pfade sind relativ zum Projektordner (Elternordner von scripts/).
Das Skript enthält keine Zugangsdaten und keine personenbezogenen Daten.
"""
import argparse
import hashlib
import io
import math
import struct
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageStat

PROJEKT = Path(__file__).resolve().parent.parent

# ---------------------------------------------------------------------------
# Einstellungen
# ---------------------------------------------------------------------------
BILDER = [
    {"name": "startseite", "quelle": "startseite-urban-bold.jpg",
     "ziel": "startseite.webp", "typ": "foto", "groesse": (1500, 1000)},
    {"name": "akkuschrauber", "quelle": "akkuschrauber-w24-compact-18v.png",
     "ziel": "akkuschrauber-w24-compact-18v.webp", "typ": "ki", "groesse": (1448, 1086)},
    {"name": "werkzeugkoffer", "quelle": "werkzeugkoffer-w24-basic.png",
     "ziel": "werkzeugkoffer-w24-basic-45-teilig.webp", "typ": "ki", "groesse": (1448, 1086)},
    {"name": "schrauben-set", "quelle": "schrauben-duebel-set-universal-w24.png",
     "ziel": "schrauben-duebel-set-universal-w24-150-teilig.webp", "typ": "ki", "groesse": (1448, 1086)},
]

# Retusche am Startseitenbild (Koordinaten in Pixeln des UNGEDREHTEN Originals, 4160 x 6240)
RETUSCHE = {
    "maske": (3806, 1256, 3881, 1726),   # x0, y0, x1, y1: dieser Bereich wird ersetzt
    "quelle": (3725, 3785),              # schriftfreies Nachbarfeld (x-Bereich, gleiche Zeilen wie die Maske)
    "ref_hoehe": 28,                     # Zeilen über/unter der Maske für die Helligkeitsanpassung
    "rand_seite": 3,                     # weicher Übergang am Maskenrand (Pixel)
    "rand_oben_unten": 8,
}

XMP_KI = (
    '<?xpacket begin="﻿" id="W5M0MpCehiHzreSzNTczkc9d"?>\n'
    '<x:xmpmeta xmlns:x="adobe:ns:meta/">\n'
    ' <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">\n'
    '  <rdf:Description rdf:about=""\n'
    '    xmlns:Iptc4xmpExt="http://iptc.org/std/Iptc4xmpExt/2008-02-29/"\n'
    '    xmlns:dc="http://purl.org/dc/elements/1.1/">\n'
    '   <Iptc4xmpExt:DigitalSourceType>'
    'http://cv.iptc.org/newscodes/digitalsourcetype/trainedAlgorithmicMedia'
    '</Iptc4xmpExt:DigitalSourceType>\n'
    '   <dc:description><rdf:Alt><rdf:li xml:lang="x-default">'
    'KI-generiertes Bild (ChatGPT, OpenAI). Unsignierter Hinweis, '
    'kein Ersatz für den ursprünglichen C2PA-Nachweis des Originals.'
    '</rdf:li></rdf:Alt></dc:description>\n'
    '  </rdf:Description>\n'
    ' </rdf:RDF>\n'
    '</x:xmpmeta>\n'
    '<?xpacket end="w"?>'
).encode("utf-8")
KI_TYP_URL = "http://cv.iptc.org/newscodes/digitalsourcetype/trainedAlgorithmicMedia"


# ---------------------------------------------------------------------------
# Hilfsfunktionen
# ---------------------------------------------------------------------------
def sha256(pfad):
    return hashlib.sha256(Path(pfad).read_bytes()).hexdigest()


def hashes_ordner(ordner):
    return {p.name: sha256(p) for p in sorted(Path(ordner).iterdir()) if p.is_file()}


def rel(pfad):
    """Pfad möglichst relativ zum Projekt anzeigen."""
    try:
        return str(Path(pfad).resolve().relative_to(PROJEKT))
    except ValueError:
        return str(pfad)


def _zeilen(kanal):
    w, h = kanal.size
    d = list(kanal.getdata())
    return [d[y * w:(y + 1) * w] for y in range(h)]


def koernung(bild):
    """Mittlere absolute Helligkeitsdifferenz benachbarter Pixel (Maß für die Körnung)."""
    g = bild.convert("L")
    w, h = g.size
    d = list(g.getdata())
    s = n = 0
    for y in range(h):
        z = d[y * w:(y + 1) * w]
        for x in range(w - 1):
            s += abs(z[x] - z[x + 1])
            n += 1
    return s / n


# ---------------------------------------------------------------------------
# Retusche (reines Pillow, kein Webdienst, keine KI)
# ---------------------------------------------------------------------------
def retuschiere(bild, cfg=RETUSCHE):
    """Ersetzt die Maske durch Textur aus schriftfreien Nachbarfeldern.

    Vorgehen: Die Textur (Körnung und feine Struktur) wird unverändert aus dem schriftfreien
    Nachbarfeld kopiert, und zwar aus denselben Zeilen (so bleiben Helligkeitsverlauf und
    Struktur in der Höhe passend). Ist die Maske breiter als das Nachbarfeld, wird am Rand
    gespiegelt (keine Naht). Die Gesamthelligkeit wird je Farbkanal mit einem festen Wert an
    die Streifen direkt über und unter der Maske angepasst. Am Rand der Maske wird weich
    übergeblendet. Außerhalb der Maske bleibt jeder Pixel exakt erhalten.
    """
    x0, y0, x1, y1 = cfg["maske"]
    w, h = x1 - x0, y1 - y0
    qx0, qx1 = cfg["quelle"]
    rh = cfg["ref_hoehe"]
    wq = qx1 - qx0
    k_orig = bild.crop((x0, y0, x1, y1)).split()
    k_q = bild.crop((qx0, y0, qx1, y1)).split()
    # Referenz: Streifen direkt über und unter der Maske, im selben Feld (Mitte) und im Nachbarfeld
    mitte_ref = [bild.crop((x0, y0 - rh, x1, y0)), bild.crop((x0, y1, x1, y1 + rh))]
    quell_ref = [bild.crop((qx0, y0 - rh, qx1, y0)), bild.crop((qx0, y1, qx1, y1 + rh))]
    rs, rv = cfg["rand_seite"], cfg["rand_oben_unten"]

    neu = []
    for c in range(3):
        orig = _zeilen(k_orig[c])
        Q = _zeilen(k_q[c])
        m = [ImageStat.Stat(t).mean[c] for t in mitte_ref]
        q = [ImageStat.Stat(t).mean[c] for t in quell_ref]
        versatz = (m[0] + m[1]) / 2 - (q[0] + q[1]) / 2   # fester Helligkeitsunterschied
        flach = []
        for y in range(h):
            for x in range(w):
                sx = x if x < wq else 2 * wq - 1 - x      # Spiegelung, falls die Maske breiter ist
                v = Q[y][sx] + versatz
                ax = min(1.0, (x + 1) / (rs + 1), (w - x) / (rs + 1))
                ay = min(1.0, (y + 1) / (rv + 1), (h - y) / (rv + 1))
                a = min(ax, ay)
                v = max(0.0, min(255.0, v))
                flach.append(int(round(orig[y][x] * (1 - a) + v * a)))
        kanal = Image.new("L", (w, h))
        kanal.putdata(flach)
        neu.append(kanal)

    ergebnis = bild.copy()
    ergebnis.paste(Image.merge("RGB", neu), (x0, y0))
    return ergebnis


def pruefe_retusche(vorher, nachher, cfg=RETUSCHE):
    """Prüft: Alle geänderten Pixel liegen innerhalb der Maske. Gibt Kennzahlen zurück."""
    x0, y0, x1, y1 = cfg["maske"]
    box = ImageChops.difference(vorher, nachher).getbbox()
    innerhalb = box is not None and box[0] >= x0 and box[1] >= y0 and box[2] <= x1 and box[3] <= y1
    qx0, qx1 = cfg["quelle"]
    mittel = lambda b: sum(ImageStat.Stat(b).mean) / 3  # noqa: E731
    return {
        "aenderungs_box": box,
        "nur_in_maske": bool(innerhalb),
        "koernung_vorher": koernung(vorher.crop((x0, y0, x1, y1))),
        "koernung_nachher": koernung(nachher.crop((x0, y0, x1, y1))),
        "koernung_nachbarfeld": koernung(vorher.crop((qx0, y0, qx1, y1))),
        "helligkeit_nachher": mittel(nachher.crop((x0, y0, x1, y1))),
        "helligkeit_ref_oben": mittel(vorher.crop((x0, y0 - 28, x1, y0))),
        "helligkeit_ref_unten": mittel(vorher.crop((x0, y1, x1, y1 + 28))),
    }


def vergleichsbild(vorher, nachher, pfad, cfg=RETUSCHE):
    """Vorher/Nachher/Differenz des Ausschnitts (nur zur Kontrolle)."""
    cx0, cy0, cx1, cy1 = 3680, 1150, 4000, 1830
    f = 2.2
    a = vorher.crop((cx0, cy0, cx1, cy1))
    b = nachher.crop((cx0, cy0, cx1, cy1))
    diff = ImageChops.difference(a, b).convert("L").point(lambda p: 255 if p > 0 else 0)
    W, H = int(a.width * f), int(a.height * f)
    teile = [a.resize((W, H), Image.LANCZOS), b.resize((W, H), Image.LANCZOS),
             diff.convert("RGB").resize((W, H), Image.NEAREST)]
    titel = ["Vorher", "Nachher", "Geänderte Pixel (weiß)"]
    rand, kopf = 16, 44
    leinwand = Image.new("RGB", (3 * W + 4 * rand, H + kopf + 2 * rand), (245, 242, 236))
    d = ImageDraw.Draw(leinwand)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
    except OSError:
        font = ImageFont.load_default()
    for i, (t, name) in enumerate(zip(teile, titel)):
        x = rand + i * (W + rand)
        leinwand.paste(t, (x, kopf + rand))
        d.text((x, 10), name, fill=(31, 78, 95), font=font)
    leinwand.save(pfad)


# ---------------------------------------------------------------------------
# WebP schreiben und prüfen
# ---------------------------------------------------------------------------
def webp_bytes(bild, qualitaet, xmp=None):
    puffer = io.BytesIO()
    optionen = {"format": "WEBP", "quality": qualitaet, "method": 6}
    if xmp:
        optionen["xmp"] = xmp
    bild.save(puffer, **optionen)
    return puffer.getvalue()


def hoechste_qualitaet(bild, limit, qmax, qmin, xmp=None):
    for q in range(qmax, qmin - 1, -1):
        daten = webp_bytes(bild, q, xmp)
        if len(daten) <= limit:
            return q, daten
    raise SystemExit(f"Selbst bei Qualität {qmin} größer als {limit} Byte. Abbruch.")


def psnr(a, b):
    rms = ImageStat.Stat(ImageChops.difference(a, b)).rms
    mse = sum(r * r for r in rms) / len(rms)
    return float("inf") if mse == 0 else 10 * math.log10(255 * 255 / mse)


def riff_chunks(daten):
    assert daten[:4] == b"RIFF" and daten[8:12] == b"WEBP", "keine WebP-Datei"
    pos, aus = 12, []
    while pos + 8 <= len(daten):
        tag = daten[pos:pos + 4].decode("ascii", "replace")
        groesse = struct.unpack("<I", daten[pos + 4:pos + 8])[0]
        aus.append((tag, groesse, daten[pos + 8:pos + 8 + groesse]))
        pos += 8 + groesse + (groesse & 1)
    return aus


def pruefe_metadaten(pfad, soll_ki):
    """Prüft die Chunks der WebP-Datei: nur Bilddaten (und bei KI-Bildern XMP), kein EXIF/ICC."""
    chunks = riff_chunks(Path(pfad).read_bytes())
    tags = [t for t, _, _ in chunks]
    erlaubt = {"VP8 ", "VP8X", "XMP "}
    fehler = []
    if not set(tags) <= erlaubt:
        fehler.append(f"unerwartete Chunks: {sorted(set(tags) - erlaubt)}")
    xmp = [d for t, _, d in chunks if t == "XMP "]
    if soll_ki:
        if len(xmp) != 1:
            fehler.append("XMP-Chunk fehlt")
        else:
            try:
                wurzel = ET.fromstring(xmp[0].decode("utf-8").split("?>", 1)[1])
                text = " ".join(e.text or "" for e in wurzel.iter()
                                if e.tag.endswith("DigitalSourceType"))
                if text.strip() != KI_TYP_URL:
                    fehler.append("DigitalSourceType stimmt nicht")
            except Exception as e:  # noqa: BLE001
                fehler.append(f"XMP nicht lesbar: {e}")
    elif xmp:
        fehler.append("XMP vorhanden, aber nicht erwartet")
    return tags, len(xmp[0]) if xmp else 0, fehler


# ---------------------------------------------------------------------------
# Hauptprogramm
# ---------------------------------------------------------------------------
def main():
    ap = argparse.ArgumentParser(add_help=False, description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--hilfe", "-h", action="help", help="Hilfe anzeigen")
    ap.add_argument("--original-ordner", default="bilder-original")
    ap.add_argument("--ausgabe-ordner", default="website/bilder")
    ap.add_argument("--limit", type=int, default=300000, help="maximale Dateigröße in Byte")
    ap.add_argument("--qmax", type=int, default=95, help="höchste getestete WebP-Qualität")
    ap.add_argument("--qmin", type=int, default=70, help="niedrigste erlaubte WebP-Qualität")
    ap.add_argument("--drehung", choices=("uhrzeigersinn", "gegen"), default="uhrzeigersinn")
    ap.add_argument("--ohne-retusche", action="store_true")
    ap.add_argument("--ueberschreiben", action="store_true", help="vorhandene Ausgabedateien ersetzen")
    ap.add_argument("--vergleich-ordner", help="optional: Vorher/Nachher-Bild der Retusche hier ablegen")
    args = ap.parse_args()

    orig = Path(args.original_ordner)
    orig = orig if orig.is_absolute() else PROJEKT / orig
    ziel = Path(args.ausgabe_ordner)
    ziel = ziel if ziel.is_absolute() else PROJEKT / ziel
    ziel.mkdir(parents=True, exist_ok=True)
    if orig.resolve() == ziel.resolve():
        raise SystemExit("Ausgabeordner darf nicht der Originalordner sein.")

    for b in BILDER:
        if (ziel / b["ziel"]).exists() and not args.ueberschreiben:
            raise SystemExit(f"{rel(ziel / b['ziel'])} existiert schon. Mit --ueberschreiben ersetzen.")

    vorher = hashes_ordner(orig)
    print("Prüfsummen der Originale vor der Verarbeitung gelesen:", len(vorher), "Dateien")

    ergebnisse = []
    for b in BILDER:
        quelle = orig / b["quelle"]
        print(f"\n== {b['name']}: {rel(quelle)} ==")
        bild = Image.open(quelle).convert("RGB")
        original_groesse = quelle.stat().st_size
        retusche_info = None

        if b["typ"] == "foto":
            if not args.ohne_retusche:
                retuschiert = retuschiere(bild)
                retusche_info = pruefe_retusche(bild, retuschiert)
                if args.vergleich_ordner:
                    vo = Path(args.vergleich_ordner)
                    vo.mkdir(parents=True, exist_ok=True)
                    vergleichsbild(bild, retuschiert, vo / "retusche-vorher-nachher.png")
                if not retusche_info["nur_in_maske"]:
                    raise SystemExit("Retusche hat außerhalb der Maske etwas verändert. Abbruch.")
                bild = retuschiert
            drehung = Image.Transpose.ROTATE_270 if args.drehung == "uhrzeigersinn" else Image.Transpose.ROTATE_90
            bild = bild.transpose(drehung)  # verlustfreie 90-Grad-Drehung
            if bild.size != b["groesse"]:
                bild = bild.resize(b["groesse"], Image.LANCZOS)
        else:
            if bild.size != b["groesse"]:
                raise SystemExit(f"{b['quelle']}: unerwartete Größe {bild.size}")

        referenz = bild
        xmp = XMP_KI if b["typ"] == "ki" else None
        q, daten = hoechste_qualitaet(bild, args.limit, args.qmax, args.qmin, xmp)
        pfad = ziel / b["ziel"]
        pfad.write_bytes(daten)
        dekodiert = Image.open(io.BytesIO(daten)).convert("RGB")
        ergebnisse.append({
            "name": b["name"], "datei": rel(pfad), "pixel": dekodiert.size,
            "original": original_groesse, "neu": len(daten), "q": q,
            "psnr": psnr(referenz, dekodiert), "ki": b["typ"] == "ki",
            "retusche": retusche_info,
        })
        print(f"   geschrieben: {rel(pfad)}  {dekodiert.size[0]}x{dekodiert.size[1]}  q={q}  {len(daten)} Byte")

    # --- Kontrollen ---
    print("\n== Kontrolle der Originale ==")
    nachher = hashes_ordner(orig)
    unveraendert = vorher == nachher
    print("Originale und PDFs unverändert:", "JA" if unveraendert else "NEIN")
    for name, h in nachher.items():
        print(f"   {h[:16]}…  {name}")

    print("\n== Kontrolle der Ausgabedateien ==")
    alles_ok = unveraendert
    for e, b in zip(ergebnisse, BILDER):
        tags, xmp_len, fehler = pruefe_metadaten(PROJEKT / e["datei"] if not Path(e["datei"]).is_absolute() else e["datei"], e["ki"])
        w, h = e["pixel"]
        verhaeltnis = "4:3" if w * 3 == h * 4 else ("3:2" if w * 2 == h * 3 else f"{w}:{h}")
        grenze_ok = e["neu"] <= args.limit
        print(f"   {e['datei']}: {w}x{h} ({verhaeltnis}), {e['neu']} Byte, Grenze {'eingehalten' if grenze_ok else 'ÜBERSCHRITTEN'}, "
              f"Chunks {tags}, XMP {xmp_len} Byte, {'OK' if not fehler else 'FEHLER ' + str(fehler)}")
        alles_ok = alles_ok and grenze_ok and not fehler

    print("\n== Ergebnis je Bild ==")
    print("| Datei | Pixel | Original (Byte) | Neu (Byte) | Qualität | Einsparung | PSNR (dB) |")
    print("|---|---|---|---|---|---|---|")
    for e in ergebnisse:
        spar = (1 - e["neu"] / e["original"]) * 100
        print(f"| {Path(e['datei']).name} | {e['pixel'][0]}x{e['pixel'][1]} | {e['original']} | {e['neu']} | "
              f"{e['q']} | {spar:.1f} % | {e['psnr']:.1f} |")
        if e["retusche"]:
            r = e["retusche"]
            print(f"\nRetusche: geänderte Pixel liegen nur in der Maske: {r['nur_in_maske']}, Änderungsbereich {r['aenderungs_box']}")
            print(f"Körnung (mittlere Nachbardifferenz): Maske vorher {r['koernung_vorher']:.2f}, "
                  f"nachher {r['koernung_nachher']:.2f}, Nachbarfeld {r['koernung_nachbarfeld']:.2f}")
            print(f"Helligkeit (0-255): Maske nachher {r['helligkeit_nachher']:.1f}, Streifen über der Maske "
                  f"{r['helligkeit_ref_oben']:.1f}, unter der Maske {r['helligkeit_ref_unten']:.1f}")
    sys.exit(0 if alles_ok else 1)


if __name__ == "__main__":
    main()
