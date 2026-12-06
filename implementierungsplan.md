# Implementierungsplan: Webanalyse mit Einwilligung und Statistik-Dashboard

WERKSTATT24 · KI-Weiterbildung, Tag 49 und 50 · Stand 06.12.2026 · Freigegeben vom Projektverantwortlichen (Version 2, zusammengeführt)

**Status (06.12.2026):**
- Aufgabe 1 (Planen): erledigt.
- Aufgabe 2 (Tabelle in Supabase): ausgeführt und getestet (Testlauf 11 und 12), committet.
- Aufgabe 3 (Banner und Tracking): umgesetzt und getestet (Testlauf 13 simuliert, Testlauf 14 gegen Supabase als anon, Testlauf 15 manuell mit echten Konten), committet (`cfee1e6`). Offen: ungeklärte Abweichung M6, direkte Admin-POST-Anfrage, einige Einzeltests. Diese Punkte gingen in Aufgabe 5 über (dort erledigt bzw. als ungeklärt dokumentiert). Die Testdaten blieben bis Aufgabe 5 erhalten und sind dort gelöscht.
- Aufgabe 4 (Dashboard): funktional abgeschlossen, getestet mit nachgebauter Schnittstelle (Testlauf 16) und mit dem echten Admin gegen die Rohdaten (Testlauf 17), lokal committet. Restprüfungen (zwei Ereignistypen, Netzwerktests, echter Zwischenspeicher) gingen in Aufgabe 5 über (dort erledigt, der echte Zwischenspeicher ist zurückgestellt).
- Aufgabe 5 (Gesamttest): **lokal abgeschlossen (06.12.2026).** Sicherheits- und Gesamtprüfung (Testlauf 18), Restprüfungen (Testlauf 19), Testdaten bereinigt (alle 49 Ereignisse aus 8 Sitzungen, Tabelle leer, Löschsperre wieder gesetzt). **Zurückgestellt bzw. nicht nachgewiesen:** echter Browser-Zwischenspeicher (Besucher-Test auf Shopseiten, Nachweis auf der Admin-Seite). **Ungeklärt dokumentiert:** M6. **Veröffentlichung nicht durchgeführt**, sie braucht eine eigene Freigabe. Die Voraussetzungen stehen in `tests/funktionstests.md` („Ausstehende Voraussetzungen für die Veröffentlichung“).

Jeder weitere Schritt braucht eine eigene Freigabe.

Alle Daten in Beispielen und Tests sind erfunden. Alle Bestellungen und Umsätze sind Demo-Werte.

---

## 1. Ziel

Eine eigene, einwilligungsbasierte Webanalyse mit JavaScript und der bestehenden Supabase-Datenbank (Region Frankfurt, kostenloser Tarif). Es gibt keine fremden Analysedienste und keine zusätzlichen kostenpflichtigen Dienste.

Die Statistik beantwortet:
1. Wie häufig wird der Shop besucht?
2. Welche Produkte wecken das größte Interesse?
3. Welche Produkte kommen besonders häufig in den Warenkorb?
4. An welcher Stelle brechen Besucher den Bestellvorgang ab?
5. Wie häufig führen Sitzungen zu einer Demo-Bestellung?

Die Bonusaufgabe mit weiteren Ereignistypen ist zurückgestellt (siehe `TODO.md`).

## 2. Ausgangslage (geprüft am 06.12.2026)

**Git**
- `main` steht auf `248e2ff` und ist 4 Commits vor `origin/main`.
- Nicht versioniert ist nur die PDF.
- **Kein Push:** GitHub Pages veröffentlicht noch den alten Stand. Ein Push würde ihn ungewollt ersetzen.

**Datenbank**
- 9 Tabellen in `supabase/schema.sql`.
- Rechte: erst `revoke all`, dann GRANT für einzelne Spalten.
- RLS-Regeln heißen `<tabelle>_<aktion>_<rolle>`.
- `privat.ist_admin()` ist `security definer` und darf nur von `authenticated` ausgeführt werden.
- anon hat keinen Zugriff auf das Schema `privat`.
- In `public` gibt es noch keine Funktion.
- Es gibt keine Erweiterung (kein `pg_cron`).
- `supabase/tests/rls-test.sql` arbeitet mit `begin … rollback`, `set local role` und `request.jwt.claims`.

**Website**
- `app.js` läuft auf allen 15 Seiten. Dort entstehen die Ereignisse:
  - **In den Warenkorb** (Startseite und Produktseite): Erfolgszweig Z. 167–185, immer +1.
  - **Plus, Minus, Entfernen** im Warenkorb: Z. 493–501.
  - **Prüfung des Warenkorbs:** `pruefe()` Z. 438–479. Sie läuft mehrfach.
  - **Demo-Bestellung:** Z. 513–529. Der Warenkorb wird in Z. 523 geleert.
- `produktdaten.js` meldet geladene Daten über `window.W24Produktdaten.seite` und das Ereignis `w24:produktdaten`.
- `konto-basis.js` stellt `W24Konto` bereit, unter anderem `bestaetigterNutzer()`, `istAdmin(user)`, `holeClient()` und `anfrage()`.
  - Beim bloßen Laden passiert nichts: Der Client entsteht erst beim ersten Aufruf, und `pagehide`/`pageshow` wirken nur nach `schuetzeSeite()`.

**Bauskript `scripts/oeffentliche-fassung-bauen.py`**
- Positivliste und Ausschlussliste.
- Verboten sind `form`, `input`, `textarea`, `select` und Anmeldebegriffe in öffentlichem JavaScript.
- Die Hinweisseite statt `konto.html` wird aus dem Kopf von `bildnachweis.html` gebaut.

**Datenschutzseite**
- Ein Entwurf mit dem Abschnitt „Keine Cookies, kein Tracking“, der angepasst werden muss.

**Supabase Free**
- Cron (`pg_cron`) lässt sich unter Integrations → Cron einschalten. **Bestätigt am 06.12.2026:** In unserem Free-Projekt ist `pg_cron` verfügbar und eingeschaltet.
- Ein Projekt wird nach einer Woche ohne Nutzung pausiert. Dann läuft auch Cron nicht.
- 500 MB Datenbank, danach eine Einschränkung mit Fehler 402.
- Kein festes Limit für Anfragen an die Datenschnittstelle.
- `ON CONFLICT DO NOTHING` mit Konfliktziel bräuchte Leserechte für anon. Darum wird es nicht verwendet.

## 3. Grundsätze

1. **Keine Einwilligung, keine Erfassung.**
   - Ohne gültige Einwilligung entsteht kein Ereignis, auch nicht im Arbeitsspeicher.
   - Es entsteht keine Statistik-Sitzungs-ID, es wird nichts gespeichert und nichts gesendet.
