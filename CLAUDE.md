# CLAUDE.md – Projekt WERKSTATT24

## Rolle und Ziel
- WERKSTATT24 ist ein **fiktiver Demo-Shop** für Heimwerkerbedarf, Werkzeuge und Zubehör. Er ist Teil einer KI-Weiterbildung.
- Alle Unternehmens- und Produktdaten sind erfunden.
- Ich soll jede Lösung selbst verstehen und präsentieren können. Unterstütze und erkläre, statt Lösungen ohne Verständnis zu liefern.

## Zielgruppe und Positionierung
- Private Heimwerker: Einsteiger, Gelegenheits-Heimwerker und kreative Selbermacher.
- Leitsatz: „Alles, was du für dein Projekt brauchst – easy erklärt, easy gemacht."

## Startprodukte und Preise (fiktiv)
- Akkuschrauber W24 Compact 18V – 79,90 €
- Werkzeugkoffer W24 Basic, 45-teilig – 49,90 €
- Schrauben und Dübel-Set Universal W24, 150-teilig – 14,90 €
- Geplant sind 10–12 Produkte. Bundles sind vorerst nicht vorgesehen.
- Änderungen an Produkten und Preisen nur nach meiner Freigabe.

## Arbeitsweise
- Antworte auf Deutsch, verständlich und Schritt für Schritt. Ich bin kein Programmierer.
- Erkläre kurz, was du tust und warum.
- Bei Fehlern: erst die Ursache einfach erklären, dann die Lösung.
- Arbeite in kleinen Schritten und frage nach, wenn eine Entscheidung offen ist.
- Erfinde keine Produktdetails. Kennzeichne Annahmen als Annahmen.

## Gestaltung
- Modern und übersichtlich, viel Weißraum, gute Lesbarkeit, ausreichende Kontraste (auch bei Buttons und Links).
- Produktschema: 1. Produktname und Preis / 2. Ein Satz: Wofür ist es gut? / 3. Das ist dabei / 4. Dafür eignet es sich (2–3 Beispiele) / 5. Gut zu wissen.
- Einheitliches Namensschema für Produkte (Marke W24).

## Pflichtangaben
- Der Demo-Hinweis muss gut sichtbar bleiben (Demo-Streifen oben, Hinweise im Fußbereich).
- Lernprojekt-Hinweis auf allen Seiten, im Demo-Streifen (zweite Zeile, `.demo-zusatz`) und in der Fußzeile: „WERKSTATT24 ist ein fiktiver Demo-Shop im Rahmen einer KI-Weiterbildung. Es finden keine echten Verkäufe statt.“ Dazu die Bitte, keine echten persönlichen Daten einzugeben.
- Nur erfundene Testdaten verwenden.
- Keine echten Bestellungen, keine Zahlungsabwicklung. Preise sind fiktiv.
- Keine geschützten Marken oder Logos realer Unternehmen.

## Tonalität
- Freundlich, klar, lösungsorientiert, wie ein hilfsbereiter Nachbar mit Werkstatt-Erfahrung.
- Einfache Sprache, kurze Sätze, Ansprache mit „du".
- Ermutigend, aber ohne Übertreibung und ohne erfundene Leistungsdaten.

## Sicherheit
- API-Schlüssel, Passwörter und Zugangsdaten gehören nie in den Code oder auf GitHub, sondern in `.env`-Dateien, die in `.gitignore` stehen. Weise aktiv darauf hin.

## Git
- Erinnere mich regelmäßig daran, Arbeitsstände mit Git zu sichern.
- **Commit und Push nur, wenn ich ausdrücklich darum bitte.** Nie von dir aus.
- **Vor jedem Commit** prüfst du alle Dateien, die gesichert werden sollen (`git status`, `git diff`), auf Passwörter, API-Schlüssel, Tokens und echte persönliche Daten. Du sagst mir das Ergebnis, bevor du committest. Bei einem Fund: nichts committen, mich informieren.
- Vor jedem Git-Befehl sagst du mir kurz, was er tut und was ich selbst tun muss.
- `.gitignore` schützt geheime Dateien (`.env` usw.). Sie darf nicht abgeschwächt werden. Niemals `git add -f` für ignorierte Dateien verwenden.
- Beispiele in Commits und Dateien nur mit erfundenen Testdaten.

## Projektstruktur und Regeln für die Website
- `website/index.html` = Inhalt und Struktur
- `website/css/style.css` = Gestaltung (Farbvariablen, Layout, Media Queries)
- `website/produkte/` = eine Detailseite pro Produkt (siehe Abschnitt „Mehrseitige Website“)
- `website/warenkorb.html` = Warenkorbseite (siehe Abschnitt „Warenkorb“)
- `website/bildnachweis.html` = öffentliche Bildnachweisseite (siehe Abschnitt „Bilder“)
- `website/datenschutz.html`, `website/impressum.html` = **Entwürfe** von Datenschutzerklärung und Impressum (noch nicht veröffentlichungsreif, `noindex`, fehlende Angaben als [OFFEN] bzw. [ZU PRÜFEN] markiert)
- `.github/workflows/pages.yml` = GitHub-Actions-Workflow, veröffentlicht die öffentliche Fassung auf GitHub Pages, startet nur von Hand (siehe „Veröffentlichung auf GitHub Pages“)
- `scripts/oeffentliche-fassung-bauen.py` = baut und prüft die öffentliche Fassung aus `website/` (Positivliste, ohne Konto- und Admin-Seiten, Hinweisseite statt `konto.html`)
- `website/bilder/` = optimierte Bilder der Website (WebP)
- `website/anmelden.html`, `website/registrieren.html`, `website/konto.html` = Anmeldung, Registrierung, Kundenkonto (siehe „Konto und Admin-Bereich“)
- `website/admin.html`, `website/admin-produkt.html`, `website/admin-kunden.html`, `website/admin-bestellungen.html`, `website/admin-statistik.html`, `website/admin-chat.html` = Admin-Bereich (Produkte, ein Produkt bearbeiten, Kunden, Bestellungen, Statistik-Dashboard, Chat-Assistent mit Kennzahlen und Kontaktanfragen)
- `website/js/konto-basis.js` = gemeinsame Grundlage für Konto- und Admin-Seiten (Auth-Client, Sitzungsprüfung, Sperre, Formular- und Fehlerhilfen)
- `website/js/konto.js` = Anmeldung, Registrierung, Kundenkonto
- `website/js/admin.js` = Admin-Bereich
- `website/js/app.js` = Verhalten (mobiles Menü und Warenkorb, meldet Warenkorb-Ereignisse an die Statistik)
- `website/js/einwilligung.js` = Einwilligung zur Statistik: Banner und „Datenschutz-Einstellungen“ (alle Seiten)
- `website/js/statistik.js` = Statistik-Erfassung der sechs Ereignisse, nur nach Einwilligung (Startseite, Produktseiten, Warenkorb)
- `website/js/statistik-konto.js` = Rollenprüfung der Statistik (Besucher, Kunde, Admin), nur lokale Vollversion (`data-nur-lokal`)
- `website/js/produktdaten.js` = lädt die Produktdaten aus Supabase und zeigt sie an (siehe „Supabase-Anbindung der Website“)
- `website/js/chat.js` = Chatfenster des KI-Chat-Assistenten, nur Shopseiten (siehe „KI-Chat-Assistent (Regeln)“)
- `chatbot-regeln.md` = Systemanweisung des Chat-Assistenten (sechs Bausteine), Quelle für die Konstante `SYSTEMANWEISUNG` in `supabase/functions/chat/index.ts`
- `supabase/functions/chat/` = Supabase Edge Function `chat` (nur `index.ts`, mit eingebauter Systemanweisung), Bereitstellung nur durch mich im Dashboard
- `tests/chatbot-testfragen.md` = Testfragen mit erwarteter Antwort, `tests/anleitung-chatbot.md` = Einrichtung und Tests des Chats durch mich
- `supabase/chat.sql` = Tabellen `kontaktanfragen` und `chat_protokoll`, Trigger, Rechte, RLS, Auswertungsfunktionen `chat_kennzahlen` und `chat_fehler`, mit Selbstprüfung (ausgeführt am 10.12.2026; Erweiterung um Gesprächs-ID und Antwortzeit ausgeführt am 14.12.2026)
- `supabase/chat-loeschjob.sql` = Cron-Job `chat-aufraeumen` (stündlich in Minute 47, löscht Kontaktanfragen und Protokollzeilen älter als 30 Tage; ausgeführt am 10.12.2026)
- `supabase/tests/chat-test.sql` = Test von Rechten, Prüfregeln und Kennzahlen des Chats, endet mit `rollback`
- `website/js/supabase-config.js` = öffentliche Project URL und Publishable Key (sonst nichts)
- `website/js/vendor/` = supabase-js als lokale Datei mit fester Version (`supabase-js-<version>.js`), Lizenz (`supabase-js-LIZENZ.txt`), Lizenzen der mitgebündelten Pakete (`supabase-js-DRITTLIZENZEN.txt`) und Nachweis (`README.md`: Version, Quelle, Prüfsumme, Lizenzen)
- `tests/funktionstests.md` = Funktionstests der Website (Datenbankanbindung, Warenkorb, Verbindungsfehler, Konto und Admin) mit Protokoll
- `tests/anleitung-konto-admin.md` = Schritt-für-Schritt-Anleitung für meine praktischen Tests mit echten Testkonten (Browser und Supabase-Dashboard)
- `tests/anleitung-statistik.md` = Schritt-für-Schritt-Anleitung für meine Statistik-Tests mit echten Testkonten (Kunde, Admin) und für das Entfernen der Testdaten
- `website/fonts/` = lokale Schriften mit Lizenzen (aktuell nur eine README, es werden Systemschriften genutzt)
- `bildliste.md` = interne Bilddokumentation (Herkunft, Lizenz, Bearbeitung, Prüfung). Sie liegt ausschließlich lokal, steht in der `.gitignore` und wird nicht im öffentlichen Repository veröffentlicht.
- `bilder-original/` = Originale und Lizenznachweise, nur lokal, nicht in Git
- `scripts/bilder-optimieren.py` = Skript zur Bildoptimierung
- `datenmodell.md` = Datenmodell (Tabellen, ER-Diagramm, Beispieldaten), siehe Abschnitt „Datenmodell (Regeln)“
- `supabase/schema.sql` = Tabellen, Trigger, Rechte und Zugriffsregeln (RLS) für Supabase, siehe Abschnitt „Supabase (Regeln)“
- `supabase/seed.sql` = Startdaten: die Produkte mit Texten und technischen Daten (keine Konten, keine Bestellungen)
- `supabase/statistik.sql` = Statistik: Tabelle `statistik_ereignisse`, Trigger, Rechte, RLS, Auswertungsfunktionen, mit Selbstprüfung (ausgeführt am 06.12.2026)
- `supabase/statistik-loeschjob.sql` = Cron-Job `statistik-aufraeumen` (stündlich, löscht Ereignisse älter als 29 Tage; ausgeführt am 06.12.2026)
- `supabase/tests/statistik-test.sql` = Test der Statistik (Rechte, Prüfregeln, Kennzahlen, Mengenbremsen, Löschung), endet mit `rollback`
- `supabase/tests/rls-test.sql` = Test der Zugriffsregeln. Am Ende werden alle Testdaten und Datenänderungen zurückgenommen (`rollback`), verbrauchte Sequenznummern (ids) hingegen nicht.
- `supabase/pruefung/` = rein lesende Prüfabfragen und Korrekturvorschläge (zum Beispiel zu Security-Advisor-Warnungen). Ausführen nur durch mich und erst nach Freigabe. Dazu `statistik-testdaten-entfernen.sql` (erst Vorschau, dann Löschen nur der notierten Test-Sitzungs-IDs, danach Kontrolle; am 06.12.2026 ausgeführt, Löschsperre wieder gesetzt).
- `TODO.md` = Ideen für spätere Verbesserungen (nichts davon ohne meine Freigabe umsetzen)
- `implementierungsplan.md` = freigegebener Plan für Webanalyse, Einwilligung und Statistik-Dashboard (Tag 49/50), siehe „Statistik und Einwilligung (Regeln)“
- `_sicherung/` = Sicherungskopie des Stands vor dem Umbau
- Es werden keine externen Ressourcen geladen (keine Google Fonts, CDNs, externe Skripte, Bilder oder Icons von fremden Servern). Bilder liegen lokal in `website/bilder/`. Verlinkungen auf fremde Seiten (zum Beispiel Quellen- und Lizenzlinks im Bildnachweis) sind erlaubt, laden aber nichts nach. **Einzige Ausnahme:** die Datenverbindung (`fetch`) zur eigenen Supabase-Instanz, abgesichert durch die Content-Security-Policy (siehe „Supabase-Anbindung der Website“).
- SVG bleibt für geeignete Icons und Grafiken erlaubt (Inline-SVG im HTML). Produktbilder sind keine SVG-Illustrationen mehr, sondern Fotos (siehe „Bilder“).
- **Barrierefreiheit von Grafiken und Bildern (vier Fälle):**
  - Rein dekorative SVG-Grafiken: `aria-hidden="true"`.
  - Rein dekorative `<img>`-Elemente: leeres Alternativattribut `alt=""` (das Attribut muss vorhanden sein).
  - Inhaltlich relevante Bilder (`<img>`): aussagekräftiger Alternativtext.
  - Inhaltlich relevante SVG-Grafiken: geeignete zugängliche Beschreibung, zum Beispiel `role="img"` mit `aria-label` oder ein `<title>`.
