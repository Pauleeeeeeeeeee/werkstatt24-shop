# Funktionstests WERKSTATT24 – Supabase-Anbindung, Konto und Admin-Bereich

Ziel: prüfen, dass die Website ihre Produktdaten aus Supabase liest, der Warenkorb die aktuellen Datenbankpreise nutzt und Verbindungsfehler verständlich und sicher behandelt werden. Ab Testlauf 6 geht es zusätzlich um Registrierung, Anmeldung, Kundenkonto und Admin-Bereich.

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

---

# Konto und Admin-Bereich

**Wichtige Grenze:** Mit echten Testkonten meldet sich Claude nicht an. Das Passwort ginge an `supabase.co`, nicht an einen lokalen Server. Deshalb:
- **Testlauf 6:** alle Abläufe mit einem lokalen Test-Server (Testkopie im Scratchpad, außerhalb des Projekts). Er bildet die Supabase-Schnittstelle nach: Auth (`/token`, `/signup`, `/user`, `/logout`, `/settings`) und REST mit den GRANTs, RLS-Regeln und Prüfregeln aus `schema.sql`. Dazu kommen die erfundenen Konten Kunde A, Kunde B, Admin und ein Konto ohne Profil sowie je eine Testbestellung für A und B. Die Testpasswörter gibt es nur im Test-Server, nicht im Projekt.
- **Testlauf 7:** mit der echten Datenbank alles, was ohne Anmeldung geht (nur lesend).
- **Testlauf 8:** echte Konten, Registrierung und Admin-Änderungen durch den Projektverantwortlichen nach der Anleitung `tests/anleitung-konto-admin.md`.

**Grenzen des Test-Servers:** Er ist ein Nachbau. Ob die echten Regeln in Supabase genauso greifen, zeigen erst Testlauf 8 und `rls-test.sql`. Das echte Verhalten von Supabase Auth (Fehlercodes, Mindestlänge des Passworts, `@example.com`, Profil-Trigger als `supabase_auth_admin`) ist damit noch nicht geprüft.

**Art der Tests auf einen Blick**
| Testlauf | Art | Wer | Umgebung |
|---|---|---|---|
| 6 | **simuliert** | Claude | lokaler Test-Server (Nachbau), erfundene Konten |
| 7 | **automatisiert, nur lesend** | Claude | echte Supabase, ohne Anmeldung |
| 8 | **manuell, tatsächlich durchgeführt** | Projektverantwortlicher | echte Supabase, echte Testkonten (`@example.com`) |
| 9 | **manuell, tatsächlich durchgeführt** (Browser-Konsole) | Projektverantwortlicher | echte Supabase, angemeldete Sitzungen als Kunde und Admin |

Ein Test aus Testlauf 6 ersetzt keinen Test aus Testlauf 8. Was in Testlauf 8 nicht gemeldet wurde, bleibt „offen“, auch wenn es in Testlauf 6 bestanden ist.

## Testlauf 6 (06.12.2026): Test-Server (simuliert)

### K. Besucher, Anmeldung und Sitzung
| Nr. | Test | Ergebnis |
|---|---|---|
| K1 | Konto- und Admin-Seiten ohne Anmeldung: nur „Bitte melde dich an“, keine Anfrage an die Kundentabellen | bestanden |
| K2 | Leeres Anmeldeformular: Fehlerliste, Fokus auf dem ersten Feld | bestanden |
| K3 | Falsches Passwort: allgemeine Meldung „E-Mail oder Passwort ist falsch“, Passwortfeld geleert | bestanden |
| K4 | Richtige Anmeldung: Weiterleitung zum erlaubten Ziel, kein Token in der Adresse | bestanden |
| K5 | Manipuliertes `?ziel=` (fremde Adresse): wird ignoriert, Weiterleitung zu `konto.html` | bestanden |
| K6 | Speicher: sessionStorage nur `werkstatt24-sitzung` (nur auf Konto- und Admin-Seiten), LocalStorage nur `werkstatt24-warenkorb` | bestanden |
| K7 | Abgelaufene bzw. beim Server ungültige Sitzung: Anmeldehinweis, lokale Sitzung gelöscht | bestanden |
| K8 | Abmelden: Daten sofort weg, `signOut` mit `scope: "local"`, Weiterleitung mit „Du bist abgemeldet“, Zurück-Taste zeigt nur den Anmeldehinweis | bestanden |
| K9 | Seite verlassen (`pagehide`) und Rückkehr aus dem Zwischenspeicher (`pageshow`): erst Prüfung, dann Anzeige | bestanden |
| K10 | Benutzerwechsel A → B im selben Tab: Daten von A sofort ausgeblendet, danach nur Daten von B | bestanden |
| K11 | Langsame Antwort, währenddessen abgemeldet: verspätete Antwort wird verworfen | bestanden |
| K12 | Keine Konsolenausgaben, keine Passwörter oder Tokens in Konsole und Adresse | bestanden |