2. **Rolle ungeklärt, keine Sitzung.**
   - Solange nicht feststeht, ob ein Besucher, Kunde oder Admin vor dem Bildschirm sitzt, entsteht keine Statistik-Sitzungs-ID.
   - Ereignisse nach gültiger Einwilligung dürfen kurz im Arbeitsspeicher warten.
   - Gesendet werden sie erst nach erfolgreicher Rollenprüfung. Bei einem Admin oder einem Fehler werden sie verworfen.
3. **Admins werden nicht erfasst**, Kunden und Besucher schon. Die Datenbank prüft das selbst (RLS).
4. **Keine Personendaten in der Statistik.** Nicht gespeichert werden:
   - Namen, E-Mail, IP-Adresse, Benutzer-ID, Formulareingaben, Tokens, Freitext.
   - Ein Anmelde-Token darf nur im HTTP-Header `Authorization` mitgeschickt werden, für die RLS-Prüfung. Er steht nie im Ereignisinhalt, in der Tabelle oder in Testprotokollen.
5. **Der Shop geht immer vor.** Ablehnung, Netzwerkfehler oder Datenbankfehler ändern nichts an Warenkorb, Produktdaten und Demo-Bestellung.
6. **Berechnung in der Datenbank.** Kennzahlen, Trichter und Produktauswertung rechnet die Datenbank aus. Das Dashboard zeigt sie nur an.
7. **Einfach bleiben.**
   - Keine Sperren (Locks).
   - Kein eigenes Limit pro IP-Adresse.
   - Keine neuen Dienste.

## 4. Messplan

**Wo erfasst wird:** nur auf drei Seitenarten, nämlich Startseite, Produktseiten und Warenkorb. Bildnachweis, Rechtstexte, Konto- und Admin-Seiten werden nie erfasst.

| Ereignis | Auslöser | Felder | Schutz vor ungewollten Duplikaten |
|---|---|---|---|
| page_view | einmal pro Seitenaufruf. Rückkehr aus dem Browser-Zwischenspeicher (`pageshow` mit `persisted`) gilt als neuer Aufruf. Nach „Annehmen“ im selben Tab: der aktuell geöffnete Aufruf. | Seitenpfad | Merker pro Seitenaufruf |
| view_item | erstes erfolgreiches Laden der Produktdaten auf der Detailseite | Produkt-slug; Preis setzt der Server | Merker pro Seitenaufruf |
| add_to_cart | erfolgreiches „In den Warenkorb“ (Startseite, Produktseite) **und** erfolgreiches „Plus“ im Warenkorb | Produkt-slug, hinzugefügte Menge (1); Wert setzt der Server | jeder erfolgreiche Klick ist ein Ereignis. Gesperrte oder erfolglose Klicks melden nichts. |
| remove_from_cart | „Minus“ (Menge 1) und „Entfernen“ (bisherige Menge). Die automatische Bereinigung in `abgleichen()` meldet nichts. | Produkt-slug, entfernte Menge | wie oben |
| view_cart | erste erfolgreiche Prüfung des Warenkorbs pro Seitenaufruf; leerer Korb: 0 Artikel, 0 Cent | Artikelanzahl, angezeigter Gesamtwert inkl. Versand in Cent (vom Browser, begrenzt) | Merker. Nicht bei erneuten Prüfungen (Wechsel aus anderem Tab, Sichtbarwerden, vor der Bestellung). |
| purchase | erfolgreich abgeschlossene Demo-Bestellung | zufällige `bestell_id`, Slugs, Mengen, angezeigter Gesamtbetrag. Der Server berechnet Artikelanzahl und Gesamtwert. | Warenkorb vor dem Leeren sichern. `bestell_id` ist in der Datenbank eindeutig. |

**Gemeinsame Felder**
- `ereignis_id`: eine UUID je Ereignis, beim Entstehen erzeugt. Ein Wiederholungsversuch behält sie.
- `sitzung_id`: Statistik-Sitzung.
- `folge`: Reihenfolge innerhalb der Sitzung.
- `erfasst_am`: nur Serverzeit.

**Statistik-Sitzung**
- Gespeichert im LocalStorage `werkstatt24-statistik-sitzung` als `{id, zuletzt, folge}` und von allen Tabs eines Browsers gemeinsam genutzt.
- Sie wird erst angelegt, wenn Einwilligung **und** Rolle geklärt sind.
- Nach 30 Minuten ohne Ereignis gibt es eine neue ID, und `folge` beginnt wieder bei 1.
- Die Uhrzeit des Browsers dient nur dieser Prüfung.

**Seitenpfad**
- Gespeichert wird nur einer von drei Werten:
  - `/index.html` (auch für `/`),
  - `/warenkorb.html`,
  - `/produkte/<slug>.html`.
- Unterverzeichnisse wie `/werkstatt24-shop/`, Abfrageparameter und Sprungmarken werden vorher entfernt.
- Andere Seiten senden kein page_view.

**Doppelte Ereignisse**
- Ein Ereignis wird höchstens einmal wiederholt, nach einem Netzwerkfehler oder einer Serverantwort 5xx.
- Meldet die Datenbank ein Duplikat (eindeutige `ereignis_id` bzw. `bestell_id`, Code 23505 bzw. HTTP 409), gilt das Ereignis als erfasst.
- Andere Fehler: Das Ereignis wird verworfen, ohne Meldung an den Nutzer.

## 5. Einwilligung (`website/js/einwilligung.js`, neu, auf allen 15 Seiten)

**Speicherung**
- LocalStorage `werkstatt24-einwilligung` = `{"version":1,"statistik":true|false,"bis":<Zeitpunkt in ms>}`.
- Keine Kennung.
- Gültig 30 Tage.
- Fehlt der Eintrag, ist er ungültig oder abgelaufen, gilt: keine Entscheidung. Dann erscheint das Banner wieder.

**Banner**
- JavaScript erzeugt es mit `textContent`. Es ist unten fixiert und nicht modal; der Shop bleibt bedienbar.
- Aufbau: Überschrift, kurzer Text mit Link zum Datenschutzhinweis, darunter „Ablehnen“ und „Annehmen“.
  - Beide haben dieselbe Klasse, Größe und Gestaltung und stehen nebeneinander, bei 320 px je halbe Breite.
  - Nichts ist vorausgewählt.
- Nur `<button>`-Elemente, keine Formularfelder (Vorgabe des Bauskripts).
- Barrierefreiheit: `role="region"` mit `aria-labelledby`, Ansage der Entscheidung über `role="status"`, der Fokus geht nicht verloren.

**Fußzeile**
- Auf allen 15 Seiten kommt `<button type="button" class="fuss-knopf" data-einwilligung-oeffnen hidden>Datenschutz-Einstellungen</button>` dazu.
- JavaScript blendet ihn ein. Ohne JavaScript wird ohnehin nichts erfasst.
- Ein Klick öffnet das Banner mit dem aktuellen Stand.

**Annehmen**
- Gilt sofort. Erfasst wird ab dem page_view der aktuell geöffneten Seite.
- Handlungen von vorher werden nicht nachträglich erfasst.