- Bei 320 px Breite darf kein seitliches Scrollen entstehen.
- Tippflächen sind mindestens 24 × 24 CSS-Pixel groß.
- Ohne JavaScript bleibt die Navigation immer sichtbar.
- Keine zusätzlichen Shop-Funktionen ohne meine Freigabe.

## Mehrseitige Website (Regeln)
- Jedes Produkt hat genau eine Detailseite in `website/produkte/`.
- Dateinamen nur mit Kleinbuchstaben und Bindestrichen, Umlaute und ß ausgeschrieben (ü → ue), z. B. `akkuschrauber-w24-compact-18v.html`.
- Relative Pfade: Startseite nutzt `css/style.css`, `js/…` und `produkte/<datei>.html`. Produktseiten nutzen `../css/style.css`, `../js/…` und `../index.html`. Keine absoluten Pfade, keine externen Ressourcen.
- Kopfzeile, Navigation, Demo-Streifen und Fußzeile sind auf allen Seiten gleich. Wird eine davon geändert, werden alle Seiten angepasst. Navigationslinks zeigen immer auf `index.html#…` (bzw. `../index.html#…`). Die Fußzeile enthält auf jeder Seite die Links „Impressum (Entwurf)“ (`impressum.html`), „Datenschutzerklärung (Entwurf)“ (`datenschutz.html`) und „Bildnachweis“ (`bildnachweis.html`), auf Produktseiten jeweils mit `../`. Auf der jeweiligen Seite selbst trägt der Link `aria-current="page"`. Die Kopfzeile enthält auf jeder Seite vor „Warenkorb (n)“ den Link „Konto“ (`konto.html` bzw. `../konto.html`, Klasse `konto-link`), auf `konto.html` mit `aria-current="page"`. Er steht fest im HTML, damit Shopseiten kein Konto-Skript laden müssen. Nach „Bildnachweis“ steht in der Fußzeile jeder Seite `<li><button type="button" class="fuss-knopf" data-einwilligung-oeffnen hidden>Datenschutz-Einstellungen</button></li>`. `einwilligung.js` blendet ihn ein.
- Alle Seiten verwenden dieselbe `style.css` und `app.js`. Neue Stile werden nur ergänzt, bestehende nicht ohne Grund geändert.
- **Supabase ist die führende Quelle für Produktdaten** (Name, Preis, Kurzbeschreibung, Beschreibung, Lieferumfang, Einsatz, Hinweise, technische Daten, Bestand, Aktiv-Status). Das HTML enthält nur das Gerüst, das Bild mit Alternativtext, feste Überschriften und den Produktnamen als Startwert (in `<title>`, Brotkrumen und `h1`/`h3`, damit ohne JavaScript keine leeren Überschriften entstehen). Texte und Preise stehen nicht mehr im HTML. Einzelheiten: „Supabase-Anbindung der Website“.
- Bild und Alternativtext stehen im HTML (nicht in der Datenbank). Produktnamen und Preise kommen auf Startseite und Detailseite aus derselben Datenbankzeile und stimmen dadurch überein. Änderungen an Produktdaten nur nach meiner Freigabe.
- Jedes Produktbild (Startseite und Detailseite) ist ein `<img>` mit aussagekräftigem Alternativtext (`alt`). Details stehen im Abschnitt „Bilder (Regeln)“.
- Preise haben immer den Hinweis „inkl. MwSt., zzgl. Versand“.
- Versand, Lieferzeit und Rückgabe sind fiktiv und auf allen Produktseiten gleich: Versand pauschal 4,90 €, ab 50,00 € Warenwert kostenlos; Lieferzeit 2–4 Werktage; Rückgabe innerhalb von 14 Tagen ab Erhalt.
- Alle Produktdetailseiten enthalten dieselbe Breadcrumb-Navigation (`<nav class="brotkrumen" aria-label="Brotkrumen">` mit `<ol>`), direkt unter der Kopfzeile und über den Produktinformationen: Startseite (`../index.html`) › Produkte (`../index.html#produkte`) › aktueller Produktname. Der aktuelle Name ist kein Link, sondern `aria-current="page"`. Bei neuen Produktseiten wird sie mit angelegt. Es gibt nur eine Breadcrumb pro Seite.
- Jede Produktseite hat Rücklinks zur Produktübersicht (`../index.html#produkte`).
- Neue Produkte: Datensatz in Supabase (Produkt, Infos, technische Daten; nach meiner Freigabe, SQL bzw. Dashboard nur durch mich), Karte auf der Startseite mit `data-produkt="<slug>"` (mit „Zum Produkt“ und „In den Warenkorb“), neue Detailseite nach dem Muster der bestehenden Seiten (`data-produkt="<slug>"` an `.produkt-seite`) und diese Regeln. Dazu gehören ein Produktbild nach den Bildregeln sowie die Aktualisierung von `bildliste.md` und `bildnachweis.html`. Ein Produkt ohne Karte bzw. Detailseite im HTML wird nicht angezeigt. Detailseite und Bild kommen außerdem in die Positivliste von `scripts/oeffentliche-fassung-bauen.py`.
- Jede Seite hat `<meta name="robots" content="noindex">` direkt nach dem Viewport-Meta (Lernprojekt). Neue Seiten bekommen es mit.