### R. Registrierung
| Nr. | Test | Ergebnis |
|---|---|---|
| R1 | Registrierung geschlossen (`disable_signup`): Hinweis „zurzeit geschlossen“, kein Formular | bestanden |
| R2 | Leeres Formular: Vorname, Nachname, E-Mail fehlen, Passwort zu kurz | bestanden |
| R3 | Nachname mit 101 Zeichen, Adresse nicht `@example.com`, Passwort zu kurz, Passwörter verschieden: vier passende Meldungen, Fokus auf dem ersten fehlerhaften Feld | bestanden |
| R4 | Schon registrierte Adresse: „Mit dieser E-Mail-Adresse gibt es schon ein Konto“, Passwortfelder geleert | bestanden |
| R5 | Registrierung wird geschlossen, während das Formular offen ist: verständliche Meldung | bestanden |
| R6 | Gültige Registrierung: Weiterleitung zu `konto.html`, Profil mit Vor- und Nachname angelegt | bestanden |
| R7 | Schon angemeldet: Hinweis statt Formular | bestanden |

### C. Kundenkonto
| Nr. | Test | Ergebnis |
|---|---|---|
| C1 | Kunde A sieht nur eigenes Profil, eigene Adresse und eigene Bestellung (Summen 34,70 €, darin MwSt. 5,54 €) | bestanden |
| C2 | Profil und Adresse ändern: Meldung, Fokus bleibt erhalten | bestanden |
| C3 | Konto ohne Profil: „Profil anlegen“, Adresse erst danach, Empfänger vorausgefüllt | bestanden |
| C4 | Gleichzeitige Änderung (`geaendert_am` passt nicht mehr): Hinweis „zwischenzeitlich geändert“ | bestanden |
| C5 | **Unberechtigt (Konsole als Kunde A):** Profil/Adresse von B lesen → `[]`; Profil von B ändern → 0 Zeilen; Adresse für B anlegen → 42501; Preis ändern → 0 Zeilen; sich in `admins` eintragen → 42501; slug ändern → 42501; Produkt löschen → 42501; Bestellstatus ändern → 0 Zeilen | bestanden |
| C6 | Kunde auf Admin-Seiten: „Kein Zugriff“, nur Prüfung von Nutzer und `admins`, keine weiteren Anfragen | bestanden |

### D. Admin-Bereich
| Nr. | Test | Ergebnis |
|---|---|---|
| D1 | Produktliste: ungültige Werte (Preis 0, Text als Preis, Bestand −1) mit Meldung | bestanden |
| D2 | Preis und Bestand speichern; „Keine Änderung“, wenn nichts geändert wurde | bestanden |
| D3 | Deaktivieren nur nach Bestätigung; Abbrechen setzt das Kontrollkästchen zurück, nichts gespeichert | bestanden |
| D4 | Deaktiviertes Produkt verschwindet aus dem Shop | bestanden |
| D5 | Produkt bearbeiten: Texte, Listeneinträge ändern, anfügen, löschen (mit Bestätigung) | bestanden |
| D6 | Doppelte technische Bezeichnung → verständliche Meldung (23505) | bestanden |
| D7 | Ungültiger oder unbekannter slug in der Adresse: „Dieses Produkt gibt es nicht“ | bestanden |
| D8 | Kunden: Profil ändern, Rechnungsadresse anlegen und ändern, keine E-Mail sichtbar | bestanden |
| D9 | Bestellungen: Liste nur zum Ansehen, keine Statusschaltflächen | bestanden |
| D10 | **Grenzen auch für Admins (Konsole):** slug ändern, Produkt löschen, `admins` anlegen oder löschen, Bestellung löschen → alle 42501 | bestanden |