**Ablehnen oder Widerruf**
- `statistik` wird auf `false` gesetzt.
- `werkstatt24-statistik-sitzung` wird gelöscht.
- Die Warteschlange wird verworfen, laufende Anfragen werden abgebrochen, und kein neuer Versuch startet mehr.
- **Grenze:** Eine Anfrage, die der Server schon verarbeitet hat, macht ein Abbruch im Browser nicht rückgängig.

**Andere Tabs**
- Sie erfahren Änderungen über das `storage`-Ereignis.
- Ein Widerruf stoppt sie sofort.
- Eine Zustimmung gilt dort erst für die nächsten Handlungen, ohne nachträgliches page_view.

**Prüfung direkt vor dem Senden**
- `statistik.js` liest die Einwilligung **vor jedem Sendeversuch** frisch, einschließlich Ablaufdatum. Das gilt auch für Wiederholungen und für Ereignisse, die auf die Rollenprüfung warten.
- Wird ein Tab nach längerer Zeit wieder sichtbar, wird ebenfalls neu geprüft.

**Programmierschnittstelle**
- `window.W24Einwilligung = { statistikErlaubt(), beiAenderung(fn), oeffnen() }`.
- `fn(erlaubt, ausDiesemTab)`.

## 6. Tracking (`website/js/statistik.js`, neu, nur Startseite, Produktseiten, Warenkorb)

**Programmierschnittstelle:** `window.W24Statistik = { melde(typ, daten), setzeRolle(rolle, sender) }`.
- `app.js` ruft `melde` nur abgesichert auf (`if (window.W24Statistik)` plus `try/catch`).
- `produktdaten.js` bleibt unverändert. view_item hört auf `W24Produktdaten.seite` und `w24:produktdaten`.

**`melde()`**
1. Ohne gültige Einwilligung: sofort zurück, ohne zu speichern.
2. Rolle **offen:** in die Warteschlange im Arbeitsspeicher. Es entsteht keine Sitzungs-ID.
3. Rolle **besucher** oder **kunde:** sofort senden. Erst jetzt wird die Statistik-Sitzung gelesen oder angelegt und `folge` vergeben.
4. Rolle **aus:** verwerfen.

**Rollen**
- **Öffentliche Fassung:** Es gibt keine Skripte mit `data-nur-lokal`. Die Rolle ist sofort `besucher`, gesendet wird als `anon`.
- **Lokale Fassung:** Die Rolle ist `offen`, bis `statistik-konto.js` sie setzt.
- **Zeitlimit:** Ist die Rolle nach 8 Sekunden noch offen, wird die Warteschlange verworfen und die Rolle auf `aus` gesetzt.
- **Freigabe:** Die Warteschlange wird in ihrer Reihenfolge gesendet. Vor jedem Ereignis wird die Einwilligung geprüft, dann `folge` vergeben.

**Sender**
- **`besucher`:** `fetch` POST an `<Project URL>/rest/v1/statistik_ereignisse`.
  - Header: `apikey` (Publishable Key), `Content-Type`, `Prefer: return=minimal`.
  - Kein Anmelde-Token.
  - `keepalive: true`, Zeitlimit 8 Sekunden.
- **`kunde`:** die Sendefunktion aus `statistik-konto.js`, also der angemeldete supabase-js-Client. Er schickt das Token nur im `Authorization`-Header.

**Reihenfolge**
- `folge` wird beim **Senden** in der Reihenfolge des Entstehens vergeben (bzw. beim Freigeben der Warteschlange).
- Eine Wiederholung behält `folge` und `ereignis_id`.
- Damit verfälschen Laufzeiten und Wiederholungen die Reihenfolge im Trichter nicht.

## 7. Rollenprüfung in der lokalen Vollversion (`website/js/statistik-konto.js`, neu, nur lokal)

**Einbindung**
- Startseite, Produktseiten und Warenkorb laden lokal zusätzlich `konto-basis.js` (unverändert) und `statistik-konto.js`.
- Beide Skript-Tags tragen `data-nur-lokal`.

**Ablauf**
1. `W24Konto.bestaetigterNutzer()` mit Zeitlimit, über `anfrage()`. Die Funktion prüft beim Server mit `getSession` und `getUser`.
2. Das Ergebnis bestimmt die Rolle:

   | Ergebnis | Rolle | Gesendet wird |
   |---|---|---|
   | kein Nutzer | `besucher` | über `fetch` als `anon` |
   | Nutzer, `W24Konto.istAdmin(user)` = false | `kunde` | über `holeClient().from("statistik_ereignisse").insert(zeile)` |
   | Nutzer, `W24Konto.istAdmin(user)` = true | `aus` | nichts |
   | Fehler oder Zeitlimit | `aus` | nichts |

**Abmeldung oder Benutzerwechsel**
- Der Callback von `onAuthStateChange` setzt die Rolle sofort auf `offen` und verwirft die Warteschlange.
- Die neue Prüfung wird per `setTimeout` geplant. Im Callback selbst steht kein asynchroner Supabase-Aufruf (bestehende Regel).

**Mehrere Tabs**
- Die Anmeldung gilt pro Tab (sessionStorage), also auch die Rolle.
- Es gibt keine dauerhafte Sperre für den ganzen Browser.

**Prüfung in der Datenbank:** Die RLS-Regel für `authenticated` lehnt Admins ab. Auch ein manipulierter Browser kann als angemeldeter Admin keine Ereignisse eintragen.

## 8. Datenbank (`supabase/statistik.sql`, neu, wiederholbar, führt der Projektverantwortliche aus)

Die vollständige Beschreibung von Tabelle, Prüfregeln und Beispieldaten steht in `datenmodell.md`, Abschnitt „Statistik (Erweiterung)“. Kurzfassung:

**Tabelle `public.statistik_ereignisse`**
- Spalten:
  - `id`, `ereignis_id`, `sitzung_id`, `folge`, `typ`, `erfasst_am`,
  - `seitenpfad`, `produkt_slug`, `menge`, `artikel_anzahl`,
  - `wert_cent`, `wert_angezeigt_cent`,
  - `bestell_id`, `bestell_slugs`, `bestell_mengen`.
- Je Ereignistyp legt ein CHECK-Constraint fest, welche Felder belegt sein müssen und welche leer bleiben. Es gibt kein JSON und keinen Freitext.
- Eindeutig sind `ereignis_id` und `bestell_id` (Teilindex).
- `produkt_slug` hat einen Fremdschlüssel auf `produkte(slug)`.
- Indizes: `(sitzung_id, folge)`, `(erfasst_am)`, `(produkt_slug)`.

**Trigger `privat.statistik_vor_eintrag()`** (before insert, `security definer`, `search_path = ''`, kein Ausführrecht für API-Rollen)
- Setzt `erfasst_am := now()`.
- Prüft Produkte:
  - aktiv bei page_view mit Produktpfad, view_item und add_to_cart,
  - nur vorhanden bei remove_from_cart und purchase.