## Warenkorb (Regeln)
- Der Warenkorb ist eine Demo: keine echten Bestellungen, keine Zahlung, keine persönlichen Daten, keine Eingabefelder dafür. (Die Konto-Formulare sind davon getrennt und haben eigene Regeln, siehe „Konto und Admin-Bereich“.) Der Warenkorb ist an kein Konto gebunden und bleibt beim An- und Abmelden unverändert.
- Die Logik steht in `website/js/app.js`, die Seite in `website/warenkorb.html`, die Gestaltung in `style.css`. Keine externen Bibliotheken.
- Es gibt keine eigene Produktliste. Jeder „In den Warenkorb“-Button hat `data-produkt-id` (= slug = Dateiname des Produkts ohne `.html`) und steht im HTML mit `disabled`. Erst nach erfolgreichem Laden aus Supabase gibt `produktdaten.js` ihn frei (nicht bei Bestand 0). Name, Preis und Bestand nimmt `app.js` aus den geladenen Datenbankdaten, nie aus dem HTML-Text. Neben dem Button steht ein `div.korb-meldung` mit `role="status"` für die Bestätigung.
- **Menge:** höchstens der Bestand, aber nie mehr als 10 Stück pro Produkt.
- **Prüfung auf der Warenkorbseite:** beim Öffnen (und wenn der Warenkorb in einem anderen Tab geändert wurde) werden Preise, Namen, Aktiv-Status und Bestand aus Supabase geprüft. Neue Preise und Namen werden übernommen, zu hohe Mengen auf den Bestand gesenkt, inaktive, gelöschte und nicht mehr vorrätige Produkte (Bestand 0) entfernt. Jede Änderung wird sichtbar aufgelistet und per `role="status"` angesagt.
- **Preisänderungen gehen nicht verloren:** „In den Warenkorb“ ändert bei einem vorhandenen Artikel nur die Menge (nie Name oder Preis) und nennt eine Preisänderung direkt in der Bestätigung. Die Warenkorbseite vergleicht auch mit dem zuletzt angezeigten Preis. Eine Warenkorbseite im Hintergrund (Tab nicht sichtbar) prüft und speichert erst, wenn sie wieder angezeigt wird.
- **Entfernt wird nur nach einer gültigen Antwort.** Bei Verbindungsfehler, Zeitlimit oder unvollständiger bzw. ungültiger Antwort wird nichts entfernt oder geändert. Dann: Hinweis „nicht geprüft“, „Plus“ und „Demo-Bestellung absenden“ gesperrt, „Minus“ und „Entfernen“ funktionieren.
- **Direkt vor dem Absenden** der Demo-Bestellung wird erneut geprüft. Schlägt die Prüfung fehl, bleibt das Absenden gesperrt. Hat sich etwas geändert, wird nicht abgesendet: Die Änderungen werden gezeigt, und man sendet danach erneut ab.
- LocalStorage: ein Schlüssel `werkstatt24-warenkorb`, Wert = JSON-Liste `[{id, name, preisCent, menge}]`. Geschrieben wird erst beim ersten Hinzufügen, beim reinen Seitenaufruf nie. Ist der Warenkorb leer, wird der Eintrag gelöscht (`removeItem`).
- Gelesene Daten werden geprüft (ganze Zahlen, Menge 1–10). Ausgabe nur mit `textContent`, nie mit `innerHTML`. Zugriffe auf LocalStorage immer mit `try/catch`.
- Rechnen nur in ganzen Cent, Anzeige im deutschen Euroformat (`Intl.NumberFormat("de-DE")`).
- Menge 1–10, Änderung über Plus-/Minus-Schaltflächen mit verständlichen Beschriftungen für Screenreader. Entfernen einzeln möglich.
- Versand: 4,90 € pauschal, ab 50,00 € Zwischensumme kostenlos. Die Gesamtsumme zeigt eindeutig, dass Mehrwertsteuer und Versandkosten enthalten sind.
- Der Zähler „Warenkorb (n)“ in der Kopfzeile zeigt die Gesamtzahl aller Artikel und wird auf jeder Seite von `app.js` gesetzt. Der Link zeigt auf `warenkorb.html` bzw. `../warenkorb.html`.
- Änderungen (Hinzufügen, Menge, Entfernen) werden sichtbar und per `role="status"` angesagt. Der Fokus geht nach dem Neuzeichnen nie verloren.
- Demo-Bestellung: Button „Demo-Bestellung absenden“ zeigt eine Bestätigung, leert den Warenkorb und löscht den Eintrag.
- Neue Produkte brauchen keinen Eintrag im Skript, nur den Button mit `data-produkt-id` im HTML.

## Bilder (Regeln)
- **Zulässige Quellen:** nur Bilder mit geeigneten und geprüften Nutzungsrechten. Das sind Fotos, deren Lizenz Veröffentlichung, Weitergabe (das Repository ist öffentlich) und Veränderung erlaubt (zum Beispiel nach Prüfung der Pexels-Lizenz), sowie selbst erzeugte KI-Bilder, deren Nutzungsbedingungen geprüft sind. „Kostenlos“ allein reicht nicht.
- **Lizenzprüfung vor dem Einbau:** Lizenz und Nutzungsbedingungen lesen und mit Datum dokumentieren. Keine Marken oder Logos realer Unternehmen (sichtbare Schriftzüge entfernen oder anderes Bild wählen), keine erkennbaren Personen ohne Einwilligung, keine Rechte Dritter. Bei Unsicherheit: nicht einbauen und mich fragen.
- **Dokumentation:** Jedes Bild hat einen vollständigen Eintrag in `bildliste.md` (Herkunft, Lizenz, Bearbeitung, Prüfung, Alternativtext, Einsatzort). Die Datei liegt ausschließlich lokal und wird nicht im öffentlichen Repository veröffentlicht. Ein Bild kommt erst in die Website, wenn sein Eintrag vollständig ist. Unbekanntes bleibt als „offen“ markiert und wird nicht erfunden.
- **Originale und Nachweise:** Unbearbeitete Originale und Lizenznachweise (zum Beispiel PDF-Ausdrucke der Lizenzseiten) liegen in `bilder-original/` und werden nie verändert oder überschrieben. Ich sichere sie zusätzlich selbst, weil sie nicht im Repository liegen. Das gilt ebenso für die interne Bildliste `bildliste.md`: Sie muss zusammen mit den Originalbildern und Lizenznachweisen separat gesichert werden (zum Beispiel auf einem externen Datenträger).
- **Git:** `bilder-original/` steht in der `.gitignore` und bleibt aus Git. Niemals `git add -f`, die Zeile nie entfernen.
- **Format und Größe:** WebP ist das bevorzugte Format für Fotos. Maximal 300.000 Byte pro Bild (einschließlich Metadaten).
- **Seitenverhältnis und Auflösung:** Produktbilder haben einheitlich 4:3, das Startseitenbild 3:2 (kein Verzerren, kein unnötiger Zuschnitt). Die Auflösung passt zur Anzeigebreite: nicht größer als nötig, nicht hochskaliert.
- **Dateinamen:** beschreibend, nur Kleinbuchstaben und Bindestriche, Umlaute ausgeschrieben (zum Beispiel `werkzeugkoffer-w24-basic-45-teilig.webp`).
- **HTML:** Jedes `<img>` hat ein `alt`-Attribut (inhaltlich relevant: aussagekräftiger Text, rein dekorativ: `alt=""`, siehe „Barrierefreiheit von Grafiken und Bildern“) sowie die echten `width`- und `height`-Attribute, damit nichts springt. Produktbilder stehen in `<figure class="bild-figur">` mit dem Rahmen `.bild`. Lazy Loading (`loading="lazy"`) nur für Bilder unterhalb des sichtbaren Bereichs. Das Startfoto und das Hauptbild einer Detailseite werden sofort geladen (kein Lazy Loading, `fetchpriority="high"`).
- **KI-Kennzeichnung:** Jedes KI-Bild trägt sichtbar die Bildunterschrift „KI-generierte Produktabbildung (beispielhaft)“ (`<figcaption class="ki-hinweis">`) und maschinenlesbar einen eingebetteten KI-Hinweis (minimales XMP, „trainedAlgorithmicMedia“). Dieser Hinweis ist unsigniert und wird auch so beschrieben.
- **Herkunftsmetadaten:** Eingebettete Herkunftsangaben der Originale (zum Beispiel C2PA bei KI-Bildern) bleiben im Original erhalten. Gehen sie bei der Umwandlung verloren, wird das in `bildliste.md` dokumentiert. Persönliche Metadaten (EXIF, GPS, Personendaten) kommen nicht in die Webdateien.
- **Bildoptimierung:** mit dem vorhandenen Skript `scripts/bilder-optimieren.py` (nur Python und Pillow). Es liest Originale nur und überschreibt nichts ohne ausdrückliche Option. Änderungen an Retusche oder Einstellungen nur nach meiner Freigabe.
- **Bildnachweis:** Bei jedem neuen, ersetzten oder entfernten Bild werden `website/bildnachweis.html` (öffentlich) und `bildliste.md` (intern) im selben Schritt aktualisiert. Die öffentliche Seite nennt nur belegte Angaben, keine Prüfsummen, keine lokalen Pfade, keine Personendaten, keinen Tarif.

## Datenmodell (Regeln)
- **Änderungen am Datenmodell erst in `datenmodell.md`.** Erst dort ändern und mit mir abstimmen, danach SQL, Code oder Seiten anpassen.
- Das Supabase-Projekt `werkstatt24` ist eingerichtet, die SQL-Dateien liegen in `supabase/`. Die Shopseiten sind **nur lesend** angebunden: Sie lesen als `anon` aktive Produkte aus `produkte`, `produkt_infos` und `produkt_daten`. Registrierung, Anmeldung, Kundenkonto und Admin-Bereich sind freigegeben (06.12.2026) und nutzen nur die bestehenden Rechte und RLS-Regeln (siehe „Konto und Admin-Bereich“). Die Bestellfunktion braucht meine Freigabe und angepasste Regeln.
- Beispieldaten im Datenmodell sind erfunden (E-Mails nur mit `example.com`).

