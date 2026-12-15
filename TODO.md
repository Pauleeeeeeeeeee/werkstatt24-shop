# TODO WERKSTATT24: Ideen für spätere Verbesserungen

Hier stehen Punkte, die bewusst **nicht** jetzt umgesetzt werden. Neue Funktionen und Änderungen an Produkten oder Preisen brauchen weiterhin die Freigabe des Projektverantwortlichen.

## Design-Feinschliff
- [ ] **Produktkarten:** Die Preise stehen nicht auf einer Linie, wenn eine Beschreibung drei statt zwei Zeilen hat. Ursache: Die Regel `.karte p { flex-grow: 1 }` in `website/css/style.css` dehnt jeden Absatz. Später prüfen, ob Preis und Buttons am unteren Kartenrand ausgerichtet werden können, ohne das übrige Layout zu ändern. (Aufgefallen am 30.11.2026, kein Fehler durch den Bildeinbau.)

## Veröffentlichung auf GitHub Pages (offene Entscheidungen, Stand 06.12.2026)
Vollständige Liste der Voraussetzungen (Stand nach Aufgabe 5): `tests/funktionstests.md`, „Ausstehende Voraussetzungen für die Veröffentlichung“.

- [ ] **Push nur auf ausdrückliche Anweisung:** Lokal liegen mehrere Commits vor `origin/main`. Öffentlich ist weiterhin der alte Stand `d47cf41` (ohne Statistik). Vorher die Pages-Quelle umstellen (nächster Punkt).
- [ ] **Pages-Quelle umstellen, vor dem nächsten Push:** Settings → Pages → Source von „Deploy from a branch“ auf „GitHub Actions“ (nur durch den Projektverantwortlichen). Sonst veröffentlicht ein Push auf `main` automatisch den ganzen Hauptordner samt Konto- und Admin-Seiten. Danach prüfen, was unter `https://pauleeeeeeeeeee.github.io/werkstatt24-shop/` noch erreichbar ist (bisher alter Stand mit `/website/` und `/CLAUDE.md`).
- [x] **Konto und Admin in der öffentlichen Fassung:** entschieden und umgesetzt (06.12.2026). Die öffentliche Fassung hat keine Anmeldung und keinen Admin-Bereich (Positivliste in `scripts/oeffentliche-fassung-bauen.py`, Hinweisseite statt `konto.html`). Lokal bleibt alles vollständig.
- [ ] **Veröffentlichungshindernis: Datenschutzhinweis und Impressum fertigstellen.** Entwürfe liegen in `website/datenschutz.html` und `website/impressum.html`. Offen sind Betreiberangaben, Rechtsgrundlagen, Speicherfristen, Angaben zu GitHub und Supabase (Protokolle, Übermittlung außerhalb der EU, Auftragsverarbeitung) und ob ein Impressum nötig ist. Rechtlich prüfen lassen. Danach die Kennzeichnung „Entwurf“ und alle [OFFEN]/[ZU PRÜFEN] entfernen. Solange sie da sind, bricht das Bauskript im Workflow ab. `noindex` bleibt (Lernprojekt).
  - **Vor der Veröffentlichung alle Entwurfskennzeichnungen entfernen:** in den Rechtstexten selbst (Hinweiskasten „Entwurf, nicht veröffentlichungsreif“, „Stand: Entwurf vom …“, alle [OFFEN]/[ZU PRÜFEN]), in den Fußzeilen-Links aller Seiten („Impressum (Entwurf)“, „Datenschutzhinweis (Entwurf)“) und in den Seitentiteln (`<title>` von `datenschutz.html` und `impressum.html`). Achtung: Das Bauskript prüft nur den Hinweiskasten und die Markierungen [OFFEN]/[ZU PRÜFEN], nicht die Fußzeilen-Links und Seitentitel. Diese bitte selbst kontrollieren (zum Beispiel nach „Entwurf“ suchen).
