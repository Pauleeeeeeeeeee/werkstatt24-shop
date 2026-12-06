# Funktionstests WERKSTATT24 – Supabase-Anbindung der Website

Ziel: prüfen, dass die Website ihre Produktdaten aus Supabase liest, der Warenkorb die aktuellen Datenbankpreise nutzt und Verbindungsfehler verständlich und sicher behandelt werden.

**Wer testet was:**
- Tests, die Daten in Supabase ändern (Preis, Bestand, Aktiv-Status), führt nur der Projektverantwortliche im Supabase-Dashboard aus. Danach werden die Werte zurückgesetzt.
- Alle anderen Tests laufen im Browser mit dem lokalen Server aus `.claude/launch.json` (`werkstatt24-website`, Port 8765).

## Testlauf 1 (06.12.2026): Test-Server statt echter Datenbank

Die Project URL und der Publishable Key lagen noch nicht vor. Getestet wurde deshalb mit einer **Testkopie der Website** außerhalb des Projekts. In dieser Kopie zeigte die Adresse auf einen lokalen Test-Server, der die Supabase-Schnittstelle (`GET /rest/v1/produkte`) mit den Daten aus `supabase/seed.sql` nachahmt. Er kann auch Fehlerfälle erzeugen. Geändert wurden in der Kopie nur die Adresse (Konfiguration, CSP und die Adressprüfung in `produktdaten.js`). Die Projektdateien blieben unverändert.

**Grenzen dieses Laufs:** Die echten Zugriffsregeln (RLS) von Supabase, das echte Antwortformat bei Fehlern und die CSP mit der echten Adresse sind damit noch nicht geprüft. Das folgt in Testlauf 2.

### A. Datenbankanbindung
| Nr. | Test | Ergebnis |
|---|---|---|
| A1 | Startseite: 3 Karten mit Name, Kurztext, Preis und Bestand aus der Datenbank | bestanden |
| A2 | Detailseiten: alle Angaben stimmen Wort für Wort mit den bisherigen HTML-Seiten (Stand des letzten Commits) überein. 30 Infos (10 + 11 + 9), 13 technische Daten (5 + 4 + 4), Anmerkung nur beim Werkzeugkoffer. Titel und Brotkrumen stimmen. | bestanden |
| A3 | Netzwerk: nur eigene Dateien plus **eine** GET-Anfrage an `/rest/v1/produkte` (mit Filter `ist_aktiv=eq.true`). Keine Anmelde-Anfragen, keine Konsolenfehler, keine CSP-Verstöße. Die CSP blockiert erwartungsgemäß auch eingebettete Rahmen (iframe). | bestanden |
| A4 | LocalStorage nach dem Seitenaufruf leer, nach dem Hinzufügen nur `werkstatt24-warenkorb` (kein `sb-…`) | bestanden |
| A5 | Preis geändert (14,90 € → 15,90 €, im Test-Server): neue Anzeige, Warenkorb meldet die Änderung | bestanden (Test-Server) |
| A6 | Produkt inaktiv: Karte ausgeblendet, Detailseite „Dieses Produkt ist zurzeit nicht erhältlich.“ mit Bild und Link zur Übersicht, im Warenkorb entfernt mit Hinweis | bestanden (Test-Server) |
| A7 | Bestand 3: „Nur noch 3 Stück auf Lager“, höchstens 3 Stück in den Warenkorb. Bestand 0: „Zurzeit nicht verfügbar“, Button gesperrt, im Warenkorb entfernt mit Hinweis | bestanden (Test-Server) |

### B. Warenkorb
| Nr. | Test | Ergebnis |
|---|---|---|
| B1 | Hinzufügen mit Preis aus der Datenbank (1490 Cent), Zähler, Grenze 10 Stück, verständliche Meldung | bestanden |
| B2 | Bei sehr schnellen Klicks stapelten sich Meldungen (Fehler bestand schon vorher). Behoben: Es erscheint nur die neueste Meldung. | behoben |
| B3 | Manipulierter LocalStorage (Preis 1 Cent, falscher Name): Warenkorbseite korrigiert beides auf die Datenbankwerte, zeigt und sagt die Änderung an. Summe korrekt (109,70 €, versandkostenfrei). | bestanden |
| B4 | Menge über Bestand (7 bei Bestand 3): auf 3 gesenkt, Hinweis, „Plus“ gesperrt | bestanden |
| B5 | Preisänderung zwischen Öffnen und Absenden: Der erste Klick sendet **nicht**, er zeigt die Änderung. Der zweite Klick sendet die Demo-Bestellung: Eintrag gelöscht, Zähler 0, Fokus auf der Bestätigung. | bestanden |
| B6 | Änderung in einem zweiten Tab: Warenkorbseite zeichnet neu und prüft den neuen Artikel | bestanden |
| B7 | Minus, Entfernen, Fokus bleibt auf einer passenden Schaltfläche | bestanden |