## Supabase (Regeln)
- **Öffentlich, in der Website erlaubt:** die **Project URL** (`https://<projekt-ref>.supabase.co`) und der **Publishable Key**. Das ist nur sicher, weil GRANTs und RLS greifen.
- **Geheim, nie ins Projekt** (nicht in den Code, nicht auf GitHub, auch nicht in eine `.env`-Datei im Projektordner): **Secret Key** bzw. `service_role`, **Datenbankpasswort** und die **Datenbank-Verbindungs-URL** (`postgresql://…`, sie enthält das Passwort). Das Projekt braucht sie nicht. Sie gehören in einen Passwortmanager. Diese Regel ist strenger als die allgemeine `.env`-Regel und hat Vorrang.
- **SQL führe ich selbst aus**, im SQL-Editor von Supabase und erst nach meiner Freigabe. Claude führt kein SQL in Supabase aus.
- **Wiederholbare Skripte:** `if not exists`, `create or replace`, `drop policy if exists` vor `create policy`. Kein `drop table`, kein `truncate`, kein `delete`. `seed.sql` überschreibt keine zwischenzeitlichen Änderungen.
- **Jede Tabelle** hat RLS. Rechte werden zuerst für `public`, `anon` und `authenticated` entzogen und dann gezielt vergeben, wo möglich nur für einzelne Spalten (keine pauschalen UPDATE-Rechte).
- **RLS-Regeln nach Rollen trennen.** Regeln für `anon` rufen keine Admin-Funktion auf.
- **Hilfsfunktionen mit `security definer`** liegen im Schema `privat`, das über die API nicht erreichbar ist. Sie haben `set search_path = ''`, und das Ausführrecht wird nur gezielt vergeben.
- **Automatische RLS-Aktivierung (von Supabase angelegt):** Der Event-Trigger `ensure_rls` ruft `public.rls_auto_enable()` auf und schaltet RLS bei jeder neuen Tabelle ein. Er bleibt aktiv und wird nicht gelöscht. Das Ausführrecht für `PUBLIC`, `anon` und `authenticated` ist entzogen (06.12.2026, siehe `supabase/pruefung/` und `tests/funktionstests.md`). Für den Event-Trigger ist es nicht nötig. Security Advisor danach: 0 Fehler, 0 Warnungen, 0 Hinweise. Stand nach den Konto-Tests und unverändert nach dem Einrichten der Statistik (06.12.2026): 0 Fehler, 1 Warnung „Leaked Password Protection Disabled“ (Abgleich mit bekannt gewordenen Passwörtern, im kostenlosen Tarif nicht verfügbar), 0 Hinweise. Diese Warnung ist für den Demo-Shop bewusst akzeptiert und in `tests/funktionstests.md` dokumentiert. Vor einem echten Betrieb wird sie neu bewertet. Neue Warnungen werden nach demselben Muster geprüft: erst lesende Prüfabfrage, dann gezielte Korrektur nach Freigabe.
- **Admin-Rechte** kommen nur aus der Tabelle `admins`, nie aus `user_metadata`. Admins werden nur im Supabase-Dashboard angelegt oder gelöscht.
- **Registrierung** ist außerhalb der Übungen ausgeschaltet. Testkonten nur mit erfundenen Adressen (`@example.com`). Das ist eine organisatorische Regel, die Datenbank prüft sie nicht.
- **Späteres Login:** Ein angemeldeter Nutzer ohne Kundenprofil muss sein Profil vervollständigen können. Kunden lesen ihre eigenen Bestellungen. Anlegen geht nur über die spätere Bestellfunktion (eigene Freigabe), Ändern und Löschen gar nicht.
- **Produkttexte und Preise stehen nur in Supabase** (nicht mehr im HTML). Geändert werden sie nur nach meiner Freigabe, im Dashboard oder per SQL durch mich, oder durch mich angemeldet mit einem Admin-Konto im Admin-Bereich. Claude ändert keine Produktdaten. Die Website zeigt Änderungen beim nächsten Seitenaufruf.
- **Der `slug` ist die feste Produktkennung** (wie `data-produkt-id` und der Dateiname der Produktseite). Nach dem Anlegen ändert ihn niemand mehr über die API, auch kein Admin. Das ist über die Spaltenrechte abgesichert. `seed.sql` erkennt Produkte am slug. Andere Konflikte (zum Beispiel ein doppelter Name) führen zum Abbruch und werden nicht still übergangen.
- **Bestellungen nie direkt per SQL anlegen.** Ausnahme ist `rls-test.sql`, das mit `rollback` endet. Sonst würde ein Storno Bestand zurückbuchen, der nie abgebucht wurde. Bestellungen entstehen später nur über die Bestellfunktion.
- **Lücken in ids und Bestellnummern sind akzeptiert.** Zähler für neue ids werden nicht zurückgesetzt. Die Nummern sind eindeutig, aber nicht lückenlos.
- **`service_role` bekommt keine Tabellenrechte.** Der Secret Key wird nicht genutzt. Braucht ihn später eine Server-Funktion, wird das eigens geplant und freigegeben.
- **Der echte Registrierungsweg** (Supabase Auth) wird später nach dem Ablauf in `datenmodell.md` („Vorgesehener Registrierungstest“) getestet. `rls-test.sql` ersetzt diesen Test nicht.
- Zum Testen der Zugriffsregeln reicht keine normale Abfrage im SQL-Editor, denn der läuft als `postgres` und umgeht RLS. Dafür gibt es `supabase/tests/rls-test.sql`.

## Supabase-Anbindung der Website (Regeln)
- **Nur Lesen (Shopseiten).** Startseite, Produktseiten und Warenkorb lesen als `anon` mit dem Publishable Key nur aktive Produkte (`ist_aktiv = true`) aus `produkte`, `produkt_infos` und `produkt_daten`. Der Filter steht zusätzlich zur RLS-Regel im Code, weil ein angemeldeter Admin auch inaktive Produkte sehen würde. Die Shopseiten schreiben nur nach Einwilligung Statistikereignisse (`statistik.js`, sonst nichts) und melden niemanden an. Zusätzlich senden sie Chatfragen an die Funktion `chat` (`chat.js`, siehe „KI-Chat-Assistent (Regeln)“). Die Funktion schreibt je Anfrage eine Protokollzeile ohne Inhalte (`chat_protokoll`). Das Kontaktformular im Chat legt Kontaktanfragen an (`kontaktanfragen`, nur anlegen, nur mit `apikey`). Anmeldung und sonstiges Schreiben gibt es nur auf den Konto- und Admin-Seiten. Lokal prüft `statistik-konto.js` auf den Shopseiten eine vorhandene Anmeldung des Tabs (siehe „Statistik und Einwilligung“).
- **Konfiguration** nur in `website/js/supabase-config.js`: Project URL (`https://<projekt-ref>.supabase.co`) und Publishable Key (`sb_publishable_…`). `produktdaten.js` baut keine Verbindung auf, wenn die URL nicht diese Form hat oder der Schlüssel kein Publishable Key ist.
- **Keine Sitzung speichern (Produktdaten-Client):** Der Client in `produktdaten.js` läuft mit `persistSession: false`, `autoRefreshToken: false`, `detectSessionInUrl: false`. Im LocalStorage gibt es nur drei Schlüssel: `werkstatt24-warenkorb`, `werkstatt24-einwilligung` (Entscheidung, ohne Kennung) und `werkstatt24-statistik-sitzung` (nur nach Zustimmung). Die Anmeldung nutzt einen eigenen Client im sessionStorage (siehe „Konto und Admin-Bereich“).
- **supabase-js** liegt lokal in `website/js/vendor/` mit fester Versionsnummer im Dateinamen, Lizenzdatei und `README.md` (Version, Quelle, Datum, SHA-512-Prüfsumme, Lizenzen der enthaltenen Pakete). Quelle ist nur die offizielle npm-Registry, die Prüfsumme wird vor dem Einbau verglichen. Ein Update nur nach meiner Freigabe. Kein npm, kein CDN, kein Build-Schritt.
- **Skriptreihenfolge** (alle mit `defer`) auf Startseite, Produktseiten und Warenkorb: `vendor/supabase-js-<version>.js`, `supabase-config.js`, `einwilligung.js`, `produktdaten.js`, `statistik.js`, `konto-basis.js` (`data-nur-lokal`), `statistik-konto.js` (`data-nur-lokal`), `chat.js`, `app.js`. Auf Konto- und Admin-Seiten: `vendor/supabase-js-<version>.js`, `supabase-config.js`, `einwilligung.js`, `konto-basis.js`, `konto.js` bzw. `admin.js`, `app.js`. `bildnachweis.html`, `datenschutz.html` und `impressum.html` laden nur `einwilligung.js` und `app.js`.
- **Content-Security-Policy** als erstes `<meta>` nach `charset` auf **allen** Seiten, gleich lautend: `default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self'; font-src 'self'; connect-src https://<projekt-ref>.supabase.co; base-uri 'none'; form-action 'none'; object-src 'none'`. Deshalb keine Inline-Skripte, keine Inline-Stile, keine `style=`-Attribute. Ändert sich die Project URL, werden `supabase-config.js` und die CSP aller Seiten gemeinsam angepasst. `frame-ancestors` wirkt nur als HTTP-Header (siehe `TODO.md`).
- **Prüfung der Daten:** Preise sind ganze Zahlen **größer als 0** (Cent), Bestände ganze Zahlen ≥ 0, Texte nicht leer. Ungültige Produkte werden nicht angezeigt und nicht freigegeben. Ausgabe nur mit `textContent`.
- **Bestandsanzeige (feste Projektregel):** Bestand 0 = „Zurzeit nicht verfügbar“ (Button gesperrt), 1 bis 5 = „Nur noch X Stück auf Lager“, ab 6 = „Auf Lager“.
- **Wiederholungen:** supabase-js wiederholt Leseanfragen nach Netzwerkfehlern selbst (Standard). Das Zeitlimit von 8 Sekunden begrenzt das, danach erscheint der Fehlerhinweis.
- **Verbindungsfehler** (keine Antwort, Zeitlimit 8 Sekunden, Fehlerantwort, fehlende Datei oder Konfiguration): gut sichtbarer Hinweis mit `role="alert"`, alle „In den Warenkorb“-Buttons bleiben gesperrt. Ein inaktives oder fehlendes Produkt: Karte ausgeblendet, Detailseite zeigt „Dieses Produkt ist zurzeit nicht erhältlich.“
- **Rückkehr aus dem Browser-Zwischenspeicher** (Zurück-Taste, `pageshow` mit `persisted`): Produktdaten und Warenkorbprüfung werden neu geladen, damit kein veralteter Stand sichtbar bleibt.
- **Ohne JavaScript** bleibt die Navigation sichtbar, ein `<noscript>`-Hinweis erklärt, dass die Produktdaten JavaScript brauchen.
- **Funktionstests** stehen in `tests/funktionstests.md`. Tests, die Daten in Supabase ändern (Preis, Bestand, Aktiv-Status), führe ich selbst im Dashboard aus und setze die Werte danach zurück.