- [ ] **Erster Lauf des Workflows auf GitHub:** Der Workflow ist nur lokal geprüft (Syntax, Bauskript). Ob Checkout, Upload und Veröffentlichung auf GitHub durchlaufen, zeigt erst der erste Start nach Klärung der Rechtstexte.
- [ ] **Optional: Schutzregel für die Umgebung `github-pages`:** In den Repository-Einstellungen festlegen, dass nur `main` veröffentlichen darf (von GitHub empfohlen).
- [ ] **Im eigenen Admin-Browser die Statistik ablehnen**, damit eigene Besuche nicht als Besucher gezählt werden.
- [ ] **Nach der ersten Veröffentlichung:** Live-Test unter der Pages-Adresse (Shop, Warenkorb, Einwilligungsbanner, Konsole ohne CSP-Fehler, Fußzeilen-Links), mobile Ansicht und Webbkoll. Dabei entstehende Statistik-Sitzungs-IDs notieren und danach gezielt entfernen.
- [x] **Suchmaschinen:** entschieden (06.12.2026), alle Seiten haben `noindex`, da es sich um ein Lernprojekt handelt.

## Webanalyse und Statistik (Tag 49/50, Stand 06.12.2026)
Plan: `implementierungsplan.md`. Datenmodell: `datenmodell.md`, Abschnitt „Statistik“.

**Stand: Aufgaben 1–5 lokal abgeschlossen (06.12.2026).** Die Veröffentlichung ist nicht Teil davon und braucht eine eigene Freigabe. Zurückgestellte und ungeklärte Punkte stehen unten weiter als offen.

- [x] **Aufgabe 1 Planen:** Plan zusammengeführt und freigegeben. `datenmodell.md`, `CLAUDE.md` und `TODO.md` sind ergänzt (06.12.2026).
- [x] **Aufgabe 2 Tabelle in Supabase** (erledigt, 06.12.2026, siehe `tests/funktionstests.md`, Testlauf 11 und 12):
  - [x] `statistik.sql`, `statistik-loeschjob.sql`, `tests/statistik-test.sql` geschrieben, geprüft und in Supabase ausgeführt. Statistik-Test und `rls-test.sql` bestanden.
  - [x] Cron (`pg_cron`) ist in unserem Free-Projekt verfügbar und eingeschaltet. Job `statistik-aufraeumen` angelegt (ID 1, `17 * * * *`, aktiv, Rolle postgres).
  - [x] Security Advisor: 0 Errors, 1 bekannte Warning (Leaked Password Protection), 0 Suggestions. Keine neue Warnung.
  - [x] API-Rechte als anon nur lesend geprüft: Produkte lesbar, Statistiktabelle und alle vier Auswertungsfunktionen gesperrt (42501).
  - [x] **Ersten automatischen Cron-Lauf kontrolliert** (`cron.job_run_details`): Status `succeeded` (06.12.2026, Projektverantwortlicher). Erste Kontrolle vorher: noch keine Zeilen. Dokumentiert in `tests/funktionstests.md`, Testlauf 11 (T7).
  - [x] `pruefung/statistik-testdaten-entfernen.sql` geschrieben (06.12.2026, in Aufgabe 3) und in Aufgabe 5 ausgeführt (49 Ereignisse, Tabelle danach leer, Löschsperre wieder gesetzt).
