# Anleitung: Statistik-Tests mit echten Testkonten (Aufgabe 3)

WERKSTATT24 · Stand 06.12.2026 · für den Projektverantwortlichen

Diese Tests kann Claude nicht übernehmen, weil Claude sich nicht mit echten Testkonten anmeldet. Was Claude schon getestet hat, steht in `tests/funktionstests.md` (Testlauf 13 simuliert, Testlauf 14 gegen Supabase als anonymer Besucher).

**Ziel:** belegen, dass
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
**Entscheidung (06.12.2026):** Die Testdaten bleiben vorerst erhalten. Mit ihnen wird in Aufgabe 4 das Dashboard geprüft. Gelöscht wird erst in Aufgabe 5. Die vollständige Liste steht in `tests/funktionstests.md`, Testlauf 15: vier Sitzungen mit zusammen 34 Ereignissen (`…000000000601`: 6, `1fd7f8d1-…`: 11, `17e53384-…`: 4, `5df11383-…`: 13).

Mit `supabase/pruefung/statistik-testdaten-entfernen.sql`. Dort steht der genaue Ablauf (erst Vorschau, dann Löschen mit Gegenprobe).

Diese Sitzungs-IDs gehören dazu:

| Sitzungs-ID | Herkunft | Zeilen |
|---|---|---|
| `00000000-0000-4000-8000-000000000601` | Claude, API-Test (Testlauf 14) | 6 |
| `1fd7f8d1-c03c-4d1f-81a8-d5776f8d7f8c` | Claude, Browser-Test (Testlauf 14) | 11 |
| deine IDs aus den Schritten 1–7 | deine Tests | laut Vorschau |

**Erwartete Gesamtzahl:** 17 + die Zahl deiner eigenen Ereignisse. Weicht die Vorschau bei den beiden Claude-IDs von 6 bzw. 11 ab, bitte nicht löschen, sondern zuerst klären.

Danach Teil A noch einmal ausführen: Es dürfen keine Zeilen mehr kommen.

## Schritt 12: Protokoll
Ergebnisse in `tests/funktionstests.md` als neuen Testlauf eintragen: je Schritt „bestanden / nicht bestanden“, Datum, Fehlercodes, die notierten Sitzungs-IDs und die gelöschte Anzahl. **Keine** Passwörter, Tokens, Benutzer-IDs oder E-Mail-Adressen.

Danach den Stand mit Git sichern (Commit nur nach deiner ausdrücklichen Freigabe).