## Konto und Admin-Bereich (Regeln)
**Umfang (freigegeben am 06.12.2026)**
- Kunden: registrieren (Vorname, Nachname, E-Mail, Passwort), anmelden, abmelden, eigenes Profil ansehen, ändern und bei Bedarf vervollständigen, Rechnungsadresse anlegen und ändern, eigene Bestellungen ansehen.
- Admins: vorhandene Produkte bearbeiten (Texte, Listen „Das ist dabei“, „Dafür eignet es sich“, „Gut zu wissen“, technische Daten, Preis, Bestand, Aktiv-Status), Kundenprofile und Rechnungsadressen ansehen und ändern, Bestellungen nur ansehen.
- **Bewusst nicht in der Oberfläche, obwohl die Datenbank es berechtigten Admins erlaubt:** Produkte anlegen und den Status von Bestellungen ändern. Neue Produkte weiter nach „Mehrseitige Website (Regeln)“, Statuswechsel erst mit der Bestellfunktion.
- Gar nicht möglich (durch GRANT und RLS gesperrt, nicht nur ausgeblendet): Admin-Rechte vergeben, slug ändern, Produkte löschen, Bestellungen löschen, fremde Kundendaten als Kunde lesen oder ändern.
- Nicht umgesetzt: Bestellfunktion, Gastbestellung, Passwort vergessen bzw. ändern, E-Mail ändern, Konto löschen, E-Mail in der Admin-Kundenliste (siehe `TODO.md`).
- **Lieferadresse:** Die Tabelle `lieferadressen` ist im Datenmodell vorgesehen. Eingeben lässt sie sich erst mit der späteren Bestellfunktion. Die Website zeigt sie nur bei vorhandenen Bestellungen an (Kundenkonto und Admin-Bestellübersicht).
- **Teststand (06.12.2026):** Die Konto- und Admin-Funktionen sind simuliert vollständig getestet (Testlauf 6) und mit echten Testkonten überwiegend manuell bestätigt (Testlauf 8). Die Zugriffsregeln sind zusätzlich über die Browser-Konsole mit echten angemeldeten Sitzungen geprüft (Testlauf 9, nur lesende Tests und eine abgesicherte Preisänderung). Admin-Rechte vergeben bzw. entziehen, slug ändern und Löschen sind nur über `rls-test.sql` geprüft. Offene Einzeltests stehen in `tests/funktionstests.md`. Konsolen-Tests mit Schreibzugriff sind immer so abgesichert, dass auch bei einer Lücke nichts gespeichert wird (zum Beispiel durch einen absichtlich ungültigen Wert). Sonst werden sie nicht durchgeführt. Die Registrierung bleibt außerhalb gezielter Tests ausgeschaltet. Geprüft wird das nur lesend (`GET /auth/v1/settings`, `disable_signup: true`).

**Registrierung und Testkonten**
- Die Registrierung ist in Supabase nur während der Registrierungstests bzw. Übungen eingeschaltet, sonst aus. Die Seite fragt `GET /auth/v1/settings` ab und zeigt bei `disable_signup` „zurzeit geschlossen“.
- Das Formular nimmt nur Adressen mit `@example.com` an. Das ist nur eine Hilfe im Browser, keine Sicherheitsgrenze.
- Mindestlänge des Passworts: 8 Zeichen. Wirksam ist die Einstellung in Supabase, die Prüfung im Formular ist nur eine Hilfe.
- Das Admin-Testkonto lege ich im Dashboard an („Add user“) und trage seine geprüfte Benutzer-ID in `admins` ein. Admin-Rechte kommen nur aus `admins`.
- Passwörter verwaltet nur Supabase Auth. **Passwörter und Sitzungs-Tokens gehören nie in Adressen (URLs), Konsolenausgaben, Testprotokolle oder Projektdateien.** Testpasswörter nur im Passwortmanager. Claude meldet sich nicht mit echten Testkonten an.

**Sitzung**
- Eigener Auth-Client nur auf Konto- und Admin-Seiten (`konto-basis.js`): `storage: sessionStorage`, `storageKey: "werkstatt24-sitzung"`, `persistSession: true`, `autoRefreshToken: true`, `detectSessionInUrl: false`. Die Anmeldung gilt nur im jeweiligen Tab. Shopseiten laden lokal `konto-basis.js` nur für die Rollenprüfung der Statistik (`data-nur-lokal`, ohne `schuetzeSeite()`), in der öffentlichen Fassung gar kein Konto-Skript.
- Browser können Tabs samt sessionStorage wiederherstellen. Deshalb wird vor dem Laden persönlicher Daten immer beim Server geprüft (`getSession()`, danach `getUser()`). Ist die Sitzung ungültig (401/403, `session_not_found`), wird sie lokal gelöscht.
- Admin-Seiten prüfen danach die eigene Zeile in `admins` (genau eine Zeile mit der eigenen Benutzer-ID). Schlägt die Sitzungs- oder Admin-Prüfung fehl, erscheint kein geschützter Inhalt und es folgen keine weiteren Anfragen.
- Geschützte Inhalte (`[data-geschuetzt]`) stehen im HTML mit `hidden`. Die Funktion `sperre()` blendet sie aus, leert Felder, Ausgaben und Listen und bricht laufende Anfragen ab.
- Jede Anfrage hat ein Zeitlimit von 8 Sekunden und gehört zu einer „Generation“. Nach Abmeldung, Benutzerwechsel oder ungültiger Sitzung werden verspätete Antworten verworfen.
- Im `onAuthStateChange`-Callback stehen **keine** asynchronen Supabase-Aufrufe (Gefahr eines Deadlocks). Dort wird nur gesperrt und die neue Prüfung per `setTimeout` geplant.
- `pagehide`: Passwortfelder leeren, `sperre()`. `pageshow` mit `persisted`: erst neu prüfen, dann anzeigen. So bleiben nach der Zurück-Taste keine alten Daten sichtbar.
- **Abmelden** mit `signOut({ scope: "local" })`: Beendet wird nur die Sitzung dieses Tabs, Anmeldungen desselben Kontos in anderen Browsern bleiben bestehen. Danach werden die lokalen Sitzungsdaten in jedem Fall gelöscht und es geht weiter zu `anmelden.html?abgemeldet=1`.
- Weiterleitung nach der Anmeldung nur zu festen Zielen: `konto.html`, `admin.html`, `admin-kunden.html`, `admin-bestellungen.html`, `admin-statistik.html`, `admin-produkt.html?slug=<gültiger slug>`. Alles andere führt zu `konto.html`.

**Formulare und Schreiben**
- Formulare haben `method="post" novalidate` und werden nur per JavaScript gesendet (`form-action 'none'` bleibt in der CSP). Labels an jedem Feld, passende `autocomplete`-Angaben, Fehler je Feld mit `aria-invalid` und `aria-describedby`, Fehlerliste mit `role="alert"`, Fokus auf das erste fehlerhafte Feld. Beim Senden `aria-disabled` statt `disabled`, damit der Fokus bleibt.
- Jede Änderung wird mit `.select()` zurückgelesen. Kommt nicht genau eine Zeile zurück (RLS lehnt still ab), erscheint „nicht gespeichert“.
- Bei `produkte` und `kundenprofile` wird nur gespeichert, wenn `geaendert_am` noch dem geladenen Wert entspricht. Sonst: Hinweis „zwischenzeitlich geändert“.
- Rechnungsadresse: Anlegen und Ändern sind getrennte Befehle (kein upsert). PLZ genau 5 Ziffern, Land DE.
- Vor dem Deaktivieren eines Produkts und vor dem Löschen eines Listeneintrags fragt die Seite nach.
- Ausgabe nur mit `textContent`. Fehlercodes werden in verständliche deutsche Meldungen übersetzt (`fehlertext` in `konto-basis.js`).
- Alle Konto- und Admin-Seiten haben `<meta name="robots" content="noindex">`, dieselbe CSP, Kopfzeile, Demo-Streifen, Fußzeile und einen `<noscript>`-Hinweis.
- Nur erfundene Testdaten in allen Formularen (Namen, Adressen, `@example.com`).

## Statistik und Einwilligung (Regeln)
**Stand 06.12.2026:** Der Plan ist freigegeben (`implementierungsplan.md`), das Datenmodell beschrieben (`datenmodell.md`, „Statistik“). **Aufgabe 2 ist in Supabase umgesetzt:** `supabase/statistik.sql` (Tabelle `statistik_ereignisse`, Trigger, Rechte, RLS, vier Auswertungsfunktionen), `supabase/statistik-loeschjob.sql` und `supabase/tests/statistik-test.sql` sind ausgeführt, die Tests bestanden (`tests/funktionstests.md`, Testlauf 11 und 12). `pg_cron` ist in unserem Free-Projekt verfügbar, der Job `statistik-aufraeumen` läuft stündlich (Minute 17). Der erste automatische Lauf ist im Ausführungsprotokoll mit Status `succeeded` bestätigt (06.12.2026, Testlauf 11, T7). **Aufgabe 3 ist umgesetzt und committet (06.12.2026, `cfee1e6`):** Banner und Widerruf (`einwilligung.js`), Erfassung (`statistik.js`), lokale Rollenprüfung (`statistik-konto.js`), Einhängepunkte in `app.js`, Datenschutzseite, Bauskript. Getestet mit nachgebauter Schnittstelle und kontrolliert gegen Supabase (`tests/funktionstests.md`, Testlauf 13 und 14). Mit echten Testkonten überwiegend bestätigt (Testlauf 15): Kunde wird erfasst, Admin im selben Tab nicht. Offen: die ungeklärte Abweichung M6 (vier Ereignisse beim ersten Wechsel Kunde → Admin), eine direkte angemeldete Admin-POST-Anfrage und einige Einzeltests. Die Testdaten blieben für Aufgabe 4 erhalten und wurden in Aufgabe 5 gezielt gelöscht. Die offenen Punkte aus Aufgabe 3 wurden in Aufgabe 5 übernommen. **Aufgabe 4 ist funktional abgeschlossen und lokal committet (06.12.2026):** `admin-statistik.html` (8 Kennzahlen, Trichter mit Tabelle, Ereignisse, Produkte, Erläuterungen, „Aktualisieren“), Zweig in `admin.js`, Admin-Navigation „Statistik“ auf allen fünf Admin-Seiten, `ZIELE` in `konto-basis.js`, CSS, Bauskript. Getestet mit nachgebauter Schnittstelle (Testlauf 16) und von mir mit dem echten Admin gegen die Rohdaten (Testlauf 17: 8 Kennzahlen, Trichter, 12 Produktwerte bestätigt). Die Restprüfungen (zwei Ereignistypen, Netzwerktests, echter Zwischenspeicher) wurden in Aufgabe 5 übernommen. **Aufgabe 5 ist lokal abgeschlossen (06.12.2026):** Sicherheits- und Gesamtprüfung (Testlauf 18), Restprüfungen (Testlauf 19), Testdaten bereinigt. Gelöscht sind alle 49 Ereignisse aus 8 Sitzungen, davon 4 nicht eindeutig zugeordnet. Die Kontrolle ergab eine leere Tabelle, die Löschsperre ist wieder gesetzt. **Zurückgestellt bzw. nicht nachgewiesen:** echter Browser-Zwischenspeicher (Besucher-Test auf Shopseiten, Nachweis auf der Admin-Seite). **Ungeklärt dokumentiert:** M6. Veröffentlicht ist die Statistik seit 07.12.2026 mit der Vollversion (aktueller Stand siehe „Veröffentlichung auf GitHub Pages“). Jede Umsetzungsaufgabe braucht meine eigene Freigabe.