- [x] **Aufgabe 3 Banner und Tracking** (umgesetzt und committet am 06.12.2026, `cfee1e6`, siehe `tests/funktionstests.md`, Testlauf 13, 14 und 15). Die offenen Punkte darunter gehen in Aufgabe 5 über:
  - [x] `einwilligung.js`, `statistik.js`, `statistik-konto.js`, Einhängepunkte in `app.js`, Fußzeile und Skripte aller 15 Seiten, CSS, Datenschutzseite, Bauskript.
  - [x] Browser-Tests mit nachgebauter Schnittstelle (lokale und öffentliche Fassung), Fehlertests des Bauskripts.
  - [x] Kontrollierte API- und Browser-Tests gegen Supabase als anon (Test-Sitzungs-IDs im Testprotokoll).
  - [x] Meine Tests mit echten Konten, Hauptfälle (Testlauf 15): Banner, Ablehnen, Zustimmen, Widerruf, Kunde wird erfasst, Admin im selben Tab nicht, nach Abmeldung wieder erfasst, Zurück-Taste im Kundenkonto, Security Advisor.
  - [ ] **Ungeklärte Abweichung M6:** vier Ereignisse (`folge` 7–10) beim ersten Wechsel von Kunde A zum Admin. Lesend geprüft: plausibel Klicks zwischen Abmeldung und Admin-Anmeldung oder in einem anderen Tab, kein Codefehler gefunden. Mit Abfrage 2 in Testlauf 15 klären. → In Aufgabe 5 untersucht: nicht reproduziert, **bleibt ungeklärt** (Testlauf 19).
  - [x] Sitzungs-ID aus M8 ermittelt: gehört zur bestehenden Sitzung `5df11383-…`. Bestand: 4 Sitzungen, 34 Ereignisse (06.12.2026).
  - [x] Direkte, angemeldete POST-Anfrage eines echten Admins an die REST-Schnittstelle (nur abgesichert). Bisher geprüft: Oberfläche (M7) und SQL-Test mit nachgestelltem Admin. Erledigt in Testlauf 18 (A2: 403 · 42501 row-level security).
  - [ ] Restliche Schritte aus `tests/anleitung-statistik.md`: Konsolen-Tests als Kunde und Admin → Kunde erledigt (Testlauf 18). **Offen bleibt die Zurück-Taste mit echtem Browser-Zwischenspeicher** (zurückgestellt, siehe Aufgabe 5).
  - [x] Testdaten (damals 34 Zeilen in 4 Sitzungen) in Aufgabe 5 entfernt, zusammen mit allen späteren Testdaten (06.12.2026).
  - [x] Lokaler Commit (`cfee1e6`, 06.12.2026).
- [x] **Aufgabe 4 Tab Statistik** (funktional abgeschlossen und lokal committet am 06.12.2026, siehe `tests/funktionstests.md`, Testlauf 16 und 17). Die offenen Punkte gehen in Aufgabe 5 über:
  - [x] `admin-statistik.html`, Zweig in `admin.js`, Admin-Navigation auf allen fünf Admin-Seiten, `ZIELE` in `konto-basis.js`, CSS, Bauskript (neue Prüfung gegen Dashboard-Reste im Paket).
  - [x] Tests mit nachgebauter Schnittstelle: Besucher, Kunde, Admin, leere Daten, Fehler, Zeitlimit, entzogene Berechtigung, ungültige Sitzung, Abmelden und Zurück-Taste, Zwischenspeicher (nachgestellt), Benutzerwechsel, Tastatur, 320 px, Shop unverändert, öffentliche Fassung, 22 Fehlerfälle des Bauskripts.
  - [x] Meine Prüfung mit dem echten Admin (Testlauf 17): 8 Kennzahlen, Trichter und 12 Produktwerte gegen die Rohdaten bestätigt, 4 von 6 Ereignistypen bestätigt, Zugriff ohne Anmeldung, als Kunde und nach Abmeldung mit Zurück-Taste gesperrt, mobile Ansicht, Tastatur, Gestaltung akzeptiert.
  - [x] Lokaler Commit (06.12.2026).
