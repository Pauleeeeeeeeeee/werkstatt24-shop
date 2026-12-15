#!/usr/bin/env python3
"""Baut das Veröffentlichungspaket (öffentliche Fassung) von WERKSTATT24 für GitHub Pages.

Was das Skript tut:
- Kopiert NUR die Dateien aus der POSITIVLISTE aus website/ in einen neuen Zielordner. Unverändert,
  mit einer Ausnahme: Aus Startseite, Produktseiten und Warenkorb entfernt es genau die zwei
  Skriptzeilen mit data-nur-lokal (Rollenprüfung der Statistik mit konto-basis.js und
  statistik-konto.js, nur für die lokale Vollversion) und prüft das.
- Lässt Anmeldung, Registrierung, Kundenkonto, Admin-Bereich und die nur dafür nötigen Skripte weg.
- Erzeugt statt der Kontoseite eine Hinweisseite (konto.html) im gleichen Design.
- Prüft danach das ganze Paket: keine Formulare oder Eingabefelder, keine Konto-/Admin-Skripte,
  alle Verweise zeigen auf Dateien im Paket, jede Seite hat noindex und dieselbe CSP,
  jede Seite lädt einwilligung.js, statistik.js und chat.js stehen nur auf den Shopseiten, öffentliches JavaScript
  enthält keine Anmeldelogik, keine Auswertungsfunktionen der Statistik und kein Authorization/access_token.
  Kein Paketteil (HTML, CSS, JavaScript außer supabase-js) erwähnt das Statistik-Dashboard
  (admin-statistik, statistik-kacheln) oder ruft Datenbankfunktionen auf (.rpc().
- Bricht ab, solange Datenschutzhinweis oder Impressum noch Entwürfe sind
  (nur für lokale Testläufe abschaltbar mit --entwuerfe-erlauben).

Die Quelldateien in website/ werden nur gelesen, nie verändert. Ein vorhandener, nicht leerer
Zielordner wird nicht überschrieben. Nur Python-Standardbibliothek, keine Installation nötig.

Aufruf:  python3 -I scripts/oeffentliche-fassung-bauen.py website <zielordner> [--entwuerfe-erlauben]

Wichtig: Das Weglassen der Konto- und Admin-Seiten ist KEIN Ersatz für die Zugriffssicherheit
in der Datenbank (GRANT und RLS). Der Quellcode aller Seiten bleibt im öffentlichen Repository
einsehbar, und die Datenbank schützt sich selbst.
"""
import argparse
import re
import shutil
import sys
from html.parser import HTMLParser
from pathlib import Path, PurePosixPath

# Diese Dateien werden veröffentlicht (Pfade relativ zu website/). Neue Produkte, Bilder oder
# Seiten müssen hier bewusst ergänzt werden, sonst bricht der Bau ab.
POSITIVLISTE = [
    "index.html",
    "warenkorb.html",
    "produkt.html",  # Vorlagenseite für Produkte aus dem CMS (produkt.html?slug=…)
    "bildnachweis.html",
    "datenschutz.html",
    "impressum.html",
    "produkte/akkuschrauber-w24-compact-18v.html",
    "produkte/werkzeugkoffer-w24-basic-45-teilig.html",
    "produkte/schrauben-duebel-set-universal-w24-150-teilig.html",
    "css/style.css",
    "js/app.js",
    "js/einwilligung.js",
    "js/statistik.js",
    "js/chat.js",  # KI-Chat-Assistent, nur Shopseiten
    "js/produktdaten.js",
    "js/seitentexte.js",  # Start- und Service-Texte aus Supabase (CMS), nur index.html
    "js/produkt-vorlage.js",  # liest den slug auf produkt.html (CMS)
    "js/supabase-config.js",
    "js/vendor/supabase-js-2.120.0.js",
    "js/vendor/supabase-js-LIZENZ.txt",
    "js/vendor/supabase-js-DRITTLIZENZEN.txt",
    "js/vendor/README.md",
    "bilder/startseite.webp",
    "bilder/akkuschrauber-w24-compact-18v.webp",
    "bilder/werkzeugkoffer-w24-basic-45-teilig.webp",
    "bilder/schrauben-duebel-set-universal-w24-150-teilig.webp",
]