### S. Shop (Regression) und Qualität
| Nr. | Test | Ergebnis |
|---|---|---|
| S1 | Startseite: Produktdaten geladen, Buttons freigegeben, „In den Warenkorb“ schreibt nur `werkstatt24-warenkorb` | bestanden |
| S2 | Warenkorb: Preisänderung wird übernommen und angezeigt (14,90 € → 15,90 €) | bestanden |
| S3 | Bestand 0: Artikel entfernt, Änderung angezeigt, Eintrag gelöscht | bestanden |
| S4 | Verbindungsfehler: „nicht geprüft“, Plus und Absenden gesperrt, nichts entfernt | bestanden |
| S5 | Prüfung direkt vor dem Absenden (Bestand sinkt auf 3): nicht abgesendet, Menge gesenkt, Änderung angezeigt | bestanden |
| S6 | Inaktives Produkt: Detailseite zeigt „Dieses Produkt ist zurzeit nicht erhältlich.“, Button gesperrt | bestanden |
| S7 | Shopseiten laden kein Konto-Skript, legen nichts im sessionStorage ab; `bildnachweis.html` lädt nur `app.js` | bestanden |
| S8 | 320 px: kein seitliches Scrollen auf allen neuen Seiten und den Shopseiten, keine Tippfläche unter 24 × 24 px | bestanden |
| S9 | Keine CSP-Verstöße in der Konsole | bestanden |

## Testlauf 7 (06.12.2026): echte Datenbank, nur lesend, ohne Anmeldung
| Nr. | Test | Ergebnis |
|---|---|---|
| E1 | `konto.html` und `admin.html` ohne Anmeldung: nur Anmeldehinweis, keine geschützten Inhalte, nichts im sessionStorage | bestanden |
| E2 | Schnittstelle mit Publishable Key: `kundenprofile`, `rechnungsadressen`, `bestellungen`, `bestellpositionen`, `admins` → 401 (42501) | bestanden |
| E3 | Inaktive Produkte (`ist_aktiv=eq.false`) → `[]` | bestanden |
| E4 | Startseite: drei Produkte, Preise 79,90 €, 49,90 €, 14,90 €, Buttons freigegeben; Warenkorb leer, LocalStorage leer | bestanden |
| E5 | Netzwerk: nur der eigene Server und die eigene Supabase-Adresse | bestanden |
| E6 | `GET /auth/v1/settings`: Registrierung geschlossen (`disable_signup: true`) | **zunächst nicht erfüllt:** `disable_signup: false`, die Registrierung war beim Test **offen** (E-Mail-Bestätigung aus). Der Projektverantwortliche hat sie danach im Dashboard ausgeschaltet. Nachprüfung (nur lesend, 06.12.2026): `disable_signup: true` → **bestanden**. |

## Testlauf 8 (06.12.2026): echte Konten, manuell durch den Projektverantwortlichen
Ablauf nach `tests/anleitung-konto-admin.md`. Eingetragen ist nur, was der Projektverantwortliche als tatsächlich durchgeführt und erfolgreich gemeldet hat. Testkonten: `admin-test@example.com` (im Dashboard angelegt, Benutzer-ID in `admins` eingetragen) und zwei über die Website registrierte Testkunden mit `@example.com`. Passwörter stehen nirgends im Projekt.