- [x] **Aufgabe 5 Testen: lokal abgeschlossen (06.12.2026)**, siehe `tests/funktionstests.md`, Testlauf 18, Testlauf 19 und „Abschluss von Aufgabe 5“. Die **Veröffentlichung** (mit Online-Test, mobiler Ansicht und Webbkoll) ist nicht Teil des Abschlusses. Sie braucht eine eigene Freigabe, die Voraussetzungen stehen oben unter „Veröffentlichung auf GitHub Pages“. Die mit [ ] markierten Punkte darunter sind **zurückgestellt bzw. ungeklärt, nicht bestanden**. **Übernommen aus Aufgabe 3:**
  - [x] Abweichung M6 untersucht (Testlauf 19): **nicht reproduziert, Ursache nicht eindeutig geklärt**. Eingegrenzt: nicht aus einer Admin-Anmeldung (Testlauf 18, A2). Bleibt als bekannte, ungeklärte Abweichung dokumentiert.
  - [x] Direkte, angemeldete POST-Anfrage eines echten Admins an die REST-Schnittstelle (Testlauf 18, A2: 403 · 42501 row-level security).
  - [x] Konsolen-Tests als Kunde und Admin sowie Admin → Kunde im selben Tab (Testlauf 18).
  - [ ] Zurück-Taste mit echtem Browser-Zwischenspeicher bei der Statistik (Besucher-Test B4): **bewusst zurückgestellt, nicht durchgeführt** (Testlauf 19).
  - [x] Testdaten gezielt gelöscht (06.12.2026): **alle 49 Ereignisse aus 8 Sitzungen**, ausdrücklich einschließlich der 4 nicht eindeutig zugeordneten. Kontrolle: Tabelle leer. Löschsperre im Skript wieder gesetzt.

  **Übernommen aus Aufgabe 4 (nicht bestanden, sondern offen, Testlauf 17):**
  - [x] Ereignistabelle: `view_cart` = 6 und `purchase` = 3 im Dashboard bestätigt (Testlauf 19).
  - [x] Netzwerktest Dashboard (Anleitung D3): nur die vier Auswertungsfunktionen, Bestand unverändert (Testlauf 18).
  - [x] Netzwerktest als Kunde (Anleitung D4): keine Anfrage an `rpc/…` (Testlauf 18).
  - [x] Zeitraumangabe und Hinweis zur Betragsabweichung im Dashboard (Testlauf 18).
  - [ ] Zurück-Taste mit nachweislich echtem Browser-Zwischenspeicher (bfcache): Nach Admin-Abmeldung und Zurück-Taste erscheint „Bitte melde dich an“ ohne Statistikdaten (Testlauf 19). **Echter bfcache nicht nachgewiesen**, zurückgestellt.

  **Aufgabe 5, eigene Prüfungen (Testlauf 18):**
  - [x] Automatisiert A1–A6 (REST als anon, Gesamtprüfung lokal, Statistik mit Mock, öffentliche Fassung, Codeprüfung).
  - [x] Konsolen-Prüfblöcke B1–B3 (Kunde 19 bestanden + 1 Info, Admin 17 bestanden + 1 geklärter Hinweis).
  - [x] B5: Ursache für `c629cb1f-…` technisch nachgestellt (Strg+Klick auf „Im Shop ansehen“ → neuer Tab als Besucher), historische Zuordnung unbewiesen. M6 nicht reproduziert (Testlauf 19).
  - [x] B6: Cron aktiv (`17 * * * *`, letzte drei Läufe erfolgreich), Security Advisor 0 Fehler, 1 bekannte Warnung, 0 Hinweise (Testlauf 19).
  - [ ] B4: Admin-Fall ohne sichtbare Daten bestanden, echter bfcache nicht nachgewiesen. Besucher-Test zurückgestellt.
  - [x] Testdaten gelöscht, Testprotokoll und Aufgabe 5 lokal abgeschlossen (06.12.2026).
  - [ ] **Veröffentlichung, Online-Test, mobile Ansicht, Webbkoll:** eigene Freigabe (siehe „Veröffentlichung auf GitHub Pages“).
- [x] **Geklärt (Testlauf 14, 06.12.2026):** Auch das Eintragen (POST) als anon funktioniert nur mit dem Header `apikey` (Publishable Key), **ohne** `Authorization`. Die Prüfung „kein `Authorization` im öffentlichen JavaScript“ im Bauskript bleibt deshalb wie geplant.
- [x] ~~Falls Cron im kostenlosen Tarif nicht verfügbar ist: Alternative abstimmen.~~ Entfällt: `pg_cron` ist in unserem Free-Projekt verfügbar (06.12.2026).
- [ ] **Bonusaufgabe:** zusätzliche Ereignistypen, zurückgestellt.
- [ ] **Später, optional:** Limit pro IP-Adresse über `pgrst.db_pre_request` (Supabase-Doku „Securing your API“), erneute Einwilligung bei geänderten Bannertexten (Feld `version`).

