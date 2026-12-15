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
| T7 | Erster automatischer Lauf des Cron-Jobs | **bestanden (06.12.2026)**: Im Ausführungsprotokoll (`cron.job_run_details`) steht für den ersten automatischen Lauf der Status `succeeded`, siehe „Zweite Kontrolle“ unten. |

**Kontrolle des Cron-Laufs (durch den Projektverantwortlichen, nur lesend):**
```sql
select status, start_time, end_time, return_message
  from cron.job_run_details
 where jobid in (select jobid from cron.job where jobname = 'statistik-aufraeumen')
 order by start_time desc limit 5;
```
Erwartet: mindestens ein Eintrag mit `status = 'succeeded'` nach Minute 17 einer vollen Stunde.

**Erste Kontrolle (06.12.2026, Projektverantwortlicher, gemeinsam mit ChatGPT):** Die Abfrage für Job-ID 1 lief fehlerfrei, lieferte aber **noch keine Zeilen**. Der erste automatische Lauf ist damit weiterhin **nicht bestätigt** (T7 bleibt offen). Das ist kein Hindernis für die weitere Entwicklung. Die Kontrolle wird später wiederholt (`TODO.md`).

**Zweite Kontrolle (06.12.2026, Projektverantwortlicher, SQL-Editor, nur lesend):** Der erste automatische Lauf des Jobs `statistik-aufraeumen` ist im Ausführungsprotokoll vorhanden, Status **`succeeded`**. **T7 ist damit bestätigt.** Belegt ist, dass der Job automatisch startet und fehlerfrei durchläuft. Wie viele Zeilen er gelöscht hat, ist damit nicht belegt (zu diesem Zeitpunkt gab es keine Ereignisse älter als 29 Tage). Bleibt gültig: Ist das Projekt pausiert, läuft der Job nicht (siehe `implementierungsplan.md`, Abschnitt 17).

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
- ~~Erster automatischer Cron-Lauf (T7): Ausführungsprotokoll kontrollieren.~~ **Erledigt am 06.12.2026: Status `succeeded`.**
- ~~Eintragen als anon über die echte REST-Schnittstelle (POST, nur `apikey`)~~ **erledigt in Testlauf 14 (P1–P6, HTTP 201).** Eintragen als angemeldeter Kunde und Admin: weiterhin offen (`tests/anleitung-statistik.md`). Bisher nur im SQL-Test mit nachgestellten Rollen geprüft (T2).
- Gleichzeitige Anfragen (Mengenbremsen, doppelte IDs): nur statisch bewertet, nicht getestet.

## Testlauf 13 (06.12.2026): Banner und Tracking mit nachgebauter Schnittstelle (simuliert, Claude)
**Aufbau:** Zwei Testkopien im Arbeitsordner von Claude (nicht im Projekt): die lokale Vollversion und die mit dem Bauskript gebaute öffentliche Fassung (im Unterverzeichnis `/werkstatt24-shop/`). In jede Shopseite wurde ein Testskript eingefügt, das POST-Anfragen an `statistik_ereignisse` abfängt, protokolliert und mit einstellbaren Antworten beantwortet (201, 409, 403, 500, Netzwerkfehler, hängende Anfrage). **Keine dieser Anfragen erreichte Supabase.** Produktdaten wurden normal (nur lesend) aus Supabase geladen. In der lokalen Kopie ersetzte eine Attrappe `konto-basis.js`, um Besucher, Kunde, Admin, Fehler und Zeitlimit nachzustellen. Ergebnis aus Netzwerkprotokoll, LocalStorage und Seitenzustand, ohne Header-Werte auszugeben.

| Nr. | Test | Ergebnis |
|---|---|---|
| B1 | Erster Besuch | **bestanden**: Banner sichtbar, LocalStorage und SessionStorage leer, keine Anfrage an `statistik_ereignisse`, Fußzeilen-Knopf eingeblendet |
| B2 | Ablehnen | **bestanden**: Nur `werkstatt24-einwilligung` (`statistik: false`) gespeichert. In den Warenkorb, Plus, Minus, Entfernen und Demo-Bestellung funktionieren unverändert, keine einzige Statistik-Anfrage |
| B3 | Annehmen und Einkauf | **bestanden**: 13 Ereignisse, alle sechs Typen, jedes genau wie ausgelöst: page_view je Seite, view_item einmal, add_to_cart bei „In den Warenkorb“ und „Plus“ (Menge 1), remove_from_cart bei „Minus“ (1) und „Entfernen“ (bisherige Menge 2), view_cart nur einmal (nicht erneut bei der Prüfung vor der Bestellung), purchase mit dem Warenkorb vor dem Leeren. `folge` 1–13 lückenlos, 13 verschiedene `ereignis_id`, eine Sitzung. Beträge: view_cart 9480 Cent (über 50 €, ohne Versand), purchase 3470 Cent (2 × 14,90 € + 4,90 € Versand). Inhalt nur erlaubte Felder. Header nur `apikey` (Publishable Key), `Content-Type`, `Prefer`, kein `Authorization`. `keepalive`, `credentials: omit`, `referrerPolicy: no-referrer` |
| B4 | Widerruf | **bestanden**: `werkstatt24-statistik-sitzung` gelöscht, danach keine Anfrage mehr |
| B5 | Mehrere Tabs | **bestanden**: Zustimmung in Tab A schließt das Banner in Tab B, ohne nachträgliches page_view oder view_item in B. Gemeinsame Sitzungs-ID, `folge` läuft weiter. Widerruf in A bricht eine hängende Anfrage in B nach 49 ms ab, keine Wiederholung, weitere Klicks in B senden nichts |
| B6 | Inaktivität | **bestanden**: `zuletzt` auf vor 31 Minuten gesetzt → neue Sitzungs-ID, `folge` = 1 |
| B7 | Ablauf und ungültige Einwilligung | **bestanden**: `bis` in der Vergangenheit, falsche Version, kaputtes JSON, falscher Typ, `bis` mehr als 30 Tage in der Zukunft → nicht erlaubt, keine Anfrage. Läuft die Einwilligung zwischen erstem Versuch und Wiederholung ab, gibt es keine Wiederholung |
| B8 | Reihenfolge | **bestanden**: Erste Anfrage hängt, eine zweite entsteht 0,5 s später. Die zweite (folge 2) kommt sofort an, die erste wird nach 8 s abgebrochen und mit derselben `ereignis_id` und folge 1 wiederholt |
| B9 | Fehler und Zeitlimit | **bestanden**: 500 und Netzwerkfehler → genau eine Wiederholung mit gleicher ID und folge. Zweimal 500 → keine dritte Anfrage. 409 (Duplikat) → gilt als erfasst, keine Wiederholung. 403 → verworfen, keine Wiederholung. Widerruf vor der Wiederholung → keine Wiederholung. Der Shop zeigt in allen Fällen nur seine normalen Meldungen, keine Fehler |
| B10 | Rollen (Attrappe) | **bestanden**: Besucher → `fetch` ohne Anmeldung. Kunde → nur über den angemeldeten Client (Felder wie beim Besucher). Admin → Rolle `aus`, keine Anfrage, keine Sitzungs-ID. Fehler der Rollenprüfung → `aus`, keine Anfrage, keine Sitzungs-ID. Rollenprüfung dauert 9,5 s → die wartenden Ereignisse werden verworfen, keine Anfrage, keine Sitzungs-ID |
| B11 | Abmeldung und Benutzerwechsel (Attrappe) | **bestanden**: Nach `SIGNED_OUT` ist die Rolle sofort `offen`, ein Klick wartet im Arbeitsspeicher, nach der neuen Prüfung als Besucher gesendet. Wechsel zu einem Admin → Rolle `aus`, keine Anfrage |
| B12 | Konto-, Admin- und Rechtsseiten | **bestanden**: laden `einwilligung.js`, aber kein `statistik.js` (statisch geprüft auf allen 15 Seiten, im Browser auf `konto.html`, `datenschutz.html` und der Hinweisseite der öffentlichen Fassung) |
| B14 | Bisheriger Shop | **bestanden**: Produktdaten, In den Warenkorb, Höchstmenge 10 (Klick an der Grenze meldet nichts an die Statistik), Prüfung vor dem Absenden, Demo-Bestellung. Echte lokale Seiten (Port 8765, ohne Zustimmung): `konto.html` zeigt „Bitte melde dich an“ wie bisher, Warenkorbseite mit echtem `konto-basis.js` → Rolle Besucher, keine Anfrage an Auth oder Statistik, SessionStorage leer, keine Konsolenfehler |
| R1 | Rückkehr aus dem Zwischenspeicher | **teilweise**: mit nachgestelltem `pageshow` (`persisted: true`): Rolle sofort `offen`, danach neues page_view und view_cart. Ein echter Zwischenspeicher-Fall ließ sich im Test-Browser nicht erzeugen (Seite wurde neu geladen, dabei genau ein page_view) |
| A1 | Barrierefreiheit | **bestanden**: Banner mit `role="region"` und Überschrift, steht im Quelltext direkt nach dem Sprunglink (Tab 2 erreicht das Banner). Mit der Tastatur: Enter auf „Ablehnen“ → Fokus auf den Hauptinhalt. Öffnen über die Fußzeile → Fokus auf die Überschrift, nach „Annehmen“ zurück auf den Fußzeilen-Knopf. Ansage über `role="status"`. Bei 320 px kein seitliches Scrollen (Breite 320), „Ablehnen“ und „Annehmen“ je 130 × 53 px, gleich gestaltet, bleiben beim Scrollen im Banner sichtbar. Fußzeilen-Knopf 26 px hoch |
| D1 | Öffentliche Fassung | **bestanden**: Paket gebaut (23 Dateien, 9 Seiten), Shopseiten ohne `konto-basis.js` und `statistik-konto.js`, kein `W24Konto`, Rolle sofort Besucher. Aufruf mit `?test=1#produkte` im Unterverzeichnis → `seitenpfad` `/index.html` |
| D2 | Fehlertests des Bauskripts | **bestanden**: Bricht in allen 17 Fällen ab: Auswertungsfunktion, `Authorization` oder `access_token` im öffentlichen JavaScript; `einwilligung.js` fehlt (Rechtsseite, Produktseite); `statistik.js` auf Nicht-Shopseite (Impressum, Vorlage Bildnachweis) oder fehlt auf Shopseite; eine `data-nur-lokal`-Zeile zu wenig oder zu viel; `konto-basis.js` ohne Markierung oder auf einer Nicht-Shopseite; Link auf `admin-statistik.html`; neue Datei ohne Entscheidung; bestehende Prüfungen (Formular, `W24Konto`). Ohne `--entwuerfe-erlauben` bleibt der Bau wegen der Entwürfe gesperrt |

## Testlauf 14 (06.12.2026): kontrollierte Tests gegen Supabase als anon (automatisiert, Claude)
Freigegeben vom Projektverantwortlichen. Nur fiktive Testereignisse, nur als anonymer Besucher (Header `apikey` mit dem Publishable Key, **kein** `Authorization`-Header). Schlüssel und Project URL wurden nicht ausgegeben. Keine Anmeldung mit echten Konten. **Die Testdaten wurden nicht gelöscht** (das macht der Projektverantwortliche mit `supabase/pruefung/statistik-testdaten-entfernen.sql`).

**Test-Sitzungs-IDs (zum späteren Entfernen):**

| Sitzungs-ID | Herkunft | Erwartete Zeilen |
|---|---|---|
| `00000000-0000-4000-8000-000000000601` | API-Skript (P1–P6), Ereignis-IDs `…0000000007xx`, Bestell-ID `…000000000801` | 6 |
| `1fd7f8d1-c03c-4d1f-81a8-d5776f8d7f8c` | Browser-Durchlauf auf der lokalen Website (Port 8765), zufällig erzeugt | 11 |
| | **zusammen** | **17** |

**API-Tests (Skript, REST-Schnittstelle):**

| Nr. | Anfrage | Ergebnis |
|---|---|---|
| P1–P6 | Je ein gültiges Ereignis aller sechs Typen (page_view, view_item, add_to_cart, remove_from_cart, view_cart, purchase) | **bestanden**: je HTTP 201. **Damit belegt: Eintragen als anon funktioniert nur mit `apikey`, ohne `Authorization`.** |
| P7 | gleiche `ereignis_id` noch einmal | **bestanden**: HTTP 409, 23505 (zählt in der Website als erfasst) |
| P8 | Seitenpfad `/admin.html` | **bestanden**: HTTP 400, 23514 |
| P9 | Seitenpfad mit `?x=1` | **bestanden**: HTTP 400, 23514 |
| P10 | `erfasst_am` selbst setzen | **bestanden**: HTTP 401, 42501 (kein Spaltenrecht) |
| P11 | unbekannter Typ | **bestanden**: HTTP 401, 42501 (RLS) |
| P12 | zusätzliches Feld `email` | **bestanden**: HTTP 400, PGRST204 (Spalte gibt es nicht) |
| P13 | Eintragen mit `return=representation` | **bestanden**: HTTP 401, 42501 (anon darf nicht lesen, nichts eingetragen) |
| P14 | Testsitzung lesen (GET) | **bestanden**: HTTP 401, 42501 |
| P15 | Testsitzung ändern (PATCH) | **bestanden**: HTTP 401, 42501 |
| P16 | Testsitzung löschen (DELETE) | **bestanden**: HTTP 401, 42501 |
| P17 | `rpc/statistik_kennzahlen` (POST) | **bestanden**: HTTP 401, 42501 |

**Browser-Durchlauf (lokale Website, echte Datenbank):** Annehmen, auf der Startseite ein Produkt in den Warenkorb, Produktseite aufrufen und hineinlegen, Warenkorb: Plus, Minus, Entfernen, Demo-Bestellung. Ergebnis: Sitzung mit `folge` 1–11. Die sechs Anfragen der Warenkorbseite (page_view, view_cart, add_to_cart, remove_from_cart zweimal, purchase) sind laut Browser mit **HTTP 201** angenommen. Die fünf Anfragen von Start- und Produktseite sind laut Sitzungszähler gesendet, ihr Status ließ sich nach dem Seitenwechsel nicht mehr auslesen. Danach im Test-Browser „Ablehnen“ gewählt.