- Prüft die Arrays einer Bestellung: gleich lang, verschiedene Slugs, Mengen 1–10.
- Setzt die Werte selbst:
  - view_item = Preis,
  - add_to_cart = Preis × Menge,
  - purchase = Warenwert + Versand, dazu die Artikelanzahl.
- Prüft die Mengenbremsen (Abschnitt 10).

**Hilfsfunktionen in `privat`** (kein Ausführrecht für API-Rollen)
- `privat.statistik_versand_cent(warenwert)`: 490, wenn der Warenwert unter 5.000 Cent liegt, sonst 0. Die Werte stehen auch in `app.js` und werden nur gemeinsam geändert.
- `privat.statistik_aufraeumen()`: löscht Ereignisse, die älter als 29 Tage sind.

**Rechte**
- Erst `revoke all … from public, anon, authenticated`.
- `insert` nur auf die Client-Spalten, für `anon` und `authenticated`. Nicht eintragbar sind `id` und `erfasst_am`.
- `artikel_anzahl` und `wert_cent` müssen eintragbar sein, weil view_cart sie braucht. Spaltenrechte gelten für die ganze Spalte, nicht je Ereignistyp. Bei view_item, add_to_cart und purchase überschreibt der Trigger beide Werte.
- `select` und `delete` nur für `authenticated` (RLS: nur Admin).
- **Kein `update` für niemanden.** `service_role` bekommt nichts. Das Schema `privat` bleibt für anon gesperrt.

**RLS-Regeln**

| Regel | Rolle | Bedingung |
|---|---|---|
| `statistik_ereignisse_anlegen_besucher` | anon | `with check (typ in (<die 6 Typen>))`. Keine Funktion, wie es die Regel für anon verlangt. Die Typprüfung wiederholt bewusst die CHECK-Regel, damit es keine Regel `with check (true)` gibt (mögliche Warnung im Security Advisor). Die eigentliche Prüfung machen Constraints und Trigger. |
| `statistik_ereignisse_anlegen_angemeldet` | authenticated | `with check (typ in (<die 6 Typen>) and not (select privat.ist_admin()))` |
| `statistik_ereignisse_lesen_admin` | authenticated | `using ((select privat.ist_admin()))` |
| `statistik_ereignisse_loeschen_admin` | authenticated | `using ((select privat.ist_admin()))` |

**Auswertungsfunktionen in `public`**
- Alle sind `security invoker` mit `search_path = ''` und haben den Parameter `p_bis timestamptz default now()`.
- Das Fenster ist `(p_bis − 29 Tage, p_bis]`.
- Am Anfang steht jeweils: kein Admin → Fehler 42501.
- `revoke execute … from public, anon`, `grant execute … to authenticated`. Nötig, weil neue Funktionen sonst für alle ausführbar sind.

| Funktion | Ergebnis |
|---|---|
| `statistik_kennzahlen(p_bis)` | eine Zeile: Zeitraum, die 8 Kennzahlen, Grundzahlen, Anzahl der Demo-Bestellungen mit Betragsabweichung |
| `statistik_trichter(p_bis)` | 4 Zeilen: Stufe, Bezeichnung, Sitzungen, Anteil am Start, Anteil an der Vorstufe |
| `statistik_ereignisse_uebersicht(p_bis)` | je Ereignistyp: Anzahl der Ereignisse und der Sitzungen |
| `statistik_produkte(p_bis)` | je Produkt (alle aus `produkte`, fehlende Werte als 0): Ansichten, Sitzungen mit Ansicht, Warenkorbzugänge, hinzugefügte Stück, bestellte Stück |

**Automatische Löschung (`supabase/statistik-loeschjob.sql`, neu)**
- **Voraussetzung:** Der Projektverantwortliche schaltet im Dashboard Integrations → Cron ein. Ist Cron im kostenlosen Tarif nicht verfügbar, wird eine Alternative gesondert abgestimmt.
- **Job `statistik-aufraeumen`:** läuft stündlich (Minute 17) und
  - ruft `privat.statistik_aufraeumen()` auf,
  - löscht ausschließlich seine eigenen Ausführungsprotokolle in `cron.job_run_details`, die älter als 7 Tage sind. Protokolle anderer Cron-Jobs bleiben unberührt.
- **Wirkung:** Im laufenden Betrieb sind Ereignisse nach 29 Tagen plus höchstens etwa einer Stunde gelöscht, also in der Regel vor Tag 30.
- **Grenze, ehrlich formuliert:**
  - Ist das Supabase-Projekt pausiert (nach einer Woche ohne Nutzung), läuft der Job nicht. Gelöscht wird dann erst beim ersten Lauf nach dem Fortsetzen.
  - Fällt ein Lauf aus, holt der nächste das Überfällige nach.
  - Eine Löschung **garantiert** innerhalb von 30 Tagen wird deshalb nicht versprochen.
  - Die Auswertung zeigt unabhängig davon nie Daten, die älter als 29 Tage sind.

## 9. Kennzahlen, Trichter und Auswertungen

Grundlage sind immer die Ereignisse im Fenster der letzten 29 Tagen. Eine Sitzung = eine `sitzung_id` mit mindestens einem Ereignis im Fenster.

| Kennzahl | Berechnung |
|---|---|
| Sitzungen | Anzahl verschiedener `sitzung_id` |
| Seitenaufrufe | Anzahl der page_view-Ereignisse (Mehrfachaufrufe zählen mit). Nur Startseite, Produktseiten, Warenkorb. |
| Produktansichten | Anzahl der view_item-Ereignisse |
| Warenkorbquote | Sitzungen mit mindestens einem add_to_cart ÷ alle Sitzungen |
| Bestellquote | Sitzungen mit mindestens einem purchase ÷ alle Sitzungen |
| Warenkorbabbruchquote | Sitzungen mit add_to_cart, aber ohne purchase ÷ Sitzungen mit add_to_cart |
| Demo-Bestellungen | Anzahl verschiedener `bestell_id` |
| Demo-Umsatz | Summe von `wert_cent` dieser Bestellungen = Bruttogesamtbetrag inkl. Versand, auf dem Server berechnet |

**Sonderfälle**
- **Mehrere gleiche Ereignisse in einer Sitzung:** Bei den Quoten zählt jede Sitzung höchstens einmal. Ereigniszahlen wie Seitenaufrufe zählen jedes Ereignis.
- **Division durch null:** Das Ergebnis ist `null`. Das Dashboard zeigt dann „–“ und „noch keine Daten“.
- **Warenkorb von vorher** (vor der Einwilligung oder in einer früheren Sitzung gefüllt):
  - Die Bestellung zählt bei der Bestellquote mit, nicht aber bei der Abbruchquote.
  - Die Bestellquote kann deshalb größer als die Warenkorbquote sein. Das Dashboard erklärt das.