| Nr. | Test | Ergebnis |
|---|---|---|
| P1 | Mindestlänge des Passworts in Supabase auf 8 gestellt | **bestanden** (im Dashboard bestätigt, nachgemeldet) |
| P2 | Admin-Testkonto im Dashboard angelegt, Benutzer-ID in `admins` eingetragen | **bestanden** |
| P2a | Anmeldung des Admins, Admin-Rolle wird erkannt (Zugang zum Admin-Bereich) | **bestanden** |
| P3 | Registrierung zweier Testkunden über die Website (`@example.com` wird angenommen) | **bestanden** |
| P4 | Registrierung mit zu kurzem Passwort und schon vorhandener Adresse: Meldungen | offen (nicht gemeldet) |
| P5 | Registrierung danach wieder geschlossen | **bestanden** (lesend bestätigt: `disable_signup: true`) |
| P6a | Rechnungsadressen anlegen und bearbeiten | **bestanden** |
| P6b | Abmeldung; danach zeigt die Browser-Zurück-Taste keine Kundendaten | **bestanden** |
| P6c | Kunde: Profil ändern und „keine Bestellungen“ im eigenen Konto | offen (nicht gesondert gemeldet) |
| P7a | Admin-Bereich für normale Kunden gesperrt („Kein Zugriff“) | **bestanden** |
| P7b | Kunde: unberechtigte Zugriffe per Konsole | **teilweise bestanden**, siehe Testlauf 9: fremde Profile und Adressen, Preisänderung, Lesen der Admin-Tabelle bestanden. Selbst Admin werden, slug ändern und Löschen per Konsole **bewusst nicht durchgeführt**, abgedeckt durch `rls-test.sql` (P11) |
| P8 | Wechsel zwischen den Kundenkonten ohne Vermischung der angezeigten Kundendaten | **bestanden** |
| P9a | Admin: alle drei Produkte im Admin-Bereich angezeigt | **bestanden** |
| P9b | Admin: Preise, Lagerbestände und Produktbeschreibungen ändern, anschließend im Shop kontrolliert | **bestanden** |
| P9c | Werte danach zurückgesetzt | **bestanden** (lesend bestätigt: Preise 79,90 / 49,90 / 14,90 €, Bestände 25 / 40 / 100, alle aktiv, Kurzbeschreibungen und Beschreibungen wie in `seed.sql`) |
| P9d | Admin: Aktiv-Status, Listeneinträge, technische Daten, gleichzeitige Änderung | offen (nicht gemeldet) |
| P9e | Admin: beide Kunden und ihre Rechnungsadressen im Admin-Bereich angezeigt | **bestanden** |
| P9f | Admin: leere Bestellübersicht angezeigt | **bestanden** |
| P10 | Admin: Grenzen per Konsole (slug, Löschen, Admin-Rechte vergeben und entziehen) | **bewusst nicht per Konsole durchgeführt**, abgedeckt durch `rls-test.sql` (P11). Lesende Admin-Tests bestanden, siehe Testlauf 9 |
| P11 | `rls-test.sql` erneut vollständig ausgeführt; alle temporären Testdaten per `rollback` zurückgenommen | **bestanden** |
| P11a | Security Advisor danach | 0 Errors, **1 Warning** („Leaked Password Protection Disabled“), 0 Suggestions, siehe unten |
| P12 | Authentication → Users: keine fremden Konten | offen (nicht gemeldet) |

**Echter Registrierungsweg:** Mit P3 ist belegt, dass eine echte Registrierung mit Namen über Supabase Auth funktioniert und die Kunden danach im Admin-Bereich erscheinen (das Profil entsteht also auch, wenn Supabase das Konto als `supabase_auth_admin` anlegt). Die Sonderfälle des Profil-Triggers (Konto ohne Namen, Namen nur aus Leerzeichen, 101 Zeichen) sind mit echten Konten nicht getestet, siehe `datenmodell.md`.

### Security Advisor nach Testlauf 8 (06.12.2026)
| Stufe | Anzahl | Einordnung |
|---|---|---|
| Errors | 0 | – |
| Warnings | 1 | **Leaked Password Protection Disabled:** Supabase kann neue Passwörter mit einer Liste bekannt gewordener Passwörter (HaveIBeenPwned) abgleichen. Diese Funktion gibt es laut Projektverantwortlichem im kostenlosen Tarif nicht. **Bewusst akzeptiert** für den Demo-Shop: nur erfundene Testkonten, Registrierung außerhalb der Tests geschlossen, Mindestlänge 8, Testpasswörter einmalig und nur im Passwortmanager. Vor einem echten Betrieb neu bewerten (`TODO.md`). |
| Suggestions | 0 | – |

Die Warnung ist neu gegenüber dem Stand vom Vormittag (0/0/0). Sie betrifft eine Auth-Einstellung, nicht das Datenbankschema. Tabellen, Rechte und RLS sind ohne Befund.

## Testlauf 9 (06.12.2026): Sicherheitstests über die Browser-Konsole, manuell
Durchgeführt vom Projektverantwortlichen mit echten, angemeldeten Supabase-Sitzungen im Browser: ein Testkunde und das Admin-Testkonto. Grundlage waren die Befehle mit `W24Konto.holeClient()` aus der Konsolen-Anleitung vom 06.12.2026. Ausgegeben wurden nur Anzahlen, Namen und Fehlercodes, keine Tokens, Passwörter oder IDs.