**Akzeptierte Einschränkungen (06.12.2026):**
- Erfundene, aber gültige Ereignisse kann jeder mit dem öffentlichen Schlüssel senden. Die Einwilligung lässt sich auf dem Server nicht prüfen.
- Die Mengenbremsen sind ungefähr und können bei gleichzeitigen Anfragen überschritten werden. Ist die Stundengrenze ausgeschöpft, fehlen Statistikdaten, der Shop ist nicht betroffen.
- Keine garantierte Löschung nach 29 Tagen, wenn das Supabase-Projekt pausiert ist.
- Ein Admin, der in einem anderen Tab ohne Anmeldung den Shop besucht, zählt dort als Besucher. Empfehlung: im eigenen Admin-Browser „Ablehnen“.
- Zwei Tabs können dieselbe Reihenfolgenummer vergeben. `folge` ist im Browser manipulierbar (wirkt nur auf die eigene Sitzung).
- Bei angemeldeten Kunden verarbeitet Supabase die Anmeldung kurz für die RLS-Prüfung. Gespeichert wird nichts davon.
- Lokale Shopseiten laden `konto-basis.js` (öffentlich nicht).
- Wird die Rolle erst nach mehr als 8 Sekunden geklärt, sind die bis dahin wartenden Ereignisse verworfen. Spätere Ereignisse derselben Seite werden dann mit der geklärten Rolle erfasst.
- Die Rückkehr per „Zurück“ aus dem Browser-Zwischenspeicher ist nur mit einem nachgestellten `pageshow`-Ereignis getestet (der Test-Browser hat die Seite neu geladen). Mit der echten Zurück-Taste ist nur der Admin-Fall geprüft: keine Daten sichtbar. Der echte bfcache ist dabei nicht nachgewiesen (Testlauf 19).
- Die Herkunft einzelner Statistikereignisse lässt sich nachträglich nicht belegen, weil bewusst keine Tab-, Konto- oder Gerätedaten gespeichert werden. In Aufgabe 5 waren deshalb 4 Testereignisse nicht eindeutig zuzuordnen (gelöscht).
- Das Banner nimmt auf dem Handy bis zu 70 % der Höhe ein. Die Knöpfe bleiben sichtbar, der Text ist scrollbar.
- Ein Widerruf im Browser kann eine schon verarbeitete Anfrage nicht rückgängig machen.

## Sicherheit beim späteren Hosting
- [ ] **HTTP-Header statt nur Meta-Tag:** Die Content-Security-Policy steht derzeit als `<meta>` in jeder Seite. `frame-ancestors 'none'` (Schutz davor, dass fremde Seiten den Shop in einen Rahmen einbetten) wirkt nur als HTTP-Header. **GitHub Pages erlaubt keine eigenen Header.** Dort bleibt das Clickjacking-Risiko bestehen. Es ist gering, weil die öffentliche Fassung keine Anmeldung und keine Eingaben hat (siehe `CLAUDE.md`). Nur bei einem anderen Hosting mit eigenen Headern lösbar. (Notiert am 06.12.2026, ergänzt am 06.12.2026.)
- [ ] **Gemeinsamer Ursprung auf github.io:** Alle Projektseiten unter `pauleeeeeeeeeee.github.io` teilen sich LocalStorage, SessionStorage (im selben Tab) und `'self'`. Nur vertrauenswürdige Projekte unter dieser Adresse veröffentlichen, oder später eine eigene Domain nutzen.
- [ ] **Schutz vor bekannt gewordenen Passwörtern (Leaked Password Protection):** Security-Advisor-Warnung, im kostenlosen Supabase-Tarif nicht verfügbar. Für den Demo-Shop bewusst akzeptiert (06.12.2026). Vor einem echten Betrieb einschalten (Tarif prüfen) oder neu bewerten.
- [ ] **MFA für Admin-Konten:** Supabase bietet eine Zwei-Faktor-Anmeldung an. Prüfen, ob der Admin-Bereich sie verlangen soll (`aal2`). Das bräuchte Anpassungen an RLS und Website. (Notiert am 06.12.2026.)