# Diese Dateien werden bewusst NICHT veröffentlicht.
AUSGESCHLOSSEN = [
    "anmelden.html",
    "registrieren.html",
    "konto.html",  # wird durch die Hinweisseite ersetzt
    "admin.html",
    "admin-produkt.html",
    "admin-kunden.html",
    "admin-bestellungen.html",
    "js/konto-basis.js",
    "js/konto.js",
    "js/admin.js",
    "js/statistik-konto.js",  # Rollenprüfung der Statistik, nur lokal (braucht die Anmeldung)
    "admin-statistik.html",   # Statistik-Dashboard (Aufgabe 4), nur lokal
    "admin-chat.html",        # Chat-Assistent: Kennzahlen und Kontaktanfragen, nur lokal
    "admin-inhalte.html",     # CMS: Start- und Service-Texte bearbeiten, nur lokal
    "admin-produkt-neu.html", # CMS: Produkt als Entwurf anlegen, nur lokal
    "fonts/README.txt",  # nur Projektnotiz, wird von keiner Seite geladen
]

# Shopseiten: laden statistik.js, lokal zusätzlich zwei Skriptzeilen mit data-nur-lokal
def ist_shopseite(d):
    return d in ("index.html", "warenkorb.html", "produkt.html") or d.startswith("produkte/")


NUR_LOKAL_SKRIPTE = ("konto-basis.js", "statistik-konto.js")
# Namen der Auswertungsfunktionen (nur Admin) und Anmeldedaten haben im öffentlichen JavaScript nichts zu suchen
VERBOTEN_IM_JS = r"statistik_kennzahlen|statistik_trichter|statistik_ereignisse_uebersicht|statistik_produkte|chat_kennzahlen|chat_fehler|Authorization|access_token"
# Statistik-Dashboard (nur lokal): weder Seite noch Logik noch Verweise im Paket (HTML, CSS, JavaScript außer vendor)
VERBOTEN_DASHBOARD = r"admin-statistik|statistik-kacheln|statistik_kennzahlen|statistik_trichter|statistik_ereignisse_uebersicht|statistik_produkte|admin-chat|chat-kacheln|chat_kennzahlen|chat_fehler|admin-inhalte|inhalte-formulare|admin-produkt-neu|neu-formular|\.rpc\("

ENTWURFS_MERKMALE = ["Entwurf, nicht veröffentlichungsreif", "[OFFEN]", "[ZU PRÜFEN]"]
VERBOTENE_TAGS = {"form", "input", "textarea", "select"}

HINWEIS_MAIN = """<main id="hauptinhalt">
  <div class="produkt-seite">
    <div class="inhalt">

      <nav class="brotkrumen" aria-label="Brotkrumen">
        <ol>
          <li><a href="index.html">Startseite</a></li>
          <li aria-current="page">Konto</li>
        </ol>
      </nav>

      <h1>Konto</h1>
      <div class="korb-box" role="note">
        <h2>Kundenkonto und Verwaltungsbereich gibt es nur in der Lernversion</h2>
        <p>Kundenkonto und Verwaltungsbereich sind Bestandteil der lokal funktionsfähigen Lernversion von WERKSTATT24. In dieser öffentlichen Fassung gibt es deshalb keine Anmeldung, keine Registrierung und keinen Admin-Bereich.</p>
        <p>Hier wirst du nicht nach einem Passwort oder nach persönlichen Daten gefragt.</p>
      </div>

      <div class="rechtstext">
        <h2>Was du hier ausprobieren kannst</h2>
        <ul>
          <li>Die <a href="index.html#produkte">Produktübersicht</a> mit aktuellen Preisen und Beständen ansehen.</li>
          <li>Die Detailseiten der Produkte öffnen.</li>
          <li>Produkte in den <a href="warenkorb.html">Warenkorb</a> legen. Der Warenkorb wird nur in deinem Browser gespeichert. Die Demo-Bestellung bestellt nichts.</li>
        </ul>
      </div>

      <p><a class="button" href="index.html#produkte">Zur Produktübersicht</a></p>

    </div>
  </div>
</main>"""


def fehler(text):
    sys.exit("FEHLER: " + text)