| Nr. | Rolle | Test | Ergebnis |
|---|---|---|---|
| Z1 | Kunde | Sitzung beim Server bestätigt (`getUser()`) | **bestanden** |
| Z2 | Kunde | Eigenes Kundenprofil abrufen | **bestanden**: 1 Datensatz, das eigene (erfundene) Testprofil |
| Z3 | Kunde | Fremde Kundenprofile abrufen | **bestanden**: 0 Datensätze |
| Z4 | Kunde | Fremde Rechnungsadressen abrufen | **bestanden**: 0 Datensätze |
| Z5 | Kunde | Eigene Rechnungsadresse abrufen | **bestanden**: 1 Datensatz |
| Z6 | Kunde | Produktpreis ändern (abgesichert mit Preis 0) | **bestanden**: 0 veränderte Datensätze |
| Z7 | Kunde | Administratorentabelle lesen | **bestanden**: 0 Datensätze |
| Z8 | Admin | Kundenprofile abrufen | **bestanden**: 2 Datensätze |
| Z9 | Admin | Rechnungsadressen abrufen | **bestanden**: 2 Datensätze |
| Z10 | Admin | Administratorentabelle lesen | **bestanden**: 1 Datensatz, der eigene Eintrag |

**Bewusst nicht durchgeführt:** direkte Schreibversuche zum Vergeben und Entziehen von Admin-Rechten (als Kunde und als Admin) sowie slug ändern und Produkt löschen per Konsole. Diese Fälle prüft `supabase/tests/rls-test.sql`, das vollständig und erfolgreich ausgeführt wurde und alle Testdaten per `rollback` zurücknimmt (Testlauf 8, P11). Über eine echte Website-Sitzung sind sie damit nicht getestet, nur auf Datenbankebene.

**Einordnung:** Mit Testlauf 9 ist belegt, dass die Zugriffsregeln (RLS) und Rechte (GRANT) auch für echte, über Supabase Auth angemeldete Sitzungen greifen: Kunden sehen nur eigene Daten und können Preise nicht ändern, Admins sehen alle Kundendaten.

### Noch offen nach Testlauf 9
- **Nicht gemeldet:** P4 (Fehlermeldungen der Registrierung mit echter Supabase), P6c (Profiländerung im Kundenkonto, „keine Bestellungen“ im eigenen Konto), P9d (Aktiv-Status, Listeneinträge, technische Daten, gleichzeitige Änderung im Admin), P12 (Nutzerliste auf fremde Konten prüfen).
- **Nur auf Datenbankebene geprüft** (`rls-test.sql`): Admin-Rechte vergeben und entziehen, slug ändern, Produkt löschen.
- **Nur simuliert** (Testlauf 6): Bestellungen mit Inhalt (Positionen, Lieferadresse, Summen). Echt erst mit der Bestellfunktion testbar.
- Sonderfälle des Profil-Triggers mit echten Konten (siehe `datenmodell.md`).
- Optional: Ansicht ohne JavaScript in einem normalen Browser prüfen (D3).

# Öffentliche Fassung für GitHub Pages

## Testlauf 10 (06.12.2026): öffentliche Fassung lokal gebaut und geprüft (automatisiert)
Gebaut mit `scripts/oeffentliche-fassung-bauen.py` in einen Testordner außerhalb des Projekts, mit `--entwuerfe-erlauben` (nur lokal). Danach mit einem lokalen Server so ausgeliefert, dass das Paket wie bei GitHub Pages unter `/werkstatt24-shop/` liegt. **Kein Live-Test auf GitHub Pages**, es wurde nichts veröffentlicht.

| Nr. | Test | Ergebnis |
|---|---|---|
| V1 | Bau des Pakets | **bestanden**: 21 Dateien (9 Seiten), 11 Dateien bewusst ausgeschlossen |
| V2 | Bau ohne `--entwuerfe-erlauben` | **bestanden**: Abbruch (Exit-Code 1), weil Datenschutzhinweis und Impressum Entwürfe sind |
| V3 | Bau in einen nicht leeren Zielordner | **bestanden**: Abbruch |
| V4 | Alle 21 Dateien abrufbar | **bestanden**: Status 200 |
| V5 | Ausgeschlossene Seiten und Skripte (Anmeldung, Registrierung, Admin-Seiten, `konto-basis.js`, `konto.js`, `admin.js`) | **bestanden**: Status 404 |
| V6 | Startseite: Produktdaten aus Supabase | **bestanden**: 79,90 €, 49,90 €, 14,90 €, Buttons freigegeben |
| V7 | Produktseite | **bestanden**: Daten, Bild und Brotkrumen korrekt |
| V8 | Warenkorb und Demo-Bestellung | **bestanden**: Summe mit Versand korrekt, Demo-Bestellung leert den Warenkorb |
| V9 | `konto.html` (Hinweisseite) | **bestanden**: Hinweistext, keine Formulare, nur `app.js`, kein Sitzungsspeicher, keine Cookies |
| V10 | Keine Formulare, Eingabefelder, Passwortfelder oder Anmeldelogik im Paket | **bestanden** (`signInWithPassword` nur in der unveränderten Bibliothek supabase-js) |
| V11 | `noindex` und gleich lautende CSP auf allen Seiten | **bestanden** |
| V12 | Alle relativen Links und Anker vorhanden, keine Links auf ausgeschlossene Seiten | **bestanden** |
| V13 | 320 px Breite, Konsole | **bestanden**: kein seitliches Scrollen, keine Fehler |