## Supabase-Anbindung
- [ ] **supabase-js aktualisieren:** Neue Versionen gelegentlich prüfen (Sicherheitsupdates). Ein Update nur nach Freigabe, mit Prüfsumme und angepasstem `website/js/vendor/README.md`.

## Konto und Admin-Bereich
- [ ] **Passwort vergessen / Passwort ändern / E-Mail ändern / Konto löschen:** bewusst noch nicht umgesetzt (braucht E-Mail-Versand bzw. eigene Abläufe).
- [ ] **Reihenfolge von Listenpunkten im Admin ändern:** Neue Einträge kommen derzeit ans Ende. Verschieben fehlt.
- [ ] **E-Mail in der Admin-Kundenliste:** Die E-Mail liegt nur in `auth.users`. Dafür bräuchte es eine neue Datenbankfunktion (zuerst in `datenmodell.md` planen, dann Freigabe).
- [ ] **Sitzung beim Kontowechsel:** Meldet man sich im selben Tab mit einem anderen Konto an, ohne sich vorher abzumelden, bleibt die vorherige Sitzung beim Server gültig, bis sie abläuft. Im Browser ist sie gelöscht. Prüfen, ob vorher automatisch abgemeldet werden soll.
- [ ] **Offene manuelle Tests (nach Testlauf 9):** Fehlermeldungen der Registrierung mit echter Supabase, Profiländerung im Kundenkonto, Aktiv-Status, Listen und technische Daten im Admin, gleichzeitige Änderung, Kontrolle der Nutzerliste auf fremde Konten. Optional: abgesicherte Konsolen-Schreibtests für Admin-Rechte, slug und Löschen (bisher nur durch `rls-test.sql` geprüft). Siehe `tests/funktionstests.md`.
- [ ] **Lieferadresse:** im Datenmodell vorgesehen, kommt mit der Bestellfunktion (eigene Freigabe).
- [ ] **Produkte anlegen und Bestellstatus ändern in der Oberfläche:** Die Datenbank erlaubt das berechtigten Admins schon. Die Website bietet es bewusst nicht an (Entscheidung vom 06.12.2026). Neue Produkte weiter nach der Regel in `CLAUDE.md`, Statuswechsel erst mit der Bestellfunktion.

## Chat-Assistent: Spracheingabe (seit 15.12.2026, siehe `docs/sprachfunktion.md`)
- [ ] **Erkennung auf dem Gerät:** `processLocally = true` (laut MDN experimentell, Chrome und Edge ab Version 139). Dann gehen weder Audio noch Text an einen Dienst des Herstellers. Vorher prüfen: Browser-Unterstützung, einmaliger Download des Sprachpakets, Verhalten ohne Paket. Danach Hinweis und Datenschutzerklärung anpassen.
- [ ] **Antwort vorlesen** (Text-to-Speech über `speechSynthesis`). Auch dabei können bei Online-Stimmen Texte an den Hersteller gehen, also Hinweis und Datenschutzerklärung ergänzen.
- [ ] **Herstellerangaben klären:** Was Google (Chrome), Microsoft (Edge) und Apple (Safari) mit Aufnahmen der Web Speech API tun und wie lange sie gespeichert werden. Am 15.12.2026 waren keine eigenen Angaben von Google auffindbar. Dann die Stellen mit [ZU PRÜFEN] in `datenschutz.html#spracheingabe` ergänzen.
- [ ] Edge, Safari und Firefox mit echtem Mikrofon testen (bisher nur Chrome).

## Bilder und Rechte (siehe auch `bildliste.md`, Abschnitt „Noch offen“)
Hinweis: `bildliste.md` liegt ausschließlich lokal und wird nicht im öffentlichen Repository veröffentlicht. Die öffentliche Dokumentation ist `website/bildnachweis.html`.

- [ ] Prompts der KI-Bilder ergänzen oder als „nicht vorhanden“ festhalten.
- [ ] Vor einem echten Shopbetrieb: gesetzliche Kennzeichnungspflichten und weitere OpenAI-Bedingungen prüfen.