- **Sitzungswechsel** zwischen „In den Warenkorb“ und Bestellung: Sitzung 1 zählt als Abbruch, Sitzung 2 als Bestellung.
- **Abweichender Betrag:** In den Umsatz geht immer der Serverwert ein. Weicht `wert_angezeigt_cent` ab, zählt die Bestellung als „mit Betragsabweichung“.
  - Normal tritt das nicht auf, weil `pruefe()` direkt vor dem Absenden die aktuellen Preise übernimmt.
  - Ursache kann nur eine Preisänderung zwischen Prüfung und Eintrag sein (wenige Sekunden, mit Wiederholung bis etwa 16 Sekunden) oder eine Manipulation.

**Sequenzieller Trichter** (je Sitzung sortiert nach `(folge, id)`)

| Stufe | Bedingung |
|---|---|
| 1 Besuch | mindestens ein Ereignis |
| 2 In den Warenkorb | ein add_to_cart |
| 3 Warenkorb angesehen | ein view_cart **nach** dem ersten add_to_cart |
| 4 Demo-Bestellung | ein purchase **nach** diesem view_cart |

- Jede Stufe kann höchstens so groß sein wie die vorherige.
- Die Produktansicht ist keine Stufe, weil man auch direkt von der Startseite in den Warenkorb legen kann.

**Gegenüberstellung:** je Ereignistyp die Anzahl der Ereignisse und Sitzungen, ohne Reihenfolge. Sie ist ausdrücklich kein Trichter.

**Grenzen der Reihenfolge**
- Zwei Tabs können gleichzeitig dieselbe `folge` vergeben, weil LocalStorage keine Sperre kennt. Bei Gleichstand entscheidet die Eingangsreihenfolge (`id`).
- `folge` kommt vom Browser und ist damit manipulierbar. Das wirkt sich nur auf die eigene Sitzung aus.

## 10. Schutz der öffentlichen Schreibschnittstelle

| Maßnahme | Wirkung |
|---|---|
| Spalten-GRANT, kein UPDATE, kein SELECT für anon | Nichts lässt sich ändern oder auslesen. |
| CHECK je Ereignistyp, festes Pfadmuster, slug-Format, Fremdschlüssel, Bereiche (Menge 1–10, Werte 0–1.000.000), UUID-Typen | Kein Freitext, keine personenbezogenen Daten möglich. |
| Server setzt Zeit, Preise, Bestellwert und Artikelanzahl | Manipulierte Beträge sind wirkungslos. Erfundene Ereignisse verhindert das nicht (siehe unten). |
| Bestellgrenzen: höchstens 3 verschiedene Produkte, je 1–10 Stück, insgesamt höchstens 30 Stück | entspricht dem Warenkorb, begrenzt Größe und Wert eines purchase |
| eindeutige `ereignis_id` und `bestell_id` | Wiederholte Anfragen zählen nicht doppelt. |
| Mengenbremsen im Trigger: 200 Ereignisse je Sitzung, 5 purchase je Sitzung, **etwa 1.000 Ereignisse pro Stunde insgesamt** | schützt das Kontingent: höchstens etwa 700.000 Zeilen in 29 Tagen, grob 150 MB |
| Auswertung nur für Admins (Funktionen und RLS) | Kein fremder Lesezugriff. |

**Mengenbremsen:** Sie arbeiten ohne Sperren. Gezählt wird mit begrenzten Indexabfragen (`limit grenze + 1`).
- Gleichzeitige Anfragen sehen einander nicht. Die Grenze kann deshalb um die Zahl gleichzeitiger Anfragen überschritten werden.
- Das ist für das Lernprojekt als **ungefährer Schutz** akzeptiert, nicht als hartes Limit.
- Leistung: zwei kleine Indexabfragen pro Ereignis. Bei dieser Größenordnung ist das unkritisch.

**Wie weit man den Statistikwerten trauen kann (drei Stufen)**
1. **Produktpreise:** ermittelt der Server aus `produkte` (aktueller Preis beim Eintragen).
2. **Beträge und Versandkosten:** rechnet der Server aus den gemeldeten Produkten und Mengen korrekt aus.
3. **Die Ereignisse selbst:** sind nicht überprüft und können erfunden sein, auch Demo-Bestellungen. Eine mathematisch korrekte Berechnung heißt nicht, dass die gemeldete Demo-Bestellung tatsächlich stattgefunden hat.

Nur vom Browser kommen und nur auf Bereiche geprüft sind die Werte bei view_cart, `wert_angezeigt_cent`, `folge` und `sitzung_id`.

**Bewusst akzeptierte Grenzen**
- Jeder kann mit dem öffentlichen Schlüssel gültige, aber erfundene Ereignisse senden und so die Statistik verfälschen. Das gilt auch für Demo-Bestellungen mit korrekt berechnetem Betrag.
- Die Einwilligung lässt sich auf dem Server nicht prüfen.
- Ein Angreifer kann die Stundengrenze ausschöpfen. Dann fehlen echte Statistikdaten. Der Shop ist nicht betroffen.
- Supabase verarbeitet technisch die IP-Adresse jeder Anfrage (Protokolle). In der Tabelle steht sie nicht.
- Ein Admin, der in einem anderen Tab **ohne** Anmeldung den Shop besucht, gilt dort als Besucher. Empfehlung: im eigenen Admin-Browser die Statistik ablehnen.
- Ein Limit pro IP (`pgrst.db_pre_request`) ist bewusst nicht umgesetzt (`TODO.md`).

## 11. Statistik-Dashboard (`website/admin-statistik.html`, neu)

**Einbindung**
- Neuer Eintrag „Statistik“ in der Admin-Unternavigation aller Admin-Seiten.
- `admin-statistik.html` kommt in `ZIELE` von `konto-basis.js`.
- `admin.js` bekommt einen neuen Zweig `else if ($("statistik-kacheln"))` mit `K.schuetzeSeite({admin: true, zeige: statistik})`. Er nutzt `K.anfrage`, `K.fehlertext`, `K.formatEuro` und `sperre()`.
- Die Seite lädt weder `statistik.js` noch `statistik-konto.js`. Der Admin-Bereich löst keine Ereignisse aus.

**Inhalt**
- 8 KPI-Kacheln (Raster mit 4, 2 bzw. 1 Spalte). Quoten in % mit einer Nachkommastelle.
- Trichter als Balken mit einer Tabelle für Screenreader. Die Balkenbreite setzt JavaScript per `style.setProperty`; das erlaubt die CSP.
- Gegenüberstellung der Ereignistypen.
- Produkttabelle, auf dem Handy als Karten nach dem vorhandenen Muster.
- Hinweis „Demo-Bestellungen mit Betragsabweichung: n“.
- Erläuterungen als `<dl>`, darunter:
  - „Seitenaufrufe zählen nur Startseite, Produktseiten und Warenkorb.“
  - „Daten der letzten 29 Tage.“
  - „Bestellquote kann über der Warenkorbquote liegen.“
