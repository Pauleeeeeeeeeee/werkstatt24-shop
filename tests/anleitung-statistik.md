# Anleitung: Statistik-Tests mit echten Testkonten (Aufgabe 3 und 4)

WERKSTATT24 · Stand 06.12.2026 · für den Projektverantwortlichen

Diese Tests kann Claude nicht übernehmen, weil Claude sich nicht mit echten Testkonten anmeldet. Was Claude schon getestet hat, steht in `tests/funktionstests.md` (Testlauf 13 simuliert, Testlauf 14 gegen Supabase als anonymer Besucher).

**Aufbau:** Teil 1 (Schritte 1–12) prüft die Erfassung aus Aufgabe 3. Teil 2 (Schritte D1–D6, am Ende) prüft das Statistik-Dashboard aus Aufgabe 4. **Teil 2 vor dem Löschen der Testdaten (Schritt 11) machen**, denn das Dashboard wird mit den vorhandenen 34 Testereignissen geprüft.

**Ziel von Teil 1:** belegen, dass
- angemeldete **Kunden** erfasst werden,
- angemeldete **Admins** nicht erfasst werden,
- Abmelden, Benutzerwechsel und Widerruf richtig wirken,
- Kunden die Statistik weder lesen noch ändern können,
- danach alle Testdaten wieder entfernt sind.

## Wichtige Regeln vorab
- Nur Testkonten mit erfundenen Adressen (`@example.com`). Passwörter nur aus dem Passwortmanager.
- **Passwörter, Tokens und Benutzer-IDs gehören nie in Protokolle, Screenshots oder Projektdateien.** Im Netzwerk-Reiter des Browsers steht beim Kunden ein `Authorization`-Header. Du prüfst nur, *ob* er da ist. Den Wert nicht kopieren.
- Die Registrierung bleibt aus. Du brauchst nur die vorhandenen Testkonten (Kunde und Admin).
- Konsolen-Befehle unten zielen immer auf eine Sitzungs-ID, die es nicht gibt (`…000000000599`). Selbst wenn eine Regel eine Lücke hätte, würde dadurch nichts gelöscht oder geändert.
- Die Konsole öffnest du mit F12 → Reiter „Konsole“. Den Netzwerk-Reiter mit F12 → „Netzwerk“, Filter: `statistik_ereignisse`.
- Lokaler Server: `http://127.0.0.1:8765` (wie in `tests/anleitung-konto-admin.md`).

**Notiere dir während der Tests jede Statistik-Sitzungs-ID.** So liest du sie in der Konsole aus (sie ist eine Zufallszahl ohne Personenbezug):

```js
JSON.parse(localStorage.getItem("werkstatt24-statistik-sitzung") || "null")?.id
```

Wird nach 30 Minuten ohne Klick eine neue Sitzung begonnen, ändert sich die ID. Dann beide notieren.

# Teil 1: Erfassung (Aufgabe 3)

## Schritt 1: Kunde angemeldet wird erfasst
1. Neuen Tab öffnen, `http://127.0.0.1:8765/anmelden.html`, als **Testkunde** anmelden.
2. Im **selben Tab** `http://127.0.0.1:8765/index.html` aufrufen (die Anmeldung gilt nur in diesem Tab).
3. Liegt noch keine Entscheidung vor, erscheint das Banner. **„Annehmen“** klicken. (Sonst unten in der Fußzeile „Datenschutz-Einstellungen“ → „Annehmen“.)
4. Konsole: `W24Statistik.zustand()` → erwartet `rolle: "kunde"`.
5. Ein Produkt öffnen, „In den Warenkorb“, zum Warenkorb, „Plus“, „Minus“, „Demo-Bestellung absenden“.
6. Netzwerk-Reiter: Jede Anfrage an `statistik_ereignisse` hat Status **201**. In den Anfrage-Headern gibt es einen Eintrag `Authorization` (nur nachsehen, nicht kopieren).
7. Sitzungs-ID notieren.