**Vorgehen**
- `implementierungsplan.md` ist die Quelle für Einwilligung, Tracking, Dashboard und Tests. `datenmodell.md` ist die Quelle für Tabelle, Rechte und Kennzahlen. Weicht die Umsetzung davon ab, werden erst diese Dateien geändert und mit mir abgestimmt.
- Reihenfolge nach den fünf Unterrichtsaufgaben: 1 Planen (erledigt), 2 Tabelle in Supabase, 3 Banner und Tracking, 4 Tab Statistik, 5 Testen und veröffentlichen. Die Veröffentlichung braucht eine eigene Freigabe.
- SQL (`supabase/statistik.sql`, Löschjob, Tests) führe ich selbst aus. Cron schalte ich selbst im Dashboard ein. Bonus-Ereignistypen sind zurückgestellt.

**Feste Regeln für die Umsetzung**
- **Keine Einwilligung, keine Erfassung.** Ohne gültige Einwilligung entsteht kein Ereignis, auch nicht im Arbeitsspeicher. Es gibt dann keine Statistik-Sitzungs-ID und keine Anfrage. Die Einwilligung wird vor jedem Sendeversuch frisch geprüft, auch bei Wiederholungen. Nach einem Widerruf startet kein neuer Versuch.
- **Rolle ungeklärt, keine Sitzung.** Solange die Rolle (Besucher, Kunde, Admin) nicht geprüft ist, entsteht keine Statistik-Sitzungs-ID. Ereignisse dürfen nach gültiger Einwilligung kurz im Arbeitsspeicher warten. Bei einem Admin, einem Fehler oder nach 8 Sekunden werden sie verworfen.
- **Admins werden nicht erfasst**, Kunden und Besucher schon. Die Datenbank lehnt Admins per RLS ab. Es gibt keine dauerhafte Sperre für den ganzen Browser.
- **Erfasst werden nur sechs Ereignisse** (page_view, view_item, add_to_cart inkl. „Plus“, remove_from_cart inkl. „Minus“, view_cart, purchase), nur auf Startseite, Produktseiten und Warenkorb. Automatische Warenkorbbereinigungen zählen nicht.
- **Keine Personendaten in der Statistik:** keine Namen, E-Mails, IP-Adressen, Benutzer-IDs, Formulareingaben oder Freitexte. Ein Anmelde-Token darf nur im HTTP-Header `Authorization` mitgeschickt werden (RLS-Prüfung). Nie im Ereignisinhalt, in der Tabelle, in Konsolenausgaben oder in Testprotokollen.
- **Der Server rechnet:** Zeit, Preise, Bestellwert (brutto inkl. Versand) und Artikelanzahl einer Bestellung setzt der Trigger. Kennzahlen, Trichter und Produktauswertung berechnen Datenbankfunktionen, die nur Admins aufrufen dürfen. Das Dashboard zeigt nur an.
- **Versandregel doppelt:** 490 Cent unter 5000 Cent Warenwert stehen in `app.js` und in `privat.statistik_versand_cent()`. Beide werden nur gemeinsam geändert.
- **Der Shop geht vor:** Ablehnung, Netzwerk- oder Datenbankfehler ändern nichts an Produktdaten, Warenkorb und Demo-Bestellung. Statistikfehler bleiben unsichtbar.
- **Aufbewahrung 29 Tage**, stündliche Löschung per Cron, Auswertung über 29 Tage. Bei pausiertem Projekt wird später gelöscht. Nirgends eine garantierte Löschung versprechen.
- **Mengenbremsen** (200 Ereignisse und 5 Bestellungen je Sitzung, etwa 1000 pro Stunde insgesamt) sind ein ungefährer Schutz ohne Sperren, kein hartes Limit.
- **Testdaten** sind erfunden und erkennbar: in SQL-Tests feste IDs `00000000-0000-4000-8000-0000000005xx` und Zeitpunkte im Jahr 2099 (mit `rollback`). Bei Browser-Tests mit der echten Datenbank werden die Statistik-Sitzungs-IDs protokolliert und danach gezielt entfernt (alle bisherigen am 06.12.2026 in Aufgabe 5 entfernt). SQL-Tests belasten und verändern vorhandene Daten so wenig wie möglich.
- **Datenschutzseite:** Sie beschreibt nur die tatsächlich umgesetzte Statistik. Entwurfskennzeichnungen und [OFFEN]/[ZU PRÜFEN] bleiben, die Rechtsgrundlage ist [ZU PRÜFEN].

**Regeln seit der Umsetzung von Aufgabe 3** (auch in den betroffenen Abschnitten eingetragen):
- LocalStorage: drei Schlüssel, `werkstatt24-warenkorb`, `werkstatt24-einwilligung` und `werkstatt24-statistik-sitzung`. SessionStorage unverändert `werkstatt24-sitzung`, nur durch die Anmeldung.
- Shopseiten schreiben nach Einwilligung Statistikereignisse (sonst weiterhin nur lesend). Besucher senden per `fetch` nur mit dem Header `apikey` (Publishable Key), ohne `Authorization` (geprüft am 06.12.2026). Kunden senden lokal über den angemeldeten Client.
- Lokale Shopseiten laden zusätzlich `konto-basis.js` und `statistik-konto.js` (markiert mit `data-nur-lokal`). Für die öffentliche Fassung gilt weiter: kein Konto-Skript, keine Anmeldelogik.
- Skriptreihenfolge und Fußzeile (Knopf „Datenschutz-Einstellungen“ auf allen Seiten) sind umgesetzt. Seit Aufgabe 4: Admin-Navigation („Statistik“) auf allen Admin-Seiten und `admin-statistik.html` in `ZIELE` von `konto-basis.js`.
- **Dashboard (seit Aufgabe 4):** Es zeigt nur, was die vier Auswertungsfunktionen liefern (`statistik_kennzahlen`, `statistik_trichter`, `statistik_ereignisse_uebersicht`, `statistik_produkte`), und rechnet nichts nach. Abruf erst nach bestätigter Admin-Rolle (`schuetzeSeite({ admin: true })`). Bei Fehlern werden die Zahlen ausgeblendet und gelöscht, bei fehlender Berechtigung (42501, 401, 403) wird die ganze Seite gesperrt. Die Seite lädt weder `statistik.js` noch `statistik-konto.js` und löst keine Ereignisse aus. Trichter-Balken nur per `style.setProperty` (CSP), Tabelle als zugängliche Alternative.
- Bauskript: Positivliste um `einwilligung.js` und `statistik.js`, Ausschluss um `statistik-konto.js` und `admin-statistik.html` ergänzt. Es entfernt genau die zwei `data-nur-lokal`-Zeilen je Shopseite mit Prüfung und prüft zusätzlich: `einwilligung.js` auf jeder Seite, `statistik.js` genau auf den Shopseiten, kein Rest von `data-nur-lokal`, `konto-basis.js`, `statistik-konto.js`, kein `Authorization`, `access_token` oder Name einer Auswertungsfunktion im öffentlichen JavaScript (außer supabase-js). Keine bestehende Prüfung wurde abgeschwächt. Seit Aufgabe 4 prüft es außerdem: Kein Paketteil (HTML, CSS, JavaScript außer supabase-js) enthält `admin-statistik`, `statistik-kacheln`, den Namen einer Auswertungsfunktion oder `.rpc(`.
- Die Einwilligung (`version: 1`) wird bei geänderten Bannertexten nicht automatisch neu abgefragt (siehe `TODO.md`).
- `supabase/pruefung/statistik-testdaten-entfernen.sql` ist eine begründete Ausnahme von „kein delete“: nur für notierte Test-Sitzungs-IDs, erst Vorschau, ausführen nur durch mich. Teil B prüft jede Sitzung einzeln und die Gesamtzahl und bricht bei jeder Abweichung ab. Die Löschsperre (`v_erwartet := -1`) wird nur für eine freigegebene Löschung ersetzt und danach wieder gesetzt.