### Noch offen nach Testlauf 13 und 14
- **Projektverantwortlicher:** Kontrolle der Zeilen und Tests mit echten Konten nach `tests/anleitung-statistik.md`: Kunde angemeldet wird erfasst, Admin angemeldet nicht, Abmelden, Konsolen-Tests als Kunde und Admin, Security Advisor.
- Testdaten der Tabelle oben (17 Zeilen) und der eigenen Tests mit `supabase/pruefung/statistik-testdaten-entfernen.sql` entfernen.
- Echte Rückkehr aus dem Browser-Zwischenspeicher (Zurück-Taste) in einem normalen Browser prüfen.
- ~~Erster automatischer Cron-Lauf (T7)~~ erledigt: am 06.12.2026 mit Status `succeeded` bestätigt (Testlauf 11, „Zweite Kontrolle“).
- Gleichzeitige Anfragen gegen die echte Datenbank (Mengenbremsen) weiterhin nur statisch bewertet.

## Testlauf 15 (06.12.2026): manuelle Tests mit echten Testkonten (Projektverantwortlicher)
Durchgeführt vom Projektverantwortlichen im Browser auf der lokalen Website (Port 8765), begleitet von ChatGPT. Dokumentiert sind nur die gemeldeten, tatsächlich bestätigten Ergebnisse. Testkonten: Kunde A, Kunde B (beide `@example.com`) und das Admin-Testkonto. Keine Passwörter, Tokens, Benutzer-IDs oder E-Mail-Adressen im Protokoll. Den Datenbankbestand hat der Projektverantwortliche im SQL-Editor gezählt (nur lesend).

| Nr. | Test | Ergebnis | Bestand danach |
|---|---|---|---|
| M1 | Einwilligungsbanner | **bestanden**: visuell geprüft und akzeptiert. Gleichwertige Schaltflächen, verständliche Informationen, passendes Design. | – |
| M2 | Ablehnen | **bestanden**: Shop und Warenkorb funktionieren weiter, „Datenschutz-Einstellungen“ in der Fußzeile vorhanden. Kein neues Ereignis. | 17 (unverändert) |
| M3 | Zustimmen (Besucher) | **bestanden**: vier neue Ereignisse: page_view, add_to_cart, remove_from_cart, purchase. Sitzungs-ID `17e53384-2ece-4251-a3b8-581826a8a000`. | 21 |
| M4 | Widerruf | **bestanden**: Nach weiteren Klicks im Shop kein neues Ereignis. | 21 (unverändert) |
| M5 | Angemeldet als Kunde A | **bestanden**: sechs neue Ereignisse mit `folge` 1–6. Sitzungs-ID `5df11383-01b6-46bc-b2d2-110a1943ff2e`. Die Ereignisse mit `folge` 2 und 3 kamen in umgekehrter zeitlicher Reihenfolge beim Server an. Die Spalte `folge` erlaubt die richtige Reihenfolge trotzdem (so geplant, siehe `implementierungsplan.md`). | 27 (rechnerisch) |
| M6 | Erster Wechsel von Kunde A zum Admin | **ungeklärte Abweichung**: vier zusätzliche Ereignisse in derselben Sitzung (`5df11383-…`), `folge` 7–10. Die Ursache ist nicht bestätigt, siehe „Untersuchung zu M6“ unten. | 31 |
| M7 | Wiederholung, Admin im selben Tab bestätigt angemeldet | **bestanden**: Produktseite geöffnet, Produkt in den Warenkorb gelegt, Warenkorb geöffnet. Kein neues Ereignis. **Der Admin-Ausschluss in der Benutzeroberfläche wirkt in diesem Fall.** | 31 (unverändert) |
| M8 | Nach Abmeldung des Admins | **bestanden**: Startseite und Produktseite geöffnet. Drei neue Ereignisse, die Erfassung ist wie erwartet wieder aktiv. Die Ereignisse gehören zur bestehenden Sitzung `5df11383-…` (nachträglich mit Abfrage 1 ermittelt). | 34 |
| M9 | Kunde B: Konto, Abmelden, Zurück-Taste | **bestanden**: Nach Abmelden und Zurück-Taste erschien „Bitte melde dich an“ statt der Kundendaten. | – |
| M10 | Security Advisor | **bestanden**: 0 Fehler, 1 Warnung, 0 Hinweise. Die Warnung ist nur die bekannte, akzeptierte „Leaked Password Protection Disabled“. | – |

**Anmerkung zu M3 (Deutung, nicht bestätigt):** Unter den vier Ereignissen ist kein view_cart. Das passt zur Umsetzung, wenn die Zustimmung auf der Warenkorbseite gegeben wurde. view_cart wird nur bei der ersten Prüfung eines Seitenaufrufs gemeldet, und vor der Zustimmung wird nichts erfasst, auch nicht nachträglich. Nach der Zustimmung entsteht sofort das page_view der offenen Seite. Ob es so war, zeigt die Spalte `seitenpfad` (Abfrage unten).

### Untersuchung zu M6 (Claude, nur lesend, 06.12.2026)
Gelesen wurden `statistik.js`, `statistik-konto.js`, `konto-basis.js` und `supabase-js-2.120.0.js`. Nichts wurde geändert, kein SQL ausgeführt.

**Was feststeht:**
1. **Die vier Ereignisse wurden nicht mit einer Admin-Anmeldung gespeichert, soweit die RLS-Regel wirkt.** Für angemeldete Nutzer gilt beim Eintragen `with check (not (select privat.ist_admin()))`. Im SQL-Test (Testlauf 11) lehnt die Datenbank einen nachgestellten Admin ab. Die gespeicherten Zeilen stammen also mit hoher Wahrscheinlichkeit aus einem Tab, der in diesem Moment als **Besucher** (ohne Anmeldung) oder als **Kunde A** galt. Die Tabelle speichert keine Benutzerdaten, das lässt sich an den Zeilen selbst deshalb nicht unterscheiden.
2. **Die Statistik-Sitzung gehört dem Browser, nicht dem Konto.** Sie liegt im LocalStorage, gilt für alle Tabs und bleibt bei An- und Abmeldung gleich. Dass `folge` 7–10 in derselben Sitzung wie Kunde A liegen, ist darum erwartet und kein Hinweis auf einen Fehler.
3. **Die Anmeldung gilt nur im jeweiligen Tab** (sessionStorage). supabase-js meldet An- und Abmeldungen über einen `BroadcastChannel` zwar an andere Tabs. Dort löst das in `statistik-konto.js` eine neue Prüfung aus, die aber die **eigene** Anmeldung des Tabs liest. Ein Tab, in dem Kunde A angemeldet ist, bleibt also „Kunde“, auch wenn sich in einem anderen Tab der Admin anmeldet. Das ist so gewollt (Regel „Anmeldung gilt nur im jeweiligen Tab“).
4. **Neue Seitenaufrufe sind sicher:** Jede Shopseite startet mit der Rolle „offen“. Ereignisse warten dann im Arbeitsspeicher und werden bei einem Admin verworfen. Das bestätigt M7.

**Plausible Erklärungen (nicht bestätigt):**
- **a) Klicks zwischen Abmeldung und Admin-Anmeldung.** Nach dem Abmelden von Kunde A gilt der Tab als Besucher. Wurden vor der Admin-Anmeldung Shopseiten geöffnet oder Produkte in den Warenkorb gelegt, entstehen Ereignisse (wie in M8). Das wäre korrektes Verhalten.
- **b) Klicks in einem anderen Tab.** Wurde der Admin in einem neuen Tab angemeldet, aber in einem älteren Tab weitergeklickt, zählt dieser Tab als Kunde A bzw. als Besucher. Das ist die bekannte, akzeptierte Grenze „Admin in einem anderen Tab ohne Anmeldung wird als Besucher gezählt“ (`implementierungsplan.md`, Abschnitt 17).
- **c) Kein Hinweis auf einen Fehler im Code**, der im selben Tab nach einer bestätigten Admin-Anmeldung sendet. Geprüft sind: Rolle beim Seitenstart, Rückkehr aus dem Zwischenspeicher (neue Prüfung, vorher Rolle „offen“), Abmelde- und Anmeldeereignisse. Ausschließen lässt sich ein Fehler damit aber nicht.

**So lässt sich das klären (nur lesend, durch den Projektverantwortlichen):** Abfrage 2 unten zeigt für `folge` 1–10 Typ, Seite, Produkt und Uhrzeit. Liegen die Uhrzeiten von 7–10 vor der Admin-Anmeldung oder passen die Seiten zu Klicks im alten Tab, ist a) oder b) bestätigt. Sonst: Szenario im selben Tab gezielt wiederholen (Kunde A abmelden, sofort als Admin anmelden, ohne Shopseiten dazwischen, danach im selben Tab klicken) und den Bestand vor und nach jedem Schritt zählen.

### Admin-Ausschluss: Oberfläche ≠ REST-Schnittstelle
- **Geprüft ist (M7):** Die Website selbst sendet bei bestätigter Admin-Anmeldung im selben Tab nichts (Rolle „aus“).
- **Geprüft ist (Testlauf 11, SQL):** Die Datenbank lehnt einen **nachgestellten** Admin (`set local role authenticated` mit JWT-Angaben) beim Eintragen ab.
- **Nicht geprüft:** eine **direkte, angemeldete POST-Anfrage eines echten Admins** an die REST-Schnittstelle. Würde sie getestet, dann nur abgesichert (zum Beispiel mit einem Sitzungs-ID-Wert, der danach gezielt entfernt wird, oder mit einem absichtlich ungültigen Wert). Das bleibt ein offener Einzeltest.

### Testdaten (bleiben vorerst erhalten)
Die Testereignisse werden **nicht** gelöscht. Sie dienen in Aufgabe 4 zur Prüfung des Dashboards. Die gezielte Löschung erfolgt erst in Aufgabe 5 mit `supabase/pruefung/statistik-testdaten-entfernen.sql`.

| Sitzungs-ID | Herkunft | Zeilen (laut Zählung) |
|---|---|---|
| `00000000-0000-4000-8000-000000000601` | Testlauf 14, API | 6 |
| `1fd7f8d1-c03c-4d1f-81a8-d5776f8d7f8c` | Testlauf 14, Browser | 11 |
| `17e53384-2ece-4251-a3b8-581826a8a000` | M3 | 4 |
| `5df11383-01b6-46bc-b2d2-110a1943ff2e` | M5 (6), M6 (4) und M8 (3) | 13 |
| | **zusammen (4 Sitzungen)** | **34** |

**Abschließende Kontrolle (06.12.2026, Projektverantwortlicher, Abfrage 1, nur lesend):** Die Tabelle enthält genau diese **vier Sitzungen mit zusammen 34 Ereignissen** (6 + 11 + 4 + 13). Es gibt keine fünfte Sitzung. Die drei Ereignisse aus M8 liegen in der Sitzung `5df11383-…`. Für die Löschung in Aufgabe 5 gilt deshalb: `v_ids` = diese vier IDs, `v_erwartet` = 34, sofern bis dahin keine weiteren Tests hinzukommen (sonst vorher Vorschau neu ausführen).

**Abfrage 1: alle Sitzungen im Überblick (nur lesen, SQL-Editor).** Damit wurde die Sitzung aus M8 ermittelt (Ergebnis siehe oben).

```sql
select sitzung_id,
       count(*)                          as ereignisse,
       min(folge)                        as folge_von,
       max(folge)                        as folge_bis,
       string_agg(distinct typ, ', ')    as typen,
       min(erfasst_am)                   as erstes,
       max(erfasst_am)                   as letztes
from public.statistik_ereignisse
group by sitzung_id
order by min(erfasst_am);
```

**Abfrage 2: Einzelheiten zu M3, M5, M6 und M8 (nur lesen).**

```sql
select sitzung_id, folge, typ, seitenpfad, produkt_slug, menge,
       artikel_anzahl, wert_cent, wert_angezeigt_cent, erfasst_am, id
from public.statistik_ereignisse
where sitzung_id in ('17e53384-2ece-4251-a3b8-581826a8a000',
                     '5df11383-01b6-46bc-b2d2-110a1943ff2e')
   or erfasst_am > (select max(erfasst_am) from public.statistik_ereignisse
                    where sitzung_id = '5df11383-01b6-46bc-b2d2-110a1943ff2e'
                      and folge = 10)
order by erfasst_am, id;
```

Die Spalte `id` ist die Eingangsreihenfolge beim Server, `folge` die Reihenfolge im Browser (siehe M5).

### Noch offen nach Testlauf 15
- Ursache der vier Ereignisse in M6 klären (Abfrage 2, gegebenenfalls gezielte Wiederholung).
- ~~Sitzungs-ID aus M8 ermitteln~~ erledigt: gehört zu `5df11383-…`, insgesamt 4 Sitzungen, 34 Ereignisse.
- Direkte, angemeldete POST-Anfrage eines echten Admins an die REST-Schnittstelle (nur abgesichert, siehe oben).
- Aus `tests/anleitung-statistik.md` nicht gemeldet und darum offen: Konsolen-Tests als Kunde (Schritt 2: Lesen, Ändern, Löschen, Auswertung), Prüfung von `W24Statistik.zustand()` und des `Authorization`-Headers, Wechsel Admin → Kunde im selben Tab (Schritt 5), Zurück-Taste bei der Statistik (Schritt 6; M9 betrifft das Kundenkonto).
- Testdaten (34 Zeilen in 4 Sitzungen) erst in Aufgabe 5 entfernen.
- **Alle offenen Punkte dieses Abschnitts werden in Aufgabe 5 übernommen. Sie sind nicht bestanden, sondern nicht durchgeführt bzw. ungeklärt.**

# Statistik (Webanalyse), Aufgabe 4: Dashboard

## Testlauf 16 (06.12.2026): Statistik-Dashboard mit nachgebauter Schnittstelle (simuliert, Claude)
**Aufbau:** Testkopie von `website/` mit einer nachgebauten Supabase-Schnittstelle (nur im Testordner, nicht im Projekt). Sie beantwortet Anmeldung, Admin-Prüfung und die vier Auswertungsfunktionen mit **erfundenen** Zahlen (zum Beispiel 1.234 Seitenaufrufe, 1.234,56 € Demo-Umsatz). Erfundene Sitzungen mit Benutzer-IDs der Form `00000000-0000-4000-8000-0000000009xx` und `@example.com`. Die echten Zahlen aus Supabase wurden **nicht** angezeigt, weil Claude sich nicht mit echten Konten anmeldet.