**Erwartet:** etwa 8 Ereignisse (page_view je Seite, view_item, add_to_cart zweimal, remove_from_cart, view_cart, purchase), alle mit 201.

## Schritt 2: Was ein Kunde mit der Statistik nicht darf
Im selben Tab, angemeldet als Kunde, Konsole öffnen und die Befehle einzeln ausführen:

```js
const c = W24Konto.holeClient();
const x = "00000000-0000-4000-8000-000000000599";
```

| Befehl | Erwartet |
|---|---|
| `await c.from("statistik_ereignisse").select("id")` | `data: []` (0 Zeilen, Kunden sehen nichts) |
| `await c.from("statistik_ereignisse").update({ menge: 2 }).eq("sitzung_id", x).select()` | Fehler `42501` |
| `await c.from("statistik_ereignisse").delete().eq("sitzung_id", x).select()` | Fehler `42501` oder `data: []` |
| `await c.rpc("statistik_kennzahlen")` | Fehler `42501` |

Die Ausgaben enthalten keine Personendaten. Nur „bestanden / nicht bestanden“ und den Fehlercode ins Protokoll übernehmen.

## Schritt 3: Abmelden
1. Im Kunden-Tab auf `konto.html` gehen und „Abmelden“.
2. Danach im selben Tab `index.html` aufrufen.
3. Konsole: `W24Statistik.zustand()` → `rolle: "besucher"`.
4. Ein Produkt in den Warenkorb legen. Netzwerk: Anfrage mit **201**, diesmal **ohne** `Authorization`-Header.

## Schritt 4: Admin angemeldet wird nicht erfasst
1. **Neuen Tab** öffnen, als **Admin-Testkonto** anmelden.
2. Im selben Tab `index.html` aufrufen. Die Einwilligung gilt im ganzen Browser, das Banner erscheint also nicht noch einmal.
3. Konsole: `W24Statistik.zustand()` → erwartet `rolle: "aus"`.
4. Produkt öffnen, in den Warenkorb, Warenkorb ansehen, Demo-Bestellung absenden.
5. Netzwerk-Reiter mit Filter `statistik_ereignisse`: **keine einzige Anfrage**.
6. Nur lesend in der Konsole (Admins dürfen lesen):

| Befehl | Erwartet |
|---|---|
| `await W24Konto.holeClient().from("statistik_ereignisse").select("id", { count: "exact", head: true })` | eine Zahl in `count`, kein Fehler |
| `await W24Konto.holeClient().rpc("statistik_kennzahlen")` | eine Zeile mit Kennzahlen, kein Fehler |

Dass die Datenbank selbst Admins beim Eintragen ablehnt, ist im SQL-Test geprüft (`supabase/tests/statistik-test.sql`, Testlauf 11). Ein Eintragsversuch als Admin über die Konsole ist **nicht** nötig und soll nicht gemacht werden.

## Schritt 5: Benutzerwechsel im selben Tab
1. Im Admin-Tab auf `konto.html` abmelden, im selben Tab als **Testkunde** anmelden.
2. `index.html` aufrufen → `W24Statistik.zustand()` → `rolle: "kunde"`, ein Klick erzeugt wieder eine Anfrage mit 201.
3. Umgekehrt (Kunde abmelden, Admin anmelden) → `rolle: "aus"`, keine Anfrage.

## Schritt 6: Zurück-Taste (Browser-Zwischenspeicher)
Dieser Fall ist bisher nur nachgestellt getestet.
1. Als Besucher (abgemeldet) mit Einwilligung: Startseite → ein Produkt → **Zurück-Taste**.
2. Netzwerk: Für die Startseite kommt erneut ein `page_view` mit 201 (egal, ob der Browser die Seite neu lädt oder aus dem Zwischenspeicher holt).
3. Zum Warenkorb → ein Produkt → Zurück: erneut `page_view` und `view_cart`.