## KI-Chat-Assistent (Regeln)
**Stand 11.12.2026:** Funktion, Chatfenster, Kontaktformular, Chat-Protokoll und Admin-Seite „Chat-Assistent“ sind gebaut (seit 14.12.2026 auf `main` und auf GitHub Pages veröffentlicht). Die Funktion ist bereitgestellt, `chat.sql` und `chat-loeschjob.sql` sind ausgeführt (10.12.2026). Eingerichtet wird von mir nach `tests/anleitung-chatbot.md`, getestet nach `tests/funktionstests.md`, Testlauf 20 bis 22.
- **Systemanweisung:** steht in `chatbot-regeln.md` (nur die sechs Bausteine) und wortgleich als Konstante `SYSTEMANWEISUNG` in `supabase/functions/chat/index.ts`. Beide werden nur gemeinsam geändert. Seit 10.12.2026 enthält sie **keine Produktliste** mehr. Fest bleiben nur Demo-Hinweis, Versand, Lieferzeit, Rückgabe und Bezahlung.
- **Produktdaten aus Supabase (seit 10.12.2026):** Die Funktion liest bei jeder Frage die aktiven Produkte (gleiche Spalten und Prüfregeln wie `produktdaten.js`) und hängt sie als Block `<sortiment>` an die Systemanweisung. Zugriff nur **lesend** als `anon` mit dem Publishable Key (`SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEYS`, von Supabase bereitgestellt), nur auf `produkte`, `produkt_infos`, `produkt_daten`, nur `ist_aktiv = true`. Kein Secret Key, kein `service_role`, keine Änderung an GRANT oder RLS. Claude selbst hat keinen Datenbankzugang, die Abfrage ist fest im Code. Das Ergebnis wird höchstens 60 Sekunden im Arbeitsspeicher der Funktion zwischengespeichert. Verfügbarkeit nach der festen Bestandsregel (0 / 1–5 / ab 6), keine genaue Stückzahl ab 6. Texte werden auf eine Zeile gekürzt, spitze Klammern ersetzt. Ohne gültige Produktdaten (Fehler, Zeitlimit 5 Sekunden, kein gültiges Produkt) wird Claude nicht gefragt, der Chat meldet „Der Chat ist zurzeit nicht verfügbar.“ Hinweis: Der Chat kennt alle aktiven Produkte der Datenbank, auch eines, das noch keine Karte oder Detailseite hat. Testfragen stehen getrennt in `tests/chatbot-testfragen.md`. Weiterleitung nur an die Demo-Adresse `service@example.com`, als Demo gekennzeichnet.
- **Funktion `chat`:** Modell `claude-haiku-5-5`, `effort: low`, `max_tokens` 1024. Höchstens 500 Zeichen pro Frage, ausgewertet werden die letzten 10 Nachrichten. Erlaubte Ursprünge nur `http://127.0.0.1:8765` und `https://pauleeeeeeeeeee.github.io`, dazu ein Publishable Key im Header `apikey`. Claude hat genau ein Werkzeug, `kontaktformular_anzeigen` (Anliegen `bestellung`, `reklamation`, `konto`, `sonstiges`). Es zeigt nur das Formular an, speichern tut erst das Chatfenster. „Verify JWT“ ist aus, die Funktion prüft selbst. Die SDK-Version ist fest (`npm:@anthropic-ai/sdk@1.18.0`), ein Update nur nach meiner Freigabe.
- **API-Schlüssel:** nur als Supabase-Secret `ANTHROPIC_API_KEY`, eingetragen von mir. Nie in eine Datei, einen Prompt, einen Screenshot oder auf GitHub. Kostenschutz ist das Ausgabenlimit bei Anthropic, denn `Origin` lässt sich außerhalb des Browsers fälschen.
- **Keine Speicherung der Chat-Inhalte:** Der Verlauf liegt nur im Arbeitsspeicher der Seite, kein neuer LocalStorage- oder SessionStorage-Schlüssel. Fragen und Antworten kommen in keine Tabelle und in kein Funktionsprotokoll (dort nur Fehlercodes). Gespeichert werden nur:
  - **`chat_protokoll`:** je Anfrage an Claude eine Zeile mit Zeitpunkt, Ergebnis (`ok`/`fehler`), Fehlerart, Ein- und Ausgabe-Tokens, ob das Formular angeboten wurde, **Gesprächs-ID** und **Antwortzeit** (`antwortzeit_ms`, 0 bis 60000, misst nur die Funktion; beide seit 14.12.2026, für neue Zeilen Pflicht per RLS, ältere Zeilen leer). Keine Inhalte, keine IP-Adresse, keine Benutzer- oder Statistikkennung. Schreibt die Funktion als `anon` (nur anlegen, `return=minimal`).
  - **Gesprächs-ID:** zufällige UUID Version 4, erzeugt von `chat.js` beim Klick auf „Verstanden, Chat starten“, nur im Arbeitsspeicher (kein Storage-Schlüssel), bei jeder Frage im Anfragekörper (`gespraech_id`). Neu laden = neues Gespräch. Ohne gültige ID antwortet die Funktion mit 400, ohne Protokoll und ohne Claude. Fragen und Antworten werden weiterhin nicht gespeichert, deshalb entfällt das Maskieren von E-Mail-Adressen und Telefonnummern (begründete Abweichung von der Tag-56-Checkliste, siehe `datenmodell.md`).
  - **`kontaktanfragen`:** Name, E-Mail, Anliegen, Nachricht und Status (`neu`/`erledigt`) aus dem Kontaktformular. Die Datenbank nimmt nur Adressen `…@example.com` an (Prüfregel).
  - Beide Tabellen: `anon` darf nur anlegen (Spaltenrechte), lesen nur Admins per RLS. Bei `kontaktanfragen` dürfen Admins nur `status` ändern. Zeitpunkt und Status setzt der Trigger. Mengenbremsen etwa 20 Kontaktanfragen und 1000 Protokollzeilen pro Stunde, ungefähr und ohne Sperren. Löschung nach 30 Tagen per Cron-Job `chat-aufraeumen`, bei pausiertem Projekt später. Nie eine garantierte Löschung versprechen.
  - Jeder mit dem öffentlichen Schlüssel kann gültig aussehende, aber erfundene Anfragen oder Protokollzeilen anlegen. Die Kostenschätzung auf der Admin-Seite ist keine Abrechnung, maßgeblich ist die Anthropic Console.
  - Die Produktdaten werden höchstens 60 Sekunden im Arbeitsspeicher der Funktion zwischengespeichert (siehe oben).
- **Chatfenster:** nur auf den Shopseiten, ganz per JavaScript aufgebaut (kein Eingabefeld im HTML). Hinweis vor der ersten Frage (KI, keine persönlichen Daten, keine Speicherung, Link zur Datenschutzerklärung `#chat`). Das Kontaktformular erscheint nur, wenn die Funktion es anbietet. Es wird per JavaScript aufgebaut, hat Pflichtfelder und ein Bestätigungsfeld (Demo, nur Testdaten, Speicherung etwa 30 Tage) mit Link auf `#kontaktformular`. Es sendet per `fetch` nur mit `apikey` an `/rest/v1/kontaktanfragen`. Nur `fetch` mit `apikey`, kein `Authorization`. Ausgabe nur mit `textContent`. Keine Statistikereignisse.
- **Admin-Seite `admin-chat.html`:** Kennzahlen über `chat_kennzahlen` (seit 14.12.2026 auch Gespräche, mittlere und längste Antwortzeit) und `chat_fehler` (nur Admins, die Datenbank rechnet) und die Liste der Kontaktanfragen mit „erledigt“ bzw. „neu“. Sie steht in der Admin-Navigation aller Admin-Seiten (Link „Chat-Assistent“) und in `ZIELE` von `konto-basis.js`.
- **Bauskript:** `js/chat.js` steht in der Positivliste und muss genau auf den Shopseiten eingebunden sein. `admin-chat.html` steht in der Ausschlussliste. Die Namen `chat_kennzahlen` und `chat_fehler` sowie `admin-chat` sind im öffentlichen Paket verboten (außer in der Vollversion). Die CSP bleibt unverändert (`connect-src` deckt `/functions/v1/chat` und `/rest/v1/kontaktanfragen` ab).
- **Datenschutzerklärung:** Abschnitte „KI-Chat-Assistent“ (`#chat`), „Technisches Chat-Protokoll“ (`#chat-protokoll`) und „Kontaktformular im Chat“ (`#kontaktformular`). Angaben von Anthropic, Supabase und GitHub sind belegt (abgerufen am 11.12.2026). Rechtsgrundlagen sind Vorschläge, Ausführungsregion der Funktion und Speicherdauer der Funktionsprotokolle sind [ZU PRÜFEN].

## Veröffentlichung auf GitHub Pages (Regeln)
**Entscheidung (07.12.2026, ersetzt die Entscheidung vom 06.12.2026 zur abgespeckten öffentlichen Fassung):** Auf meine ausdrückliche Anweisung wird die **Vollversion** veröffentlicht, exakt wie die lokale Lernversion: alle Dateien aus `website/` unverändert, einschließlich Anmeldung, Registrierung, Kundenkonto, Admin-Bereich und Statistik-Dashboard. Der Workflow ruft das Bauskript mit `--vollversion` auf. Es kopiert alle Dateien Byte für Byte und prüft weiter: keine Datei ohne Entscheidung (Positiv- oder Ausschlussliste), `noindex`, gleiche CSP, `einwilligung.js` auf jeder Seite, `statistik.js` nur auf Shopseiten, keine externen Ressourcen, keine absoluten Pfade, alle Verweise und Sprungziele vorhanden. Die Prüfungen auf Formulare, Passwortfelder, Konto-/Admin-Skripte und Dashboard entfallen in diesem Modus. Die Datenschutzseite ist entsprechend angepasst. Bewusst akzeptierte Folgen: Passwörter werden über eine GitHub-Pages-Seite gesendet (GitHub rät davon ab), Konto- und Admin-Seiten sind ohne `frame-ancestors` gegen Clickjacking ungeschützt. Deshalb gilt verstärkt: Registrierung bleibt aus, nur Testkonten mit `@example.com`, starke einmalige Passwörter, keine echten Daten. Der Ablauf ohne `--vollversion` (Positivliste, Hinweisseite statt `konto.html`) bleibt im Skript erhalten. Die folgenden Abschnitte beschreiben teils noch die abgespeckte Fassung, maßgeblich ist diese Entscheidung.