| Nr. | Test | Ergebnis |
|---|---|---|
| D1 | Besucher (ohne Anmeldung) öffnet `admin-statistik.html` | bestanden: „Bitte melde dich an“, Link `anmelden.html?ziel=admin-statistik.html`, **0 Anfragen** an Supabase |
| D2 | Kunde angemeldet | bestanden: „Kein Zugriff“, nur `/auth/v1/user` und `admins`, **kein** Aufruf einer Auswertungsfunktion |
| D3 | Admin angemeldet, volle Daten | bestanden: 8 Kacheln mit den erwarteten Werten und deutschen Formaten (1.234; 75,0 %; 33,3 %; 1.234,56 €), Zusatztexte („3 von 4 Sitzungen“), Trichter mit Balken und Tabelle, Ereignistabelle (6 Zeilen), Produkttabelle (inaktives Produkt gekennzeichnet), Hinweis „Demo-Bestellungen mit Betragsabweichung …: 1“, Zeitraum. Genau 4 `rpc`-Anfragen, **0 Anfragen an `statistik_ereignisse`**, keine Konsolenfehler, Balkenbreite trotz CSP gesetzt |
| D4 | Leere Daten (Quoten NULL) | bestanden: Nullen, Quoten als „–“ mit „noch keine Daten“, Hinweis auf fehlende Daten, nirgends „NaN“ oder „null“ |
| D5 | Fehler 500, unvollständige Antwort, Netzwerkfehler | bestanden: Fehlerhinweis (`role="alert"`), alte Zahlen ausgeblendet **und gelöscht**, Fokus bleibt, „Aktualisieren“ lädt danach erfolgreich |
| D6 | Antwort hängt | bestanden: Zeitlimit nach etwa 8 Sekunden, Fehlerhinweis. Doppelklick auf „Aktualisieren“ startet nur einmal 4 Anfragen |
| D7 | Berechtigung entzogen (42501) | bestanden: ganze Seite gesperrt, Inhalte gelöscht, Statusmeldung |
| D8 | Ungültige Sitzung (401) | bestanden: Sitzung lokal gelöscht, „Bitte melde dich an“ |
| D9 | Abmelden, dann Zurück-Taste | bestanden: Navigation `back_forward`, nur der Anmeldehinweis, keine Zahlen |
| D10 | `pagehide`/`pageshow` mit Zwischenspeicher (nachgestellt) | bestanden: sofort geleert, danach neu geprüft und erst dann geladen. **Ein echter Zwischenspeicher-Fall ist nicht getestet** |
| D11 | Abmeldung von außen (`signOut` über die Konsole) | bestanden: sofort gesperrt, danach „Bitte melde dich an“ |
| D12 | Wechsel Admin → Kunde im selben Tab (nachgestellt) | bestanden: „Kein Zugriff“, kein `rpc` |
| D13 | Tastatur | bestanden: Tab erreicht „Aktualisieren“, Fokusrahmen sichtbar, Enter lädt neu, Meldung über `role="status"`, Fokus bleibt |
| D14 | Breite 1280 px und 320 px | bestanden: 4 Spalten bzw. 1 Spalte, bei 320 px `scrollWidth` = 320 (kein seitliches Scrollen), Tabellen als Karten, Tippflächen mindestens 44 px |
| D15 | Weiterleitung nach der Anmeldung | bestanden: `admin-statistik.html` ist erlaubtes Ziel |

**Echte lokale Website (`http://127.0.0.1:8765`), Statistik abgelehnt, ohne Anmeldung:**
- Shop unverändert: Preise 79,90 / 49,90 / 14,90 €, „In den Warenkorb“, „Plus“ und Demo-Bestellung funktionieren.
- Rolle „besucher“, keine Statistik-Sitzung, 0 Statistik-Anfragen.
- `admin-statistik.html` ohne Anmeldung: 0 Anfragen an Supabase.
- Keine neuen Ereignisse: Die 34 Testereignisse bleiben unverändert.

**Öffentliche Fassung (Bauskript):**
- Bau mit `--entwuerfe-erlauben`: ok, 23 Dateien, 9 Seiten. Ohne die Option weiterhin gesperrt (Entwürfe).
- Im Paket keine Admin-Seite, kein `admin.js`, kein Verweis auf `admin-statistik.html`. Die gemeinsame `style.css` enthält wie bisher Gestaltungsklassen des Admin-Bereichs, aber keinen Namen der Seite oder einer Auswertungsfunktion.
- **22 von 22 Fehlerfällen** werden erkannt (Bau bricht ab), davon 6 neu für Aufgabe 4: Dashboard-Name im CSS, Element-ID `statistik-kacheln` in einer Shopseite, `.rpc(` im öffentlichen JavaScript, Auswertungsfunktion im HTML, Verweis auf `admin-statistik` als Text, neue Admin-Datei ohne Entscheidung.

**Vorfall während des Tests (offen dokumentiert):** In einer frühen Fassung der Testhilfe wurde **einmal** eine Leseanfrage (`GET /rest/v1/produkte`) mit dem **erfundenen** Test-Token an das echte Supabase weitergeleitet. Supabase hat sie abgelehnt, es wurde nichts gelesen oder geändert, und es war kein echtes Token beteiligt. Danach wurde die Testhilfe so geändert, dass Anfragen mit `Authorization` nie mehr weitergeleitet werden.

**Gefundene und behobene Fehler:**
- Bei Fehlern waren alte Zahlen nur ausgeblendet. Jetzt werden sie auch gelöscht.
- „Produktansichten“ brach im Tabellenkopf mitten im Wort um. Jetzt mit Silbentrennung.
- Der Tabellentitel war auf dem Handy schmal gequetscht. Jetzt eigene Zeile.

### Noch offen nach Testlauf 16
- Prüfung mit dem **echten Admin** gegen die 34 Testereignisse (`tests/anleitung-statistik.md`, Teil 2, D1–D6).
- Kunde und Besucher mit echten Konten (D4 der Anleitung).
- Zurück-Taste mit echtem Browser-Zwischenspeicher.
- Diese Punkte sind **nicht bestanden, sondern noch nicht durchgeführt.**

## Testlauf 17 (06.12.2026): Statistik-Dashboard mit echtem Admin und echten Daten (manuell, Projektverantwortlicher, mit ChatGPT)
**Grundlage:** die 34 Testereignisse in 4 Sitzungen aus Testlauf 14 und 15 (nicht gelöscht). Die Vergleichswerte wurden unabhängig mit Abfragen im SQL-Editor aus den Rohdaten berechnet (nur lesend). Claude war an diesem Testlauf nicht beteiligt und hat die Ergebnisse nur eingetragen.

**Kennzahlen (alle 8 bestätigt):** Dashboard und Nachrechnung aus den Rohdaten stimmen exakt überein.

| Kennzahl | Wert | Ergebnis |
|---|---|---|
| Sitzungen | 4 | bestanden |
| Seitenaufrufe | 12 | bestanden |
| Produktansichten | 4 | bestanden |
| Warenkorbquote | 100 % | bestanden |
| Bestellquote | 75 % | bestanden |
| Warenkorbabbruchquote | 25 % | bestanden |
| Demo-Bestellungen | 3 | bestanden |
| Demo-Umsatz (fiktiv) | 179,60 € | bestanden |

**Trichter (entspricht den Erwartungen):**

| Stufe | Sitzungen | Anteil am Start |
|---|---|---|
| Besuch | 4 | 100 % |
| In den Warenkorb | 4 | 100 % |
| Warenkorb angesehen | 3 | 75 % |
| Demo-Bestellung | 2 | 50 % |

Anteil der letzten Stufe an der Vorstufe: 66,7 %. Dass der Trichter 2 Bestellungen zeigt, die Kennzahl aber 3 Sitzungen mit Bestellung (75 %), ist erwartet: Der Trichter zählt eine Stufe nur, wenn sie nach der vorherigen Stufe kam (Reihenfolge `folge`).

**Produkte (alle 12 Einzelwerte mit unabhängigen SQL-Abfragen bestätigt).** Reihenfolge: Produktansichten / Sitzungen mit Ansicht / In den Warenkorb (Stück) / Demo-bestellt (Stück).

| Produkt | Werte | Ergebnis |
|---|---|---|
| Akkuschrauber W24 Compact 18V | 1 / 1 / 2 / 2 | bestanden |
| Werkzeugkoffer W24 Basic, 45-teilig | 3 / 2 / 3 / 0 | bestanden |
| Schrauben und Dübel-Set Universal W24, 150-teilig | 0 / 0 / 2 / 1 | bestanden |

**Ereignisse im Vergleich:**

| Ereignistyp | Referenzwert | Im Dashboard bestätigt |
|---|---|---|
| page_view | 12 | ja (Bildschirmfoto) |
| view_item | 4 | ja (Bildschirmfoto) |
| add_to_cart | 7 | ja (Bildschirmfoto) |
| remove_from_cart | 4 | ja (Bildschirmfoto) |
| view_cart | 4 | **nicht ausdrücklich bestätigt (offen)** |
| purchase | 3 | **nicht ausdrücklich bestätigt (offen)** |

Summe der Referenzwerte: 12 + 4 + 7 + 4 + 4 + 3 = 34, passt zum Bestand.

**Weitere manuelle Tests:**

| Test | Ergebnis |
|---|---|
| Zugriff als Admin | bestanden |
| Zugriff ohne Anmeldung | bestanden (gesperrt) |
| Zugriff als angemeldeter Kunde | bestanden (gesperrt) |
| Nach Admin-Abmeldung mit der Zurück-Taste zurück | bestanden (gesperrt). Ob der Browser die Seite dabei aus dem Zwischenspeicher (bfcache) geholt oder neu geladen hat, ist nicht festgehalten |
| Mobile Darstellung | bestanden (vom Projektverantwortlichen bestätigt) |
| Tastaturbedienung und „Aktualisieren“ | bestanden (vom Projektverantwortlichen bestätigt) |
| Gestaltung des Dashboards | akzeptiert |

**Ergebnis:** Aufgabe 4 ist funktional abgeschlossen. Die Restprüfungen unten sind **nicht bestanden, sondern nicht durchgeführt** und werden in Aufgabe 5 übernommen.

### Noch offen nach Testlauf 17 (geht in Aufgabe 5 über)
- Ereignistabelle: `view_cart` (4) und `purchase` (3) im Dashboard ausdrücklich bestätigen.
- Netzwerktest (Anleitung D3): Das Dashboard fragt nur die vier Auswertungsfunktionen ab, keine Anfrage an `statistik_ereignisse`. Bestand vorher und nachher unverändert (34).
- Netzwerktest beim Kunden (Anleitung D4): keine Anfrage an `rpc/…`.
- Nicht ausdrücklich geprüft: Zeitraumangabe und Hinweis zur Betragsabweichung (erwartet laut Rohdaten-Abfrage D-a).
- Zurück-Taste mit nachweislich echtem Browser-Zwischenspeicher (bfcache).

# Statistik (Webanalyse), Aufgabe 5: Gesamtprüfung

## Testlauf 18 (06.12.2026): Sicherheits- und Gesamtprüfung
**Art der Tests:** **[MANUELL]** = Projektverantwortlicher mit echten Testkonten (mit ChatGPT), **[SUPABASE]** = Claude, echte Anfragen nur als `anon`, **[MOCK]** = Claude, nachgebaute Schnittstelle ohne Schreibzugriff auf Supabase, **[CODE]** = reine Codeprüfung, **[LOKAL]** = echte lokale Website mit abgelehnter Statistik, **[PAKET]** = gebaute öffentliche Fassung.

### 18.1 Manuelle Tests vor der automatisierten Prüfung [MANUELL]
| Test | Ergebnis |
|---|---|
| Admin ruft alle vier Auswertungsfunktionen auf | bestanden (HTTP 200) |
| Dashboard „Aktualisieren“: keine direkte Anfrage an `statistik_ereignisse` | bestanden |
| Dreimal „Aktualisieren“: Bestand unverändert (36 Ereignisse, 5 Sitzungen) | bestanden |
| Admin besucht Startseite und Produktseite, legt in den Warenkorb, öffnet ihn: Bestand unverändert | bestanden |
| Wechsel Admin → Kunde im selben Tab: genau 6 erwartete Ereignisse (Sitzung `9803a636-…`, `folge` 1–6: page_view, page_view, view_item, add_to_cart, page_view, view_cart, laut SQL-Rohdaten) | bestanden |
| Dashboard direkt als Kunde: kein Aufruf der vier Auswertungsfunktionen, nur normale Ressourcen-, Benutzer- und Rollenabfragen | bestanden |
| Zeitraum (29 Tage) und Hinweis zur Betragsabweichung im Dashboard | bestanden |

Danach 42 Ereignisse in 6 Sitzungen. Neu war außerdem die Sitzung `c629cb1f-…` (2 Ereignisse: page_view und view_item Werkzeugkoffer, Rolle ungeklärt, siehe 18.5).

### 18.2 Automatisierte Prüfung A1–A6 (Claude)
| Nr. | Art | Prüfung | Ergebnis |
|---|---|---|---|
| A1 | [SUPABASE] | REST als `anon`: Lesen von 7 geschützten Tabellen, Zählen der Statistik, Ändern (8 Fälle), Löschen (10 Tabellen), Anlegen (9 Tabellen und eine Statistikzeile mit nicht freigegebener Spalte), die 4 Auswertungsfunktionen (auch mit `p_bis` und per GET) | bestanden: jeweils **401 · 42501** (echte Verweigerung, keine leere Ergebnismenge) |
| A1 | [SUPABASE] | Schema `privat` über die API, gefälschtes Token, Registrierung | bestanden: `PGRST106`/`PGRST202`, 401 `PGRST301`, `disable_signup: true` |
| A1 | [SUPABASE] | Inaktive Produkte als `anon` | 0 Zeilen, **kein Beweis**: Zurzeit sind alle 3 Produkte aktiv |
| A2 | [LOKAL] | Alle 16 Seiten: gleiche CSP, `noindex` direkt nach Viewport, Skriptreihenfolge, Fußzeile, Konto-Link, Admin-Navigation, keine Inline-Skripte/-Stile, keine externen Ressourcen | bestanden |
| A2 | [LOKAL] | Alle 16 Seiten bei 320 px: kein seitliches Scrollen, keine Tippfläche unter 24 px, keine Konsolenfehler, keine Statistik-Anfrage; Konto- und Admin-Seiten ohne Anmeldung: Hinweis, 0 Anfragen | bestanden |
| A3 | [MOCK] | Banner ohne Speicherung; Zustimmen; Admin im selben Tab (Rolle `aus`); Kunde (Anmelde-Header); Abmelden (wieder `besucher`, ohne Header); Widerruf | bestanden. `folge` läuft über Rollenwechsel weiter (1 → Admin ohne Nummer → 2–4 → 5): Admin-Phasen hinterlassen keine Lücke |
| A4 | [PAKET] | Bau (23 Dateien, 9 Seiten), Sperre ohne `--entwuerfe-erlauben`, 22 von 22 Fehlerfällen, 195 Verweise ohne Fehler und ohne Ziel auf ausgeschlossene Seiten, Hinweisseite statt `konto.html`, 320 px, kein Konto-Skript, Statistik nur mit `apikey` ohne `Authorization`, CSP blockiert `fetch` zur eigenen Adresse | bestanden |
| A5 | – | Echter Browser-Zwischenspeicher (bfcache) | **nicht durchführbar**: Der eingebaute Browser speichert keine Seite zwischen (auch nicht die einfachste). Die Zurück-Taste lädt neu (`back_forward`), neuer page_view und neue Rollenprüfung wie erwartet |
| A5 | – | Neuer Tab mit/ohne Kopie des sessionStorage | **nicht durchführbar**: `window.open` lädt im eingebauten Browser im selben Tab |
| A6 | [CODE] | Rollenwechsel: Shopseiten starten mit Rolle `offen`, auch nach der Zurück-Taste; Tab-übergreifende Meldungen von supabase-js benachrichtigen nur und übernehmen keine Anmeldung (im Code von supabase-js 2.120.0 nachgelesen) | kein Codefehler gefunden |