## Schritt 7: Widerruf
1. Fußzeile → „Datenschutz-Einstellungen“ → „Ablehnen“.
2. Konsole: `localStorage.getItem("werkstatt24-statistik-sitzung")` → `null`.
3. Klicks im Shop erzeugen **keine** Anfrage mehr. Warenkorb und Demo-Bestellung funktionieren weiter.

**Empfehlung:** Lass im Browser, in dem du als Admin arbeitest, die Statistik dauerhaft auf **„Ablehnen“**. Ein Admin in einem Tab ohne Anmeldung würde sonst als Besucher gezählt.

## Schritt 8: Kontrolle in Supabase (nur lesen)
Im SQL-Editor (läuft als `postgres`, sieht also alles). Deine notierten IDs eintragen:

```sql
select sitzung_id, folge, typ, seitenpfad, produkt_slug, menge,
       artikel_anzahl, wert_cent, wert_angezeigt_cent, erfasst_am
from public.statistik_ereignisse
where sitzung_id in ('DEINE-ID-1', 'DEINE-ID-2')
order by sitzung_id, folge;
```

Prüfen:
- Es gibt nur die sechs Typen und nur die erlaubten Felder (keine Namen, E-Mails oder Benutzer-IDs, die Tabelle hat dafür gar keine Spalten).
- Bei `purchase` sind `wert_cent` und `wert_angezeigt_cent` gleich.
- Aus dem Admin-Schritt (Schritt 4) stammt **keine** Zeile.

## Schritt 9: Security Advisor
Dashboard → Advisors → Security Advisor → „Rerun linter“.
**Erwartet wie bisher:** 0 Fehler, 1 Warnung „Leaked Password Protection Disabled“ (bewusst akzeptiert), 0 Hinweise. Jede neue Meldung bitte notieren und nicht selbst „reparieren“, erst gemeinsam prüfen.

## Schritt 10: Cron-Job kontrollieren (freiwillige Wiederholung)
Der erste automatische Lauf ist schon bestätigt (06.12.2026, Status `succeeded`, Testlauf 11, T7). Diese Kontrolle ist nur noch eine Stichprobe, ob der Job weiter regelmäßig läuft.
Nur lesend im SQL-Editor:

```sql
select r.start_time, r.end_time, r.status, r.return_message
from cron.job_run_details r
join cron.job j on j.jobid = r.jobid
where j.jobname = 'statistik-aufraeumen'
order by r.start_time desc
limit 5;
```

**Erwartet:** Läufe etwa stündlich zur Minute 17 mit `status = succeeded`. Ergebnis kurz ins Protokoll deines Testlaufs.

## Schritt 11: Testdaten entfernen (erst in Aufgabe 5)
**Erledigt am 06.12.2026:** Alle 49 Ereignisse aus den 8 Sitzungen der Tabelle unten sind gelöscht, ausdrücklich einschließlich der 4 nicht eindeutig zugeordneten. Die Kontrolle (Teil C) ergab: Tabelle leer. Die Löschsperre im Skript ist wieder gesetzt. Protokoll: `tests/funktionstests.md`, „Abschluss von Aufgabe 5“. Der folgende Text beschreibt den Ablauf für künftige Tests.

**Entscheidung (06.12.2026):** Die Testdaten bleiben vorerst erhalten. Mit ihnen wird in Aufgabe 4 das Dashboard geprüft. Gelöscht wird erst in Aufgabe 5. Die vollständige Liste steht in `tests/funktionstests.md`, Testlauf 15: vier Sitzungen mit zusammen 34 Ereignissen (`…000000000601`: 6, `1fd7f8d1-…`: 11, `17e53384-…`: 4, `5df11383-…`: 13).

Mit `supabase/pruefung/statistik-testdaten-entfernen.sql`. Dort steht der genaue Ablauf (erst Vorschau, dann Löschen mit Gegenprobe).