**Negativtests** (absichtlich fehlerhafte Kopien von `website/`, jeweils Abbruch mit Exit-Code 1 erwartet):

| Nr. | Fehler | Ergebnis |
|---|---|---|
| N1 | Unbekannte neue Datei | **bestanden**: Abbruch |
| N2 | Formular mit Eingabefeld auf einer öffentlichen Seite | **bestanden**: Abbruch |
| N3 | Link auf `anmelden.html` | **bestanden**: Abbruch |
| N4 | Fehlendes `noindex` | **bestanden**: Abbruch |
| N5 | Zielordner innerhalb von `website/` | **bestanden**: Abbruch |

**Lokale Vollversion (Regression, Port 8765):** Anmeldeseite mit E-Mail- und Passwortfeld, Registrierung zeigt „zurzeit geschlossen“, Kundenkonto und Admin-Kunden ohne Anmeldung nur mit Anmeldehinweis, Shoppreise korrekt, keine Konsolenfehler: **bestanden**. Anmeldung mit echten Konten wurde dabei nicht erneut getestet (siehe Testlauf 8).

**Workflow:** `.github/workflows/pages.yml` nur lokal geprüft (YAML gültig). Der erste echte Lauf auf GitHub steht aus (siehe `TODO.md`).

# Statistik (Webanalyse), Aufgabe 2: Tabelle in Supabase

## Testlauf 11 (06.12.2026): SQL in Supabase ausgeführt (manuell, Projektverantwortlicher)
Ausgeführt vom Projektverantwortlichen im SQL-Editor von Supabase. Die Ergebnisse wurden anhand von Screenshots gemeinsam mit ChatGPT kontrolliert. Claude hat kein SQL ausgeführt.

| Nr. | Schritt | Ergebnis |
|---|---|---|
| T1 | `supabase/statistik.sql` | **ausgeführt, bestanden**: vollständig gelaufen, einschließlich der eingebauten Selbstprüfung (Struktur, Regeln, Trigger, Rechte, RLS, keine Publikation). Ein erster Lauf war an einem mehrdeutigen Operator (`text || "char"`, Fehler 42725) abgebrochen und hatte nichts gespeichert. Nach der Korrektur (`attidentity::text`) lief das Skript vollständig. |
| T2 | `supabase/tests/statistik-test.sql` | **ausgeführt, bestanden**: „Alle Statistik-Tests bestanden“. Alle Testdaten wurden per `rollback` zurückgenommen. Die id-Zähler von `statistik_ereignisse` sind dabei weitergelaufen (akzeptiert). |
| T3 | `supabase/tests/rls-test.sql` (Regression) | **ausgeführt, bestanden**: Die bisherigen Zugriffsregeln sind unverändert. Testdaten zurückgenommen. |
| T4 | Erweiterung `pg_cron` | **verfügbar und eingeschaltet** (Dashboard → Integrations → Cron), und zwar in unserem konkreten Projekt im kostenlosen Tarif (Free). Das war vorher nur vermutet. |
| T5 | `supabase/statistik-loeschjob.sql` | **ausgeführt, bestanden**: Job-ID 1, Name `statistik-aufraeumen`, Zeitplan `17 * * * *`, `active = true`, ausführende Rolle `postgres`. |
| T6 | Security Advisor danach | 0 Errors, **1 Warning** („Leaked Password Protection Disabled“, bekannt und akzeptiert, siehe Testlauf 8), 0 Suggestions. **Keine neue Warnung** durch die Statistik. |
| T7 | Erster automatischer Lauf des Cron-Jobs | **offen**: Der Job ist eingerichtet, das ist aber noch kein Beleg für eine erfolgreiche Ausführung. Zu prüfen im Ausführungsprotokoll (`cron.job_run_details`, Status `succeeded`), siehe unten. |