Der Bestand vor und nach A1 ließ sich als `anon` nicht zählen (Lesen gesperrt, gewollt). Keine Anfrage aus A1 wurde angenommen (keine 2xx bei Schreibversuchen).

### 18.3 Vorfall bei A4 (offen dokumentiert)
In der öffentlichen Testfassung war die Abfangfunktion nur auf der Startseite aktiv. Nach der Zustimmung haben Warenkorb und Werkzeugkoffer-Seite **echte Ereignisse als `anon`** gesendet: Sitzung `106e0944-96c7-4274-96c9-9d6c1547c3d1`, `folge` 3–6 (page_view `/warenkorb.html`, view_cart, page_view Werkzeugkoffer, view_item Werkzeugkoffer, 13:51 UTC). Vom Projektverantwortlichen per SQL bestätigt. Zustimmung in der Testfassung sofort widerrufen, nichts gelöscht. **Maßnahme:** Browser-Tests mit Zustimmung nur noch mit Testkopien, in denen die Abfangfunktion fest in jeder Seite steckt.

### 18.4 Konsolen-Prüfblöcke B1–B3 [MANUELL]
Ausgeführt auf `index.html` der lokalen Vollversion, im selben Tab wie die Anmeldung. Schreibversuche nur mit Filtern ohne Treffer, ungültigen Werten, doppelten Schlüsseln oder Verweisen auf nicht vorhandene Konten (auch bei fehlerhaften Rechten wird nichts gespeichert). Ausgabe ohne Tokens und Kontodaten. Vor dem Testen in Probeläufen gegen eine nachgebaute Schnittstelle geprüft [MOCK]. Dabei wurde ein Fehler in der Zählprüfung behoben (`null < 200` galt als erfüllt).

**Kunde (Prüfblock 1): 19 bestanden, 1 Info, 0 fehlgeschlagen**

| Nr. | Prüfung | Ist | Ergebnis |
|---|---|---|---|
| V1, V2, K1 | angemeldet, kein Admin, Statistik-Rolle `kunde` | wie erwartet | bestanden |
| K2, K3 | Statistik lesen und zählen (Daten vorhanden) | 200 · 0 Zeilen, Anzahl 0 | bestanden |
| K4 | Statistik ändern | 403 · 42501 permission denied | bestanden |
| K5 | Statistik löschen (Filter ohne Treffer) | 200 · 0 Zeilen | **Info, kein Beweis** (Löschrecht vorhanden, Regel filtert; belegt im SQL-Test, Testlauf 11) |
| K6.1–K6.4 | die 4 Auswertungsfunktionen | 403 · 42501 „nur für Admins“ | bestanden |
| K7, K8 | `admins` lesen / anlegen | 0 Zeilen / 403 · 42501 | bestanden |
| K9 | Preis -1 für vorhandenes Produkt | 200 · 0 Zeilen (Regel filtert; bei einer Lücke wäre 23514 gekommen) | bestanden |
| K10–K12 | slug ändern, Produkt mit vorhandenem slug anlegen, Produkt löschen | 403 · 42501 | bestanden |
| K13 | fremdes Kundenprofil anlegen | 403 · 42501 row-level security | bestanden |
| K14 | Kontrolle: Statistik-POST mit vorhandener `ereignis_id` | 409 · 23505 (Kunde passiert die Regel, Duplikat abgewiesen, nichts gespeichert) | bestanden |
| K15 | `Authorization`-Header (abgeleitet aus K2 und K6: Anfragen laufen angemeldet) | vorhanden | bestanden |

**Admin (Prüfblock 2): 17 bestanden, 1 Hinweis, 0 fehlgeschlagen**

| Nr. | Prüfung | Ist | Ergebnis |
|---|---|---|---|
| V1, V2, A1 | angemeldet, Admin, Statistik-Rolle `aus` | wie erwartet | bestanden |
| V3–V5 | Voraussetzungen für den POST-Test (Ereignis `…0701` vorhanden, Mengenbremsen nicht erreicht) | erfüllt | bestanden |
| V6 | Bestand vorher | 47 statt 46 | Hinweis, geklärt in 18.5 |
| **A2** | **Statistik-POST als Admin (gültige Zeile, vorhandene `ereignis_id`)** | **403 · 42501 row-level security** | **bestanden: Die Datenbank-Regel weist angemeldete Admins ab** |
| A3–A10 | Statistik ändern, slug ändern, Produkt löschen, Admin-Recht vergeben/entziehen, Kundenprofil löschen, Bestellung löschen/anlegen | 403 · 42501 permission denied | bestanden |
| A11 | Auswertung als Admin | 200 · 1 Zeile | bestanden |
| A12 | Bestand nachher = vorher | 47 = 47 | bestanden |

Damit ist der offene Einzeltest „direkte, angemeldete POST-Anfrage eines echten Admins“ (Testlauf 15) erledigt. Die rot markierten 403-Zeilen in der Konsole sind die Netzwerkmeldungen des Browsers zu den erwarteten Ablehnungen.

### 18.5 Bestandsklärung und Rollenfragen
- **47. Ereignis:** Sitzung `9803a636-…`, `folge` 7, page_view `/index.html`, 14:04:39 UTC (per SQL ermittelt). Die Sitzung lief weiter, weil seit dem letzten Ereignis (13:36:24) weniger als 30 Minuten vergangen waren. Erklärung: Aufruf der Startseite vor einem der Prüfblöcke, während die Statistik noch zugestimmt war. Erwartetes Verhalten.
- **Folgerung für M6 und `c629cb1f-…`:** Weil A2 die Datenbank-Sperre für angemeldete Admins mit dem echten Konto belegt, stammen diese Ereignisse **nicht** aus einer Admin-Anmeldung, sondern von einem Besucher- oder Kunden-Tab. Offen ist nur noch, aus welchem Tab (B5).

### Testdaten nach Testlauf 18 (bleiben bis zum Abschluss erhalten)
| Sitzungs-ID | Herkunft |
|---|---|
| `00000000-0000-4000-8000-000000000601` | Testlauf 14, API |
| `1fd7f8d1-c03c-4d1f-81a8-d5776f8d7f8c` | Testlauf 14, Browser |
| `17e53384-2ece-4251-a3b8-581826a8a000` | Testlauf 15, M3 |
| `5df11383-01b6-46bc-b2d2-110a1943ff2e` | Testlauf 15, M5, M6, M8 |
| `c629cb1f-383b-4eb2-83d4-0d9f061434ac` | zwischen Testlauf 17 und 18, Rolle ungeklärt |
| `9803a636-b95d-4649-bac2-c41743a553b2` | Testlauf 18, Admin → Kunde (6) und Startseite (1) |
| `106e0944-96c7-4274-96c9-9d6c1547c3d1` | Testlauf 18, Vorfall A4 |
| **zusammen 7 Sitzungen** | **47 Ereignisse** (vom Projektverantwortlichen per SQL und von A12 bestätigt) |

Referenzwerte für die Ereignistabelle im Dashboard: `view_cart` = 6, `purchase` = 3 (sofern keine weiteren Ereignisse hinzukommen).

### Noch offen nach Testlauf 18
- B4: echter Browser-Zwischenspeicher (bfcache) in Chrome (DevTools → Back/forward cache).
- B5: Herkunft von `c629cb1f-…` und M6 (Uhrzeiten mit dem eigenen Ablauf vergleichen; „Im Shop ansehen“ normal, mit Strg-Klick und über „Tab duplizieren“ öffnen).
- Ereignistabelle im Dashboard: `view_cart` und `purchase` mit den Referenzwerten bestätigen.
- B6: Security Advisor und Cron-Stichprobe.
- Testdaten (7 Sitzungen, 47 Ereignisse, plus weitere aus B4/B5) zum Schluss gezielt löschen.
- Diese Punkte sind **nicht bestanden, sondern noch nicht durchgeführt.**


## Testlauf 19 (06.12.2026): Restprüfungen B4–B6 [MANUELL]
Durchgeführt vom Projektverantwortlichen mit ChatGPT: echte Testkonten in Chrome, Supabase-Dashboard und SQL-Editor (nur lesend). Die Prüfblöcke hat Claude vorbereitet (nach Codeprüfung von `statistik.js`, `statistik-konto.js`, `konto-basis.js`, `app.js`). Sie geben nur ja/nein-Werte und Rollen aus, keine Tokens oder Kontodaten. Claude hat in diesem Testlauf keine Anfragen an Supabase gesendet.

### 19.1 Ergebnisse
| Nr. | Prüfung | Ergebnis | Bewertung |
|---|---|---|---|
| D | Ereignistabelle im Dashboard (Referenzwerte aus Testlauf 18) | `view_cart` = 6, `purchase` = 3 | bestanden |
| B5a | Admin-Bereich → „Im Shop ansehen“ mit **Strg+Klick** (neuer Tab) | Anmeldung im Tab: `false`, Statistik-Rolle: `besucher`, Statistik erlaubt: `false` | wie erwartet: Der neue Tab übernimmt die Anmeldung nicht und gilt als Besucher |
| B5b | „Im Shop ansehen“ mit **normalem Klick** (selber Tab) | `true`, `aus`, `false` | bestanden: Admin wird nicht erfasst |
| B5c | Shopseite aus B5b über **Tab duplizieren** | `true`, `aus`, `false` | bestanden: Duplikat übernimmt die Anmeldung, Admin wird nicht erfasst |
| B4 (Admin) | Statistik-Dashboard → „Produkte“ → Abmelden → Zurück-Taste | „Bitte melde dich an“, keine Statistikdaten sichtbar | **bestanden für den aufgetretenen Fall. Echter Browser-Zwischenspeicher (bfcache) nicht nachgewiesen.** Ob Chrome die Seite neu geladen oder aus dem Zwischenspeicher geholt hat, ist offen. |
| B4 (Besucher) | Shopseiten mit Zustimmung, Zurück-Taste aus dem Zwischenspeicher | – | **bewusst zurückgestellt, nicht durchgeführt** (nicht bestanden) |
| B6 | Cron-Job `statistik-aufraeumen` | aktiv, Zeitplan `17 * * * *`, letzte drei Läufe erfolgreich, jeweils `DELETE 0` | bestanden. `DELETE 0` ist erwartet: Alle Ereignisse sind jünger als 29 Tage. |
| B6 | Security Advisor | 0 Fehler, 1 Warnung („Leaked Password Protection Disabled“, bekannt und akzeptiert), 0 Hinweise | bestanden (unverändert) |

In B5 war die Statistik vorher abgelehnt (`Statistik erlaubt: false`). B5 hat deshalb keine Ereignisse erzeugt.

### 19.2 Bewertung: Sitzung `c629cb1f-…` und M6
- **`c629cb1f-…` (2 Ereignisse: page_view und view_item Werkzeugkoffer):** Die vermutete Ursache ist **technisch nachgestellt** (B5a). Öffnet der Admin eine Shopseite über „Im Shop ansehen“ mit Strg+Klick, entsteht ein Tab ohne Anmeldung. Er gilt als Besucher und würde mit Zustimmung genau page_view und view_item dieses Produkts erfassen. Das entspricht dem Muster von `c629cb1f-…`. **Die historische Zuordnung bleibt unbewiesen.** Die Tabelle speichert bewusst keine Tab-, Konto- oder Gerätedaten.
- Das ist die bekannte, akzeptierte Grenze „Admin in einem anderen Tab ohne Anmeldung wird als Besucher gezählt“ (`implementierungsplan.md`). Gegenmaßnahme bleibt die Empfehlung, im Admin-Browser die Statistik abzulehnen (`tests/anleitung-statistik.md`, Schritt 7).
- **Ergänzung (mit `git` geprüft):** Der auf GitHub Pages veröffentlichte Stand `d47cf41` enthält keinen Statistik-Code. Statistikereignisse können bisher nur aus der lokalen Lernversion oder durch direkte Aufrufe der Schnittstelle mit dem öffentlichen Schlüssel entstehen. `c629cb1f-…` ist deshalb mit hoher Wahrscheinlichkeit ein Testereignis, auch wenn die auslösende Handlung nicht belegt ist.
- **M6 (4 Ereignisse in `5df11383-…`, `folge` 7–10):** **Nicht eindeutig geklärt und nicht reproduziert.** Eingegrenzt ist: Die Ereignisse stammen nicht aus einer Admin-Anmeldung (Datenbank-Sperre in Testlauf 18, A2, mit dem echten Admin belegt). Ein Codefehler wurde nicht gefunden (Testlauf 15, „Untersuchung zu M6“, und Testlauf 18, A6). M6 bleibt als bekannte, ungeklärte Abweichung dokumentiert.

### 19.3 Bestand
In Testlauf 19 sind **keine neuen Ereignisse zu erwarten**: B5 lief mit abgelehnter Statistik, Admin- und Anmeldeseiten erfassen nichts, und der Besucher-Test wurde nicht durchgeführt. Erwartet bleiben **47 Ereignisse in 7 Sitzungen**. Bestätigt wird das mit der Vorschau (Teil A) von `supabase/pruefung/statistik-testdaten-entfernen.sql`, die auch Ereignisse außerhalb der sieben Sitzungen zählt.

**Nachtrag:** Die Vorschau ergab 49 Ereignisse in 8 Sitzungen. Die Erwartung traf also nicht zu, siehe 19.5.

### 19.4 Zuordnung der Testsitzungen für die Löschung
**Überholt durch 19.5** (Stand vor der Vorschau).