- Kennzeichnung „Demo-Bestellungen“ und „Demo-Umsatz (fiktiv)“.
- Knopf „Aktualisieren“.

**Ohne Daten:** Hinweis „In den letzten 29 Tagen wurden keine Statistikdaten erfasst.“ Die Quoten erscheinen als „–“.

**Darstellung:** im WERKSTATT24-Design. Neue CSS-Klassen werden nur ergänzt. Bei 320 px kein seitliches Scrollen, Tippflächen ≥ 24 px.

## 12. Öffentliche und lokale Fassung

| | Lokale Vollversion | Öffentliche Demo-Fassung |
|---|---|---|
| Einwilligung (`einwilligung.js`) | alle Seiten | alle Seiten |
| Tracking (`statistik.js`) | Startseite, Produktseiten, Warenkorb | dieselben Seiten |
| Rollenprüfung (`konto-basis.js`, `statistik-konto.js`) | Shopseiten, mit `data-nur-lokal` | **entfernt** |
| Sendet als | Besucher: anon; Kunde: angemeldet; Admin: nichts | nur anon |
| Admin-Statistik | ja | nein |

**Bauskript (keine Prüfung wird abgeschwächt)**
- **Positivliste:** `js/einwilligung.js`, `js/statistik.js`.
- **Ausschlussliste:** `js/statistik-konto.js`, `admin-statistik.html`.
- **Kopieren:** Aus Startseite, Produktseiten und Warenkorb entfernt es genau die Zeilen mit `data-nur-lokal` und bricht ab, wenn es nicht genau 2 pro Seite sind. Alle anderen Dateien bleiben unverändert.
- **Neue Prüfungen:**
  - Jede Seite lädt `einwilligung.js`.
  - `statistik.js` steht nur auf den drei Shop-Seitenarten.
  - Kein Verweis auf `konto-basis.js` oder `statistik-konto.js` bleibt übrig.
  - Öffentliches JavaScript enthält weder die Namen der Auswertungsfunktionen noch `Authorization` oder `access_token`.
- **Hinweisseite:** Die erwartete Kopf-Vorlage (aus `bildnachweis.html`) lautet künftig `einwilligung.js` + `app.js`.

Veröffentlicht wird weiterhin nichts. Hindernisse sind die Rechtstexte und die Pages-Einstellung.

## 13. Dateien

**Neu**
- `implementierungsplan.md` (erledigt)
- `supabase/statistik.sql`
- `supabase/statistik-loeschjob.sql`
- `supabase/tests/statistik-test.sql`
- `supabase/pruefung/statistik-testdaten-entfernen.sql`
- `website/js/einwilligung.js`
- `website/js/statistik.js`
- `website/js/statistik-konto.js`
- `website/admin-statistik.html`
- `tests/anleitung-statistik.md`

**Geändert**
- `datenmodell.md`, `CLAUDE.md`, `TODO.md` (Planung erledigt, Ergebnisse folgen)
- `website/js/app.js`: Meldungen an 6 Stellen
- `website/js/admin.js`: Zweig „Statistik“
- `website/js/konto-basis.js`: nur `ZIELE` ergänzen
- alle 15 HTML-Seiten:
  - Fußzeilen-Knopf und `einwilligung.js`,
  - auf den 5 Shopseiten zusätzlich `statistik.js` und die 2 lokalen Skripte,
  - Admin-Navigation auf den Admin-Seiten
- `website/css/style.css`: nur Ergänzungen
- `website/datenschutz.html`
- `scripts/oeffentliche-fassung-bauen.py`
- `tests/funktionstests.md`

**Unverändert:** `produktdaten.js`, `supabase/schema.sql`, `supabase/seed.sql`, `supabase/tests/rls-test.sql`, die bestehenden neun Tabellen.

## 14. Umsetzungsreihenfolge (fünf Unterrichtsaufgaben)

| Aufgabe | Inhalt | Wer | Halt |
|---|---|---|---|
| 1 Planen | dieser Plan, `datenmodell.md`, `CLAUDE.md`, `TODO.md` | Claude | **erledigt.** Freigabe für Aufgabe 2 abwarten |
| 2 Tabelle in Supabase | `statistik.sql`, `tests/statistik-test.sql`, `statistik-loeschjob.sql`, Löschskript für Testdaten | Claude schreibt. Der Projektverantwortliche führt aus (erst `statistik.sql`, dann den Test), schaltet Cron ein, legt den Job an und prüft den Security Advisor. | Freigabe der SQL-Dateien, dann Ergebnis der Ausführung |
| 3 Banner und Tracking | `einwilligung.js`, `statistik.js`, `statistik-konto.js`, `app.js`, HTML, CSS, `datenschutz.html` | Claude, Tests mit dem nachgebauten Test-Server, dann mit der echten Datenbank | Freigabe der Browser-Tests mit der echten Datenbank |
| 4 Tab Statistik | `admin-statistik.html`, `admin.js`, Navigation, `ZIELE`, CSS | Claude (nachgebauter Test-Server), dann der Projektverantwortliche mit dem echten Admin | — |
| 5 Testen und veröffentlichen | Gesamttest, Bauskript, Doku, Testprotokoll | Claude und Projektverantwortlicher | **Lokal abgeschlossen (06.12.2026).** Commit nur auf Anweisung. **Veröffentlichung erst nach eigener Freigabe**: Rechtstexte, Pages-Quelle, danach Online-Test und Webbkoll |

Nach jeder Aufgabe erinnert Claude an die Sicherung mit Git. Commit und Push nur auf ausdrückliche Anweisung.

## 15. Testkonzept

**Testdaten**
- Erfunden und eindeutig erkennbar.
- SQL-Tests: Sitzungs-IDs `00000000-0000-4000-8000-0000000005xx` und `erfasst_am` im Jahr **2099**.
- Browser-Tests mit der echten Datenbank: Die erzeugten Statistik-Sitzungs-IDs werden im Protokoll festgehalten. Das ist keine Personenangabe.
- Danach entfernt der Projektverantwortliche genau diese IDs mit `supabase/pruefung/statistik-testdaten-entfernen.sql`. Das Skript zeigt erst eine Vorschau, dann folgt `delete … where sitzung_id = any(…)`. Das ist eine begründete Ausnahme von der Regel „kein delete in Skripten“.
- Tokens und Passwörter erscheinen in keinem Protokoll.

**A. SQL-Test `supabase/tests/statistik-test.sql`** (`begin … rollback`, funktioniert mit vorhandenen Daten, wiederholbar)