### C. Verbindungsfehler
| Nr. | Test | Ergebnis |
|---|---|---|
| C1 | Serverfehler (500): Hinweis mit `role="alert"`, alle „In den Warenkorb“-Buttons gesperrt | bestanden |
| C2 | Zeitlimit (Antwort erst nach 12 s): Ladehinweis, nach 8,1 s Fehlerhinweis, Buttons gesperrt | bestanden |
| C3 | Leere Antwort (`null`): wie Fehler behandelt, nichts entfernt | bestanden |
| C4 | Ungültige Antwort (Preis 0): nichts aus dem Warenkorb entfernt, „Plus“ und „Absenden“ gesperrt, „Minus“ und „Entfernen“ funktionieren. Startseite: nur das fehlerhafte Produkt gesperrt, Hinweis sichtbar. | bestanden |
| C5 | Prüfung schlägt direkt vor dem Absenden fehl: nicht abgesendet, Button gesperrt, Warenkorb bleibt, Fokus auf dem Hinweis | bestanden |
| C6 | Echte Projektdateien ohne Adresse und ohne supabase-js-Datei: Sicherheitsbremse greift, Fehlerhinweis, Buttons gesperrt, LocalStorage unberührt, keine Konsolenfehler | bestanden |

### D. Bestehende Qualitätsregeln
| Nr. | Test | Ergebnis |
|---|---|---|
| D1 | 320 px Breite: kein seitliches Scrollen (Startseite, Produktseite, Warenkorb), keine Tippfläche unter 24 × 24 px | bestanden |
| D2 | Design, Bilder und Alternativtexte unverändert (Sichtprüfung per Screenshot) | bestanden |
| D3 | Ohne JavaScript: Navigation sichtbar, `<noscript>`-Hinweis vorhanden | nur im Code geprüft (das Menü klappt nur mit der Klasse `js` ein). JavaScript ließ sich im Testbrowser nicht abschalten. |
| D4 | Keine externen Ressourcen außer der eigenen Supabase-Adresse in CSP und Konfiguration | bestanden (Suche im Code) |

## Testlauf 2 (06.12.2026): mit der echten Supabase-Instanz
Echte Project URL und Publishable Key in `supabase-config.js` und in der CSP aller 6 Seiten. supabase-js 2.120.0 liegt in `website/js/vendor/` (SHA-256 wie im README). Lokaler Server `werkstatt24-website` (Port 8765). **Keine Änderungen an der Datenbank:** nur lesende Anfragen. Die Demo-Bestellung sendet nichts an die Datenbank.

| Nr. | Test | Ergebnis |
|---|---|---|
| R1 (A1) | Startseite: 3 Produkte mit Name, Kurztext, Preis (79,90 / 49,90 / 14,90 €) und „Auf Lager“, Buttons frei, kein Fehlerhinweis | bestanden |
| R2 (A2) | Alle 3 Detailseiten Wort für Wort gleich mit den HTML-Seiten des letzten Commits (Name, Preis, Kurztext, Beschreibung, 30 Infos, 13 technische Daten, Anmerkung nur beim Werkzeugkoffer, Titel, Brotkrumen) | bestanden |
| R3 (A3) | Netzwerk: nur der eigene Server und `maqneymolmynclbamlbn.supabase.co`. Genau eine Anfrage `GET /rest/v1/produkte?…&ist_aktiv=eq.true` pro Seite. Keine Konsolenfehler. | bestanden |
| R4 (A4) | LocalStorage nach Seitenaufruf leer, nach dem Hinzufügen nur `werkstatt24-warenkorb` | bestanden |
| R5 | Zugriffsregeln als Besucher (nur lesend, mit Publishable Key): inaktive Produkte → `[]`, `kundenprofile`, `bestellungen`, `admins`, `rechnungsadressen` → 401 „permission denied“ (42501) | bestanden |
| R6 (B1) | Hinzufügen mit Preis aus der Datenbank (1490 Cent), Zähler | bestanden |
| R7 (B3) | Manipulierter LocalStorage (Preis 1 Cent, falscher Name) wird auf die Datenbankwerte korrigiert, Änderung sichtbar und angesagt, Summe 109,70 € versandkostenfrei | bestanden |
| R8 (B7) | Plus, Minus, Entfernen, Fokus und Ansage | bestanden |
| R9 (B5) | Demo-Bestellung: direkt vorher genau eine Prüfanfrage an die Datenbank, dann Bestätigung, Eintrag gelöscht, Zähler 0, Fokus auf der Bestätigung | bestanden |
| R10 (C1, C5) | Echter Verbindungsfehler (Adresse vorübergehend auf ein nicht vorhandenes Projekt gesetzt, danach zurückgesetzt und geprüft): Startseite zeigt nach 8 s den Fehlerhinweis, Buttons gesperrt. Warenkorb: nichts entfernt, Hinweis „nicht geprüft“, Plus und Absenden gesperrt, Minus frei. Die CSP blockiert die fremde Adresse. | bestanden |