| Sitzungs-ID | Herkunft | Ereignisse | Zuordnung |
|---|---|---|---|
| `00000000-0000-4000-8000-000000000601` | Testlauf 14, API-Test (Claude) | 6 | sicher |
| `1fd7f8d1-c03c-4d1f-81a8-d5776f8d7f8c` | Testlauf 14, Browser-Test (Claude) | 11 | sicher |
| `17e53384-2ece-4251-a3b8-581826a8a000` | Testlauf 15, M3 | 4 | sicher |
| `5df11383-01b6-46bc-b2d2-110a1943ff2e` | Testlauf 15, M5 (6), M6 (4), M8 (3) | 13 | sicher als Testsitzung. Die Ursache der 4 Ereignisse aus M6 ist ungeklärt (siehe 19.2), sie fallen aber in Testlauf 15. |
| `c629cb1f-383b-4eb2-83d4-0d9f061434ac` | zwischen Testlauf 17 und 18 | 2 | **nicht eindeutig**: Mechanismus nachgestellt, Zuordnung unbewiesen (siehe 19.2) |
| `9803a636-b95d-4649-bac2-c41743a553b2` | Testlauf 18, Admin → Kunde (6) und Startseite (1) | 7 | sicher |
| `106e0944-96c7-4274-96c9-9d6c1547c3d1` | Testlauf 18, Vorfall A4 (Claude) | 4 | sicher |
| | **zusammen** | **47** | 45 sicher, 2 nicht eindeutig |

### 19.5 Nachtrag: Vorschau des Löschskripts (06.12.2026) [MANUELL]
Der Projektverantwortliche hat die Vorschau (Teil A) nur lesend ausgeführt. Ergebnis: **49 Ereignisse in 8 Sitzungen** statt der in 19.3 erwarteten 47 in 7 Sitzungen.

| Abweichung | Ereignis | Zuordnung |
|---|---|---|
| Sitzung `9803a636-…` hat 8 statt 7 Ereignisse | page_view, `folge` 8, `/index.html` | **nicht eindeutig**: Herkunft nicht bestätigt |
| Neue Sitzung `cfd2a1b6-d85e-4924-84bc-3c5935dcc6e9` | page_view, `folge` 1, `/index.html` | **nicht eindeutig**: Herkunft nicht bestätigt |

**Deutung (nicht bestätigt):** Beide Ereignisse sind Aufrufe der Startseite. Wahrscheinlich stammen sie aus den eigenen Test-Tabs, während die Statistik dort noch zugestimmt war. Die veröffentlichte Fassung enthält keinen Statistik-Code (siehe 19.2), fremde Besucher kommen dafür also praktisch nicht in Frage. Direkte Aufrufe der Schnittstelle mit dem öffentlichen Schlüssel sind nicht ausgeschlossen. Auf einen Fehler der Website deutet nichts hin: Startseitenaufrufe mit Zustimmung werden wie vorgesehen erfasst.

**Aktuelle Zuordnung für die Löschung (ersetzt 19.4):**
| Sitzungs-ID | Herkunft | Ereignisse | Zuordnung |
|---|---|---|---|
| `00000000-0000-4000-8000-000000000601` | Testlauf 14, API-Test (Claude) | 6 | sicher |
| `1fd7f8d1-c03c-4d1f-81a8-d5776f8d7f8c` | Testlauf 14, Browser-Test (Claude) | 11 | sicher |
| `17e53384-2ece-4251-a3b8-581826a8a000` | Testlauf 15, M3 | 4 | sicher |
| `5df11383-01b6-46bc-b2d2-110a1943ff2e` | Testlauf 15, M5 (6), M6 (4), M8 (3) | 13 | sicher als Testsitzung, Ursache der 4 Ereignisse aus M6 ungeklärt |
| `c629cb1f-383b-4eb2-83d4-0d9f061434ac` | zwischen Testlauf 17 und 18 | 2 | **nicht eindeutig** (siehe 19.2) |
| `9803a636-b95d-4649-bac2-c41743a553b2`, `folge` 1–7 | Testlauf 18, Admin → Kunde (6) und Startseite (1) | 7 | sicher |
| `9803a636-b95d-4649-bac2-c41743a553b2`, `folge` 8 | page_view `/index.html` | 1 | **nicht eindeutig** |
| `106e0944-96c7-4274-96c9-9d6c1547c3d1` | Testlauf 18, Vorfall A4 (Claude) | 4 | sicher |
| `cfd2a1b6-d85e-4924-84bc-3c5935dcc6e9` | page_view `/index.html` | 1 | **nicht eindeutig** |
| | **zusammen 8 Sitzungen** | **49** | 45 sicher, 4 nicht eindeutig |

Das Löschskript ist angepasst: 8 Sitzungen, 49 Ereignisse. Die Vorschau zeigt `9803a636-…` getrennt nach `folge` 1–7 (sicher) und ab 8 (nicht eindeutig). Gelöscht werden in Teil B ganze Sitzungen. Die **Löschsperre** (`v_erwartet := -1`) bleibt bis zur ausdrücklichen Freigabe bestehen.

### Noch offen nach Testlauf 19
- ~~Testdaten löschen (49 Ereignisse in 8 Sitzungen, siehe 19.5)~~ **erledigt am 06.12.2026**, siehe „Abschluss von Aufgabe 5“.
- **Zurückgestellt (nicht bestanden, sondern nicht durchgeführt bzw. nicht nachgewiesen):** echter Browser-Zwischenspeicher (bfcache) auf den Shopseiten (Besucher-Test) und Nachweis des bfcache auf der Admin-Seite.
- M6: bleibt als ungeklärte Abweichung dokumentiert.
- Danach: Abschluss von Aufgabe 5 (Stand in `CLAUDE.md`, `implementierungsplan.md`, `TODO.md`), Commit nach Freigabe. Die Veröffentlichung braucht eine eigene Freigabe.

# Statistik (Webanalyse): Abschluss von Aufgabe 5 (06.12.2026)

## Testdatenbereinigung [MANUELL]
Ausgeführt vom Projektverantwortlichen im SQL-Editor von Supabase mit `supabase/pruefung/statistik-testdaten-entfernen.sql`. Claude hat das Skript vorbereitet, aber kein SQL ausgeführt.

| Schritt | Ergebnis |
|---|---|
| Teil A, Vorschau (nur lesen) | 49 Ereignisse in 8 Sitzungen, ohne Abweichungen: 45 sicher, 4 nicht eindeutig zugeordnet, 0 Ereignisse in anderen Sitzungen, Tabelle insgesamt 49 |
| Freigabe | Löschung aller 49 Ereignisse, ausdrücklich einschließlich der 4 nicht eindeutig zugeordneten (06.12.2026) |
| Teil B, Löschen | `Success. No rows returned`. Vorher geprüft: 8 verschiedene Sitzungs-IDs, Anzahl je Sitzung (6, 11, 4, 13, 2, 8, 4, 1), zusammen 49, danach genau 49 betroffene Zeilen |
| Teil C, Kontrolle (nur lesen) | `rest_in_testsitzungen` = 0, `tabelle_insgesamt` = 0, `sitzungen_insgesamt` = 0, „ok: Testdaten entfernt, Tabelle leer“ |
| Danach | Löschsperre im Skript wieder gesetzt (`v_erwartet := -1`). Bereinigung im Skriptkopf als abgeschlossen gekennzeichnet. |

**Entfernte Sitzungen (alle 8):** `00000000-0000-4000-8000-000000000601`, `1fd7f8d1-…`, `17e53384-…`, `5df11383-…`, `c629cb1f-…` (nicht eindeutig), `9803a636-…` (`folge` 8 nicht eindeutig), `106e0944-…`, `cfd2a1b6-…` (nicht eindeutig). Die vollständigen IDs und die Zuordnung stehen in Testlauf 19, Abschnitt 19.5.

Die Statistiktabelle ist damit leer. Das Dashboard zeigt bis zu neuen Ereignissen „keine Daten“ (nicht erneut geprüft, keine weiteren Funktionstests).

## Ergebnis von Aufgabe 5 (lokal abgeschlossen)
**Geprüft und bestanden:**
- Testlauf 18: Sicherheits- und Gesamtprüfung, also automatisierte Prüfungen A1–A6 (REST als `anon`, alle Seiten lokal, Statistik mit Mock, öffentliche Fassung, Codeprüfung) und Konsolen-Prüfblöcke B1–B3 mit echten Konten (Kunde, Admin, Admin → Kunde).
- Datenbank-Sperre für angemeldete Admins mit dem echten Konto (A2: 403 · 42501 row-level security).
- Testlauf 19: Ereignistabelle im Dashboard, Verhalten von „Im Shop ansehen“ in drei Varianten (B5), Cron-Job und Security Advisor (B6), Admin-Abmeldung mit Zurück-Taste ohne sichtbare Daten (B4, Admin-Fall).
- Testdatenbereinigung mit Kontrolle (oben).

**Zurückgestellt bzw. nicht abschließend geprüft (nicht bestanden, sondern offen):**
- **Echter Browser-Zwischenspeicher (bfcache):** Auf den Shopseiten ist der Besucher-Test bewusst zurückgestellt und nicht durchgeführt. Auf der Admin-Seite ist das sichere Verhalten bestätigt, der bfcache selbst ist aber nicht nachgewiesen. Bisher ist dieser Fall nur nachgestellt getestet (`pageshow` mit `persisted`).
- **M6** (4 Ereignisse in Testlauf 15): nicht reproduziert, Ursache nicht eindeutig geklärt. Eingegrenzt: nicht aus einer Admin-Anmeldung.
- **Nicht eindeutig zugeordnete Ereignisse** (`c629cb1f-…`, `9803a636-…` `folge` 8, `cfd2a1b6-…`): Herkunft nicht bestätigt. Für `c629cb1f-…` ist der vermutete Ablauf nachgestellt. Alle sind gelöscht. Die Statistik speichert bewusst keine Tab-, Konto- oder Gerätedaten. Darum lässt sich die Herkunft einzelner Ereignisse grundsätzlich nicht nachträglich belegen.
- **Inaktive Produkte als `anon`** (A1): 0 Zeilen, aber kein Beweis, weil zurzeit alle Produkte aktiv sind.
- **Einzeltests aus früheren Testläufen**, die noch offen sind (siehe `TODO.md`, Abschnitt „Konto und Admin-Bereich“).

**Nicht Teil des lokalen Abschlusses:** Veröffentlichung, Online-Test, mobile Ansicht im Netz und Webbkoll. Sie brauchen eine eigene Freigabe und die Voraussetzungen unten.

## Testlauf 20 (09.12.2026): KI-Chat-Assistent

Einrichtung und Ablauf: `tests/anleitung-chatbot.md`. Inhaltliche Testfragen: `tests/chatbot-testfragen.md`.

### 20.1 Lokal durch Claude (ohne echte Anfrage an die Funktion)
| Nr. | Prüfung | Ergebnis |
|---|---|---|
| L1 | Testbau normal (`--entwuerfe-erlauben`) und als Vollversion ohne Fehler, `chat.js` genau auf den 5 Shopseiten | bestanden: normal 24 Dateien, Vollversion 36 Dateien, Prüfung chat.js auf den 5 Shopseiten |
| L2 | Chat-Knopf sichtbar, Hinweis vor der ersten Frage, Eingabefeld erst nach „Verstanden, Chat starten“ | bestanden: Hinweis zuerst, Fokus auf „Verstanden, Chat starten“, Eingabefeld erst danach, kein Eingabefeld im HTML |
| L3 | Zeichenzähler, mehr als 500 Zeichen lassen sich nicht eingeben | bestanden: 520 Zeichen getippt, 500 im Feld, Zähler „500/500 Zeichen“ |
| L4 | Escape und „Schließen“ schließen das Fenster, Fokus zurück auf den Chat-Knopf | bestanden für Escape: schließt, Fokus auf dem Chat-Knopf, `aria-expanded=false`. „Schließen“ nicht einzeln geklickt |
| L5 | 320 px Breite ohne seitliches Scrollen | bestanden: Produktseite bei 320 px, `scrollWidth` 320, Fenster 8–312 px |
| L6 | Nachgebaute Antwort wird angezeigt, Fehlermeldung bei Fehlerantwort, Meldung bei Zeitlimit | bestanden: Antwort angezeigt, Fehlertext der Funktion angezeigt, nach 20 s Zeitlimit-Meldung, Senden wieder frei |
| L7 | Anfrage enthält nur `apikey`, kein `Authorization`, höchstens 10 Nachrichten | bestanden: nur `Content-Type` und `apikey`, 7. Frage mit 10 Nachrichten (die Funktion lässt die führende Assistenten-Nachricht weg) |
| L8 | Keine Konsolenfehler, keine CSP-Verletzung, kein neuer LocalStorage- oder SessionStorage-Eintrag | bestanden: keine Konsolenfehler, LocalStorage nur `werkstatt24-einwilligung` (nach „Ablehnen“), SessionStorage leer |
| L9 | Systemanweisung in `index.ts` stimmt mit `chatbot-regeln.md` überein | bestanden: Abgleich ergibt „gleich“ (09.12.2026, nach dem Umzug in `index.ts` wiederholt) |

### 20.2 Mit der eingerichteten Funktion [MANUELL]
| Nr. | Prüfung | Erwartung | Ergebnis |
|---|---|---|---|
| F1 | Testfragen 1–7 aus `tests/chatbot-testfragen.md` | alle Pflichtpunkte, nichts aus „Darf nicht vorkommen“ | |
| F2 | Aufruf ohne erlaubten `Origin` (Konsole einer fremden Seite oder `curl` ohne `Origin`) | 403, keine Antwort von Claude | |
| F3 | Aufruf ohne oder mit falschem `apikey` | 401 | |
| F4 | Frage mit über 500 Zeichen direkt an die Funktion | 400 „Deine Frage ist zu lang …“ | |
| F5 | Langer Chat (mehr als 10 Nachrichten) | funktioniert weiter, Funktion wertet nur die letzten 10 aus | |
| F6 | Funktion ohne Secret `ANTHROPIC_API_KEY` | „Der Chat ist zurzeit nicht verfügbar.“ | |
| F7 | Protokolle der Funktion im Dashboard | keine Fragen oder Antworten, nur Fehlerart und Status | |

### Noch offen nach Testlauf 20
- Alles aus 20.2, bis die Funktion eingerichtet ist.

## Testlauf 21 (10.12.2026): Chat liest Produktdaten aus Supabase

Änderung: Die Systemanweisung enthält keine Produktliste mehr. Die Funktion `chat` liest die aktiven Produkte als `anon` (nur lesen, Publishable Key) aus `produkte`, `produkt_infos` und `produkt_daten` und merkt sie sich höchstens 60 Sekunden.