Diese Sitzungs-IDs gehören dazu:

| Sitzungs-ID | Herkunft | Zeilen |
|---|---|---|
| `00000000-0000-4000-8000-000000000601` | Claude, API-Test (Testlauf 14) | 6 |
| `1fd7f8d1-c03c-4d1f-81a8-d5776f8d7f8c` | Claude, Browser-Test (Testlauf 14) | 11 |
| `17e53384-2ece-4251-a3b8-581826a8a000` | deine Tests, M3 (Testlauf 15) | 4 |
| `5df11383-01b6-46bc-b2d2-110a1943ff2e` | deine Tests, M5, M6 und M8 (Testlauf 15) | 13 |
| `c629cb1f-383b-4eb2-83d4-0d9f061434ac` | zwischen Testlauf 17 und 18, **nicht eindeutig zugeordnet** (Testlauf 19) | 2 |
| `9803a636-b95d-4649-bac2-c41743a553b2` | Testlauf 18 (7), dazu 1 page_view Startseite (`folge` 8), **nicht eindeutig zugeordnet** (Testlauf 19, 19.5) | 8 |
| `106e0944-96c7-4274-96c9-9d6c1547c3d1` | Claude, Vorfall A4 (Testlauf 18) | 4 |
| `cfd2a1b6-d85e-4924-84bc-3c5935dcc6e9` | 1 page_view Startseite, **nicht eindeutig zugeordnet** (Testlauf 19, 19.5) | 1 |
| weitere IDs aus späteren Tests (falls vorhanden) | deine Tests | laut Vorschau |

**Erwartete Gesamtzahl:** 49 (Stand der Vorschau nach Testlauf 19: 45 sicher, 4 nicht eindeutig zugeordnet) + die Zahl der Ereignisse aus späteren Tests. Weicht die Vorschau bei einer der acht bekannten IDs von der Tabelle ab, bitte nicht löschen, sondern zuerst klären.

Danach Teil C ausführen (Kontrolle, nur lesen): Bei den gelöschten Sitzungen dürfen keine Ereignisse mehr stehen. Für künftige Tests vorher in Teil A, B und C die neuen IDs, Sollwerte und die Anzahl eintragen. Die Löschsperre (`v_erwartet := -1`) erst nach Freigabe ersetzen und danach wieder setzen.

## Schritt 12: Protokoll
Ergebnisse in `tests/funktionstests.md` als neuen Testlauf eintragen: je Schritt „bestanden / nicht bestanden“, Datum, Fehlercodes, die notierten Sitzungs-IDs und die gelöschte Anzahl. **Keine** Passwörter, Tokens, Benutzer-IDs oder E-Mail-Adressen.

Danach den Stand mit Git sichern (Commit nur nach deiner ausdrücklichen Freigabe).

# Teil 2: Statistik-Dashboard prüfen (Aufgabe 4)

Claude hat das Dashboard nur mit einer nachgebauten Schnittstelle und erfundenen Zahlen getestet (`tests/funktionstests.md`, Testlauf 16). **Stand 06.12.2026:** D1, D2, D4 (ohne Netzwerk-Reiter) und D5 sind durchgeführt (Testlauf 17). Offen für Aufgabe 5: D3, der Netzwerk-Teil von D4 und die Bestätigung von `view_cart` und `purchase` in der Ereignistabelle. Ob es mit der echten Datenbank und dem echten Admin richtig rechnet und anzeigt, prüfst du hier. **Alles in Teil 2 ist nur lesend.** Nichts wird gelöscht oder geändert.

## Schritt D1: Ausgangslage im SQL-Editor festhalten (nur lesen)
Der SQL-Editor läuft als `postgres`. Die vier Auswertungsfunktionen kannst du dort **nicht** aufrufen: Sie fragen „Bist du Admin?“, und `postgres` hat keine Anmeldung, die Antwort ist also „nein“ (Fehler 42501). Das ist richtig so. Deshalb zählst du die Rohdaten selbst und vergleichst sie danach mit dem Dashboard.

