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
- `website/bilder/` = optimierte Bilder der Website (WebP)
- `website/js/app.js` = Verhalten (mobiles Menü und Warenkorb)
- `website/fonts/` = lokale Schriften mit Lizenzen (aktuell nur eine README, es werden Systemschriften genutzt)
- `bildliste.md` = interne Bilddokumentation (Herkunft, Lizenz, Bearbeitung, Prüfung). Sie liegt ausschließlich lokal, steht in der `.gitignore` und wird nicht im öffentlichen Repository veröffentlicht.
- `bilder-original/` = Originale und Lizenznachweise, nur lokal, nicht in Git
- `scripts/bilder-optimieren.py` = Skript zur Bildoptimierung
- `datenmodell.md` = Datenmodell (Tabellen, ER-Diagramm, Beispieldaten), siehe Abschnitt „Datenmodell (Regeln)“
- `supabase/schema.sql` = Tabellen, Trigger, Rechte und Zugriffsregeln (RLS) für Supabase, siehe Abschnitt „Supabase (Regeln)“
- `supabase/seed.sql` = Startdaten: die Produkte mit Texten und technischen Daten (keine Konten, keine Bestellungen)
- `supabase/tests/rls-test.sql` = Test der Zugriffsregeln. Am Ende werden alle Testdaten und Datenänderungen zurückgenommen (`rollback`), verbrauchte Sequenznummern (ids) hingegen nicht.
- `TODO.md` = Ideen für spätere Verbesserungen (nichts davon ohne meine Freigabe umsetzen)
- `_sicherung/` = Sicherungskopie des Stands vor dem Umbau
- Es werden keine externen Ressourcen geladen (keine Google Fonts, CDNs, externe Skripte, Bilder oder Icons von fremden Servern). Bilder liegen lokal in `website/bilder/`. Verlinkungen auf fremde Seiten (zum Beispiel Quellen- und Lizenzlinks im Bildnachweis) sind erlaubt, laden aber nichts nach.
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
- Relative Pfade: Startseite nutzt `css/style.css`, `js/app.js` und `produkte/<datei>.html`. Produktseiten nutzen `../css/style.css`, `../js/app.js` und `../index.html`. Keine absoluten Pfade, keine externen Ressourcen.
- Kopfzeile, Navigation, Demo-Streifen und Fußzeile sind auf allen Seiten gleich. Wird eine davon geändert, werden alle Seiten angepasst. Navigationslinks zeigen immer auf `index.html#…` (bzw. `../index.html#…`). Die Fußzeile enthält auf jeder Seite den Link „Bildnachweis“ (`bildnachweis.html` bzw. `../bildnachweis.html`), auf der Bildnachweisseite selbst mit `aria-current="page"`.
- Alle Seiten verwenden dieselbe `style.css` und `app.js`. Neue Stile werden nur ergänzt, bestehende nicht ohne Grund geändert.
- Die Website liest ihre Produktdaten direkt aus dem HTML (keine Datenbankabfrage, kein JSON, kein Skript). Eine Kopie der Produktdaten liegt zusätzlich in Supabase, ist aber noch nicht an die Website angebunden (siehe „Supabase (Regeln)“).
- Produktname, Bild und Preis müssen auf Startseite und Detailseite übereinstimmen. Änderungen nur nach meiner Freigabe.
- Jedes Produktbild (Startseite und Detailseite) ist ein `<img>` mit aussagekräftigem Alternativtext (`alt`). Details stehen im Abschnitt „Bilder (Regeln)“.
- Preise haben immer den Hinweis „inkl. MwSt., zzgl. Versand“.
- Versand, Lieferzeit und Rückgabe sind fiktiv und auf allen Produktseiten gleich: Versand pauschal 4,90 €, ab 50,00 € Warenwert kostenlos; Lieferzeit 2–4 Werktage; Rückgabe innerhalb von 14 Tagen ab Erhalt.
- Alle Produktdetailseiten enthalten dieselbe Breadcrumb-Navigation (`<nav class="brotkrumen" aria-label="Brotkrumen">` mit `<ol>`), direkt unter der Kopfzeile und über den Produktinformationen: Startseite (`../index.html`) › Produkte (`../index.html#produkte`) › aktueller Produktname. Der aktuelle Name ist kein Link, sondern `aria-current="page"`. Bei neuen Produktseiten wird sie mit angelegt. Es gibt nur eine Breadcrumb pro Seite.
- Jede Produktseite hat Rücklinks zur Produktübersicht (`../index.html#produkte`).
- Neue Produkte: Karte auf der Startseite (mit „Zum Produkt“ und „In den Warenkorb“), neue Detailseite nach dem Muster der bestehenden Seiten und diese Regeln. Dazu gehören ein Produktbild nach den Bildregeln sowie die Aktualisierung von `bildliste.md` und `bildnachweis.html`.