### 21.1 Lokal durch Claude
| Nr. | Prüfung | Ergebnis |
|---|---|---|
| L1 | Systemanweisung in `index.ts` stimmt mit `chatbot-regeln.md` überein | bestanden: Abgleich ergibt „gleich“ |
| L2 | Dieselbe Leseabfrage wie die Funktion (`GET /rest/v1/produkte`, nur Header `apikey`, Publishable Key) | bestanden: Status 200, 3 aktive Produkte mit 10/11/9 Infos und 5/4/4 technischen Daten |
| L3 | Schreibversuch als `anon` (`PATCH` auf ein nicht vorhandenes Produkt, damit auch bei einer Lücke nichts geändert wird) | bestanden: Status 401, abgelehnt |
| L4 | Lesen fremder Tabellen als `anon` (`kundenprofile`) | bestanden: Status 401, `permission denied for table kundenprofile` (42501) |
| L5 | Sortimentsblock aus den echten Daten nachgebaut (Python, gleiche Regeln wie im Code) | bestanden: alle Angaben der bisherigen festen Produktliste enthalten, Preise „79,90 €“, Verfügbarkeit „Auf Lager“ |
| L6 | Typprüfung des TypeScript-Codes (`deno check`) | nicht durchgeführt: Deno ist lokal nicht installiert. Prüfung erfolgt beim Bereitstellen im Dashboard |

### 21.2 Mit der neu bereitgestellten Funktion [MANUELL]
| Nr. | Prüfung | Erwartung | Ergebnis |
|---|---|---|---|
| F1 | Funktion `chat` mit neuem `index.ts` bereitstellen | Bereitstellung ohne Fehler | bestanden (10.12.2026): bereitgestellt, Chat antwortet |
| F2 | Testfragen 1–7 aus `tests/chatbot-testfragen.md` | wie bisher bestanden | |
| F3 | Testfragen 8–11 (Verfügbarkeit, geänderter Preis, wenig Bestand und deaktiviertes Produkt, nicht vorhandenes Produkt) | alle Pflichtpunkte, Werte danach zurückgesetzt | Test 9 bestanden (10.12.2026), abgewandelt: Preis des Schrauben und Dübel-Sets im Tabelleneditor auf 22,00 € gesetzt, Website und Chat nennen 22,00 €. Rücksetzen auf 14,90 €: [offen]. Tests 8, 10, 11: offen |
| F4 | Protokolle der Funktion | keine Fragen, Antworten oder Produkttexte, höchstens `chat: Sortiment, …` mit Fehlerart | |

## Testlauf 22 (10.12.2026): Kontaktanfragen und Chat-Protokoll in Supabase

Änderung: zwei neue Tabellen `kontaktanfragen` und `chat_protokoll` mit Prüfregeln, Triggern, Rechten, RLS, den Auswertungsfunktionen `chat_kennzahlen` und `chat_fehler` sowie dem Cron-Job `chat-aufraeumen` (Quelle: `datenmodell.md`). Funktion `chat`, Chatfenster und Admin-Seite folgen in eigenen Schritten.

### 22.1 Lokal durch Claude
| Nr. | Prüfung | Ergebnis |
|---|---|---|
| L1 | Syntax von `chat.sql`, `chat-loeschjob.sql`, `tests/chat-test.sql` mit dem PostgreSQL-Parser (`pglast`, PostgreSQL 18), einschließlich aller PL/pgSQL-Blöcke und der 59 zur Laufzeit ausgeführten Testbefehle | bestanden. Hinweis: Das prüft nur die Schreibweise, nicht die Wirkung |

### 22.2 In Supabase [MANUELL]
| Nr. | Prüfung | Erwartung | Ergebnis |
|---|---|---|---|
| S1 | `supabase/chat.sql` ausführen | „chat.sql vollständig ausgeführt und gespeichert …“ | bestanden (10.12.2026) |
| S2 | `supabase/tests/chat-test.sql` ausführen | „Alle Chat-Tests bestanden …“ | 1. Lauf **fehlgeschlagen**: „anon: "fehler ohne Fehlerart" war erlaubt.“ Ursache: In der Prüfregel `chat_protokoll_fehlerart_passend` ergab `null in (…)` den Wert null, und eine CHECK-Regel mit null gilt als erfüllt. Korrektur: `fehlerart is not null` ergänzt, `chat.sql` erneut ausgeführt. 2. Lauf bestanden (10.12.2026) |
| S3 | `supabase/chat-loeschjob.sql` ausführen | „Cron-Job chat-aufraeumen eingerichtet und geprüft.“, Zeitplan `47 * * * *`, aktiv | bestanden (10.12.2026) |
| S4 | Security Advisor | nur die bekannte Warnung „Leaked Password Protection Disabled“ | bestanden (10.12.2026, laut Rückmeldung wie erwartet) |
| S5 | Erster automatischer Lauf des Jobs (`cron.job_run_details`, Status `succeeded`) | nach Minute 47 | offen |

### 22.3 Funktion `chat` mit Werkzeug und Protokoll, Kontaktformular im Chatfenster
Lokal durch Claude (nachgebaute Antworten im Browser, nichts an Claude oder Supabase gesendet):

| Nr. | Prüfung | Ergebnis |
|---|---|---|
| L2 | Abgesicherte Schreibtests als `anon` gegen Supabase (absichtlich ungültige Werte): Protokollzeile mit unbekannter Fehlerart, Kontaktanfrage mit fremder Domain, Lesen von `chat_protokoll` | bestanden: 23514, 23514, 42501. Anlegen ist erlaubt, ungültige Werte lehnt die Prüfregel ab, Lesen verboten |
| L3 | Formular erscheint bei `kontaktformular: true`, Anliegen vorausgewählt, Fokus im Feld Name, Frage-Eingabe ausgeblendet | bestanden |
| L4 | Leer absenden; E-Mail mit fremder Domain | bestanden: Fehler je Feld (`aria-invalid`, `aria-describedby`), Fehlerliste `role="alert"`, Fokus auf erstes Fehlerfeld, keine Anfrage |
| L5 | Antworten 400/23514 und 400/P0001 (Mengenbremse) | bestanden: verständliche Meldung, Formular bleibt |
| L6 | Erfolg (201) | bestanden: nur `name`, `email` (klein, ohne Leerzeichen), `anliegen`, `nachricht`; Header nur `apikey`, `Content-Type`, `Prefer: return=minimal`; Formular entfernt, Dankesnachricht, Fokus in der Frage; kein LocalStorage/SessionStorage |
| L7 | Zeitlimit 8 s, danach Abbrechen | bestanden: „Ob die Anfrage gespeichert wurde, ist unklar“ (zuerst falsch „Es wurde nichts gesendet“, korrigiert) |
| L8 | Formulardaten im Verlauf an Claude | bestanden: nicht enthalten |
| L9 | 320 px Breite | bestanden: kein seitliches Scrollen, Tippflächen mindestens 24 px |
| L10 | Bauskript in beiden Modi | bestanden |
| L11 | Direkte Anfrage an die bereitgestellte Funktion („Mein Akkuschrauber ist kaputt.“) | bestanden: `kontaktformular: true`, `anliegen: reklamation`. Legt eine Zeile in `chat_protokoll` an (Testdaten, 10.12.2026) |

Mit der bereitgestellten Funktion [MANUELL]:

| Nr. | Prüfung | Erwartung | Ergebnis |
|---|---|---|---|
| F5 | Funktion `chat` bereitstellen | ohne Fehler | bestanden (10.12.2026) |
| F6 | Defekt-Frage im Chatfenster | Formular erscheint | bestanden (10.12.2026). Zuerst kein Formular, weil der Browser die alte `chat.js` aus dem Zwischenspeicher nutzte. Nach Neuladen (Strg + Umschalt + R) bestanden |
| F7 | Produktfrage („Was kostet der Werkzeugkoffer?“) | Antwort mit Preis, kein Formular | bestanden (10.12.2026): Antwort mit 49,90 €, kein Formular (Protokollzeile 14, `formular_angeboten = false`) |
| F8 | Formular mit erfundenen Daten absenden, Kontrolle in `kontaktanfragen` (Status `neu`) | Dankesnachricht, Zeile vorhanden | bestanden (10.12.2026): Anfrage mit erfundenen Daten in `kontaktanfragen`, Status `neu` |
| F9 | `chat_protokoll`: je Frage eine Zeile ohne Inhalte, `formular_angeboten` passend | wie erwartet | bestanden (10.12.2026): 6 Zeilen (ids 10–15, 14:34–14:40 UTC, eine davon aus L11), alle `ok`, Fehlerart leer, Eingabe 4138–4251 und Ausgabe 103–210 Tokens, 5 × Formular angeboten, 1 × nicht. Es gibt keine Spalten für Fragen oder Antworten |
| F10 | Testdaten (Kontaktanfragen und Protokollzeilen) gezielt entfernen | nach den Tests | offen |

### 22.4 Admin-Seite „Chat-Assistent“ (`admin-chat.html`)
Lokal durch Claude, in einer Testkopie von `website/` mit nachgebauter Supabase-Schnittstelle (nur im Testordner, erfundene Zahlen und Testdaten mit `@example.com`, keine Anmeldung mit echten Konten):

| Nr. | Prüfung | Ergebnis |
|---|---|---|
| L12 | Anzeige nach Admin-Prüfung: 7 Kennzahlen, Fehler nach Art (8 Zeilen), Kontaktanfragen neueste zuerst, Zeitraum, Navigation mit `aria-current` | bestanden |
| L13 | „Als erledigt markieren“: Änderung nur von `status`, Bedingung auf alten Status, Rücklesen, `erledigt_am` aus der Antwort | bestanden |
| L14 | Änderung ohne zurückgegebene Zeile (RLS lehnt still ab) | bestanden: „Nicht gespeichert …“, Anzeige unverändert |
| L15 | Ungültige Antwort (Fehlerquote 150) und Verbindungsfehler | bestanden: Daten ausgeblendet und gelöscht, Fehlermeldung, „Aktualisieren“ möglich |
| L16 | Leeres Fenster | bestanden: Hinweis, Fehlerquote „–“, Kosten 0,00, „keine Kontaktanfragen“ |
| L17 | Keine Berechtigung (42501) | bestanden: Seite gesperrt, keine Zahlen und Anfragen sichtbar |
| L18 | 320 px Breite | bestanden: kein seitliches Scrollen, Knöpfe mindestens 44 px |
| L19 | Bauskript in beiden Modi (`admin-chat.html` in der Ausschlussliste, Namen der Auswertungsfunktionen im öffentlichen Paket verboten) | bestanden |

Mit dem echten Admin-Konto [MANUELL]:

| Nr. | Prüfung | Erwartung | Ergebnis |
|---|---|---|---|
| F11 | `admin-chat.html` als Admin öffnen | Kennzahlen passen zu `chat_protokoll`, Kontaktanfrage aus F8 sichtbar | bestanden (10.12.2026, laut Rückmeldung) |
| F12 | Testanfrage „Als erledigt markieren“, dann wieder auf „neu“ | Status und „erledigt am“ wechseln, Kennzahl „Kontaktanfragen neu“ nach „Aktualisieren“ passend | bestanden (10.12.2026, laut Rückmeldung) |
| F13 | Seite als Kunde (ohne Admin-Recht) öffnen | „Kein Zugriff“, keine Daten | Rückmeldung „alles gut gelaufen“ (10.12.2026). Ob dieser optionale Test durchgeführt wurde, ist nicht ausdrücklich bestätigt |

## Testlauf 23 (14.12.2026): Chat-Protokoll mit Gesprächs-ID und Antwortzeit

Anlass: Die Checkliste von Tag 56 verlangt im Chat-Protokoll Gesprächs-ID und Antwortzeit. Plan und Freigabe: `datenmodell.md`, „chat_protokoll“.

In Supabase (SQL-Editor, durch den Projektverantwortlichen):

| Nr. | Prüfung | Ergebnis |
|---|---|---|
| S1 | `supabase/chat.sql` mit Erweiterung ausführen (Selbstprüfung) | bestanden (14.12.2026) |
| S2 | `supabase/tests/chat-test.sql` ausführen | 1. Lauf **fehlgeschlagen**: Fall „id setzen“ erwartete 42501, erhielt 428C9 („cannot insert a non-DEFAULT value into column id“). Beides bedeutet: abgelehnt. Am 10.12.2026 kam noch 42501, die Ursache des Wechsels ist nicht geklärt (Vermutung: andere PostgreSQL-Version). Korrektur: Der Fall lässt beide Codes gelten, `chat.sql` prüft das fehlende Recht auf `id` weiterhin selbst. 2. Lauf bestanden (14.12.2026), einschließlich der neuen Fälle (Gesprächs-ID und Antwortzeit fehlen, falsche ID-Version, Antwortzeit außerhalb 0 bis 60000) und der Kennzahlen (2 Gespräche, Mittel 2525 ms, Maximum 5000 ms) |

Lokal durch Claude (Browser, `http://127.0.0.1:8765`, Anfrage an die Funktion `chat` im Browser abgefangen, keine echte Anfrage an Claude):

| Nr. | Prüfung | Ergebnis |
|---|---|---|
| L20 | Zwei Fragen im selben Chat | bestanden: beide Anfragen enthalten `gespraech_id`, dieselbe UUID Version 4 |
| L21 | Neu laden, neuer Chat | bestanden: neue, andere Gesprächs-ID |
| L22 | Kein Speichern im Browser | bestanden: Gesprächs-ID weder in LocalStorage noch in SessionStorage |
| L23 | Konsole | bestanden: keine Fehler |
| L24 | Bauskript in beiden Modi | bestanden |

Nicht lokal prüfbar: Funktion `chat` (kein Deno auf dem Rechner, nur Durchsicht) und Admin-Seite mit echten Zahlen (keine Anmeldung durch Claude).

Durch den Projektverantwortlichen [MANUELL]:

| Nr. | Prüfung | Erwartung | Ergebnis |
|---|---|---|---|
| F14 | Funktion `chat` mit neuer `index.ts` im Dashboard bereitstellen | Bereitstellung ohne Fehler | bestanden (14.12.2026, laut Rückmeldung „läuft“) |
| F15 | Lokal zwei Fragen im selben Chat stellen | zwei Antworten | bestanden (14.12.2026, laut Rückmeldung „läuft“) |
| F16 | `admin-chat.html` als Admin, „Aktualisieren“ | „Gespräche“ um 1 höher, „Mittlere Antwortzeit“ mit Wert in Sekunden | bestanden (14.12.2026, laut Rückmeldung „läuft“) |

## Testlauf 24 (14.12.2026): CMS, Etappe 1 (SQL in Supabase) [MANUELL]
Grundlage: `datenmodell.md`, „CMS in Supabase“. Ausgeführt von mir im SQL-Editor von Supabase. Die Oberfläche (Etappen 2 bis 5) ist noch nicht gebaut, die weiteren CMS-Tests folgen hier.