def ohne_nur_lokal(d, text):
    """Entfernt aus einer Shopseite genau die zwei Zeilen mit data-nur-lokal und prüft sie."""
    zeilen = text.splitlines(keepends=True)
    lokal = [z for z in zeilen if "data-nur-lokal" in z]
    praefix = "../" if d.startswith("produkte/") else ""
    erwartet = [f'<script src="{praefix}js/{name}" defer data-nur-lokal></script>' for name in NUR_LOKAL_SKRIPTE]
    if [z.strip() for z in lokal] != erwartet:
        fehler(f"{d}: erwartet genau diese 2 Zeilen mit data-nur-lokal: {erwartet}, gefunden {len(lokal)}")
    rest = "".join(z for z in zeilen if "data-nur-lokal" not in z)
    if len(rest.splitlines()) != len(zeilen) - 2:
        fehler(f"{d}: Entfernen der data-nur-lokal-Zeilen fehlgeschlagen")
    return rest


def hinweisseite(vorlage):
    """Kontoseite für die öffentliche Fassung aus Kopf und Fuß von bildnachweis.html."""
    kopf, rest = vorlage.split('<main id="hauptinhalt">', 1)
    _, fuss = rest.split("</main>", 1)
    ersatz = [
        (kopf, "<title>Bildnachweis – WERKSTATT24</title>", "<title>Konto – WERKSTATT24</title>"),
        (kopf, '<a class="konto-link" href="konto.html">Konto</a>',
         '<a class="konto-link" href="konto.html" aria-current="page">Konto</a>'),
        (fuss, '<a href="bildnachweis.html" aria-current="page">Bildnachweis</a>',
         '<a href="bildnachweis.html">Bildnachweis</a>'),
    ]
    for teil, alt, _ in ersatz:
        if teil.count(alt) != 1:
            fehler(f"Vorlage bildnachweis.html hat sich verändert, Baustein nicht gefunden: {alt}")
    kopf = kopf.replace(ersatz[0][1], ersatz[0][2]).replace(ersatz[1][1], ersatz[1][2])
    fuss = fuss.replace(ersatz[2][1], ersatz[2][2])
    skripte = re.findall(r"<script[^>]*>", kopf)
    if skripte != ['<script src="js/einwilligung.js" defer>', '<script src="js/app.js" defer>']:
        fehler("Vorlage lädt andere Skripte als einwilligung.js und app.js.")
    return kopf + HINWEIS_MAIN + fuss


class Leser(HTMLParser):
    def __init__(self):
        super().__init__()
        self.verweise, self.ids, self.tags, self.meta = [], set(), set(), []

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        self.tags.add(tag)
        if "id" in a:
            self.ids.add(a["id"])
        if tag == "meta":
            self.meta.append(a)
        for k in ("href", "src", "action", "srcset"):
            if a.get(k):
                self.verweise.append((tag, k, a[k]))