**Beobachtung (R10):** supabase-js 2.120.0 wiederholt Leseanfragen nach einem Netzwerkfehler von sich aus (Einstellung `retry`, Standard: an). Deshalb erscheint der Fehlerhinweis nicht sofort, sondern spätestens nach dem Zeitlimit von 8 Sekunden. Das ist gewollt: Kurze Aussetzer überbrücken die Wiederholungen, und das Zeitlimit sorgt für einen klaren Hinweis und beendet auch die Wiederholungen.

## Testlauf 3 (06.12.2026): Dashboard-Tests durch den Projektverantwortlichen
Echte Datenbank, Werte im Supabase-Dashboard geändert und danach zurückgesetzt. Geprüft im normalen Browser.

| Nr. | Test | Ergebnis |
|---|---|---|
| A5 | Preis geändert: neuer Preis auf Website und im Warenkorb übernommen | **Mangel 1:** Preis übernommen, aber **keine Hinweismeldung** im Warenkorb |
| A6 | Produkt deaktiviert: Karte auf der Startseite ausgeblendet, im Warenkorb mit Hinweis entfernt | bestanden |
| A6 | Detailseite des inaktiven Produkts | **Mangel 2:** Produktangaben verschwanden, aber der Hinweis „Dieses Produkt ist zurzeit nicht erhältlich.“ fehlte |
| A7 | Bestand niedrig: „Nur noch X Stück“, Mengengrenze im Warenkorb | bestanden |
| A7 | Bestand 0: „Zurzeit nicht verfügbar“, im Warenkorb mit Hinweis entfernt | bestanden |

### Mangel 1: fehlende Preismeldung – Ursache und Behebung
**Ursache (im Test-Server nachgestellt):** Die Warenkorbseite meldet eine Preisänderung nur, wenn der gespeicherte Preis vom Datenbankpreis abweicht. Der gespeicherte Preis wurde aber vorher schon still auf den neuen Wert gesetzt, und zwar auf zwei Wegen:
1. „In den Warenkorb“ auf der Produktseite überschrieb bei einem schon vorhandenen Artikel Name und Preis.
2. Eine zweite, im Hintergrund geöffnete Warenkorbseite bemerkte die Änderung (über das `storage`-Ereignis), prüfte selbst und speicherte den neuen Preis. Die Meldung erschien dann nur in diesem Hintergrund-Tab.

**Behebung (`website/js/app.js`, Speicherformat unverändert):**
- „In den Warenkorb“ ändert bei vorhandenen Artikeln nur noch die Menge. Ist der Preis anders, sagt die Bestätigung das sofort: „Hinweis: Der Preis hat sich geändert (alt → neu). Im Warenkorb siehst du den aktuellen Preis.“
- Die Warenkorbseite vergleicht zusätzlich mit dem Preis, den sie zuletzt angezeigt hat. Auch eine zwischenzeitliche Aktualisierung des gespeicherten Preises verhindert die Meldung dann nicht mehr.
- Eine Warenkorbseite im Hintergrund (Tab nicht sichtbar) prüft und speichert erst, wenn sie wieder angezeigt wird (`visibilitychange`). Der Zähler wird sofort aktualisiert.