## Warenkorb (Regeln)
- Der Warenkorb ist eine Demo: keine echten Bestellungen, keine Zahlung, keine persönlichen Daten, keine Eingabefelder dafür.
- Die Logik steht in `website/js/app.js`, die Seite in `website/warenkorb.html`, die Gestaltung in `style.css`. Keine externen Bibliotheken.
- Es gibt keine eigene Produktliste. Jeder „In den Warenkorb“-Button hat `data-produkt-id` (= Dateiname des Produkts ohne `.html`). Name (`h1`/`h3`) und Preis (`.preis`) liest `app.js` aus dem HTML der Karte bzw. Produktseite. Neben dem Button steht ein `div.korb-meldung` mit `role="status"` für die Bestätigung.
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
- Das Supabase-Projekt `werkstatt24` ist eingerichtet, die SQL-Dateien liegen in `supabase/`. Die Website ist noch **nicht** angebunden. Eine Anbindung (Login, Kontoseiten, Bestellfunktion) braucht meine Freigabe und angepasste Regeln.
- Beispieldaten im Datenmodell sind erfunden (E-Mails nur mit `example.com`).

## Supabase (Regeln)
- **Öffentlich, in der Website erlaubt:** die **Project URL** (`https://<projekt-ref>.supabase.co`) und der **Publishable Key**. Das ist nur sicher, weil GRANTs und RLS greifen.
- **Geheim, nie ins Projekt** (nicht in den Code, nicht auf GitHub, auch nicht in eine `.env`-Datei im Projektordner): **Secret Key** bzw. `service_role`, **Datenbankpasswort** und die **Datenbank-Verbindungs-URL** (`postgresql://…`, sie enthält das Passwort). Das Projekt braucht sie nicht. Sie gehören in einen Passwortmanager. Diese Regel ist strenger als die allgemeine `.env`-Regel und hat Vorrang.
- **SQL führe ich selbst aus**, im SQL-Editor von Supabase und erst nach meiner Freigabe. Claude führt kein SQL in Supabase aus.
- **Wiederholbare Skripte:** `if not exists`, `create or replace`, `drop policy if exists` vor `create policy`. Kein `drop table`, kein `truncate`, kein `delete`. `seed.sql` überschreibt keine zwischenzeitlichen Änderungen.
- **Jede Tabelle** hat RLS. Rechte werden zuerst für `public`, `anon` und `authenticated` entzogen und dann gezielt vergeben, wo möglich nur für einzelne Spalten (keine pauschalen UPDATE-Rechte).
- **RLS-Regeln nach Rollen trennen.** Regeln für `anon` rufen keine Admin-Funktion auf.
- **Hilfsfunktionen mit `security definer`** liegen im Schema `privat`, das über die API nicht erreichbar ist. Sie haben `set search_path = ''`, und das Ausführrecht wird nur gezielt vergeben.
- **Admin-Rechte** kommen nur aus der Tabelle `admins`, nie aus `user_metadata`. Admins werden nur im Supabase-Dashboard angelegt oder gelöscht.
- **Registrierung** ist außerhalb der Übungen ausgeschaltet. Testkonten nur mit erfundenen Adressen (`@example.com`). Das ist eine organisatorische Regel, die Datenbank prüft sie nicht.
- **Späteres Login:** Ein angemeldeter Nutzer ohne Kundenprofil muss sein Profil vervollständigen können. Kunden lesen ihre eigenen Bestellungen. Anlegen geht nur über die spätere Bestellfunktion (eigene Freigabe), Ändern und Löschen gar nicht.
- **Produkttexte stehen doppelt** (HTML und Datenbank). Sie müssen übereinstimmen und werden nur nach meiner Freigabe an beiden Stellen geändert.
- **Der `slug` ist die feste Produktkennung** (wie `data-produkt-id` und der Dateiname der Produktseite). Nach dem Anlegen ändert ihn niemand mehr über die API, auch kein Admin. Das ist über die Spaltenrechte abgesichert. `seed.sql` erkennt Produkte am slug. Andere Konflikte (zum Beispiel ein doppelter Name) führen zum Abbruch und werden nicht still übergangen.
- **Bestellungen nie direkt per SQL anlegen.** Ausnahme ist `rls-test.sql`, das mit `rollback` endet. Sonst würde ein Storno Bestand zurückbuchen, der nie abgebucht wurde. Bestellungen entstehen später nur über die Bestellfunktion.
- **Lücken in ids und Bestellnummern sind akzeptiert.** Zähler für neue ids werden nicht zurückgesetzt. Die Nummern sind eindeutig, aber nicht lückenlos.
- **`service_role` bekommt keine Tabellenrechte.** Der Secret Key wird nicht genutzt. Braucht ihn später eine Server-Funktion, wird das eigens geplant und freigegeben.
- **Der echte Registrierungsweg** (Supabase Auth) wird später nach dem Ablauf in `datenmodell.md` („Vorgesehener Registrierungstest“) getestet. `rls-test.sql` ersetzt diesen Test nicht.
- Zum Testen der Zugriffsregeln reicht keine normale Abfrage im SQL-Editor, denn der läuft als `postgres` und umgeht RLS. Dafür gibt es `supabase/tests/rls-test.sql`.