def pruefe_paket(ziel, erwartet=None, voll=False):
    """Prüft das Paket. voll=True (Vollversion): alle Dateien aus website/ unverändert, deshalb
    entfallen die Prüfungen auf Formulare, Passwortfelder, Konto-/Admin-Skripte und Dashboard.
    Weiter geprüft werden: Dateiliste, noindex, gleiche CSP, einwilligung.js, statistik.js nur auf
    Shopseiten, keine externen Ressourcen, keine absoluten Pfade, alle Verweise und Sprungziele."""
    dateien = {p.relative_to(ziel).as_posix() for p in ziel.rglob("*") if p.is_file()}
    erwartet = set(POSITIVLISTE) if erwartet is None else set(erwartet)
    if dateien != erwartet:
        fehler(f"Paketinhalt weicht ab: zu viel {sorted(dateien - erwartet)}, fehlt {sorted(erwartet - dateien)}")
    csp_werte, seiten = set(), {}
    for d in sorted(x for x in dateien if x.endswith(".html")):
        text = (ziel / d).read_text(encoding="utf-8")
        leser = Leser()
        leser.feed(text)
        seiten[d] = leser
        verboten = leser.tags & VERBOTENE_TAGS
        if verboten and not voll:
            fehler(f"{d}: enthält Formular-/Eingabeelemente {sorted(verboten)}")
        if not voll and re.search(r"type=\"password\"|autocomplete=\"(current|new)-password\"|data-anmelde-link", text):
            fehler(f"{d}: enthält Passwortfeld oder Anmeldelink")
        if not any(m.get("name") == "robots" and m.get("content") == "noindex" for m in leser.meta):
            fehler(f"{d}: noindex fehlt")
        skripte = [v for tag, k, v in leser.verweise if tag == "script" and k == "src"]
        praefix = "../" if d.startswith("produkte/") else ""
        if skripte.count(praefix + "js/einwilligung.js") != 1:
            fehler(f"{d}: lädt einwilligung.js nicht (genau einmal)")
        if (praefix + "js/statistik.js" in skripte) != ist_shopseite(d):
            fehler(f"{d}: statistik.js gehört nur auf Startseite, Produktseiten und Warenkorb")
        if skripte.count(praefix + "js/chat.js") != (1 if ist_shopseite(d) else 0):
            fehler(f"{d}: chat.js gehört genau einmal auf Startseite, Produktseiten und Warenkorb, sonst nirgends")
        if skripte.count(praefix + "js/seitentexte.js") != (1 if d == "index.html" else 0):
            fehler(f"{d}: seitentexte.js gehört genau einmal auf index.html, sonst nirgends")
        if skripte.count(praefix + "js/produkt-vorlage.js") != (1 if d == "produkt.html" else 0):
            fehler(f"{d}: produkt-vorlage.js gehört genau einmal auf produkt.html, sonst nirgends")
        if not voll and ("data-nur-lokal" in text or any(n in text for n in NUR_LOKAL_SKRIPTE)):
            fehler(f"{d}: Verweis auf nur lokale Skripte übrig (data-nur-lokal, konto-basis.js, statistik-konto.js)")
        csp = [m.get("content") for m in leser.meta if m.get("http-equiv") == "Content-Security-Policy"]
        if len(csp) != 1:
            fehler(f"{d}: CSP fehlt oder doppelt")
        csp_werte.add(csp[0])
    if len(csp_werte) != 1:
        fehler("Die CSP ist nicht auf allen Seiten gleich.")
    verboten_pfade = set() if voll else set(AUSGESCHLOSSEN) - {"konto.html"}
    for d, leser in seiten.items():
        for tag, k, v in leser.verweise:
            if re.match(r"^(https?:|mailto:)", v):
                if tag != "a":
                    fehler(f"{d}: externe Ressource {v}")
                continue
            if v.startswith("/"):
                fehler(f"{d}: absoluter Pfad {v}")
            if v.startswith("#"):
                if len(v) > 1 and v[1:] not in leser.ids:
                    fehler(f"{d}: Sprungziel {v} fehlt")
                continue
            pfad, _, anker = v.partition("#")
            pfad = pfad.split("?")[0]
            teile = []
            for t in (PurePosixPath(d).parent / pfad).as_posix().split("/"):
                if t == "..":
                    if not teile:
                        fehler(f"{d}: Verweis verlässt das Paket: {v}")
                    teile.pop()
                elif t not in ("", "."):
                    teile.append(t)
            zielpfad = "/".join(teile)
            if zielpfad in verboten_pfade:
                fehler(f"{d}: verweist auf ausgeschlossene Datei {zielpfad}")
            if zielpfad not in dateien:
                fehler(f"{d}: Ziel fehlt im Paket: {v}")
            if anker and zielpfad in seiten and anker not in seiten[zielpfad].ids:
                fehler(f"{d}: Sprungziel #{anker} fehlt in {zielpfad}")
    if voll:
        return len(dateien), len(seiten)
    for d in (x for x in dateien if x.endswith((".html", ".css", ".js")) and "vendor/" not in x):
        text = (ziel / d).read_text(encoding="utf-8", errors="replace")
        if re.search(VERBOTEN_DASHBOARD, text):
            fehler(f"{d}: enthält Verweis oder Logik des Statistik-Dashboards (admin-statistik, Auswertungsfunktion oder .rpc)")
    for d in (x for x in dateien if x.endswith(".js")):
        text = (ziel / d).read_text(encoding="utf-8", errors="replace")
        if "vendor/" not in d and re.search(r"konto-basis|W24Konto|signInWithPassword|signUp", text):
            fehler(f"{d}: enthält Anmeldelogik")
        if "vendor/" not in d and re.search(VERBOTEN_IM_JS, text):
            fehler(f"{d}: enthält Auswertungsfunktion der Statistik oder Anmeldedaten (Authorization/access_token)")
    return len(dateien), len(seiten)