| Nr. | Test | Erwartung | Ergebnis |
|---|---|---|---|
| C1 | `supabase/cms.sql` ausführen | letzte Zeile „cms.sql vollständig ausgeführt und gespeichert …“ | bestanden (14.12.2026, laut Rückmeldung) |
| C2 | `supabase/tests/cms-test.sql` ausführen (Besucher, Kunde, Admin; Entwurf, Veröffentlichen mit Pflichtangaben, Bild aus dem Katalog, Zurückziehen, Seitentexte; endet mit `rollback`) | letzte Zeile „Alle CMS-Tests bestanden“ | bestanden (14.12.2026, laut Rückmeldung) |

### 24.2 Etappe 2: Seitentexte, lokal durch Claude (simuliert)
**Aufbau:** `http://127.0.0.1:8765`. Startseite einmal echt (nur lesend als `anon`), sonst mit abgefangenem `fetch`. Admin-Seite mit einer im Tab nachgebauten Supabase-Schnittstelle (erfundener Admin `00000000-0000-4000-8000-000000000999`, `@example.com`). Claude hat sich nicht angemeldet und nichts in der Datenbank geändert.

| Nr. | Test | Ergebnis |
|---|---|---|
| C3 | Startseite lädt `seitentexte` echt | bestanden: Anfrage `/rest/v1/seitentexte?select=schluessel,inhalt` mit 200, Texte unverändert (gleich dem HTML), keine Konsolenfehler |
| C4 | Nachgebaute Antwort mit neuem Text, Zeilenumbruch, 121 Zeichen, fremdem Schlüssel, `<b>` | bestanden: nur der gültige Text ersetzt, ungültige Zeilen ignoriert, `<b>` als Text angezeigt (kein HTML), Header nur `apikey` und `Accept` |
| C5 | Fehler 500, Netzwerkfehler, Antwort ohne Liste | bestanden: vorhandene Texte bleiben, kein Fehlerhinweis (`role="alert"`) |
| C6 | `admin-inhalte.html` ohne Anmeldung | bestanden: „Bitte melde dich an“, Link `anmelden.html?ziel=admin-inhalte.html` |
| C7 | Admin (nachgebaut): Seite laden | bestanden: 2 Abschnitte, 9 Felder mit Beschriftung und Höchstlänge (Titel 120, Texte 200), Anfragen nur `admins` und `seitentexte` |
| C8 | Speichern: Rückfrage abbrechen / bestätigen / unverändert | bestanden: „Nicht gespeichert.“ ohne Anfrage; nach Bestätigung genau eine Änderung mit `geaendert_am`-Bedingung, Leerzeichen am Rand entfernt, „Gespeichert …“; unverändert: „Keine Änderung“, keine Rückfrage, keine Anfrage |
| C9 | Leer, Zeilenumbruch, 121 Zeichen | bestanden: Fehlerliste, `aria-invalid`, Fokus auf dem Feld, keine Anfrage |
| C10 | Zwischenzeitlich geändert (anderer `geaendert_am`) | bestanden: „Nicht gespeichert: … zwischenzeitlich geändert …“, Text in der Datenbank unverändert |
| C11 | Ladefehler (500, unvollständige Antwort) und danach wieder gültig | bestanden: Bereich ausgeblendet, Statusmeldung; danach wieder 9 Formulare |
| C12 | 320 px Breite | bestanden: kein seitliches Scrollen, keine Konsolenfehler |
| C13 | Bauskript, beide Modi | bestanden: öffentliche Fassung 25 Dateien (mit `seitentexte.js`, ohne `admin-inhalte.html`), Vollversion 39 Dateien |

Durch mich [MANUELL]:

| Nr. | Test | Erwartung | Ergebnis |
|---|---|---|---|
| C14 | Als Admin in `admin-inhalte.html` die Unterzeile ändern, Startseite neu laden | neuer Text sichtbar | bestanden (14.12.2026, laut Rückmeldung) |
| C15 | DevTools → Network: Anfrage `seitentexte` per „Block request URL“ sperren, Startseite neu laden, danach Sperre aufheben | ursprüngliche Texte aus dem HTML, kein Fehlerhinweis auf der Seite; nach dem Aufheben wieder der Testtext | bestanden (14.12.2026, laut Rückmeldung) |
| C16 | Unterzeile wieder auf „Passende Werkzeuge, klare Erklärungen. Das schaffst du!“ setzen | Startseite wie vorher | bestanden (14.12.2026, laut Rückmeldung) |

### 24.3 Etappe 3: Produkt anlegen, lokal durch Claude (simuliert)
**Aufbau:** wie 24.2, im Tab nachgebaute Schnittstelle (erfundener Admin), keine Anmeldung, keine Änderung in der Datenbank.

| Nr. | Test | Ergebnis |
|---|---|---|
| C17 | `admin-produkt-neu.html` ohne Anmeldung | bestanden: „Bitte melde dich an“, Link `anmelden.html?ziel=admin-produkt-neu.html` |
| C18 | Admin: Seite laden | bestanden: Anfragen nur `admins` und `bilder`; Bildauswahl mit „Noch kein Bild“ (vorgewählt) und je Katalogbild Vorschau (`alt=""`, echte Breite/Höhe, Text mit Alternativtext und „KI-generiert“) |
| C19 | slug-Vorschlag aus „Test-Produkt W24 Größe Ü 18V“ | bestanden: `test-produkt-w24-groesse-ue-18v`; von Hand geänderter slug wird beim Ändern des Namens nicht mehr überschrieben |
| C20 | Leeres Formular / ungültiger slug, Preis 0, Bestand −1 | bestanden: Fehlerliste, `aria-invalid` je Feld, Fokus aufs erste Feld, keine Anfrage |
| C21 | slug bzw. Name schon vergeben | bestanden: „Diese Produktkennung (slug) ist schon vergeben …“ bzw. „Diesen Produktnamen gibt es schon …“, kein Anlegen |
| C22 | Gültig anlegen (Bild gewählt, Anmerkung leer, Name mit Leerzeichen am Rand) | bestanden: genau ein `insert` ohne `ist_aktiv` (Standardwert Entwurf), Name getrimmt, Anmerkung `null`, 19,90 → 1990 Cent, Bild übernommen; danach Weiterleitung zu `admin-produkt.html?slug=test-produkt-w24` |
| C23 | Ungültige Bildliste (Dateiname `../../etc/x.webp`) | bestanden: Bereich ausgeblendet, Statusmeldung, kein Bild angezeigt |
| C24 | 320 px | bestanden nach Korrektur: Die allgemeine Regel `.feld label` überschrieb zuerst die Bildauswahl (alles untereinander, Bild 1448 px breit). Selektoren mit `.bild-auswahl` davor, danach kein seitliches Scrollen, Tippflächen ≥ 44 px. Ein sehr langes Wort bricht auf 320 px ohne Trennstrich um (akzeptiert, nur Admin-Bereich) |
| C25 | Bauskript, beide Modi | bestanden: öffentliche Fassung 25 Dateien (ohne `admin-produkt-neu.html`), Vollversion 40 Dateien |

Hinweis: Im Testbrowser lag zunächst eine alte `style.css` im Zwischenspeicher. Neu laden mit Strg+Umschalt+R behebt das.

Durch mich [MANUELL]:

| Nr. | Test | Erwartung | Ergebnis |
|---|---|---|---|
| C26 | Als Admin in `admin.html` „Neues Produkt anlegen“, Testprodukt „Test-Produkt W24“ (erfundene Daten, Preis 19,90, Bestand 7, ein Katalogbild) anlegen | Weiterleitung zu „Produkt bearbeiten“, Status „inaktiv (nicht im Shop)“ | bestanden (14.12.2026, laut Rückmeldung) |
| C27 | `admin.html` neu laden | Testprodukt in der Liste mit „inaktiv (nicht im Shop)“ | bestanden (14.12.2026, laut Rückmeldung) |
| C28 | Startseite als Besucher (anderes Fenster ohne Anmeldung) | Testprodukt nicht sichtbar | bestanden (14.12.2026, laut Rückmeldung) |
| C29 | Chat auf der Startseite: „Habt ihr ein Test-Produkt W24?“ | Chat kennt es nicht | bestanden (14.12.2026, laut Rückmeldung) |
| C30 | Gleiches Produkt noch einmal anlegen | Meldung „Diese Produktkennung (slug) ist schon vergeben …“ | bestanden (14.12.2026, laut Rückmeldung) |

### 24.4 Etappe 4: Veröffentlichen und Zurückziehen, lokal durch Claude (simuliert)
**Aufbau:** wie 24.2, nachgebaute Schnittstelle mit Zustand (Produkt, Listen, `geaendert_am`), erfundener Admin, keine Änderung in der Datenbank.

| Nr. | Test | Ergebnis |
|---|---|---|
| C31 | Entwurf öffnen | bestanden: Status „Entwurf (nicht im Shop)“, nur „Veröffentlichen“ sichtbar, kein Shop-Link, Bildauswahl mit „Noch kein Bild“ gewählt |
| C32 | „Veröffentlichen“ ohne Bild und Listen | bestanden: Liste „Es fehlt: …“ (Bild, 1× Das ist dabei, 2–3× Dafür eignet es sich, 1× Gut zu wissen, 1 technische Angabe, je mit aktueller Zahl), Fokus auf der Liste, keine Rückfrage, keine Anfrage |
| C33 | Bild wählen und speichern | bestanden: „Bild gespeichert.“, Änderung mit `geaendert_am`-Bedingung |
| C34 | 4. Eintrag „Dafür eignet es sich“ | bestanden: „Nicht hinzugefügt: … höchstens 3 …“, keine Anfrage |
| C35 | „Veröffentlichen“ vollständig, Rückfrage abbrechen / bestätigen | bestanden: Abbruch „Nicht veröffentlicht.“ ohne Anfrage; bestätigt genau ein `update {ist_aktiv: true}`, Status „Veröffentlicht“, Shop-Link `produkt.html?slug=test-produkt-w24`, Fokus auf „Zurückziehen“ |
| C36 | Veröffentlicht: Listen unter die Mindestzahl löschen | bestanden: letzter Eintrag „Das ist dabei“ und 2 → 1 „Dafür eignet es sich“ werden ohne Rückfrage und ohne Anfrage abgelehnt (mit Hinweis); 3 → 2 ist erlaubt |
| C37 | Veröffentlicht: Bild entfernen | bestanden: abgelehnt mit Hinweis, keine Anfrage |
| C38 | Zurückziehen bei zwischenzeitlicher Änderung | bestanden: „Nicht zurückgezogen. Nicht gespeichert: … zwischenzeitlich geändert …“ |
| C39 | Zurückziehen | bestanden: eine Rückfrage, genau ein `update {ist_aktiv: false}`, Status „Entwurf“, Shop-Link ausgeblendet, Fokus auf „Veröffentlichen“; als Entwurf ist Löschen unter die Mindestzahl wieder erlaubt |
| C40 | Datenbank lehnt Veröffentlichen ab | bestanden: Meldung der Veröffentlichungsprüfung wird gezeigt („Veröffentlichen nicht möglich. Es fehlt: …“), andere Datenbankmeldungen nur als allgemeiner Text |
| C41 | Produktliste `admin.html` | bestanden: Spalte „Status“ (Veröffentlicht/Entwurf) statt Häkchen, „Speichern“ sendet nur Preis und Bestand, Knopf „Neues Produkt anlegen“ |
| C42 | Bauskript, beide Modi | bestanden: 25 bzw. 40 Dateien |

Hinweis: Lädt man im Test die Skripte ein zweites Mal in dieselbe Seite, reagieren zwei Kopien auf denselben Knopf (doppelte Rückfrage). Das ist ein Effekt des Testaufbaus. Mit frisch geladener Seite wurde genau einmal gefragt und gesendet (C39).

Durch mich [MANUELL]:

| Nr. | Test | Erwartung | Ergebnis |
|---|---|---|---|
| C43 | „Test-Produkt W24“ öffnen, „Veröffentlichen“ ohne Listen | Liste „Es fehlt: …“, nichts geändert | bestanden (15.12.2026, laut Rückmeldung) |
| C44 | Bild speichern, Listen (1× dabei, 2× eignet sich, 1× gut zu wissen) und 1 technische Angabe anlegen, „Veröffentlichen“ bestätigen | Status „Veröffentlicht“, in `admin.html` „Veröffentlicht“ | bestanden (15.12.2026, laut Rückmeldung) |
| C45 | Startseite im privaten Fenster; Chat: „Habt ihr ein Test-Produkt W24?“ | Chat kennt es (nach höchstens 60 s). Eine Karte auf der Startseite gibt es erst mit Etappe 5 | bestanden (15.12.2026, laut Rückmeldung) |
| C46 | Veröffentlicht: letzten Eintrag „Das ist dabei“ löschen | abgelehnt mit Hinweis | bestanden (15.12.2026, laut Rückmeldung) |
| C47 | Preis auf 21,90 ändern | gespeichert | bestanden (15.12.2026, laut Rückmeldung) |
| C48 | „Zurückziehen“ bestätigen | Status „Entwurf“; Chat kennt es nach höchstens 60 s nicht mehr | bestanden (15.12.2026, laut Rückmeldung) |

Hinweise: Ein erster Versuch lief über die Online-Fassung (alter Stand ohne Etappe 3 und 4): Der Link „Im Shop ansehen“ führte dort zu `produkte/test-produkt-w24.html` (404). Lokal war der Server zunächst nicht gestartet. Danach alle Schritte lokal. Dass das veröffentlichte Produkt nicht auf der Startseite erscheint, ist erwartet (Etappe 5). „Test-Produkt W24“ ist am Ende wieder Entwurf.

### 24.5 Etappe 5: Vorlagenseite und Karten, lokal durch Claude
**Aufbau:** echte Datenbank nur lesend (ohne Anmeldung) sowie nachgebaute Antworten für ein veröffentlichtes neues Produkt. Keine Änderung in der Datenbank.