### Mangel 2: fehlender Hinweis auf der Detailseite – Ursache und Behebung
**Befund:** Beim frischen Laden der Seite erschien der Hinweis im Test (Test-Server und echte Datenbank mit einer Seite für ein nicht vorhandenes Produkt). Der Fehler ließ sich so nicht nachstellen.
**Wahrscheinliche Ursache:** Normale Browser legen Seiten beim Weiterklicken in einen Zwischenspeicher (Back-Forward-Cache) und zeigen sie bei „Zurück“ unverändert wieder an, ohne neu zu laden. Die Seite zeigte dann noch den alten Stand. Außerdem wurde der Hinweis bisher erst nach dem Ausblenden der Produktangaben eingeblendet und beim erneuten Laden nicht sauber zurückgesetzt.
**Behebung (`website/js/produktdaten.js`):**
- Kommt eine Seite aus dem Zwischenspeicher zurück (`pageshow` mit `persisted`), lädt sie die Produktdaten neu. Das neueste Ergebnis gewinnt.
- Der Hinweis mit Rücklink „Zur Produktübersicht“ wird **zuerst** eingeblendet, danach werden Preis, Bestand, Button und Abschnitte ausgeblendet. Bild und Produktname bleiben stehen.
- Wird das Produkt wieder aktiv, verschwindet der Hinweis und alle Angaben erscheinen wieder.

## Testlauf 4 (06.12.2026): Nachtest nach den Korrekturen
Test-Server (Testkopie im Scratchpad, wie Testlauf 1) und kurze Gegenprobe mit der echten Datenbank (nur lesend).

| Nr. | Test | Ergebnis |
|---|---|---|
| N1 | Mangel 1, ein Tab: bei 14,90 € hinzufügen, Preis → 15,90 €, erneut hinzufügen. Bestätigung nennt die Preisänderung, gespeicherter Preis bleibt 14,90 €, Warenkorbseite meldet „14,90 € → 15,90 €“ und übernimmt den neuen Preis | bestanden |
| N2 | Mangel 1, zwei Tabs: Warenkorb im Hintergrund (Zustand „unsichtbar“ nachgestellt), Artikel im anderen Tab hinzugefügt. Hintergrund-Tab speichert nichts (nur Zähler aktualisiert), neu geöffneter Warenkorb meldet die Änderung, der Hintergrund-Tab holt Prüfung und Meldung beim Anzeigen nach | bestanden |
| N3 | Mangel 2: Detailseite eines inaktiven Produkts zeigt „Dieses Produkt ist zurzeit nicht erhältlich.“, den Link „Zur Produktübersicht“ (`../index.html#produkte`) und das Bild. Preis, Bestand, Abschnitte ausgeblendet, Button gesperrt, kein Fehlerhinweis | bestanden |
| N4 | Mangel 2, Wechsel ohne Neuladen (Rückkehr aus dem Zwischenspeicher nachgestellt): aktiv → inaktiv: Hinweis erscheint, Button gesperrt. Inaktiv → aktiv: Hinweis weg, alle Angaben sichtbar, Button frei | bestanden |
| N5 (A6) | Inaktiv: Karte auf der Startseite ausgeblendet, im Warenkorb mit Hinweis entfernt, andere Artikel bleiben | bestanden |
| N6 (A7, B4) | Bestand 3: „Nur noch 3 Stück auf Lager“, Menge 7 → 3 mit Hinweis, „Plus“ gesperrt, weiteres Hinzufügen abgelehnt. Bestand 0: „Zurzeit nicht verfügbar“, Button gesperrt, im Warenkorb entfernt mit Hinweis | bestanden |
| N7 (C1) | Serverfehler: nichts entfernt, Hinweis „nicht geprüft“, „Plus“ und „Absenden“ gesperrt, „Minus“ frei | bestanden |
| N8 (B3) | Manipulierter Preis (1 Cent) und Name: auf Datenbankwerte korrigiert, beide Änderungen gemeldet | bestanden |
| N9 (B5) | Preisänderung direkt vor dem Absenden: erster Klick sendet nicht und zeigt die Änderung, zweiter Klick sendet, Warenkorb geleert, Fokus auf der Bestätigung | bestanden |
| N10 | Echte Datenbank: Hinzufügen und Warenkorbprüfung ohne Änderungsmeldung (Preise unverändert), Absenden frei | bestanden |