def main():
    ap = argparse.ArgumentParser(description="Baut die öffentliche Fassung (nur Positivliste).")
    ap.add_argument("quelle", help="Ordner website/")
    ap.add_argument("ziel", help="neuer, leerer Zielordner")
    ap.add_argument("--entwuerfe-erlauben", action="store_true",
                    help="NUR für lokale Testläufe: Entwürfe von Datenschutz/Impressum zulassen")
    ap.add_argument("--vollversion", action="store_true",
                    help="Alle Dateien aus website/ unverändert übernehmen, einschließlich Anmeldung, "
                         "Registrierung, Kundenkonto und Admin-Bereich (exakt wie die lokale Lernversion)")
    args = ap.parse_args()
    quelle, ziel = Path(args.quelle).resolve(), Path(args.ziel).resolve()

    if not (quelle / "index.html").is_file():
        fehler(f"{quelle} ist nicht der Ordner website/.")
    if ziel == quelle or quelle in ziel.parents:
        fehler("Der Zielordner darf nicht in website/ liegen.")
    if ziel.exists() and any(ziel.iterdir()):
        fehler(f"Zielordner {ziel} ist nicht leer, nichts überschrieben.")

    vorhanden = {p.relative_to(quelle).as_posix() for p in quelle.rglob("*") if p.is_file()}
    unbekannt = vorhanden - set(POSITIVLISTE) - set(AUSGESCHLOSSEN)
    if unbekannt:
        fehler(f"Neue Dateien ohne Entscheidung (Positivliste oder Ausschluss ergänzen): {sorted(unbekannt)}")
    fehlend = set(POSITIVLISTE) - vorhanden
    if fehlend:
        fehler(f"Dateien der Positivliste fehlen: {sorted(fehlend)}")

    entwuerfe = [d for d in ("datenschutz.html", "impressum.html")
                 if any(m in (quelle / d).read_text(encoding="utf-8") for m in ENTWURFS_MERKMALE)]
    if entwuerfe and not args.entwuerfe_erlauben:
        fehler(f"Veröffentlichung gesperrt: {', '.join(entwuerfe)} sind noch Entwürfe "
               "(Angaben ergänzen, rechtlich prüfen, Entwurfskennzeichnung entfernen).")

    if args.vollversion:
        # Vollversion: jede Datei aus website/ unverändert (Byte für Byte), nichts weggelassen.
        for d in sorted(vorhanden):
            (ziel / d).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(quelle / d, ziel / d)
        for d in sorted(vorhanden):
            if (ziel / d).read_bytes() != (quelle / d).read_bytes():
                fehler(f"{d}: Kopie weicht vom Original ab")
        anzahl, seiten = pruefe_paket(ziel, erwartet=vorhanden, voll=True)
        print(f"Vollversion gebaut: {ziel}")
        print(f"{anzahl} Dateien, davon {seiten} Seiten, alle unverändert aus website/ "
              "(mit Anmeldung, Konto und Admin-Bereich).")
        if entwuerfe:
            print(f"Hinweis: {', '.join(entwuerfe)} sind als Entwurf gekennzeichnet.")
        return

    for d in POSITIVLISTE:
        (ziel / d).parent.mkdir(parents=True, exist_ok=True)
        if d.endswith(".html") and ist_shopseite(d):
            text = (quelle / d).read_text(encoding="utf-8")
            (ziel / d).write_text(ohne_nur_lokal(d, text), encoding="utf-8")
        else:
            shutil.copyfile(quelle / d, ziel / d)
    vorlage = (quelle / "bildnachweis.html").read_text(encoding="utf-8")
    (ziel / "konto.html").write_text(hinweisseite(vorlage), encoding="utf-8")
    POSITIVLISTE.append("konto.html")

    anzahl, seiten = pruefe_paket(ziel)
    print(f"Paket gebaut: {ziel}")
    print(f"{anzahl} Dateien, davon {seiten} Seiten. Ausgeschlossen: {len(AUSGESCHLOSSEN)} Dateien.")
    if entwuerfe:
        print(f"ACHTUNG Testlauf: {', '.join(entwuerfe)} sind Entwürfe. Nicht veröffentlichen.")


if __name__ == "__main__":
    main()
