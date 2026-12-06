# TODO WERKSTATT24: Ideen für spätere Verbesserungen

Hier stehen Punkte, die bewusst **nicht** jetzt umgesetzt werden. Neue Funktionen und Änderungen an Produkten oder Preisen brauchen weiterhin die Freigabe des Projektverantwortlichen.

## Design-Feinschliff
- [ ] **Produktkarten:** Die Preise stehen nicht auf einer Linie, wenn eine Beschreibung drei statt zwei Zeilen hat. Ursache: Die Regel `.karte p { flex-grow: 1 }` in `website/css/style.css` dehnt jeden Absatz. Später prüfen, ob Preis und Buttons am unteren Kartenrand ausgerichtet werden können, ohne das übrige Layout zu ändern. (Aufgefallen am 30.11.2026, kein Fehler durch den Bildeinbau.)

## Veröffentlichung auf GitHub Pages (offene Entscheidungen, Stand 06.12.2026)
- [ ] **Pages-Quelle umstellen, vor dem nächsten Push:** Settings → Pages → Source von „Deploy from a branch“ auf „GitHub Actions“ (nur durch den Projektverantwortlichen). Sonst veröffentlicht ein Push auf `main` automatisch den ganzen Hauptordner samt Konto- und Admin-Seiten. Danach prüfen, was unter `https://pauleeeeeeeeeee.github.io/werkstatt24-shop/` noch erreichbar ist (bisher alter Stand mit `/website/` und `/CLAUDE.md`).
- [x] **Konto und Admin in der öffentlichen Fassung:** entschieden und umgesetzt (06.12.2026). Die öffentliche Fassung hat keine Anmeldung und keinen Admin-Bereich (Positivliste in `scripts/oeffentliche-fassung-bauen.py`, Hinweisseite statt `konto.html`). Lokal bleibt alles vollständig.
- [ ] **Veröffentlichungshindernis: Datenschutzhinweis und Impressum fertigstellen.** Entwürfe liegen in `website/datenschutz.html` und `website/impressum.html`. Offen sind Betreiberangaben, Rechtsgrundlagen, Speicherfristen, Angaben zu GitHub und Supabase (Protokolle, Übermittlung außerhalb der EU, Auftragsverarbeitung) und ob ein Impressum nötig ist. Rechtlich prüfen lassen. Danach die Kennzeichnung „Entwurf“ und alle [OFFEN]/[ZU PRÜFEN] entfernen. Solange sie da sind, bricht das Bauskript im Workflow ab. `noindex` bleibt (Lernprojekt).
  - **Vor der Veröffentlichung alle Entwurfskennzeichnungen entfernen:** in den Rechtstexten selbst (Hinweiskasten „Entwurf, nicht veröffentlichungsreif“, „Stand: Entwurf vom …“, alle [OFFEN]/[ZU PRÜFEN]), in den Fußzeilen-Links aller Seiten („Impressum (Entwurf)“, „Datenschutzhinweis (Entwurf)“) und in den Seitentiteln (`<title>` von `datenschutz.html` und `impressum.html`). Achtung: Das Bauskript prüft nur den Hinweiskasten und die Markierungen [OFFEN]/[ZU PRÜFEN], nicht die Fußzeilen-Links und Seitentitel. Diese bitte selbst kontrollieren (zum Beispiel nach „Entwurf“ suchen).
- [ ] **Erster Lauf des Workflows auf GitHub:** Der Workflow ist nur lokal geprüft (Syntax, Bauskript). Ob Checkout, Upload und Veröffentlichung auf GitHub durchlaufen, zeigt erst der erste Start nach Klärung der Rechtstexte.
- [ ] **Optional: Schutzregel für die Umgebung `github-pages`:** In den Repository-Einstellungen festlegen, dass nur `main` veröffentlichen darf (von GitHub empfohlen).
- [ ] **Nach der ersten Veröffentlichung:** Live-Test unter der Pages-Adresse (Shop, Warenkorb, Konsole ohne CSP-Fehler, Fußzeilen-Links).
- [x] **Suchmaschinen:** entschieden (06.12.2026), alle Seiten haben `noindex`, da es sich um ein Lernprojekt handelt.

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

## Bilder und Rechte (siehe auch `bildliste.md`, Abschnitt „Noch offen“)
Hinweis: `bildliste.md` liegt ausschließlich lokal und wird nicht im öffentlichen Repository veröffentlicht. Die öffentliche Dokumentation ist `website/bildnachweis.html`.

- [ ] Prompts der KI-Bilder ergänzen oder als „nicht vorhanden“ festhalten.
- [ ] Vor einem echten Shopbetrieb: gesetzliche Kennzeichnungspflichten und weitere OpenAI-Bedingungen prüfen.