**Stand 14.12.2026:** Die Pages-Quelle steht auf **„GitHub Actions“** (von mir geprüft am 14.12.2026). Ein Push auf `main` veröffentlicht deshalb nichts. Veröffentlicht wird nur über den Workflow „GitHub Pages veröffentlichen (manuell)“, gestartet von mir.
- **07.12.2026:** Vollversion veröffentlicht (Stand `2d5f061`, Läufe #1 und #2).
- **14.12.2026:** `develop` per Fast-Forward nach `main` übernommen und gepusht (`92d66b2`), danach veröffentlicht (Läufe #3 und #4, versehentlich doppelt, beide mit demselben Stand, beide erfolgreich). Neu online: KI-Chat-Assistent mit Kontaktformular, Admin-Seite „Chat-Assistent“, Datenschutzerklärung nach Art. 13 DSGVO und Impressum nach § 5 DDG, beide als Entwurf mit Platzhaltern. Live lesend kontrolliert (14.12.2026): neues Impressum, Fußzeile, Produktdaten laden, Chat-Knopf vorhanden. Den Chat selbst hat Claude online nicht ausprobiert.
- **14.12.2026 (später):** Erweiterung des Chat-Protokolls (Gesprächs-ID, Antwortzeit) per Fast-Forward nach `main` übernommen und gepusht (`da2cd12`), Funktion `chat` neu bereitgestellt, danach veröffentlicht (ein Workflow-Lauf, erfolgreich laut Rückmeldung). Live lesend kontrolliert: `chat.js` und `datenschutz.html` online identisch mit dem lokalen Stand, `admin.js` und `admin-chat.html` mit den neuen Kennzahlen. Eine Chatfrage online hat Claude nicht gestellt.
- Früher (bis 06.12.2026): „Deploy from a branch“ (`main`, Hauptordner). Damals war jeder Push auf `main` automatisch veröffentlicht, auch Projektdateien wie `CLAUDE.md`.

**Voraussetzungen und offene Punkte (Stand 14.12.2026):**
1. Rechtstexte fertigstellen und rechtlich prüfen lassen, danach alle Entwurfskennzeichnungen entfernen. (offen)
2. Pages-Quelle auf „GitHub Actions“ umstellen. (erledigt, geprüft am 14.12.2026)
3. Push nur auf meine ausdrückliche Anweisung. (gilt weiter)
4. Workflow von Hand starten. (erledigt am 07.12. und 14.12.2026)
4a. Ausgabenlimit in der Anthropic Console prüfen, weil der Chat öffentlich ist. (erledigt, von mir geprüft am 14.12.2026)
5. Die Registrierung bleibt aus.
6. Statistik im Admin-Browser ablehnen. (erledigt am 14.12.2026; gilt je Adresse und 30 Tage, danach erneut ablehnen)
6a. Supabase-Region Frankfurt (`eu-central-1`) im Dashboard bestätigen. (erledigt, von mir geprüft am 14.12.2026)
7. Danach Online-Test, mobile Ansicht und Webbkoll (Test-Sitzungs-IDs notieren und entfernen).

Vollständige Liste: `tests/funktionstests.md`, „Ausstehende Voraussetzungen für die Veröffentlichung“.

**Vorgesehener Weg**
- Veröffentlicht wird nur über `.github/workflows/pages.yml`, Start nur von Hand (`workflow_dispatch`) mit einer Bestätigung, dass Datenschutzerklärung und Impressum fertig sind, nur vom Branch `main`.
- Veröffentlicht wird die **öffentliche Fassung**: Der Workflow baut sie mit `scripts/oeffentliche-fassung-bauen.py` aus `website/`. Grundlage ist eine **Positivliste**: Startseite, Produktseiten, Warenkorb, Bildnachweis, Datenschutz, Impressum, `style.css`, `app.js`, `einwilligung.js`, `statistik.js`, `produktdaten.js`, `supabase-config.js`, supabase-js mit Lizenzdateien und die Bilder. Ausgeschlossen sind Anmeldung, Registrierung, Kundenkonto, Admin-Seiten (auch `admin-statistik.html`), `konto-basis.js`, `konto.js`, `admin.js`, `statistik-konto.js` und `fonts/README.txt`. Statt `konto.html` erzeugt das Skript eine Hinweisseite: „Kundenkonto und Verwaltungsbereich sind Bestandteil der lokal funktionsfähigen Lernversion.“
- Das Skript ändert nichts in `website/`, kopiert die Dateien unverändert (Ausnahme: aus den Shopseiten genau die zwei `data-nur-lokal`-Zeilen entfernt) und prüft das Paket. Es bricht ab bei: neuen Dateien ohne Entscheidung (Positivliste oder Ausschluss), Formularen oder Eingabefeldern, Passwortfeldern, Verweisen auf ausgeschlossene Seiten, fehlenden Zielen, fehlendem `noindex`, abweichender CSP, Anmeldelogik in den Skripten und, solange `datenschutz.html` oder `impressum.html` noch Entwürfe sind. Für lokale Testläufe gibt es `--entwuerfe-erlauben`. **Entscheidung (07.12.2026):** Auf meine ausdrückliche Anweisung nutzt auch der Workflow `--entwuerfe-erlauben`. Datenschutzerklärung und Impressum werden sichtbar als Entwurf veröffentlicht (Anbieterangaben weiter [OFFEN]). Sobald die Angaben vollständig sind, wird die Option aus dem Workflow wieder entfernt.
- **Neue Dateien in `website/`** (Produkte, Bilder, Seiten) werden bewusst in die Positivliste oder die Ausschlussliste des Skripts aufgenommen. Sonst bricht der Bau ab.
- Lokaler Testbau (Ziel außerhalb von `website/`, Zielordner muss leer sein): `python3 -I scripts/oeffentliche-fassung-bauen.py website <ordner>/werkstatt24-shop --entwuerfe-erlauben`. Den Ordner danach mit einem lokalen Server prüfen, so dass das Paket wie bei GitHub Pages im Unterverzeichnis `/werkstatt24-shop/` liegt.
- Alle Seiten haben `<meta name="robots" content="noindex">` (Lernprojekt).
- Minimale Rechte: global keine, beim Vorbereiten nur `contents: read`, beim Veröffentlichen nur `pages: write` und `id-token: write`. Die Actions sind auf feste Commits (SHA) gepinnt. Es werden keine Geheimnisse gebraucht.
- Die Pages-Quelle (Settings → Pages → Build and deployment → Source) steht auf „GitHub Actions“ (geprüft am 14.12.2026) und bleibt so. Stünde sie auf „Deploy from a branch“, würde jeder Push auf `main` automatisch den ganzen Hauptordner veröffentlichen, auch Projektdateien.
- Claude ändert keine GitHub-Einstellungen, startet den Workflow nicht und pusht nicht ohne meine ausdrückliche Anweisung.

**Keine Passwortübermittlung über GitHub Pages**
- GitHub schreibt in den Nutzungsgrenzen von Pages, dass Pages-Seiten nicht für sensible Vorgänge wie das Senden von Passwörtern oder Kreditkartennummern genutzt werden sollen. Pages ist außerdem nicht für echten Online-Handel gedacht. WERKSTATT24 verkauft nichts, das zeigt der Lernprojekt-Hinweis.
- **Entscheidung (06.12.2026):** Die öffentliche Fassung hat keine Anmeldung, keine Registrierung, kein Kundenkonto und keinen Admin-Bereich. Sie fragt keine Passwörter und keine persönlichen Kundendaten ab. Der Shop (Produktdaten aus Supabase, Produktseiten, Warenkorb) funktioniert öffentlich, denn er liest nur als `anon`.
- Die **lokale Lernversion** (`website/`, `http://127.0.0.1:8765`) behält den vollen Umfang: Registrierung, Anmeldung, Kundenkonto und Admin-Bereich. Vorgeführt werden sie lokal, live oder mit Bildschirmfotos bzw. einem Video mit Testdaten.
- **Kein Ersatz für die Zugriffssicherheit:** Das Weglassen der Seiten schützt keine Daten. Geschützt werden sie ausschließlich durch GRANT und RLS in Supabase und die geschlossene Registrierung. Jede Person kann mit der öffentlichen Project URL und dem Publishable Key direkt die Supabase-Schnittstelle ansprechen.
- **Veröffentlichte Website ≠ Quellcode:** Veröffentlicht wird nur das Paket (Website-Dateien). Der vollständige Quellcode ist trotzdem im öffentlichen Repository auf GitHub einsehbar, auch Konto- und Admin-Seiten, `admin.js`, SQL-Dateien, Tests und diese Dokumentation. Daher gehören auch dort nie Geheimnisse hinein.
- Die öffentliche Registrierung in Supabase bleibt ausgeschaltet. Geprüft wird das nur lesend.

**Bekannte Einschränkungen von GitHub Pages**
- **Gemeinsamer Ursprung:** Alle Projektseiten unter `pauleeeeeeeeeee.github.io` haben denselben Ursprung (Origin). Sie teilen sich LocalStorage (`werkstatt24-warenkorb`, `werkstatt24-einwilligung`, `werkstatt24-statistik-sitzung`), im selben Tab auch den SessionStorage (`werkstatt24-sitzung`), und `'self'` in der CSP gilt für alle diese Projekte. Unkritisch, solange alle Projekte unter dieser Adresse von mir stammen und vertrauenswürdig sind.
- **Keine eigenen HTTP-Header:** GitHub Pages erlaubt keine eigenen Sicherheitsheader. Die CSP wirkt nur als `<meta>`. `frame-ancestors` und `X-Frame-Options` sind nicht möglich.
- **Clickjacking:** Deshalb könnten fremde Seiten die Website unsichtbar in einen Rahmen einbetten und Klicks unterschieben. Das beträfe vor allem Konto- und Admin-Seiten. Sie werden deshalb (und wegen der Passwörter) nicht öffentlich angeboten. Für die öffentlichen Shopseiten bleibt das Risiko gering, denn dort gibt es keine Anmeldung und keine Eingaben.
- **Anmeldeseite nicht öffentlich:** `anmelden.html` wird nicht veröffentlicht. Die Supabase-Anmeldeschnittstelle selbst ist trotzdem über die öffentliche Project URL erreichbar (Versuche begrenzt Supabase, Leaked Password Protection ist im kostenlosen Tarif aus). Deshalb starke, einmalige Passwörter für Test- und Admin-Konten.
- GitHub protokolliert laut eigener Dokumentation die IP-Adressen der Besucher. Das steht in der Datenschutzerklärung.

**Rechtstexte**
- `datenschutz.html` und `impressum.html` sind Entwürfe. Sie beschreiben nur tatsächlich genutzte Technik. Betreiberangaben, Rechtsgrundlagen, Speicherfristen und Verträge werden nicht erfunden, sondern als [OFFEN] bzw. [ZU PRÜFEN] markiert. Veröffentlichungsreif sind sie erst nach meinen Angaben und einer rechtlichen Prüfung.