Belastung und Nebenwirkungen des SQL-Tests:
- **Vorübergehende Datenbankbelastung:** Für die Stundengrenze entstehen in der Transaktion bis zu etwa 800 zusätzliche kleine Zeilen. Je Zeile laufen der Trigger und einige kleine Indexabfragen, erwartet sind wenige Sekunden. Andere Nutzer sehen diese Zeilen nicht und werden nicht blockiert. Die Testprodukte sind während des Laufs kurz gesperrt.
- **ID-Zähler:** Sie laufen trotz `rollback` weiter. Ein Lauf verbraucht bis zu etwa 1.100 ids von `statistik_ereignisse`. Die Lücken sind akzeptiert.
- **Löschtest:** Echte Ereignisse, die älter als 29 Tage sind, werden vorübergehend mitgelöscht. Das `rollback` holt sie zurück.

| Bereich | Fälle |
|---|---|
| Gültige Ereignisse (anon) | alle 6 Typen. Der Server setzt Zeit, Preise, Bestellwert inkl. Versand (unter und über 50 €). |
| Ungültige Ereignisse | unbekannter Typ; Felder eines anderen Typs; Pfad mit `?`, `#`, `/admin.html` oder unbekanntem slug; inaktives Produkt bei view_item; Menge 0 und 11; ungültige UUID; Arrays verschieden lang; doppelter slug in einer Bestellung; `erfasst_am` oder `id` selbst setzen → Rechtefehler; `wert_cent` oder `artikel_anzahl` bei purchase vorgeben → werden vom Server überschrieben |
| Duplikate | gleiche `ereignis_id` und gleiche `bestell_id` → 23505 |
| Mengenbremsen | 5 purchase je Sitzung, das sechste wird abgelehnt; 200 Ereignisse je Sitzung (eine Test-Sitzung, 201 Einfügungen); Stundengrenze vollständig: Der Test füllt die Ereignisse der letzten Stunde in der Transaktion bis 1.000 auf und prüft, dass das 1.001. abgelehnt wird. Vorher Abbruch, wenn schon mehr als 700 Ereignisse in der letzten Stunde liegen. |
| Bestellgrenzen | 4 verschiedene Produkte → abgelehnt (mit Meldung geprüft); 21 Positionen → abgelehnt; 3 Produkte × 10 Stück = 30 Stück → angenommen, Artikelanzahl und Betrag vom Server |
| Fehlercodes | unbekannter oder leerer Typ über anon bzw. Kunde → 42501 (RLS-Regel greift vor CHECK); zusätzlich als postgres ohne RLS → 23514 (CHECK) bzw. 23502 (NOT NULL) |
| Erfolgsmeldung | erscheint nur, wenn der letzte Test erreicht wurde (Merker per Sitzungssperre, die ein `rollback` nicht aufhebt); sonst „FEHLER“ |
| Rechte anon | select, update, delete und die 4 Funktionen → abgelehnt |
| Rechte Kunde | eintragen ok; lesen 0 Zeilen; update abgelehnt; delete 0 Zeilen; Funktionen → 42501 |
| Rechte Admin | eintragen abgelehnt (RLS); lesen und löschen ok; update abgelehnt; Funktionen ok |
| Kennzahlen | fester Testdatensatz in 2099. Darin: Mehrfachereignisse, Bestellung ohne add_to_cart, Sitzungswechsel, Bestellung unter und über 50 €, Betragsabweichung, ein Ereignis außerhalb des Fensters, Reihenfolge vertauscht eingefügt. Die Sollwerte sind von Hand berechnet und stehen im Skript; Aufruf mit `p_bis = '2099-01-31'`. Dazu ein leeres Fenster: keine Division durch 0. |
| Löschung | Ein Testereignis wird künstlich auf 30 Tage gealtert, eines auf 28 Tage. `privat.statistik_aufraeumen()` löscht nur das erste. Nebenbei würden fällige echte Altdaten mitgelöscht, die der Job ohnehin entfernt; durch `rollback` kommen sie zurück. |

**B. Browser-Tests (Claude).** Zuerst mit dem nachgebauten Test-Server, dann mit der echten Datenbank nach Freigabe. Geprüft wird über die mitgelesenen Netzwerkanfragen, ohne Header-Werte auszugeben.

| Nr. | Test | Erwartung |
|---|---|---|
| B1 | Erster Besuch | Banner sichtbar, keine Anfrage an `statistik_ereignisse`, keine Statistik-Schlüssel im LocalStorage |
| B2 | Ablehnen | Shop, Warenkorb und Demo-Bestellung unverändert, keine Anfrage |
| B3 | Annehmen | alle 6 Ereignisse genau einmal, inklusive Plus und Minus. Der Inhalt hat nur erlaubte Felder, ohne Token im Inhalt. Der Pfad ist ohne Abfrageparameter. |
| B4 | Widerruf | danach keine Anfrage mehr, `werkstatt24-statistik-sitzung` ist gelöscht |
| B5 | Mehrere Tabs | Ein Widerruf in Tab A stoppt Tab B. Eine Zustimmung in Tab A löst in Tab B kein nachträgliches page_view aus. Gemeinsame Sitzungs-ID. |
| B6 | Inaktivität | `zuletzt` auf vor 31 Minuten gesetzt → neue Sitzungs-ID, `folge` beginnt bei 1 |
| B7 | Einwilligung läuft ab | `bis` liegt in der Vergangenheit → kein Senden (auch kein Wiederholungsversuch), Banner erscheint |
| B8 | Reihenfolge | verzögerte bzw. wiederholte Antwort (nachgebauter Test-Server) → `folge` bleibt die Reihenfolge des Entstehens |
| B9 | Verbindungsfehler und Zeitlimit | Shop unverändert, keine sichtbaren Fehler, höchstens ein Wiederholungsversuch |
| B10 | Rolle lokal (nachgebauter Test-Server) | Besucher → anon; Kunde → angemeldet; Admin → nichts; Rollenprüfung schlägt fehl oder dauert länger als 8 Sekunden → nichts, keine Sitzungs-ID |
| B11 | Abmeldung und Benutzerwechsel (nachgebauter Test-Server) | Die Rolle wird sofort offen, die Warteschlange verworfen, neu geprüft |
| B12 | Admin-Seiten | senden nie etwas |
| B13 | Dashboard (nachgebauter Test-Server) | Werte wie berechnet, leerer Zustand, 320 px, Tastatur, Demo-Kennzeichnung |
| B14 | Bisheriger Shop | die wichtigsten Tests aus den Testläufen 1, 2, 4 und 6: Produktdaten, Warenkorb, Prüfung vor dem Absenden, Konto- und Admin-Seiten |

**C. Direkte API-Aufrufe (Claude, als anon, ohne Anmeldung)**
- `GET /rest/v1/statistik_ereignisse` → keine Daten bzw. abgelehnt.
- `PATCH` und `DELETE` → abgelehnt.
- `POST /rest/v1/rpc/statistik_kennzahlen` → abgelehnt.
- Ungültiger POST → 400.
- Gültiger POST mit einer Test-Sitzungs-ID, die im Protokoll steht.