**Abfrage D-a: Grundzahlen** (gleiches Zeitfenster wie das Dashboard: die letzten 29 Tage)

```sql
with e as (
  select * from public.statistik_ereignisse
  where erfasst_am > now() - interval '29 days'
), s as (
  select sitzung_id,
         bool_or(typ = 'add_to_cart') as mit_warenkorb,
         bool_or(typ = 'purchase')    as mit_bestellung
  from e group by sitzung_id
)
select (select count(*) from e)                                         as ereignisse_gesamt,
       (select count(*) from s)                                         as sitzungen,
       (select count(*) from e where typ = 'page_view')                 as seitenaufrufe,
       (select count(*) from e where typ = 'view_item')                 as produktansichten,
       (select count(*) from s where mit_warenkorb)                     as sitzungen_mit_warenkorb,
       (select count(*) from s where mit_bestellung)                    as sitzungen_mit_bestellung,
       (select count(*) from s where mit_warenkorb and not mit_bestellung) as sitzungen_mit_abbruch,
       (select count(distinct bestell_id) from e where typ = 'purchase') as demo_bestellungen,
       (select coalesce(sum(wert_cent), 0) from e where typ = 'purchase') as demo_umsatz_cent,
       (select count(*) from e where typ = 'purchase'
          and wert_angezeigt_cent is distinct from wert_cent)           as mit_abweichung;
```

**Abfrage D-b: Ereignistypen**

```sql
select typ, count(*) as ereignisse, count(distinct sitzung_id) as sitzungen
from public.statistik_ereignisse
where erfasst_am > now() - interval '29 days'
group by typ
order by typ;
```

**Abfrage D-c: Produkte**

```sql
select produkt_slug,
       count(*) filter (where typ = 'view_item')                        as ansichten,
       count(distinct sitzung_id) filter (where typ = 'view_item')      as sitzungen_mit_ansicht,
       coalesce(sum(menge) filter (where typ = 'add_to_cart'), 0)       as stueck_in_den_warenkorb
from public.statistik_ereignisse
where erfasst_am > now() - interval '29 days' and produkt_slug is not null
group by produkt_slug
order by produkt_slug;
```

Die Ergebnisse notierst du (es sind nur Zahlen, keine Personendaten). **Erwartet bei `ereignisse_gesamt`: 34** und bei `sitzungen`: **4**, sofern du seit Testlauf 15 nichts Neues getestet hast. Die Quoten rechnest du nicht selbst aus, das Dashboard zeigt die Werte der Datenbank.

Hinweis: Die bestellten Stück je Produkt stecken in den Spalten `bestell_slugs` und `bestell_mengen` (Listen). Diese Zahl prüfst du einfach durch Ansehen von Abfrage 2 in `tests/funktionstests.md` (Testlauf 15), eine eigene Abfrage ist nicht nötig.

## Schritt D2: Dashboard als Admin öffnen
1. Neuen Tab öffnen, `http://127.0.0.1:8765/anmelden.html`, als **Admin-Testkonto** anmelden.
2. Oben in der Admin-Navigation auf **„Statistik“** klicken (oder `http://127.0.0.1:8765/admin-statistik.html`).
3. Kurz erscheint „Statistik wird geladen …“, danach die Zahlen.

**Vergleich mit D1:**