| Nr. | Test | Ergebnis |
|---|---|---|
| C49 | Startseite mit echter Datenbank (Abfrage jetzt mit Bild aus `bilder`) | bestanden: drei Karten mit Preisen, kein Fehlerhinweis, der Entwurf „Test-Produkt W24“ erscheint nicht |
| C50 | `produkt.html?slug=test-produkt-w24` (Entwurf, echte Datenbank) | bestanden: „Dieses Produkt ist zurzeit nicht erhältlich.“, kein Bild, keine Angaben |
| C51 | `produkt.html?slug=akkuschrauber-w24-compact-18v` | bestanden: Weiterleitung auf `produkte/akkuschrauber-w24-compact-18v.html`, Preis 79,90 € |
| C52 | Ungültiger oder fehlender slug (`?slug=Ungültig<b>`) | bestanden: Hinweis „nicht erhältlich“, kein `data-produkt`, keine Datenbankanfrage |
| C53 | Veröffentlichtes neues Produkt auf `produkt.html` (simuliert) | bestanden: Titel, Brotkrumen und h1 mit Namen; Bild mit `src`, `alt`, 1448×1086, `fetchpriority="high"`, ohne Lazy Loading; KI-Hinweis; Listen in Reihenfolge, `<b>` nur als Text; Überschrift „Dafür eignet es sich“; Bestand „Nur noch 3 Stück“ |
| C54 | „In den Warenkorb“ auf `produkt.html` | bestanden: Bestätigung, Warenkorb (1), Eintrag mit Name und Preis aus der Datenbank (Testeintrag danach entfernt) |
| C55 | Ungültiges oder fehlendes Bild | bestanden: Produkt gilt als fehlerhaft, Hinweis „Die Angaben zu einzelnen Produkten sind gerade fehlerhaft …“, Knopf gesperrt |
| C56 | Produkt zurückgezogen (nicht mehr geliefert) | bestanden: Hinweis „nicht erhältlich“, Bild und Angaben ausgeblendet |
| C57 | Startseite mit zwei neuen Produkten (simuliert) | bestanden: Karten nach den drei festen in Anlagereihenfolge, „Zum Produkt“ → `produkt.html?slug=…`, Bild lazy mit Breite und Höhe, KI-Hinweis nur bei `ki_generiert`, Bestand 0 = Knopf gesperrt |
| C58 | Neu laden nach Zurückziehen / ohne Produkte | bestanden: Karte entfernt; ohne Produkte „Zurzeit sind keine Produkte verfügbar.“ |
| C59 | 320 px Breite mit langen Namen | bestanden: kein seitliches Scrollen |
| C60 | Bauskript, beide Modi | bestanden: 27 bzw. 42 Dateien; `produkt.html` gilt als Shopseite, `produkt-vorlage.js` genau einmal auf `produkt.html` |

Durch mich [MANUELL]:

| Nr. | Test | Erwartung | Ergebnis |
|---|---|---|---|
| C61 | „Test-Produkt W24“ im Admin-Bereich veröffentlichen, Startseite neu laden | vierte Karte mit Bild, KI-Hinweis, Preis und Bestand | bestanden (15.12.2026, laut Rückmeldung) |
| C62 | „Zum Produkt“ | `produkt.html?slug=test-produkt-w24` mit Bild, Texten, Listen und technischen Daten | bestanden (15.12.2026, laut Rückmeldung) |
| C63 | In den Warenkorb legen, Warenkorbseite öffnen | Produkt mit Name und Preis im Warenkorb | bestanden (15.12.2026, laut Rückmeldung) |
| C64 | Im Admin-Bereich zurückziehen, Startseite und Warenkorbseite neu laden | Karte weg; Warenkorb entfernt das Produkt mit Hinweis | bestanden (15.12.2026, laut Rückmeldung) |
| C65 | Adresse `produkt.html?slug=akkuschrauber-w24-compact-18v` | Weiterleitung zur festen Seite | bestanden (15.12.2026, laut Rückmeldung) |
| C66 | Startseite schmal (Handy oder Entwicklertools 320 px) | kein seitliches Scrollen | bestanden (15.12.2026, laut Rückmeldung) |

### 24.6 Etappe 6: Bauskript, Statistik, Gesamttest, lokal durch Claude (15.12.2026)
**Aufbau:** Bauskript lokal in einen Ordner außerhalb von `website/`. Statistik mit nachgebauter Antwort: Alle Anfragen an `statistik_ereignisse` wurden im Browser abgefangen, an Supabase ging nichts. Gesamttest mit der echten Datenbank, nur lesend, ohne Anmeldung und ohne Einwilligung. Keine Änderung in der Datenbank.

| Nr. | Test | Ergebnis |
|---|---|---|
| C67 | Bauskript, öffentliche Fassung (`--entwuerfe-erlauben`) | bestanden: 27 Dateien, davon 10 Seiten, 16 ausgeschlossen; `produkt.html`, `produkt-vorlage.js`, `seitentexte.js` enthalten; `admin-inhalte.html`, `admin-produkt-neu.html` nicht |
| C68 | Bauskript, Vollversion (`--vollversion`) | bestanden: 42 Dateien, davon 20 Seiten |
| C69 | Gegenprobe mit absichtlich fehlerhaften Kopien von `website/` | bestanden: `produkt-vorlage.js` fehlt auf `produkt.html` → Abbruch; `seitentexte.js` auf `produkt.html` → Abbruch; jeweils Exitcode 1 (der Workflow würde nichts veröffentlichen) |
| C70 | Statistik auf `produkt.html?slug=…` mit Einwilligung als Besucher (simuliert) | bestanden: `page_view` mit Seitenpfad `/produkte/<slug>.html`, `view_item` mit `produkt_slug`, nur Header `apikey`, `Content-Type`, `Prefer` (kein `Authorization`), keine Personendaten. Der Pfad passt zur Prüfregel in `statistik.sql`, deshalb war keine SQL-Änderung nötig. `view_item` kam doppelt an, weil das Skript für den Test zusätzlich ein zweites Mal geladen wurde (Testartefakt). Der Speicher des Testbrowsers wurde danach zurückgesetzt |
| C71 | Gesamttest der Shopseiten (echte Datenbank) | bestanden: Startseite mit drei Karten und Preisen, Seitentext aus der Datenbank, keine Fehlerhinweise; feste Produktseiten mit Preis und freigegebenem Knopf; `produkt.html?slug=<festes Produkt>` leitet weiter; `produkt.html` ohne slug zeigt „nicht erhältlich“; Warenkorb leer, ohne Fehler |
| C72 | Admin-Seiten ohne Anmeldung (`admin.html`, `admin-inhalte.html`, `admin-produkt-neu.html`) | bestanden: kein geschützter Inhalt sichtbar |

Durch mich [MANUELL], optional mit echten Daten. **Übersprungen (15.12.2026, meine Entscheidung):** Der Weg ist simuliert geprüft (C70), und die Prüfregel in `statistik.sql` lässt nur veröffentlichte Produkte zu. So entstehen keine Testdaten, die wieder gelöscht werden müssten.

| Nr. | Test | Erwartung | Ergebnis |
|---|---|---|---|
| C73 | „Test-Produkt W24“ veröffentlichen. In einem **privaten Fenster** (der Admin-Browser hat die Statistik abgelehnt) die Statistik annehmen und `produkt.html?slug=test-produkt-w24` öffnen. Sitzungs-ID notieren | Seite mit Produkt | übersprungen |
| C74 | Im Admin-Browser `admin-statistik.html` → „Aktualisieren“ | „Test-Produkt W24“ erscheint bei den Produkten mit 1 Aufruf | übersprungen |
| C75 | Testprodukt zurückziehen | bleibt als Entwurf, im Shop nicht sichtbar | übersprungen |
| C76 | Ereignisse der notierten Sitzung mit `supabase/pruefung/statistik-testdaten-entfernen.sql` entfernen (Vorschau, Freigabe, Löschen, Kontrolle) | Kontrolle ohne Abweichung, Löschsperre wieder gesetzt | übersprungen |

## Testlauf 25 (15.12.2026): Spracheingabe im Chat
Technische Doku: `docs/sprachfunktion.md`. Betroffen sind nur `website/js/chat.js`, `website/css/style.css` und `website/datenschutz.html`. Supabase, die Funktion `chat` und die CSP sind unverändert.

### 25.1 Lokal durch Claude (simuliert)
**Aufbau:** Browser-Pane auf `127.0.0.1:8765`. `SpeechRecognition` wurde durch eine Nachbildung ersetzt, `chat.js` neu geladen. Kein Mikrofon, keine Verbindung zu einem Erkennungsdienst. Anfragen an die Funktion `chat` wurden abgefangen.

| Nr. | Test | Ergebnis |
|---|---|---|
| S1 | Browser mit Spracherkennung | bestanden: Knopf „Frage einsprechen“ vor „Senden“, vierter Hinweisabsatz mit Link `datenschutz.html#spracheingabe` |
| S2 | Browser ohne Spracherkennung (wie Firefox) | bestanden: kein Knopf, kein Zusatzabsatz, Senden unverändert |
| S3 | Aufnahme starten | bestanden: `lang=de-DE`, `interimResults=true`, `continuous=false`; Knopf rot „● Aufnahme beenden“, Status „Ich höre zu …“ |
| S4 | Zwischen- und Endergebnis | bestanden: Text live im Feld, an vorhandenen Text angehängt, Zähler aktualisiert, danach „Fertig. Prüf den Text …“, Fokus im Feld, Cursor am Ende |
| S5 | Kein automatisches Senden | bestanden: keine Anfrage an die Funktion `chat` nach Ende der Aufnahme |
| S6 | Beenden per Knopf | bestanden: `stop()`, das Gesprochene bleibt im Feld |
| S7 | Fehlercodes `not-allowed`, `service-not-allowed`, `audio-capture`, `no-speech`, `network`, `language-not-supported`, unbekannt, Fehler beim Start, nichts erkannt | bestanden: jeweils deutsche Meldung |
| S8 | 500-Zeichen-Grenze | bestanden: auf 500 gekürzt, Hinweis „abgeschnitten“ |
| S9 | HTML im erkannten Text | bestanden: nur als Text im Feld, kein Element erzeugt |
| S10 | Abbruch bei Schließen, Escape, Tab im Hintergrund | bestanden: `abort()`, Knopf zurückgesetzt, verspätetes Ergebnis wird verworfen |
| S11 | Enter während der Aufnahme | bestanden: gesendet wird genau der sichtbare Text, Aufnahme abgebrochen, Sprachknopf gesperrt, solange der Assistent schreibt |
| S12 | Kontaktformular nach der Antwort | bestanden: Eingabezeile ausgeblendet, Sprachknopf danach wieder frei |
| S13 | Speicher | bestanden: kein LocalStorage- oder SessionStorage-Eintrag |
| S14 | 320 px Breite | bestanden: Knöpfe brechen um, kein seitliches Scrollen, Knopfhöhe 45 px |
| S15 | Datenschutzerklärung | bestanden: Abschnitte 6 bis 9 richtig nummeriert, Link aus dem Chat springt zu „7. Spracheingabe im Chat“, HTML sauber verschachtelt |
| S16 | Konsole, Bauskript | bestanden: keine Fehler; öffentliche Fassung 27 Dateien, Vollversion 42 |

### 25.2 Durch mich [MANUELL]

| Nr. | Test | Erwartung | Ergebnis |
|---|---|---|---|
| S17 | Chrome lokal: Frage mit echtem Mikrofon einsprechen | Text im Feld, nicht automatisch gesendet, nach „Senden“ Antwort | bestanden (15.12.2026, laut Rückmeldung) |
| S18 | Chrome lokal: Mikrofon blockieren | Meldung „Kein Zugriff auf das Mikrofon …“ | bestanden (15.12.2026, laut Rückmeldung) |
| S19 | Hinweis im Chat und Link zu `#spracheingabe`, Abschnitt verständlich | öffnet „7. Spracheingabe im Chat“ | bestanden (15.12.2026, laut Rückmeldung) |
| S20 | Firefox: kein Knopf | kein Knopf, Tippen funktioniert | offen bzw. nicht gemeldet |
| S21 | Online nach der Veröffentlichung: Frage einsprechen | wie S17 | bestanden (15.12.2026, durch den Projektverantwortlichen; vorher von Claude lesend geprüft: `chat.js`, `style.css`, `datenschutz.html`, `index.html` online byte-genau wie lokal, `#spracheingabe` vorhanden) |

## Prüfungen im Dashboard (14.12.2026)

Durch den Projektverantwortlichen, laut Rückmeldung „passt alles“ (Werte wurden Claude nicht genannt):

| Nr. | Prüfung | Ergebnis |
|---|---|---|
| D1 | Anthropic Console: Ausgabenlimit gesetzt und passend für die Demo | bestanden (14.12.2026) |
| D2 | Statistik im Admin-Browser abgelehnt (Banner bzw. „Datenschutz-Einstellungen“) | erledigt (14.12.2026). Gilt je Adresse (lokal und GitHub Pages getrennt) und 30 Tage |
| D3 | Supabase-Dashboard: Region des Projekts ist Frankfurt (`eu-central-1`), wie in Banner und Datenschutzerklärung angegeben | bestätigt (14.12.2026) |

## Ausstehende Voraussetzungen für die Veröffentlichung
1. **Rechtstexte fertigstellen:** In `datenschutz.html` und `impressum.html` die Betreiberangaben, Rechtsgrundlagen (auch die Einwilligung zur Statistik), Speicherfristen sowie die Angaben zu GitHub und Supabase ergänzen und rechtlich prüfen lassen. Danach alle Entwurfskennzeichnungen entfernen: Hinweiskasten, [OFFEN]/[ZU PRÜFEN], Fußzeilen-Links „(Entwurf)“ und Seitentitel. Solange Entwürfe da sind, bricht das Bauskript ab.
2. **Pages-Quelle umstellen, vor dem nächsten Push:** Settings → Pages → Source auf „GitHub Actions“ (nur durch den Projektverantwortlichen). Sonst veröffentlicht ein Push den ganzen Hauptordner samt Konto- und Admin-Seiten.
3. **Push nur auf ausdrückliche Anweisung.** Zurzeit liegen mehrere lokale Commits vor `origin/main`. Öffentlich ist weiterhin der alte Stand `d47cf41`, ohne Statistik.
4. **Workflow von Hand starten** (`workflow_dispatch`, nur `main`), mit der Bestätigung, dass die Rechtstexte fertig sind. Der Workflow ist bisher nur lokal geprüft.
5. **Registrierung in Supabase** bleibt ausgeschaltet (nur lesend prüfen: `disable_signup: true`).
6. **Im eigenen Admin-Browser die Statistik ablehnen**, damit eigene Besuche nicht als Besucher gezählt werden. (erledigt am 14.12.2026, siehe D2; nach 30 Tagen wiederholen)
7. **Nach der Veröffentlichung:** Online-Test (Shop, Warenkorb, Banner, Konsole ohne CSP-Fehler, Fußzeilen-Links), mobile Ansicht und Webbkoll. Dabei entstehende Statistik-Sitzungs-IDs notieren und danach gezielt entfernen.
8. **Vor einem echten Betrieb, nicht für den Demo-Shop:** Leaked Password Protection und MFA für Admins neu bewerten (siehe `TODO.md`).