## Testlauf 5 (06.12.2026): Abschließende Dashboard-Tests durch den Projektverantwortlichen
Echte Datenbank, normaler Browser, lokaler Server `werkstatt24-website` (Port 8765). Werte im Dashboard geändert und danach zurückgesetzt.

| Nr. | Test | Ergebnis |
|---|---|---|
| A5 | Preisänderung: neuer Preis übernommen, Hinweismeldung im Warenkorb | bestanden (Mangel 1 behoben) |
| A7 | Niedriger Bestand und Mengenbegrenzung | bestanden |
| A7 | Bestand 0 | bestanden |
| A6 | Inaktives Produkt verschwindet aus Produktübersicht und Warenkorb | bestanden |
| A6 | Direkter Aufruf der Detailseite eines inaktiven Produkts: vorgesehener Hinweis erscheint | bestanden (Mangel 2 behoben) |

## Security Advisor (06.12.2026)
Ergebnis: **0 Fehler, 2 Warnungen**, beide zur Funktion `public.rls_auto_enable()`:
1. „Public Can Execute SECURITY DEFINER Function“
2. „Signed-In Users Can Execute SECURITY DEFINER Function“

**Einordnung:** Die Funktion stammt nicht aus `schema.sql`. Supabase hat sie selbst angelegt (Option „RLS für neue Tabellen automatisch aktivieren“). Ein Event-Trigger ruft sie bei jeder neuen Tabelle auf und schaltet dort RLS ein. Die Funktion läuft mit den Rechten ihres Eigentümers (`SECURITY DEFINER`), und nach den Standardrechten dürfen auch `anon` und angemeldete Nutzer sie ausführen. Ein direkter Aufruf einer Event-Trigger-Funktion ist in PostgreSQL nicht möglich. Das Risiko ist deshalb gering, das Recht ist aber unnötig und widerspricht der Projektregel (Ausführrechte nur gezielt vergeben).

**Vorgehen:**
1. Prüfen (rein lesend): `supabase/pruefung/rls-auto-enable-pruefen.sql`. Es zeigt Funktion, Rückgabetyp, Rechte, wirksames Ausführrecht je Rolle, Event-Trigger und Quelltext.
2. Korrekturvorschlag, nur nach Freigabe und nur durch den Projektverantwortlichen: `supabase/pruefung/rls-auto-enable-korrektur.sql`. Er enthält eine einzige Anweisung, `revoke execute … from public, anon, authenticated`. Funktion und Event-Trigger bleiben bestehen. PostgreSQL prüft das Ausführrecht beim Auslösen eines Event-Triggers nicht, die automatische RLS-Aktivierung bleibt also erhalten. Eine Probe vorher und nachher (Testtabelle, die automatisch zurückgenommen wird) belegt das.
3. Danach den Security Advisor erneut laufen lassen und das Ergebnis hier eintragen.

Ausgeführt vom Projektverantwortlichen am 06.12.2026:

| Schritt | Ergebnis |
|---|---|
| Prüfabfragen 1–5 | erfolgreich: `public.rls_auto_enable()` ist eine `SECURITY DEFINER`-Funktion mit Rückgabetyp `event_trigger`, Eigentümer `postgres`, fester `search_path` = `pg_catalog`. Der Event-Trigger `ensure_rls` ist aktiv. |
| Ausführrecht vorher | `anon`, `authenticated`, `postgres` und `service_role`: true |
| Probe vorher | RLS automatisch aktiv = t |
| Korrektur | `REVOKE EXECUTE ON FUNCTION public.rls_auto_enable() FROM PUBLIC, anon, authenticated;` erfolgreich |
| Ausführrecht nachher | `anon` false, `authenticated` false, `postgres` true, `service_role` false |
| Probe nachher | RLS automatisch aktiv = t. Die automatische RLS-Aktivierung bleibt erhalten. |
| Security Advisor | 0 Fehler, 0 Warnungen, 0 Hinweise |

**Anmerkung:** `service_role` hatte das Recht nur über `PUBLIC` und hat es deshalb jetzt ebenfalls nicht mehr. Das passt zur Projektregel, dass `service_role` nicht genutzt wird.

### Weiterhin offen
- Optional: Ansicht ohne JavaScript in einem normalen Browser prüfen (D3).