**D. Öffentliche Fassung**
- Bau und alle bisherigen Prüfungen.
- Neue Fehlertests:
  - Auswertungsfunktion oder `Authorization` im öffentlichen JavaScript,
  - fehlendes `einwilligung.js`,
  - `admin-statistik.html` oder `statistik-konto.js` im Paket,
  - eine Zeile `data-nur-lokal` zu viel oder zu wenig.
- Im Paket gibt es keine Anmeldelogik. Das Tracking läuft als anon.

**E. Tests des Projektverantwortlichen mit echten Konten** (`tests/anleitung-statistik.md`)
- Kunde angemeldet → Ereignisse werden erfasst.
- Admin angemeldet → nichts wird erfasst.
- Abmelden und Benutzerwechsel.
- Konsolen-Tests als Kunde und Admin (lesen und löschen, abgesichert).
- Kennzahlen mit eigenen notierten Testklicks von Hand nachrechnen und mit dem Dashboard vergleichen.
- Security Advisor.
- Cron-Job prüfen (`cron.job`, `cron.job_run_details`).
- Testdaten gezielt entfernen.

**F. Angreifer-Sicht** (eigener Abschnitt im Testprotokoll)
- Fluten, fremde Lesezugriffe, Aufruf von Funktionen, Ändern über PATCH.
- Personendaten in Felder schmuggeln, gesperrte Spalten setzen.
- Duplikate und wiederholte Anfragen, gefälschte Bestellwerte.
- Als Admin eintragen.
- Verbleibende Grenzen dokumentieren.

**G. Später, erst nach Freigabe der Veröffentlichung:** Online-Test, mobile Darstellung, Webbkoll.

## 16. Dokumentation

- **`datenmodell.md`:** Statistik-Datenmodell (erledigt).
- **`CLAUDE.md`:** Regeln zur Statistik (erledigt). Mit der Umsetzung werden folgende Regeln angepasst:
  - LocalStorage-Schlüssel,
  - Shopseiten schreiben,
  - Skriptreihenfolge,
  - Fußzeile,
  - lokale Skripte auf Shopseiten,
  - Bauskript.
- **`TODO.md`:** Fortschritt und Einschränkungen (erledigt, wird fortgeschrieben).
- **`datenschutz.html`** (Aufgabe 3):
  - Abschnitt „Statistik (nur mit deiner Einwilligung)“ mit tatsächlichen Angaben: Ereignisse, Felder, 29 Tage und Grenze bei Pausierung, Widerruf, keine IP in der Tabelle; bei angemeldeten Kunden wird die Anmeldung zur Prüfung kurz verarbeitet, aber nicht gespeichert.
  - Neue LocalStorage-Schlüssel.
  - Die Überschrift wird „Keine Cookies, keine fremden Analysedienste“.
  - Rechtsgrundlage als [ZU PRÜFEN].
  - Alle Entwurfskennzeichnungen bleiben.
- **`tests/funktionstests.md`:** neue Testläufe mit klarer Trennung zwischen simuliert, automatisiert und manuell.

## 17. Verbleibende Grenzen (vom Projektverantwortlichen akzeptiert)

1. **Lokale Shopseiten laden `konto-basis.js`.** Die Regeln „Shopseiten laden kein Konto-Skript“ und „das Bauskript kopiert unverändert“ gelten künftig nur für die öffentliche Fassung.
2. **Admin in einem anderen Tab ohne Anmeldung** wird als Besucher gezählt.
3. **Angemeldete Kunden:** Supabase verarbeitet ihre Anmeldung kurz für die RLS-Prüfung, speichert aber nichts davon in der Statistik.
4. **Ohne `keepalive` für Kunden:** Ereignisse angemeldeter Kunden laufen über supabase-js. Unkritisch, weil alle Ereignisse ohne Seitenwechsel entstehen.
5. **Versandregel doppelt** (`app.js` und SQL), nur gemeinsam ändern.
6. **Ungefähre Grenzen:** Die Mengenbremsen können bei parallelen Anfragen etwas überschritten werden. Gleiche `folge` aus zwei Tabs ist möglich.
7. **Löschung nicht garantiert,** wenn das Projekt pausiert ist. `pg_cron` ist in unserem Free-Projekt verfügbar, der Job ist eingerichtet (06.12.2026). Der erste automatische Lauf ist im Ausführungsprotokoll mit Status `succeeded` bestätigt (06.12.2026).
8. **Manipulierbar:** Erfundene Ereignisse sind möglich, und die Einwilligung lässt sich auf dem Server nicht prüfen.
9. **Rechtliches:** Rechtsgrundlage (Einwilligung, unter anderem § 25 TDDDG) und Bannertext sind [ZU PRÜFEN]. Hier stehen keine Rechtsaussagen.
10. **Späte Rollenklärung (seit Aufgabe 3):** Dauert die Rollenprüfung länger als 8 Sekunden, werden die bis dahin wartenden Ereignisse verworfen. Wird die Rolle danach doch noch geklärt, werden spätere Ereignisse wieder erfasst. Es fehlen dann nur die frühen Ereignisse dieses Seitenaufrufs (zum Beispiel page_view).
11. **Rückkehr aus dem Browser-Zwischenspeicher** ist nur mit einem nachgestellten `pageshow`-Ereignis getestet. Mit der echten Zurück-Taste ist nur der Admin-Fall geprüft (Testlauf 19: nach Abmeldung keine Daten sichtbar). Der echte bfcache ist nicht nachgewiesen, der Besucher-Test ist zurückgestellt.
12. **Banner auf kleinen Bildschirmen:** Es nimmt höchstens 70 % der Höhe ein und ist in sich scrollbar. Die beiden Knöpfe bleiben dabei sichtbar.
13. **Herkunft einzelner Ereignisse nicht belegbar:** Die Statistik speichert bewusst keine Tab-, Konto- oder Gerätedaten. Darum lassen sich Ereignisse nachträglich nicht sicher einem Ablauf zuordnen (Aufgabe 5: 4 Testereignisse nicht eindeutig zugeordnet, gelöscht).

**Stand der Umsetzung (06.12.2026):** Die Aufgaben 1–5 sind lokal abgeschlossen und committet (siehe Status oben). Die direkte angemeldete Admin-POST-Anfrage ist geprüft: Die Datenbank lehnt sie ab (Testlauf 18, A2). Die Abweichung M6 ist nicht reproduziert und bleibt ungeklärt. Der Cron-Job läuft (Testlauf 19). Die Statistiktabelle ist nach der Testdatenbereinigung leer. Veröffentlicht ist nichts.

**Technischer Punkt, geklärt (Testlauf 14):** Lesen (Testlauf 12) und **Eintragen (POST)** funktionieren als anon nur mit dem Header `apikey` (Publishable Key), **ohne** `Authorization`-Header. Die Prüfung im Bauskript (kein `Authorization` im öffentlichen JavaScript) bleibt deshalb unverändert.