**Kontrolle des Cron-Laufs (offen, durch den Projektverantwortlichen, nur lesend):**
```sql
select status, start_time, end_time, return_message
  from cron.job_run_details
 where jobid in (select jobid from cron.job where jobname = 'statistik-aufraeumen')
 order by start_time desc limit 5;
```
Erwartet: mindestens ein Eintrag mit `status = 'succeeded'` nach Minute 17 einer vollen Stunde.

**Erste Kontrolle (06.12.2026, Projektverantwortlicher, gemeinsam mit ChatGPT):** Die Abfrage für Job-ID 1 lief fehlerfrei, lieferte aber **noch keine Zeilen**. Der erste automatische Lauf ist damit weiterhin **nicht bestätigt** (T7 bleibt offen). Das ist kein Hindernis für die weitere Entwicklung. Die Kontrolle wird später wiederholt (`TODO.md`).

## Testlauf 12 (06.12.2026): API-Rechte als anonymer Besucher (automatisiert, nur lesend)
Durchgeführt von Claude per Skript, nur mit **GET**-Anfragen an die REST-Schnittstelle. Gesendet wurde nur der Header `apikey` mit dem öffentlichen Publishable Key aus `website/js/supabase-config.js`, **ohne `Authorization`-Header**. Es wurde nichts eingetragen, geändert oder gelöscht. Schlüssel, Project URL und Tokens wurden nicht ausgegeben. Die Löschfunktion im Schema `privat` wurde absichtlich nicht aufgerufen.

| Nr. | Anfrage | Erwartung | Ergebnis |
|---|---|---|---|
| API1 | `produkte` lesen (`slug, ist_aktiv`) | aktive Produkte | **bestanden**: HTTP 200, 3 Produkte, alle `ist_aktiv = true` |
| API2 | `produkte` mit `ist_aktiv = false` | keine Zeilen (RLS) | **bestanden**: HTTP 200, 0 Zeilen |
| API3 | `produkt_infos` lesen | lesbar | **bestanden**: HTTP 200 |
| API4 | `produkt_daten` lesen | lesbar | **bestanden**: HTTP 200 |
| API5 | `statistik_ereignisse` lesen | verweigert | **bestanden**: HTTP 401, Code 42501 „permission denied for table statistik_ereignisse“ |
| API6 | `statistik_ereignisse` zählen (`select=count`) | verweigert | **bestanden**: HTTP 401, 42501 |
| API7 | `rpc/statistik_kennzahlen` | verweigert | **bestanden**: HTTP 401, 42501 „permission denied for function“ |
| API8 | `rpc/statistik_trichter` | verweigert | **bestanden**: HTTP 401, 42501 |
| API9 | `rpc/statistik_ereignisse_uebersicht` | verweigert | **bestanden**: HTTP 401, 42501 |
| API10 | `rpc/statistik_produkte` | verweigert | **bestanden**: HTTP 401, 42501 |
| API11 | `rpc/statistik_kennzahlen` mit `p_bis` | verweigert | **bestanden**: HTTP 401, 42501 |

**Ergebnis zum offenen technischen Punkt:** Lesende Anfragen funktionieren mit dem Publishable Key im Header `apikey` **ohne** `Authorization`-Header (API1–API4). Ob das auch für das **Eintragen** von Statistikereignissen (POST) gilt, ist noch **nicht** geprüft, weil in diesem Testlauf nichts eingetragen werden durfte. Das wird in Aufgabe 3 mit dem Test-Server bzw. nach Freigabe mit der echten Datenbank geprüft.

### Noch offen nach Testlauf 11 und 12
- Erster automatischer Cron-Lauf (T7): Ausführungsprotokoll kontrollieren.
- Eintragen als anon über die echte REST-Schnittstelle (POST, nur `apikey`) sowie als angemeldeter Kunde und Admin: erst in Aufgabe 3, nach Freigabe. Bisher nur im SQL-Test mit nachgestellten Rollen geprüft (T2).
- Gleichzeitige Anfragen (Mengenbremsen, doppelte IDs): nur statisch bewertet, nicht getestet.