| Im Dashboard | Muss gleich sein wie |
|---|---|
| Sitzungen | `sitzungen` |
| Seitenaufrufe | `seitenaufrufe` |
| Produktansichten | `produktansichten` |
| Warenkorbquote, Zusatz „x von y Sitzungen“ | x = `sitzungen_mit_warenkorb`, y = `sitzungen` |
| Bestellquote, Zusatz | x = `sitzungen_mit_bestellung` |
| Warenkorbabbruchquote, Zusatz | x = `sitzungen_mit_abbruch`, y = `sitzungen_mit_warenkorb` |
| Demo-Bestellungen | `demo_bestellungen` |
| Demo-Umsatz (fiktiv) | `demo_umsatz_cent` geteilt durch 100, in Euro |
| Hinweis „Betragsabweichung“ | `mit_abweichung` |
| Tabelle „Ereignisse im Vergleich“ (deutsche Namen, zum Beispiel „Seitenaufruf“ für `page_view`) | Abfrage D-b (fehlende Typen = 0) |
| Tabelle „Produkte“: Produktansichten, Sitzungen mit Ansicht, In den Warenkorb (Stück) | Abfrage D-c (Produkte ohne Zeile = 0) |
| Trichter, Stufe 1 „Besuch“ | `sitzungen` |

Der Trichter zählt eine Stufe nur, wenn sie **nach** der vorherigen kam (Reihenfolge `folge`). Er kann darum kleinere Zahlen zeigen als die Kacheln. Das ist kein Fehler.

Außerdem prüfen:
- Der Zeitraum oben nennt die letzten 29 Tage bis jetzt.
- Bei „Demo-Bestellungen“ und „Demo-Umsatz“ steht, dass es fiktive Werte sind.
- Die Balken im Trichter haben unterschiedliche Längen, daneben stehen Zahl und Prozent. Darunter steht dieselbe Information als Tabelle.
- **Aktualisieren** klicken: Meldung „Statistik wird aktualisiert …“, danach dieselben Zahlen.

## Schritt D3: Das Dashboard erzeugt selbst keine Ereignisse
1. Im Admin-Tab F12 → „Netzwerk“, Filter `statistik`.
2. Seite neu laden und zweimal „Aktualisieren“ klicken.
3. **Erwartet:** nur Anfragen an `rpc/statistik_kennzahlen`, `rpc/statistik_trichter`, `rpc/statistik_ereignisse_uebersicht`, `rpc/statistik_produkte` (je Laden vier). **Keine** Anfrage an `statistik_ereignisse`.
4. Danach Abfrage D-a noch einmal: `ereignisse_gesamt` ist unverändert.

## Schritt D4: Kunde und Besucher sehen nichts
1. Im Admin-Tab auf „Abmelden“. Erwartet: Weiterleitung zur Anmeldeseite.
2. **Zurück-Taste** drücken. Erwartet: keine Zahlen, nur der Hinweis „Bitte melde dich an“ (die Seite prüft beim Zurückkehren neu).
3. Im selben Tab als **Testkunde** anmelden, dann `http://127.0.0.1:8765/admin-statistik.html` aufrufen. Erwartet: „Kein Zugriff“, keine Zahlen. Im Netzwerk-Reiter: keine Anfrage an `rpc/…`.
4. Abmelden, ohne Anmeldung `admin-statistik.html` aufrufen. Erwartet: „Bitte melde dich an“.

## Schritt D5: Handy-Breite und Tastatur
1. Als Admin im Dashboard F12 → Symbol für die Geräteansicht, Breite **320 px**. Erwartet: kein seitliches Scrollen, Kacheln untereinander, Tabellen als Karten.
2. Breite wieder normal. Nur mit der **Tab-Taste** zu „Aktualisieren“ gehen, **Enter** drücken. Erwartet: sichtbarer Fokusrahmen, die Seite lädt neu, der Fokus bleibt auf dem Knopf.

## Schritt D6: Protokoll
In `tests/funktionstests.md` als neuen Testlauf eintragen: je Schritt „bestanden / nicht bestanden“, die Zahlen aus D1 und ob das Dashboard sie genauso zeigt. **Keine** Passwörter, Tokens, Benutzer-IDs oder E-Mail-Adressen, keine Bildschirmfotos mit Kontodaten.

Danach den Stand mit Git sichern (Commit nur nach deiner ausdrücklichen Freigabe).
