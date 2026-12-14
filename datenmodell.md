# WERKSTATT24 – Datenmodell

Stand: 06.12.2026 · Entwurf, umgesetzt als SQL in `supabase/schema.sql` und `supabase/seed.sql` (siehe „Umsetzung in Supabase“) · Alle Beispiele sind erfundene Testdaten.

**Wichtig:** Diese Datei ist die Quelle für das Datenmodell. Änderungen am Datenmodell werden zuerst hier gemacht und erst danach in SQL, Code oder Seiten übernommen.

Das Modell stammt aus dem Entwurf „WERKSTATT24 – Datenmodell“ (PDF vom 06.12.2026): acht Tabellen in Supabase (PostgreSQL), bis zur 3. Normalform. Dazu kommen drei **Erweiterungen**, die im PDF nicht stehen (siehe Abschnitt „Erweiterungen gegenüber dem PDF“). Die Shopseiten lesen ihre Produktdaten seit dem 06.12.2026 nur lesend aus Supabase (Rolle `anon`, nur aktive Produkte). Der Warenkorb bleibt eine Demo ohne Konto und ohne persönliche Daten. Seit dem 06.12.2026 gibt es zusätzlich Registrierung, Anmeldung, Kundenkonto und Admin-Bereich. Diese Seiten nutzen als angemeldeter Nutzer (`authenticated`) nur die bestehenden Rechte und RLS-Regeln. Die Bestellfunktion braucht weiter eine eigene Freigabe. Am Datenmodell haben Anbindung, Konto und Admin-Bereich nichts geändert (keine neuen Tabellen, Spalten, Funktionen oder Regeln). Seit dem 10.12.2026 liest auch die Edge Function `chat` (KI-Chat-Assistent) die aktiven Produkte, genau wie die Shopseiten: als `anon` mit dem Publishable Key, nur lesend, nur `produkte`, `produkt_infos` und `produkt_daten`. Auch das ändert am Datenmodell nichts.

**Statistik (Erweiterung, geplant, Stand 06.12.2026):** Für die Webanalyse kommt eine zehnte Tabelle `statistik_ereignisse` dazu, mit eigenen Rechten, Auswertungsfunktionen und automatischer Löschung. Sie ist hier beschrieben, aber **noch nicht in Supabase angelegt**. Die SQL-Datei `supabase/statistik.sql` folgt nach eigener Freigabe. Die neun bestehenden Tabellen und ihre Regeln bleiben unverändert. Einzelheiten zu Einwilligung, Tracking und Dashboard stehen in `implementierungsplan.md`.

**Chat-Assistent (Erweiterung, Stand 10.12.2026):** Für den KI-Chat kommen zwei Tabellen dazu: `kontaktanfragen` (Kontaktformular im Chat, wenn die KI ein Anliegen für Menschen erkennt) und `chat_protokoll` (je Anfrage an Claude eine Zeile mit Ergebnis, Fehlerart und Tokens, **ohne Inhalte**). Beide werden nach 30 Tagen automatisch gelöscht. Admins sehen sie auf der neuen Seite `admin-chat.html`. Beschrieben in „kontaktanfragen“, „chat_protokoll“ und „Chat-Assistent in Supabase“. **In Supabase angelegt** (10.12.2026): `supabase/chat.sql`, `supabase/chat-loeschjob.sql` und `supabase/tests/chat-test.sql` sind ausgeführt, der Test ist bestanden (`tests/funktionstests.md`, Testlauf 22). Funktion `chat`, Chatfenster und `admin-chat.html` folgen. Die bestehenden Tabellen und Regeln bleiben unverändert.

**CMS (Erweiterung, freigegeben am 14.12.2026, in Supabase angelegt am 14.12.2026):** Der Admin-Bereich wird ein kleines CMS. Neu sind zwei Tabellen (`bilder`, `seitentexte`), eine Spalte `produkte.bild_datei`, ein neuer Standardwert für `produkte.ist_aktiv` (`false`) und eine Prüfung beim Veröffentlichen. Beschrieben im Abschnitt „CMS in Supabase“. Umgesetzt in `supabase/cms.sql`, getestet mit `supabase/tests/cms-test.sql` (Testlauf 24).

## Festlegungen

**Vom Projektverantwortlichen festgelegt (laut PDF):**
- Bestellen nur mit Kundenkonto. Rollen: Besucher, Kunde, Admin.
- Mit Adressen, Versand, MwSt. (19 % für alles), Lagerbestand und Produktinfo-Schema.
- Status: neu, versendet, storniert. Kunden sehen ihre Bestellung nur an.
- Wird ein Konto gelöscht, werden auch Profil, Adressen und Bestellungen gelöscht.
- Versand 4,90 € (490 Cent), ab 50,00 € (5000 Cent) Warenwert kostenlos. Menge 1 bis 10 (wie in `CLAUDE.md`).

**Weitere Regeln aus dem Entwurf.** Im PDF standen sie als „Annahmen von mir (bitte prüfen)“. Die Kennzeichnung als Annahme entfällt auf Wunsch des Projektverantwortlichen (06.12.2026). Sie gelten jetzt als feste Regeln:
- Der Lagerbestand sinkt beim Bestellen und steigt beim Stornieren wieder. Besucher können ihn sehen.
- Der Status wechselt nur von neu zu versendet oder von neu zu storniert.
- Die 19 % MwSt. gelten auch für die Versandkosten.
- Produkte werden nicht gelöscht, sondern mit `ist_aktiv` ausgeblendet.
- Jeder Kunde hat höchstens eine gespeicherte Rechnungsadresse, jede Bestellung genau eine Lieferadresse. Die Rechnungsadresse wird nicht je Bestellung festgehalten. Als Land ist nur Deutschland vorgesehen.
- Pro Bestellung kommt jedes Produkt in höchstens einer Position vor.

## Erweiterungen gegenüber dem PDF
Die Produktseiten enthalten Inhalte, für die das PDF keinen Platz hatte. Sie sind hier ergänzt (Entscheidung vom 06.12.2026). Alles andere entspricht dem PDF.

| Erweiterung | Was | Warum |
|---|---|---|
| `produkte.beschreibung` | langer Beschreibungstext der Produktseite | steht auf jeder Produktseite unter „Beschreibung“ |
| `produkte.lieferumfang_anmerkung` | optionaler Satz zum Lieferumfang | Werkzeugkoffer: „Das sind Beispiele für den Inhalt der 45 Teile.“ |
| Tabelle `produkt_daten` | Tabelle „Technische Daten“ der Produktseite (Bezeichnung und Wert je Zeile) | steht auf jeder Produktseite, braucht mehrere Zeilen je Produkt (1. Normalform) |

## Beziehungen

```mermaid
erDiagram
    auth_users ||--o| kundenprofile : "hat 0 oder 1"
    auth_users ||--o| admins : "ist 0 oder 1"
    kundenprofile ||--o| rechnungsadressen : "hat 0 oder 1"
    kundenprofile ||--o{ bestellungen : "gibt auf"
    bestellungen ||--|| lieferadressen : "geht an"
    bestellungen ||--|{ bestellpositionen : "enthaelt"
    produkte ||--o{ bestellpositionen : "kommt vor in"
    produkte ||--o{ produkt_infos : "hat"
    produkte ||--o{ produkt_daten : "hat"
    produkte ||--o{ statistik_ereignisse : "wird erfasst in"

    auth_users {
        uuid id PK "von Supabase verwaltet"
    }
    kundenprofile {
        uuid id PK, FK
        text vorname
        text nachname
        timestamptz erstellt_am
        timestamptz geaendert_am
    }
    admins {
        uuid user_id PK, FK
        timestamptz seit
    }
    rechnungsadressen {
        bigint id PK
        uuid kunde_id UK, FK
        text empfaenger
        text strasse
        text hausnummer
        text plz
        text ort
        char2 land
    }
    bestellungen {
        bigint id PK
        text bestellnummer UK
        uuid kunde_id FK
        text status
        integer versandkosten_cent
        timestamptz bestellt_am
        timestamptz status_geaendert_am
    }
    lieferadressen {
        bigint bestellung_id PK, FK
        text empfaenger
        text strasse
        text hausnummer
        text plz
        text ort
        char2 land
    }
    bestellpositionen {
        bigint bestellung_id PK, FK
        bigint produkt_id PK, FK
        text produktname
        integer einzelpreis_cent
        smallint mwst_prozent
        smallint menge
    }
    produkte {
        bigint id PK
        text slug UK
        text name UK
        text kurzbeschreibung
        text beschreibung "Erweiterung"
        text lieferumfang_anmerkung "Erweiterung, optional"
        integer preis_cent
        integer lagerbestand
        boolean ist_aktiv
        timestamptz erstellt_am
        timestamptz geaendert_am
    }
    produkt_infos {
        bigint id PK
        bigint produkt_id FK
        text art
        smallint position
        text inhalt
    }
    produkt_daten {
        bigint id PK "Erweiterung"
        bigint produkt_id FK
        smallint position
        text bezeichnung
        text wert
    }
    statistik_ereignisse {
        bigint id PK "Statistik, geplant"
        uuid ereignis_id UK
        uuid sitzung_id
        integer folge
        text typ
        timestamptz erfasst_am
        text seitenpfad "optional"
        text produkt_slug FK "optional"
        smallint menge "optional"
        smallint artikel_anzahl "optional"
        integer wert_cent "optional"
        integer wert_angezeigt_cent "optional"
        uuid bestell_id UK "optional"
        text_array bestell_slugs "optional"
        smallint_array bestell_mengen "optional"
    }
    kontaktanfragen {
        bigint id PK "Chat"
        text name
        text email "nur @example.com"
        text anliegen
        text nachricht
        text status
        timestamptz erstellt_am
        timestamptz erledigt_am "optional"
    }
    chat_protokoll {
        bigint id PK "Chat"
        timestamptz erfasst_am
        text ergebnis
        text fehlerart "optional"
        integer eingabe_tokens
        integer ausgabe_tokens
        boolean formular_angeboten
    }
```

`kontaktanfragen` und `chat_protokoll` stehen bewusst für sich: Sie sind mit keinem Konto, keiner Bestellung und keinem Produkt verknüpft (keine Fremdschlüssel).

Lesehilfe: `||` = genau eins, `o|` = null oder eins, `o{` = null bis viele, `|{` = eins bis viele. Die Tabelle `auth_users` heißt in Supabase `auth.users` und wird von Supabase verwaltet (Mermaid erlaubt keinen Punkt im Namen). `char2` steht für `char(2)`. `text_array` und `smallint_array` stehen für `text[]` und `smallint[]`. Zwischen Bestellungen und Produkten besteht eine n-zu-n-Beziehung. `bestellpositionen` löst sie auf.

`statistik_ereignisse` hat bewusst **keine** Verbindung zu `auth_users`, `kundenprofile` oder `bestellungen`. Die Statistik ist nicht mit Konten verknüpft. `bestell_id` ist eine zufällige Demo-Kennung und kein Verweis auf `bestellungen`. Der Fremdschlüssel `produkt_slug` verweist auf `produkte.slug`. Die Slugs in `bestell_slugs` prüft ein Trigger, weil ein Array keinen Fremdschlüssel haben kann.

## Tabellen
PK = Primärschlüssel (eindeutige Kennung einer Zeile). FK = Fremdschlüssel (Verweis auf eine andere Tabelle). UNIQUE = Wert darf nur einmal vorkommen. Alle Spalten sind Pflicht, außer sie sind als „optional“ markiert. `_cent` = ganze Cent. `timestamptz` = Zeitpunkt mit Zeitzone. Spalten und Tabellen mit **Erweiterung** stehen nicht im PDF.

### produkte

| Spalte | Datentyp | Regel | Beispiel |
|---|---|---|---|
| id | bigint | PK, automatisch | 1 |
| slug | text | UNIQUE; Kleinbuchstaben, Ziffern, Bindestriche; wie `data-produkt-id`; nach dem Anlegen über die API nicht mehr änderbar (auch nicht vom Admin) | akkuschrauber-w24-compact-18v |
| name | text | UNIQUE, nicht leer | Akkuschrauber W24 Compact 18V |
| kurzbeschreibung | text | nicht leer, ein Satz | Handlicher Akkuschrauber zum Bohren und Schrauben. |
| beschreibung | text | **Erweiterung.** nicht leer, langer Text der Produktseite | Der W24 Compact 18V ist ein kompakter Akkuschrauber … |
| lieferumfang_anmerkung | text | **Erweiterung.** optional, nicht leer wenn gesetzt | Das sind Beispiele für den Inhalt der 45 Teile. |
| preis_cent | integer | > 0, inkl. MwSt. | 7990 |
| lagerbestand | integer | ≥ 0, Standard 0 | 24 (Testwert) |
| ist_aktiv | boolean | Standard true; **ab CMS Standard false** (neue Produkte starten als Entwurf). `true` = veröffentlicht, `false` = Entwurf oder zurückgezogen. Beim Wechsel auf `true` prüft die Datenbank die Pflichtangaben (siehe „CMS in Supabase“) | true |
| bild_datei | text | **Erweiterung CMS.** optional; FK → bilder.datei; Pflicht zum Veröffentlichen | akkuschrauber-w24-compact-18v.webp |
| erstellt_am | timestamptz | Standard now() | 2026-12-01 10:00:00+01 |
| geaendert_am | timestamptz | bei jeder Änderung neu | 2026-12-01 10:00:00+01 |

Startpreise: Akkuschrauber 7990, Werkzeugkoffer 4990, Schrauben und Dübel-Set 1490.

### produkt_infos
Eine Zeile je Listenpunkt für „Das ist dabei“ (`lieferumfang`), „Dafür eignet es sich“ (`einsatz`) und „Gut zu wissen“ (`hinweis`).

| Spalte | Datentyp | Regel | Beispiel |
|---|---|---|---|
| id | bigint | PK, automatisch | 10 |
| produkt_id | bigint | FK → produkte.id, wird mit dem Produkt gelöscht | 1 |
| art | text | nur `lieferumfang`, `einsatz`, `hinweis` | einsatz |
| position | smallint | ≥ 1; UNIQUE zusammen mit produkt_id und art | 1 |
| inhalt | text | nicht leer | Ein Regal an der Wand montieren |

### produkt_daten (Erweiterung)
Eine Zeile je Zeile der Tabelle „Technische Daten“ auf der Produktseite. Alle Angaben sind fiktiv.

| Spalte | Datentyp | Regel | Beispiel |
|---|---|---|---|
| id | bigint | PK, automatisch | 1 |
| produkt_id | bigint | FK → produkte.id, wird mit dem Produkt gelöscht | 1 |
| position | smallint | ≥ 1; UNIQUE zusammen mit produkt_id | 1 |
| bezeichnung | text | nicht leer; UNIQUE zusammen mit produkt_id | Marke |
| wert | text | nicht leer (Text, weil Werte wie „18 V“ oder „45“ vorkommen) | W24 |

### kundenprofile
E-Mail und Anmeldung verwaltet Supabase in `auth.users`. Deine Tabellen enthalten kein Passwort.

| Spalte | Datentyp | Regel | Beispiel |
|---|---|---|---|
| id | uuid | PK und FK → auth.users.id, Löschen wird weitergegeben | 00000000-0000-4000-8000-000000000001 |
| vorname | text | nicht leer und nicht nur Leerraum (Leerzeichen, Tabulator, Zeilenumbruch), höchstens 100 Zeichen | Mara |
| nachname | text | nicht leer und nicht nur Leerraum, höchstens 100 Zeichen | Muster |
| erstellt_am | timestamptz | Standard now() | 2026-12-02 09:15:00+01 |
| geaendert_am | timestamptz | bei jeder Änderung neu | 2026-12-02 09:15:00+01 |

### admins
Eigene Tabelle, damit sich niemand beim Bearbeiten des eigenen Profils selbst zum Admin machen kann.

| Spalte | Datentyp | Regel | Beispiel |
|---|---|---|---|
| user_id | uuid | PK und FK → auth.users.id, Löschen wird weitergegeben | 00000000-0000-4000-8000-000000000099 |
| seit | timestamptz | Standard now() | 2026-12-01 08:00:00+01 |

### rechnungsadressen
Die im Kundenkonto gespeicherte Rechnungsadresse. Ändert der Kunde sie, gilt die neue auch für alte Bestellungen.

| Spalte | Datentyp | Regel | Beispiel |
|---|---|---|---|
| id | bigint | PK, automatisch | 1 |
| kunde_id | uuid | UNIQUE; FK → kundenprofile.id, Löschen wird weitergegeben | …0001 |
| empfaenger | text | nicht leer | Mara Muster |
| strasse | text | nicht leer | Beispielweg |
| hausnummer | text | nicht leer (Text wegen „12a“) | 12a |
| plz | text | genau 5 Ziffern (Text wegen führender 0) | 00000 |
| ort | text | nicht leer | Testhausen |
| land | char(2) | Standard und einzig erlaubt: DE | DE |

### bestellungen

| Spalte | Datentyp | Regel | Beispiel |
|---|---|---|---|
| id | bigint | PK, automatisch, beginnt bei 1001 | 1001 |
| bestellnummer | text | UNIQUE, automatisch erzeugt: `W24-` + id mit 6 Ziffern | W24-001001 |
| kunde_id | uuid | FK → kundenprofile.id, Löschen wird weitergegeben | …0001 |
| status | text | nur `neu`, `versendet`, `storniert`; Standard neu | neu |
| versandkosten_cent | integer | nur 0 oder 490, setzt die Datenbank | 490 |
| bestellt_am | timestamptz | Standard now() | 2026-12-03 18:30:00+01 |
| status_geaendert_am | timestamptz | bei jedem Statuswechsel neu | 2026-12-03 18:30:00+01 |

### lieferadressen
Die Lieferadresse einer Bestellung, genau eine je Bestellung. Der Kunde gibt sie bei jeder Bestellung an.

| Spalte | Datentyp | Regel | Beispiel |
|---|---|---|---|
| bestellung_id | bigint | PK und FK → bestellungen.id, Löschen wird weitergegeben | 1001 |
| empfaenger | text | nicht leer | Mara Muster |
| strasse | text | nicht leer | Beispielweg |
| hausnummer | text | nicht leer | 12a |
| plz | text | genau 5 Ziffern | 00000 |
| ort | text | nicht leer | Testhausen |
| land | char(2) | nur DE | DE |

### bestellpositionen

| Spalte | Datentyp | Regel | Beispiel |
|---|---|---|---|
| bestellung_id | bigint | PK-Teil, FK → bestellungen.id, Löschen wird weitergegeben | 1001 |
| produkt_id | bigint | PK-Teil, FK → produkte.id, Produktlöschung gesperrt | 3 |
| produktname | text | Kopie beim Bestellen | Schrauben und Dübel-Set Universal W24, 150-teilig |
| einzelpreis_cent | integer | > 0, Kopie beim Bestellen, inkl. MwSt. | 1490 |
| mwst_prozent | smallint | Standard 19, nur 19 | 19 |
| menge | smallint | 1 bis 10 | 2 |

### statistik_ereignisse (Erweiterung Statistik, geplant)
Eine Zeile je Statistikereignis. Erfasst wird nur nach Einwilligung, nur auf Startseite, Produktseiten und Warenkorb, nie für Admins. Es gibt keine Namen, keine E-Mail, keine IP-Adresse, keine Benutzer-ID, kein Token und keinen Freitext. Alle Werte sind Kennungen, feste Pfade, Zahlen oder Produkt-Slugs.

| Spalte | Datentyp | Pflicht | Regel | Beispiel |
|---|---|---|---|---|
| id | bigint | ja | PK, automatisch (`generated always as identity`); Eingangsreihenfolge, zweites Sortierkriterium im Trichter | 1 |
| ereignis_id | uuid | ja | UNIQUE; zufällig im Browser erzeugt, bei einem Wiederholungsversuch gleich | 00000000-0000-4000-8000-000000000601 |
| sitzung_id | uuid | ja | Format UUID Version 4; zufällige Statistik-Sitzung, neu nach 30 Minuten ohne Ereignis; nicht mit Konto oder Anmeldung verknüpft | 00000000-0000-4000-8000-000000000501 |
| folge | integer | ja | 1 bis 100000; Reihenfolge innerhalb der Sitzung, vom Browser beim Senden vergeben | 1 |
| typ | text | ja | nur `page_view`, `view_item`, `add_to_cart`, `remove_from_cart`, `view_cart`, `purchase` | page_view |
| erfasst_am | timestamptz | ja | setzt nur der Server (`now()`), kein Schreibrecht für API-Rollen | 2026-12-06 10:00:00+01 |
| seitenpfad | text | je Typ | nur `/index.html`, `/warenkorb.html` oder `/produkte/<slug>.html`; bei einem Produktpfad muss ein aktives Produkt mit diesem slug existieren; keine Abfrageparameter, keine Sprungmarken | /index.html |
| produkt_slug | text | je Typ | FK → produkte.slug (Produkte werden nie gelöscht, der slug nie geändert); slug-Format | schrauben-duebel-set-universal-w24-150-teilig |
| menge | smallint | je Typ | 1 bis 10; hinzugefügte bzw. entfernte Stückzahl | 1 |
| artikel_anzahl | smallint | je Typ | 0 bis 30 (view_cart, vom Browser) bzw. 1 bis 30 (purchase, berechnet der Server) | 2 |
| wert_cent | integer | je Typ | 0 bis 1000000; bei view_cart vom Browser, sonst berechnet der Server (siehe unten) | 1490 |
| wert_angezeigt_cent | integer | je Typ | 0 bis 1000000; nur purchase: der im Browser angezeigte Gesamtbetrag, nur für den Abgleich | 3470 |
| bestell_id | uuid | je Typ | nur purchase; UNIQUE (Teilindex, wo nicht leer); zufällige Demo-Kennung | 00000000-0000-4000-8000-0000000006a1 |
| bestell_slugs | text[] | je Typ | nur purchase; 1 bis 3 Einträge (höchstens drei verschiedene Produkte je Bestellung), alle verschieden, jeder ein vorhandener Produkt-slug (prüft der Trigger) | {schrauben-duebel-set-universal-w24-150-teilig} |
| bestell_mengen | smallint[] | je Typ | nur purchase; genauso lang wie `bestell_slugs`, jeder Wert 1 bis 10, zusammen höchstens 30 Stück (wie im Warenkorb) | {2} |

**Welche Felder je Ereignistyp belegt sind** („leer“ = muss `null` sein). Das prüft ein CHECK-Constraint (`statistik_ereignisse_felder_je_typ`).

| typ | seitenpfad | produkt_slug | menge | artikel_anzahl | wert_cent | wert_angezeigt_cent | bestell_id, bestell_slugs, bestell_mengen |
|---|---|---|---|---|---|---|---|
| page_view | Pflicht | leer | leer | leer | leer | leer | leer |
| view_item | leer | Pflicht, aktives Produkt | leer | leer | Server: Preis | leer | leer |
| add_to_cart | leer | Pflicht, aktives Produkt | Pflicht | leer | Server: Preis × Menge | leer | leer |
| remove_from_cart | leer | Pflicht, vorhandenes Produkt | Pflicht | leer | leer | leer | leer |
| view_cart | leer | leer | leer | Pflicht (Browser) | Pflicht (Browser: angezeigter Gesamtbetrag inkl. Versand, leerer Korb 0) | leer | leer |
| purchase | leer | leer | leer | Server: Summe der Mengen | Server: Warenwert + Versand | Pflicht (Browser) | Pflicht |

**Was der Server selbst setzt (Trigger `privat.statistik_vor_eintrag`, vor jedem Eintrag):**
- `erfasst_am = now()`.
- Bei view_item ist `wert_cent` der aktuelle `produkte.preis_cent`, bei add_to_cart der Preis × Menge.
- Bei purchase wird `artikel_anzahl` = Summe von `bestell_mengen`. `wert_cent` = Warenwert + Versand. Der Warenwert ist die Summe aus `preis_cent × Menge` mit den aktuellen Preisen. Der Versand beträgt 490 Cent unter 5000 Cent Warenwert, sonst 0, nach den Regeln in „Summen werden berechnet, nicht gespeichert“.
- Werte, die der Browser für diese Felder schickt, werden überschrieben. `wert_angezeigt_cent` bleibt nur zum Vergleich erhalten.
- Bestellgrenzen bei purchase: höchstens 3 verschiedene Produkte, je Produkt 1 bis 10 Stück, insgesamt höchstens 30 Stück. Mehr wird abgelehnt.
- Mengenbremsen: höchstens 200 Ereignisse und 5 purchase je `sitzung_id`, insgesamt etwa 1000 Ereignisse pro Stunde. Darüber wird der Eintrag abgelehnt. Die Zählung arbeitet ohne Sperren und ist deshalb nur ungefähr. Bei gleichzeitigen Anfragen kann die Grenze etwas überschritten werden.
- Reihenfolge der Prüfungen beim Eintragen: erst der Trigger, dann die RLS-Regel (`with check`), dann NOT NULL, CHECK und Fremdschlüssel. Ein unbekannter oder leerer Typ scheitert deshalb über die API an der RLS-Regel (Fehler 42501).

**Wie weit man den Statistikwerten trauen kann (drei Stufen):**
1. **Produktpreise:** ermittelt der Server aus `produkte.preis_cent` (aktueller Preis beim Eintragen). Preise vom Browser werden überschrieben.
2. **Beträge und Versandkosten:** rechnet der Server aus den gemeldeten Produkten und Mengen korrekt aus (Wert bei add_to_cart, Bestellwert inkl. Versand und Artikelanzahl bei purchase).
3. **Die Ereignisse selbst:** sind **nicht** überprüft. Jeder mit dem öffentlichen Schlüssel kann gültig aussehende, aber erfundene Ereignisse senden, auch Demo-Bestellungen, die nie stattgefunden haben. Eine mathematisch korrekte Berechnung heißt nicht, dass die gemeldete Demo-Bestellung tatsächlich stattgefunden hat. Es gibt keine Verbindung zur Tabelle `bestellungen`.

Nur vom Browser und nur auf erlaubte Bereiche geprüft sind außerdem Artikelanzahl und Wert bei view_cart, `wert_angezeigt_cent`, `folge` und `sitzung_id`.

**Indizes:** UNIQUE auf `ereignis_id`, UNIQUE auf `bestell_id` (nur wo nicht leer), `(sitzung_id, folge)` für Trichter und Mengenbremse, `(erfasst_am)` für Auswertungsfenster, Stundengrenze und Löschung, `(produkt_slug)` für den Fremdschlüssel.

**Keine Änderung, nur Löschung:** Ein gespeichertes Ereignis kann über die API niemand ändern. Löschen dürfen nur Admins. Automatisch gelöscht wird nach 29 Tagen (siehe „Statistik in Supabase“).

### kontaktanfragen (Erweiterung Chat)
Eine Zeile je Kontaktanfrage aus dem Chatfenster. Das Formular erscheint nur, wenn die KI ein Anliegen für Menschen erkennt (Bestellung, Reklamation oder Defekt, Anmeldung oder Konto, Wunsch nach einem Menschen). Es enthält bewusst keine Telefonnummer, keine Anschrift, keine Bestellnummer und keinen Chatverlauf. Nur erfundene Testdaten, deshalb nur E-Mail-Adressen mit `@example.com`.

| Spalte | Datentyp | Pflicht | Regel | Beispiel |
|---|---|---|---|---|
| id | bigint | ja | PK, automatisch (`generated always as identity`) | 1 |
| name | text | ja | 2 bis 100 Zeichen (ohne Leerzeichen am Rand), keine Zeilenumbrüche | Erika Beispiel |
| email | text | ja | höchstens 254 Zeichen, Format `<name>@example.com` (nur Kleinbuchstaben, Ziffern und `._%+-` vor dem `@`); der Server wandelt in Kleinbuchstaben um | erika.beispiel@example.com |
| anliegen | text | ja | nur `bestellung`, `reklamation`, `konto`, `sonstiges` | reklamation |
| nachricht | text | ja | 10 bis 1000 Zeichen (ohne Leerzeichen am Rand) | Mein Akkuschrauber startet nicht mehr. |
| status | text | ja | nur `neu` oder `erledigt`; beim Anlegen setzt der Server immer `neu` | neu |
| erstellt_am | timestamptz | ja | setzt nur der Server (`now()`) | 2026-12-10 10:00:00+01 |
| erledigt_am | timestamptz | nein | setzt nur der Server: beim Wechsel auf `erledigt` `now()`, beim Wechsel zurück auf `neu` leer; CHECK: gefüllt genau dann, wenn `status = 'erledigt'` | – |

**Was der Server selbst setzt (Trigger `privat.kontakt_vor_eintrag`, vor dem Anlegen):** `erstellt_am = now()`, `status = 'neu'`, `erledigt_am = null`. Er entfernt Leerzeichen am Rand von Name, E-Mail und Nachricht und schreibt die E-Mail klein. **Mengenbremse:** höchstens etwa 20 Kontaktanfragen pro Stunde insgesamt, darüber wird abgelehnt (ungefähr, ohne Sperren, wie bei der Statistik).

**Beim Ändern (Trigger `privat.kontakt_vor_aenderung`):** Ändern darf nur ein Admin und nur `status` (Spaltenrecht). Der Trigger setzt `erledigt_am` passend zum neuen Status.

**Wie weit man den Daten trauen kann:** Jeder mit dem öffentlichen Schlüssel kann auch ohne Chat eine Anfrage anlegen. Geprüft sind nur Form und Länge der Felder. Ob die Anfrage wirklich aus dem Chat kommt, weiß die Datenbank nicht.

**Indizes:** `(erstellt_am)` für Liste, Mengenbremse und Löschung.

### chat_protokoll (Erweiterung Chat)
Eine Zeile je Anfrage, die die Funktion `chat` an Claude stellt (und je Fehler beim Laden des Sortiments). **Keine Inhalte:** keine Fragen, keine Antworten, keine Produkttexte, keine IP-Adresse, keine Benutzerkennung, kein Zeitstempel aus dem Browser. Seit der Erweiterung vom 14.12.2026 (siehe unten) gibt es eine zufällige **Gesprächs-ID** und die **Antwortzeit**. Anfragen, die schon an der Eingangsprüfung scheitern (fremde Herkunft, falscher Schlüssel, ungültige oder zu lange Frage), werden nicht protokolliert: Sie kosten nichts, und so lässt sich das Protokoll damit nicht füllen.

| Spalte | Datentyp | Pflicht | Regel | Beispiel |
|---|---|---|---|---|
| id | bigint | ja | PK, automatisch | 1 |
| erfasst_am | timestamptz | ja | setzt nur der Server (`now()`) | 2026-12-10 10:00:00+01 |
| ergebnis | text | ja | nur `ok` oder `fehler` | ok |
| fehlerart | text | je Ergebnis | bei `ok` leer, bei `fehler` Pflicht: `sortiment`, `zeitlimit`, `anfragelimit`, `schluessel`, `api`, `abgelehnt`, `leer`, `unbekannt` | – |
| eingabe_tokens | integer | ja | 0 bis 100000 (aus `usage.input_tokens`; 0, wenn Claude nicht geantwortet hat) | 2400 |
| ausgabe_tokens | integer | ja | 0 bis 4096 (aus `usage.output_tokens`, Denken eingeschlossen; heute begrenzt `max_tokens` auf 1024) | 120 |
| formular_angeboten | boolean | ja | Standard `false`; `true`, wenn Claude das Werkzeug `kontaktformular_anzeigen` aufgerufen hat | false |
| gespraech_id | uuid | für neue Zeilen | zufällige Kennung eines Gesprächs (siehe Erweiterung); bei Zeilen vor der Erweiterung leer | 3f2b8c1e-7a4d-4e9b-9c21-5d6e7f809a1b |
| antwortzeit_ms | integer | für neue Zeilen | 0 bis 60000; ganze Millisekunden, misst nur der Server; bei Zeilen vor der Erweiterung leer | 1840 |

**Bedeutung der Fehlerarten** (aus der Funktion `chat`):

| fehlerart | Ursache |
|---|---|
| sortiment | Produktdaten aus Supabase nicht ladbar (Claude wurde nicht gefragt) |
| zeitlimit | keine Verbindung zu Anthropic oder Zeitlimit |
| anfragelimit | Anfragelimit bei Anthropic erreicht (429) |
| schluessel | Secret `ANTHROPIC_API_KEY` fehlt oder ist ungültig |
| api | sonstige Fehlerantwort von Anthropic |
| abgelehnt | Claude hat die Antwort abgelehnt (`stop_reason: refusal`) |
| leer | Antwort ohne Text |
| unbekannt | anderer Fehler in der Funktion |

**Was der Server selbst setzt (Trigger `privat.chat_protokoll_vor_eintrag`):** `erfasst_am = now()`. **Mengenbremse:** etwa 1000 Zeilen pro Stunde insgesamt (ungefähr, ohne Sperren).

**Erweiterung Gesprächs-ID und Antwortzeit (freigegeben und in Supabase ausgeführt am 14.12.2026, `chat.sql` und `chat-test.sql` bestanden):**
- **Anlass:** Die Checkliste verlangt im Protokoll je Antwort Gesprächs-ID, Tokens, Kosten, Status und Antwortzeit. Tokens, Status (`ergebnis`, `fehlerart`) und Kosten (berechnet in `chat_kennzahlen`) gibt es schon. Es fehlen Gesprächs-ID und Antwortzeit.
- **Gesprächs-ID:** Das Chatfenster erzeugt sie beim Klick auf „Verstanden, Chat starten“ mit `crypto.randomUUID()` (Version 4). Sie liegt nur im Arbeitsspeicher der Seite, **nicht** im LocalStorage oder SessionStorage. Nach dem Neuladen oder einem Seitenwechsel beginnt ein neues Gespräch mit neuer ID. Sie wird bei jeder Frage im Anfragekörper mitgeschickt (`gespraech_id`). Sie hängt nicht an Konto, Statistik-Sitzung oder IP-Adresse. Die Datenbank kann damit nur Anfragen desselben Gesprächs zusammenzählen.
- **Prüfung in der Funktion:** Fehlt die Gesprächs-ID oder ist sie keine UUID Version 4, lehnt die Funktion die Anfrage an der Eingangsprüfung ab (400). Dann wird wie bisher nichts protokolliert und Claude nicht gefragt.
- **Antwortzeit:** Die Funktion misst die Zeit ab dem Ende der Eingangsprüfung bis die Antwort (oder der Fehler) feststeht, also Sortiment laden plus Anfrage an Claude. Ganze Millisekunden, begrenzt auf 0 bis 60000. Der Browser liefert keine Zeit.
- **Pflicht für neue Zeilen:** Die vorhandenen Zeilen behalten leere Werte (keine nachträglichen Änderungen). Für neue Zeilen verlangt die RLS-Regel für `anon` beide Werte (`gespraech_id is not null and antwortzeit_ms is not null`), ohne Funktionsaufruf.
- **Weiterhin keine Texte:** Fragen und Antworten werden bewusst nicht gespeichert. Deshalb entfällt das Ersetzen von E-Mail-Adressen und Telefonnummern im Protokoll. Das ist eine begründete Abweichung von der Checkliste (datensparsamer).
- **Löschung:** unverändert nach 30 Tagen durch `chat-aufraeumen`.

**Wie weit man den Daten trauen kann:** Die Funktion schreibt als `anon` mit dem öffentlichen Schlüssel (Entscheidung vom 10.12.2026, kein Secret Key). Auch Gesprächs-ID und Antwortzeit lassen sich deshalb von außen erfinden. Deshalb kann auch jemand anderes gültig aussehende, aber erfundene Zeilen anlegen. Prüfregeln und Mengenbremse begrenzen das. Die echten Kosten stehen nur in der Anthropic Console.

**Keine Änderung:** Gespeicherte Zeilen kann über die API niemand ändern oder löschen. Gelöscht wird nur automatisch nach 30 Tagen.

**Indizes:** `(erfasst_am)` für Auswertung, Mengenbremse und Löschung.

## Summen werden berechnet, nicht gespeichert
- **Warenwert** = Summe aus `einzelpreis_cent × menge` aller Positionen.
- **Versand** = 490 Cent, wenn der Warenwert unter 5000 Cent liegt, sonst 0. Maßgeblich ist der **Warenwert ohne Versand**, nicht die Gesamtsumme (wie in Warenkorb und Produktseiten: „ab 50,00 € Warenwert kostenlos“).
- **Gesamtsumme** = Warenwert + Versand (inkl. MwSt.).
- **Darin enthaltene MwSt.** = Gesamtsumme × 19 / 119, kaufmännisch auf ganze Cent gerundet (ab 0,5 Cent aufrunden). Die MwSt. gilt auch für den Versand.
- Netto = Gesamtsumme − enthaltene MwSt.

Beispiel aus dem PDF (Bestellung 1001): 2 × 1490 = 2980 Cent. Unter 5000, also kommen 490 Cent Versand dazu. Gesamt 3470 Cent (34,70 €). Enthaltene MwSt.: 3470 × 19 / 119 = 554,03, gerundet **554 Cent**.

## Normalisierung bis zur 3. Normalform
Normalisieren heißt: Jede Information steht an genau einer Stelle.

| Stufe | Bedeutung in einfachen Worten | So erfüllt das Modell sie |
|---|---|---|
| 1. Normalform | Ein Wert pro Feld, keine Listen in einer Zelle | Lieferumfang, Einsätze und Hinweise sind einzelne Zeilen in `produkt_infos`, technische Daten einzelne Zeilen in `produkt_daten` (Erweiterung), Bestellpositionen sind eigene Zeilen |
| 2. Normalform | Bei zusammengesetztem Schlüssel hängt jede Spalte vom ganzen Schlüssel ab | Menge und Preis gehören zu Bestellung **und** Produkt, Bestelldatum und Status stehen nur in `bestellungen` |
| 3. Normalform | Keine Spalte hängt von einer anderen Nicht-Schlüssel-Spalte ab | Keine Summen, keine MwSt.-Beträge, keine Kundendaten in `bestellungen`, E-Mail nur in `auth.users` |

**Bewusste Kopien, die keine Fehler sind**
- `produktname`, `einzelpreis_cent`, `mwst_prozent` und `lieferadressen` halten fest, was **beim Bestellen** galt. Das ist eine andere Information als der heutige Stand. Die Rechnungsadresse wird dagegen nicht festgehalten.
- `versandkosten_cent` wird gespeichert, damit sich alte Bestellungen bei einer neuen Versandregel nicht ändern.
- `plz` und `ort` stehen zusammen. Eine PLZ kann mehrere Orte haben, deshalb bestimmt sie den Ort nicht eindeutig.

## Rollen-Matrix
L = lesen, A = anlegen, Ä = ändern, X = löschen, – = kein Zugriff. „Eigene“ = nur Zeilen des angemeldeten Kontos. `produkt_daten` (Erweiterung) ist wie `produkt_infos` geregelt.

| Tabelle | Besucher | Kunde | Admin |
|---|---|---|---|
| produkte | L (nur aktive) | L (nur aktive) | L, A, Ä |
| produkt_infos | L (zu aktiven) | L (zu aktiven) | L, A, Ä, X |
| produkt_daten | L (zu aktiven) | L (zu aktiven) | L, A, Ä, X |
| kundenprofile | – | L, A, Ä (eigene) | L, Ä |
| admins | – | – | L (A, X nur im Supabase-Dashboard) |
| rechnungsadressen | – | L, A, Ä (eigene) | L, A, Ä |
| bestellungen | – | L (eigene); A nur über die spätere Bestellfunktion, kein direktes A, Ä, X | L, Ä (nur Status) |
| lieferadressen | – | L (eigene); A nur über die spätere Bestellfunktion, kein direktes A, Ä, X | L |
| bestellpositionen | – | L (eigene); A nur über die spätere Bestellfunktion, kein direktes A, Ä, X | L |
| statistik_ereignisse (Statistik, geplant) | A (nur gültige Ereignisse) | A (nur gültige Ereignisse) | L, X; **kein A** (Admins werden nicht erfasst) |
| kontaktanfragen (Chat) | A (nur gültige Anfragen) | A (das Chatfenster sendet immer als Besucher) | L, Ä (nur `status`); kein X (nur automatische Löschung) |
| chat_protokoll (Chat) | A (die Funktion `chat` schreibt als Besucher) | A (wie Besucher) | L (für die Auswertung); kein Ä, kein X |
| bilder (CMS) | L | L | L; kein A, Ä, X über die API (Pflege nur per SQL durch den Projektverantwortlichen) |
| seitentexte (CMS) | L | L | L, Ä (nur `inhalt`); kein A, X über die API |

Bei `kontaktanfragen` und `chat_protokoll` können Besucher und Kunden ihre eigenen Zeilen nicht lesen. Das Chatfenster sendet ohne Anmeldung (nur Header `apikey`), deshalb kommen alle Zeilen als Rolle `anon` an.

Bei `statistik_ereignisse` hat niemand Ä. Gespeicherte Ereignisse sind über die API unveränderlich. Kunden und Besucher können ihre eigenen Ereignisse nicht lesen, denn die Statistik ist nicht mit Konten verknüpft.

Änderung vom 06.12.2026: Admins werden nicht mehr über die Website oder API angelegt oder gelöscht, sondern nur im Supabase-Dashboard. So kann ein übernommenes Admin-Konto keine weiteren Admins anlegen.

**Wie das in Supabase funktioniert**
- Besucher = Rolle `anon`, Kunde = Rolle `authenticated`, Admin = angemeldet **und** in `admins` eingetragen.
- Die Regeln setzt Row Level Security um (Zugriffsregeln je Zeile). Sie muss für jede Tabelle eingeschaltet sein (neun mit der Erweiterung).
- Die **Bestellfunktion** ist ein kleines Programm in der Datenbank. Der Browser schickt nur Produkt, Menge und Lieferadresse. Preise, Versandkosten und Lagerbestand bestimmt die Datenbank. So kann niemand für 1 Cent bestellen.
- Sie legt Bestellung, Lieferadresse und Positionen in einem Schritt an. Ohne gespeicherte Rechnungsadresse ist keine Bestellung möglich. Reicht der Lagerbestand nicht, wird nichts gespeichert.
- Den ersten Admin trägt man selbst im Supabase-Dashboard ein.
- Konten löscht der Admin im Supabase-Dashboard. Der Lagerbestand wird dabei nicht zurückgebucht.

## Umsetzung in Supabase
Festgelegt am 06.12.2026. Die SQL-Dateien liegen in `supabase/`. Ausgeführt werden sie nur vom Projektverantwortlichen im SQL-Editor von Supabase.

| Datei | Inhalt |
|---|---|
| `supabase/schema.sql` | neun Tabellen, Prüfregeln, Trigger, Rechte (GRANT) und Zugriffsregeln (RLS) |
| `supabase/seed.sql` | die drei Produkte mit Beschreibung, Produktinfos und technischen Daten, ohne Konten und ohne Bestellungen |
| `supabase/tests/rls-test.sql` | prüft Rechte, Zugriffsregeln und Trigger mit Besucher, zwei Testkunden, einem Admin und Testkonten mit ungültigen Namen; nimmt am Ende alle Daten zurück (`rollback`), siehe „IDs und Bestellnummern“ |
| `supabase/statistik.sql` (geplant) | Tabelle `statistik_ereignisse`, Trigger, Hilfs- und Auswertungsfunktionen, Rechte und RLS (siehe „Statistik in Supabase“) |
| `supabase/statistik-loeschjob.sql` (geplant) | stündlicher Cron-Job für die automatische Löschung |
| `supabase/tests/statistik-test.sql` (geplant) | prüft Statistik-Tabelle, Rechte, Kennzahlen, Bestellgrenzen, Mengenbremsen (die Stundenbremse durch vollständiges Auffüllen auf 1000 Ereignisse in der Transaktion) und Löschung; `rollback`. Vorübergehend bis zu etwa 800 zusätzliche Zeilen; die id-Zähler laufen trotz `rollback` weiter (bis zu etwa 1100 ids je Lauf). |
| `supabase/pruefung/statistik-testdaten-entfernen.sql` (geplant) | entfernt gezielt notierte Test-Sitzungen aus Browser-Tests (Vorschau, dann Löschen) |

**Wiederholbar:** Beide Skripte lassen sich mehrfach ausführen. Sie löschen keine Daten (kein `drop table`, `truncate`, `delete`), legen nichts doppelt an und überschreiben keine Änderungen. Ändert sich später eine Tabelle, kommen dafür gezielte `alter table`-Befehle dazu. Die Prüfregeln für Vor- und Nachname werden bei jedem Lauf neu gesetzt (`drop constraint if exists` und `add constraint`). So gilt eine geänderte Regel auch für eine schon bestehende Tabelle. Dabei werden keine Daten gelöscht. Verletzt eine vorhandene Zeile die Regel, bricht das Skript ab und ändert nichts.

**Seed und Produktkennung:**
- Der `slug` ist die feste Kennung eines Produkts. `seed.sql` legt ein Produkt nur an, wenn es seinen slug noch nicht gibt (`on conflict (slug) do nothing`).
- Produktinfos und technische Daten kommen nur für Produkte dazu, die im selben Lauf neu angelegt wurden. Änderungen an Preis, Bestand oder Texten bleiben deshalb erhalten.
- **Andere Konflikte werden nicht still übergangen.** Hat zum Beispiel ein anderes Produkt schon denselben Namen, bricht der Seed mit einer Fehlermeldung ab und fügt nichts ein.
- Über die API darf niemand den slug ändern, auch kein Admin. Es gibt kein Spaltenrecht dafür. So kann der Seed ein umbenanntes Produkt nicht ein zweites Mal anlegen.

**IDs und Bestellnummern können Lücken haben.** Das ist akzeptiert. Die Zähler für neue ids (Sequenzen) werden nicht zurückgesetzt.
- PostgreSQL vergibt ids über Zähler, die ein `rollback` **nicht** zurücknimmt. Ein Lauf von `rls-test.sql` erhöht sie dauerhaft. Die erste echte Bestellung heißt dann zum Beispiel nicht `W24-001001`.
- Jeder weitere Lauf von `seed.sql` verbraucht Produkt-ids, auch wenn nichts eingefügt wird, ebenso ein abgelehnter Einfügeversuch.
- Die Nummern bleiben trotzdem **eindeutig**. Sie sind nur nicht lückenlos.

**Seed und Lagerbestand:** `seed.sql` nutzt den **Anfangsbestand** vor den Beispielbestellungen: Akkuschrauber 25, Werkzeugkoffer 40, Schrauben und Dübel-Set 100. Die Werte 24 / 39 / 97 in der Tabelle „produkte“ unten gelten erst nach den drei Beispielbestellungen.

**Rollen erkennen**
- Besucher = Rolle `anon`, Kunde = Rolle `authenticated`.
- Admin = `authenticated` und in `admins` eingetragen. Das prüft die Funktion `privat.ist_admin()`. Sie läuft mit den Rechten ihres Eigentümers (`security definer`). Für den gelten die Zugriffsregeln nicht. Deshalb ruft die Regel auf `admins` sich nicht endlos selbst auf (keine Rekursion).
- Das Schema `privat` ist über die API nicht erreichbar. Nur `authenticated` darf `privat.ist_admin()` ausführen. Die Regeln für Besucher (`anon`) rufen keine Funktion auf.
- Rechte werden nie aus `user_metadata` abgeleitet. Diese Angaben kann jeder Nutzer selbst ändern.

**Registrierung und Kundenprofil**
- Bei der Registrierung kann die Website `vorname` und `nachname` mitschicken. Ein Trigger auf `auth.users` legt dann das Kundenprofil an. Leerraum am Anfang und Ende (Leerzeichen, Tabulator, Zeilenumbruch) wird entfernt.
- Angenommen werden nur echte Texte. Fehlt ein Name, ist er kein Text (zum Beispiel eine Zahl oder `null`), besteht er nur aus Leerraum oder ist er nach dem Entfernen länger als 100 Zeichen, entsteht **kein Profil** und **kein Fehler**. Das Konto gibt es trotzdem. So bleibt es auch beim Admin, der im Dashboard angelegt wird.
- Ein angemeldeter Nutzer ohne Profil muss es auf der späteren Website vervollständigen können. Dafür darf ein Kunde sein eigenes Profil anlegen („A (eigene)“ in der Rollen-Matrix).
- Die Registrierung ist außerhalb der Übungen ausgeschaltet. Dass nur erfundene Adressen mit `@example.com` verwendet werden, ist eine **organisatorische** Regel und wird technisch nicht geprüft. Die E-Mail-Bestätigung ist für den Kurs ausgeschaltet.

**Vorgesehener Registrierungstest über Supabase Auth (noch nicht durchgeführt)**

Stand 06.12.2026: Die Registrierungsseite `website/registrieren.html` gibt es. Der Projektverantwortliche hat zwei Testkunden mit Namen und `@example.com` über die Website registriert (`tests/funktionstests.md`, Testlauf 8, P3). Ergebnis: Supabase nimmt `@example.com` an, Konto und Kundenprofil entstehen auch bei einer echten Registrierung. Das Admin-Konto wurde im Dashboard ohne Namen angelegt. **Noch offen** sind die Sonderfälle aus der Tabelle unten mit echten Konten (keine Namen, nur Leerzeichen, 101 Zeichen). Sie sind bisher nur durch `rls-test.sql` (als `postgres`) abgedeckt.

`rls-test.sql` legt Konten als `postgres` direkt in `auth.users` an. Bei einer echten Registrierung legt Supabase das Konto aber als Rolle `supabase_auth_admin` an. Ob der Trigger auch dann funktioniert, prüft erst dieser Test:
1. In einer Übungsphase unter Authentication die Registrierung („Allow new users to sign up“) einschalten.
2. Vier Testkonten mit erfundenen Adressen registrieren, über die spätere Website oder die Auth-Schnittstelle (`/auth/v1/signup` der Project URL mit dem Publishable Key, Namen in `data`). Die Testpasswörter sind reine Testwerte und werden nirgends im Projekt gespeichert.

   | Testkonto | Mitgeschickte Daten | Erwartet |
   |---|---|---|
   | reg-test-1@example.com | vorname „Erika“, nachname „Test“ | Konto und Profil |
   | reg-test-2@example.com | keine Namen | Konto, kein Profil, kein Fehler |
   | reg-test-3@example.com | vorname nur Leerzeichen, nachname „Test“ | Konto, kein Profil, kein Fehler |
   | reg-test-4@example.com | vorname mit 101 Zeichen, nachname „Test“ | Konto, kein Profil, kein Fehler |

3. Dazu ein Konto über „Add user“ im Dashboard anlegen (ohne Namen). Erwartet: Konto, kein Profil.
4. Im Table Editor `kundenprofile` prüfen: Es gibt genau ein neues Profil (Erika Test).
5. Meldet die Registrierung „Database error saving new user“, ist der Trigger die Ursache. Dann nichts weiter ändern, sondern die Meldung aus Logs → Auth festhalten und klären.
6. Alle Testkonten im Dashboard löschen. Das Profil wird mitgelöscht. Danach die Registrierung wieder ausschalten.

Annahme, die zu prüfen ist: Supabase lässt Adressen mit `example.com` bei der Registrierung zu. Wenn nicht, wird vor dem Test eine andere erfundene Lösung abgestimmt.

**Automatik in der Datenbank (Trigger)**
- `geaendert_am` wird bei jeder Änderung an `produkte` und `kundenprofile` neu gesetzt.
- `bestellnummer` wird beim Anlegen einer Bestellung aus der id gebildet (`W24-001001`).
- Statuswechsel: Erlaubt sind nur neu → versendet und neu → storniert. `status_geaendert_am` wird dabei gesetzt. Beim Wechsel zu storniert kommt der Lagerbestand jeder Position zurück.

**Rechte (GRANT).** Zuerst werden allen Rollen (`public`, `anon`, `authenticated`) alle Rechte an den neun Tabellen entzogen. Danach werden sie gezielt vergeben, wo möglich nur für bestimmte Spalten. Die RLS-Regeln grenzen dann die Zeilen ein.
- Schema `public`: `anon` und `authenticated` erhalten ausdrücklich `usage`. Ohne dieses Recht wäre keine Tabelle erreichbar.
- Schema `privat`: nur `authenticated` erhält `usage`.
- `service_role` (Secret Key) erhält **keine** Rechte. Weil die automatischen API-Rechte ausgeschaltet sind, kann der Secret Key die neun Tabellen damit nicht nutzen. Das ist gewollt, denn das Projekt nutzt ihn nicht. Braucht später eine Server-Funktion den Secret Key, wird das eigens geplant und freigegeben.

| Tabelle | anon | authenticated (Kunde und Admin) |
|---|---|---|
| produkte | lesen | lesen; anlegen: slug, name, kurzbeschreibung, beschreibung, lieferumfang_anmerkung, preis_cent, lagerbestand, ist_aktiv; ändern: dieselben Spalten **ohne slug**; kein Löschen |
| produkt_infos | lesen | lesen; anlegen (produkt_id, art, position, inhalt); ändern (art, position, inhalt); löschen |
| produkt_daten | lesen | lesen; anlegen (produkt_id, position, bezeichnung, wert); ändern (position, bezeichnung, wert); löschen |
| kundenprofile | – | lesen; anlegen (id, vorname, nachname); ändern (vorname, nachname) |
| admins | – | lesen |
| rechnungsadressen | – | lesen; anlegen (kunde_id und Adressfelder); ändern (nur Adressfelder) |
| bestellungen | – | lesen; ändern nur `status` |
| lieferadressen, bestellpositionen | – | lesen |

Ob ein Kunde oder ein Admin etwas tun darf, entscheidet die RLS-Regel. Beispiel: Für `preis_cent` gibt es ein Änderungsrecht, die Regel lässt aber nur Admins durch. Ein Kunde ändert damit 0 Zeilen.

**Bestellfunktion: jetzt und später**
- **Jetzt umgesetzt:** Prüfregeln (Bestand ≥ 0, Menge 1–10), Bestellnummer, Statuswechsel mit Rückbuchung. Bestellungen kann niemand über die API anlegen.
- **Keine Bestellungen direkt per SQL anlegen.** Die Rückbuchung beim Storno geht davon aus, dass der Bestand beim Bestellen abgebucht wurde. Eine direkt eingefügte Bestellung bucht nichts ab, ein späteres Storno würde den Bestand also zu hoch setzen. Ausnahme ist `rls-test.sql`: Es bucht den Bestand für seine Testbestellungen selbst ab und nimmt am Ende alles zurück.
- Die Rückbuchung geschieht **genau einmal**. `storniert` ist ein Endzustand. Eine erneute Stornierung bucht nichts, und jeder Wechsel weg von `storniert` wird abgelehnt.
- **Später (eigene Freigabe):** Bestellfunktion `bestellung_aufgeben` in der Datenbank. Sie prüft Profil und Rechnungsadresse, holt Preise und Namen aus `produkte`, bucht den Bestand in einem Schritt ab (nur wenn genug da ist), berechnet den Versand und legt Bestellung, Lieferadresse und Positionen zusammen an. Dazu kommen eine Ansicht für die Summen (mit `security_invoker`, damit die Zugriffsregeln gelten) und das Bestellen auf der Website. (Login- und Kontoseiten gibt es seit dem 06.12.2026. Sie berechnen die Summen vorerst selbst im Browser, nach den Regeln in „Summen werden berechnet, nicht gespeichert“.)

## Statistik in Supabase (Erweiterung, geplant)
Stand 06.12.2026, freigegeben im Implementierungsplan. Die SQL-Dateien folgen nach eigener Freigabe. Ausgeführt werden sie nur vom Projektverantwortlichen. `schema.sql`, `seed.sql` und `rls-test.sql` bleiben unverändert. `statistik.sql` setzt `schema.sql` voraus und ist ebenso wiederholbar (`if not exists`, `create or replace`, `drop policy if exists`, kein `drop table`, kein `truncate`, kein `delete`).

**Rechte (GRANT) für `statistik_ereignisse`.** Zuerst entzieht das Skript `public`, `anon` und `authenticated` alle Rechte. Danach vergibt es gezielt:

| Rolle | Rechte |
|---|---|
| anon | anlegen: ereignis_id, sitzung_id, folge, typ, seitenpfad, produkt_slug, menge, artikel_anzahl, wert_cent, wert_angezeigt_cent, bestell_id, bestell_slugs, bestell_mengen |
| authenticated (Kunde und Admin) | anlegen: dieselben Spalten; lesen; löschen |
| service_role | keine |

Niemand darf `id` und `erfasst_am` setzen. Kein Update-Recht. Das Schema `privat` bleibt für `anon` gesperrt. Die bestehenden Rechte der neun Tabellen ändern sich nicht.

**Zugriffsregeln (RLS)**

| Regel | für | Aktion | Bedingung |
|---|---|---|---|
| statistik_ereignisse_anlegen_besucher | anon | insert | `with check (typ in (<die 6 Typen>))`: ruft keine Funktion auf (Regel für anon). Die Typprüfung wiederholt bewusst die CHECK-Regel, damit es keine Regel `with check (true)` gibt (mögliche Warnung im Security Advisor). Die eigentliche Prüfung übernehmen CHECK-Constraints und der Trigger. |
| statistik_ereignisse_anlegen_angemeldet | authenticated | insert | `with check (typ in (<die 6 Typen>) and not (select privat.ist_admin()))`: Kunden ja, Admins nein |
| statistik_ereignisse_lesen_admin | authenticated | select | `using ((select privat.ist_admin()))` |
| statistik_ereignisse_loeschen_admin | authenticated | delete | `using ((select privat.ist_admin()))` |

**So erkennt die Datenbank Kunden und Admins.** Ein angemeldeter Kunde sendet seine Ereignisse mit seiner Anmeldung. Das Token steht nur im HTTP-Header `Authorization`, nie in den Daten. So kann die RLS-Regel mit `privat.ist_admin()` Admins ablehnen. Gespeichert wird weder das Token noch die Benutzer-ID. Besucher ohne Anmeldung senden als `anon`.

**Funktionen**

| Funktion | Art | Wer darf ausführen | Zweck |
|---|---|---|---|
| privat.statistik_vor_eintrag() | Trigger, `security definer`, `search_path = ''` | niemand direkt (Trigger brauchen kein Ausführrecht) | setzt Zeit und Serverwerte, prüft Produkte, Arrays und Mengenbremsen |
| privat.statistik_versand_cent(warenwert) | `immutable`, `search_path = ''` | niemand über die API | 490 unter 5000 Cent Warenwert, sonst 0 (dieselbe Regel wie in `app.js`, nur gemeinsam ändern) |
| privat.statistik_aufraeumen() | `search_path = ''` | niemand über die API, nur Cron (postgres) | löscht Ereignisse älter als 29 Tage, gibt die Anzahl zurück |
| public.statistik_kennzahlen(p_bis) | `security invoker`, `search_path = ''` | nur `authenticated`; prüft zuerst `privat.ist_admin()`, sonst Fehler 42501 | die 8 Kennzahlen mit Grundzahlen |
| public.statistik_trichter(p_bis) | wie oben | wie oben | sequenzieller Trichter mit 4 Stufen |
| public.statistik_ereignisse_uebersicht(p_bis) | wie oben | wie oben | Gegenüberstellung je Ereignistyp |
| public.statistik_produkte(p_bis) | wie oben | wie oben | Auswertung je Produkt |

Für alle Funktionen gilt erst `revoke execute … from public, anon, authenticated`, dann gezielt `grant`. In Supabase darf sonst jede Rolle neue Funktionen ausführen. Die Auswertungsfunktionen sind die ersten Funktionen im Schema `public`. `p_bis` hat den Standard `now()`. Das Fenster ist `(p_bis − 29 Tage, p_bis]`. Tests nutzen einen festen Zeitpunkt im Jahr 2099, damit vorhandene echte Daten das Ergebnis nicht beeinflussen.

**Kennzahlen (Fenster: 29 Tage)**

| Kennzahl | Berechnung |
|---|---|
| Sitzungen | Anzahl verschiedener `sitzung_id` |
| Seitenaufrufe | Anzahl `page_view` (nur Startseite, Produktseiten, Warenkorb) |
| Produktansichten | Anzahl `view_item` |
| Warenkorbquote | Sitzungen mit ≥ 1 `add_to_cart` ÷ Sitzungen |
| Bestellquote | Sitzungen mit ≥ 1 `purchase` ÷ Sitzungen |
| Warenkorbabbruchquote | Sitzungen mit `add_to_cart` ohne `purchase` ÷ Sitzungen mit `add_to_cart` |
| Demo-Bestellungen | Anzahl verschiedener `bestell_id` |
| Demo-Umsatz | Summe `wert_cent` der `purchase`-Ereignisse (brutto inkl. Versand, vom Server berechnet) |

- Quoten zählen jede Sitzung nur einmal.
- Ist der Nenner 0, ist die Quote `null` (keine Division durch 0).
- Zusätzlich gibt die Funktion die Grundzahlen zurück, außerdem die Anzahl der Demo-Bestellungen, bei denen `wert_angezeigt_cent` von `wert_cent` abweicht.
- Eine Bestellung ohne `add_to_cart` in derselben Sitzung (Warenkorb von vorher) zählt bei der Bestellquote, nicht bei der Abbruchquote.

**Sequenzieller Trichter:** je Sitzung, sortiert nach `(folge, id)`.
1. Besuch: mindestens ein Ereignis.
2. In den Warenkorb: ein `add_to_cart`.
3. Warenkorb angesehen: ein `view_cart` nach dem ersten `add_to_cart`.
4. Demo-Bestellung: ein `purchase` nach diesem `view_cart`.

Je Stufe gibt die Funktion die Sitzungen, den Anteil an Stufe 1 und den Anteil an der Vorstufe zurück (`null` bei 0). Davon getrennt zählt die **Gegenüberstellung** je Typ Ereignisse und Sitzungen ohne Reihenfolge.

**Produktauswertung:** je Produkt aus `produkte` (fehlende Werte als 0):
- Ansichten (`view_item`) und Sitzungen mit Ansicht,
- Warenkorbzugänge (Anzahl `add_to_cart`) und hinzugefügte Stück (Summe `menge`),
- bestellte Stück (Summe aus `bestell_mengen` je slug).

**Automatische Löschung**
- Der Cron-Job `statistik-aufraeumen` (Erweiterung `pg_cron`, im Dashboard unter Integrations → Cron einzuschalten) läuft stündlich. Er ruft `privat.statistik_aufraeumen()` auf und löscht ausschließlich seine eigenen Ausführungsprotokolle (`cron.job_run_details` dieses Jobs), die älter als 7 Tage sind. Protokolle anderer Cron-Jobs bleiben unberührt.
- Im laufenden Betrieb sind Ereignisse spätestens etwa eine Stunde nach Ablauf von 29 Tagen gelöscht.
- **Keine Garantie:** Ein pausiertes Supabase-Projekt (kostenloser Tarif, nach einer Woche ohne Nutzung) führt keine Jobs aus. Gelöscht wird dann beim ersten Lauf nach dem Fortsetzen. Die Auswertung zeigt unabhängig davon nur 29 Tage.
- Ob Cron im kostenlosen Tarif verfügbar ist, prüft der Projektverantwortliche. Sonst wird eine Alternative gesondert abgestimmt.

## Chat-Assistent in Supabase (Erweiterung)
Stand 10.12.2026. Die SQL-Dateien folgen nach eigener Freigabe: `supabase/chat.sql` (Tabellen, Trigger, Rechte, RLS, Auswertung, mit Selbstprüfung), `supabase/chat-loeschjob.sql` (Cron) und `supabase/tests/chat-test.sql` (endet mit `rollback`). Ausgeführt werden sie nur vom Projektverantwortlichen. `chat.sql` setzt `schema.sql` voraus (`privat.ist_admin()`) und ist wiederholbar (`if not exists`, `create or replace`, `drop policy if exists`, kein `drop table`, kein `truncate`; `delete` nur in der Löschfunktion für den Cron-Job). Die bestehenden Tabellen, Rechte und Regeln ändern sich nicht.

**Rechte (GRANT).** Zuerst entzieht das Skript `public`, `anon` und `authenticated` alle Rechte an beiden Tabellen. Danach vergibt es gezielt:

| Rolle | kontaktanfragen | chat_protokoll |
|---|---|---|
| anon | anlegen: name, email, anliegen, nachricht | anlegen: ergebnis, fehlerart, eingabe_tokens, ausgabe_tokens, formular_angeboten, gespraech_id, antwortzeit_ms (die letzten zwei ab der Erweiterung vom 14.12.2026) |
| authenticated (Kunde und Admin) | lesen; ändern: nur status | lesen |
| service_role | keine | keine |

Niemand darf `id`, `status` (beim Anlegen), `erstellt_am`, `erledigt_am` oder `erfasst_am` setzen. Kein Löschrecht für API-Rollen. Kunden haben zwar das Tabellenrecht zum Lesen, die RLS-Regeln lassen aber nur Admins Zeilen sehen.

**Zugriffsregeln (RLS)**

| Regel | für | Aktion | Bedingung |
|---|---|---|---|
| kontaktanfragen_anlegen_besucher | anon | insert | `with check (anliegen in (<die 4 Werte>))`: ruft keine Funktion auf (Regel für anon), kein `with check (true)` |
| kontaktanfragen_lesen_admin | authenticated | select | `using ((select privat.ist_admin()))` |
| kontaktanfragen_aendern_admin | authenticated | update | `using` und `with check` `((select privat.ist_admin()))` |
| chat_protokoll_anlegen_besucher | anon | insert | `with check (ergebnis in ('ok', 'fehler'))`, ab der Erweiterung zusätzlich `and gespraech_id is not null and antwortzeit_ms is not null`: keine Funktion, kein `true` |
| chat_protokoll_lesen_admin | authenticated | select | `using ((select privat.ist_admin()))` |

**Funktionen**

| Funktion | Art | Wer darf ausführen | Zweck |
|---|---|---|---|
| privat.kontakt_vor_eintrag() | Trigger, `security definer`, `search_path = ''` | niemand direkt | setzt Zeit und Status, säubert Felder, Mengenbremse |
| privat.kontakt_vor_aenderung() | Trigger, `search_path = ''` | niemand direkt | setzt `erledigt_am` passend zum Status |
| privat.chat_protokoll_vor_eintrag() | Trigger, `security definer`, `search_path = ''` | niemand direkt | setzt Zeit, Mengenbremse |
| privat.chat_aufraeumen() | `search_path = ''` | niemand über die API, nur Cron (postgres) | löscht in beiden Tabellen Zeilen älter als 30 Tage, gibt die Anzahlen zurück |
| public.chat_kennzahlen(p_bis) | `security invoker`, `search_path = ''` | nur `authenticated`; prüft zuerst `privat.ist_admin()`, sonst Fehler 42501 | die Kennzahlen unten; **einzige Stelle mit den Preisen** (Konstanten in der Funktion): Eingabe 0,10 $ und Ausgabe 0,50 $ je 1 Mio. Tokens (Claude Haiku 5.5, Stand 03.11.2026, gilt für Anfragen bis 100.000 Tokens). Ändert sich Modell oder Preis, wird nur diese Funktion angepasst |
| public.chat_fehler(p_bis) | wie oben | wie oben | Anzahl je Fehlerart |

Für alle Funktionen gilt erst `revoke execute … from public, anon, authenticated`, dann gezielt `grant`. `p_bis` hat den Standard `now()`, das Fenster ist `(p_bis − 30 Tage, p_bis]`. Tests nutzen einen festen Zeitpunkt im Jahr 2099.

**Kennzahlen (Fenster: 30 Tage)**

| Kennzahl | Berechnung |
|---|---|
| Anfragen | Anzahl Zeilen in `chat_protokoll` |
| Erfolgreich | Anzahl mit `ergebnis = 'ok'` |
| Fehler | Anzahl mit `ergebnis = 'fehler'` |
| Fehlerquote | Fehler ÷ Anfragen (`null` bei 0 Anfragen) |
| Eingabe-Tokens | Summe `eingabe_tokens` |
| Ausgabe-Tokens | Summe `ausgabe_tokens` |
| Geschätzte Kosten | (Summe Eingabe × 0,10 + Summe Ausgabe × 0,50) ÷ 1.000.000, in US-Dollar, auf 6 Nachkommastellen gerundet |
| Formular angeboten | Anzahl mit `formular_angeboten = true` |
| Gespräche (neu ab Erweiterung) | Anzahl verschiedener `gespraech_id` (leere nicht gezählt) |
| Mittlere Antwortzeit (neu ab Erweiterung) | Durchschnitt `antwortzeit_ms` der Zeilen mit Wert, auf ganze ms gerundet (`null`, wenn keine) |
| Längste Antwortzeit (neu ab Erweiterung) | Maximum `antwortzeit_ms` (`null`, wenn keine) |
| Kontaktanfragen neu | Anzahl in `kontaktanfragen` mit `status = 'neu'` |
| Kontaktanfragen erledigt | Anzahl in `kontaktanfragen` mit `status = 'erledigt'` |

- **Erweiterung:** Weil `chat_kennzahlen` neue Spalten zurückgibt, muss `chat.sql` die Funktion einmal mit `drop function if exists public.chat_kennzahlen(timestamptz)` entfernen und neu anlegen (PostgreSQL erlaubt mit `create or replace` keine geänderte Rückgabe). Danach werden die Ausführrechte neu vergeben. Daten gehen dabei nicht verloren.
- Die Kosten sind eine **Schätzung**: Sie gehen von den Preisen in `chat_kennzahlen` aus und zählen nur protokollierte Zeilen. Prompt-Caching nutzt die Funktion nicht. Maßgeblich ist die Abrechnung in der Anthropic Console.
- Die Admin-Seite zeigt nur, was die Funktionen liefern, und rechnet nichts nach. Die Liste der Kontaktanfragen liest sie direkt aus `kontaktanfragen` (neueste zuerst).

**Automatische Löschung**
- Cron-Job `chat-aufraeumen`, stündlich (Minute 47, versetzt zur Statistik in Minute 17). Er ruft `privat.chat_aufraeumen()` auf und löscht nur seine eigenen Ausführungsprotokolle, die älter als 7 Tage sind.
- Im laufenden Betrieb sind Zeilen spätestens etwa eine Stunde nach Ablauf von 30 Tagen gelöscht. **Keine Garantie:** Ein pausiertes Projekt führt keine Jobs aus, gelöscht wird dann beim ersten Lauf danach.
- Testdaten aus Browser-Tests werden danach gezielt gelöscht, nach dem Muster von `supabase/pruefung/statistik-testdaten-entfernen.sql` (erst Vorschau, dann Löschen nur notierter IDs, ausgeführt nur vom Projektverantwortlichen).

## Beispieldaten
Alle Daten sind **erfunden** (E-Mails mit `example.com`, Orte und Adressen ausgedacht, PLZ 00000/00001 gibt es nicht). Die Produktdaten sind wörtlich aus den Produktseiten in `website/produkte/` übernommen und stimmen mit der Startseite überein.

### produkte

| id | slug | name | kurzbeschreibung | preis_cent | lagerbestand | ist_aktiv |
|---|---|---|---|---|---|---|
| 1 | akkuschrauber-w24-compact-18v | Akkuschrauber W24 Compact 18V | Handlicher Akkuschrauber zum Bohren und Schrauben. | 7990 | 24 | true |
| 2 | werkzeugkoffer-w24-basic-45-teilig | Werkzeugkoffer W24 Basic, 45-teilig | Grundausstattung an Handwerkzeug im Koffer. | 4990 | 39 | true |
| 3 | schrauben-duebel-set-universal-w24-150-teilig | Schrauben und Dübel-Set Universal W24, 150-teilig | Sortiment aus Schrauben und Dübeln für typische Befestigungen. | 1490 | 97 | true |

`erstellt_am` und `geaendert_am`: überall 2026-12-01 10:00:00+01. Preise: Akkuschrauber W24 Compact 18V 79,90 €, Werkzeugkoffer W24 Basic 49,90 €, Schrauben und Dübel-Set Universal W24 14,90 €.

**Lagerbestand (Testwerte):** Der Anfangsbestand ist erfunden (Akkuschrauber 25 wie im PDF-Beispiel, die anderen frei gewählt). Die Tabelle zeigt den Bestand **nach** den drei Beispielbestellungen:

| produkt_id | Anfangsbestand | Bewegungen (Bestellung: Menge) | Bestand jetzt |
|---|---|---|---|
| 1 | 25 | 1002: -1 | 24 |
| 2 | 40 | 1002: -1; 1003: −1 und +1 (storniert) | 39 |
| 3 | 100 | 1001: -2; 1002: -1 | 97 |


### produkte: Beschreibung und Lieferumfang-Anmerkung (Erweiterung)

**1 – Akkuschrauber W24 Compact 18V**

- `beschreibung`: Der W24 Compact 18V ist ein kompakter Akkuschrauber für alles, was zu Hause anfällt. Du bohrst Löcher und drehst Schrauben ein, ohne ein Kabel hinter dir herzuziehen. Dank der handlichen Bauform liegt er gut in der Hand.
- `lieferumfang_anmerkung`: (leer)

**2 – Werkzeugkoffer W24 Basic, 45-teilig**

- `beschreibung`: Der W24 Basic bringt die wichtigsten Werkzeuge für Haus und Wohnung zusammen: 45 Teile, übersichtlich im Koffer. So findest du, was du brauchst, und alles hat seinen festen Platz. Er passt für den Einstieg ebenso wie als praktische Ergänzung für alle, die schon Werkzeug besitzen.
- `lieferumfang_anmerkung`: Das sind Beispiele für den Inhalt der 45 Teile.

**3 – Schrauben und Dübel-Set Universal W24, 150-teilig**

- `beschreibung`: Mit diesem Set hast du für typische Befestigungen im Haushalt die passenden Teile zur Hand. 150 Schrauben und Dübel in verschiedenen Größen liegen sortiert in einer Box, damit du nicht für jede Kleinigkeit neu einkaufen musst.
- `lieferumfang_anmerkung`: (leer)

### produkt_infos

| id | produkt_id | art | position | inhalt |
|---|---|---|---|---|
| 1 | 1 | lieferumfang | 1 | Akkuschrauber W24 Compact 18V |
| 2 | 1 | lieferumfang | 2 | 1 Akku (18 V) |
| 3 | 1 | lieferumfang | 3 | Ladegerät |
| 4 | 1 | lieferumfang | 4 | Kleines Bit-Set |
| 5 | 1 | einsatz | 1 | Ein Regal an der Wand montieren |
| 6 | 1 | einsatz | 2 | Ein Möbelstück nach Anleitung aufbauen |
| 7 | 1 | einsatz | 3 | Kleine Reparaturen im Haushalt erledigen |
| 8 | 1 | hinweis | 1 | Lade den Akku vor dem ersten Einsatz auf. |
| 9 | 1 | hinweis | 2 | Trage beim Bohren eine Schutzbrille. |
| 10 | 1 | hinweis | 3 | Spanne den Bit fest ein, bevor du loslegst. |
| 11 | 2 | lieferumfang | 1 | Werkzeugkoffer mit Verschluss |
| 12 | 2 | lieferumfang | 2 | Hammer |
| 13 | 2 | lieferumfang | 3 | Schraubendreher in mehreren Größen |
| 14 | 2 | lieferumfang | 4 | Zange |
| 15 | 2 | lieferumfang | 5 | Maßband |
| 16 | 2 | lieferumfang | 6 | Bit-Set |
| 17 | 2 | einsatz | 1 | Alltägliche Reparaturen in der Wohnung |
| 18 | 2 | einsatz | 2 | Möbel nach Anleitung aufbauen |
| 19 | 2 | einsatz | 3 | Bilder und Regale aufhängen |
| 20 | 2 | hinweis | 1 | Sortiere die Werkzeuge nach dem Gebrauch wieder ein, dann findest du sie beim nächsten Mal schnell. |
| 21 | 2 | hinweis | 2 | Miss zuerst mit dem Maßband, bevor du bohrst oder schraubst. |
| 22 | 3 | lieferumfang | 1 | Holzschrauben in mehreren Größen |
| 23 | 3 | lieferumfang | 2 | Universaldübel in mehreren Größen |
| 24 | 3 | lieferumfang | 3 | Sortierbox |
| 25 | 3 | einsatz | 1 | Bilder aufhängen |
| 26 | 3 | einsatz | 2 | Ein Regal befestigen |
| 27 | 3 | einsatz | 3 | Leisten anbringen |
| 28 | 3 | hinweis | 1 | Prüfe vor dem Bohren, aus welchem Material deine Wand besteht, zum Beispiel Vollwand oder Hohlwand. |
| 29 | 3 | hinweis | 2 | Wähle Dübel und Bohrer passend zur Wand. Wenn du unsicher bist, frag lieber vorher nach. |
| 30 | 3 | hinweis | 3 | Welche Wandarten genau passen, legen wir später fest. Bis dahin machen wir dazu keine Angabe. |


### produkt_daten (Erweiterung)

| id | produkt_id | position | bezeichnung | wert |
|---|---|---|---|---|
| 1 | 1 | 1 | Marke | W24 |
| 2 | 1 | 2 | Bauart | Akkuschrauber |
| 3 | 1 | 3 | Spannung | 18 V |
| 4 | 1 | 4 | Drehrichtung | Rechts- und Linkslauf |
| 5 | 1 | 5 | Lieferumfang | Akku, Ladegerät, Bit-Set |
| 6 | 2 | 1 | Marke | W24 |
| 7 | 2 | 2 | Anzahl Teile | 45 |
| 8 | 2 | 3 | Aufbewahrung | Koffer mit Verschluss |
| 9 | 2 | 4 | Inhalt (Beispiele) | Hammer, Schraubendreher, Zange, Maßband, Bit-Set |
| 10 | 3 | 1 | Marke | W24 |
| 11 | 3 | 2 | Anzahl Teile | 150 |
| 12 | 3 | 3 | Inhalt | Holzschrauben, Universaldübel |
| 13 | 3 | 4 | Aufbewahrung | Sortierbox |


### auth.users (von Supabase verwaltet, hier nur zur Übersicht)

| id | E-Mail | Passwort |
|---|---|---|
| 00000000-0000-4000-8000-000000000001 | mara@example.com | liegt nur bei Supabase, nicht in unseren Tabellen |
| 00000000-0000-4000-8000-000000000002 | jonas@example.com | liegt nur bei Supabase, nicht in unseren Tabellen |
| 00000000-0000-4000-8000-000000000099 | admin@example.com | liegt nur bei Supabase, nicht in unseren Tabellen |

Die E-Mail-Adressen sind Platzhalter. In der echten Datenbank dürfen nur erfundene Konten mit solchen Adressen angelegt werden.

### kundenprofile (zwei Kunden)

| id | vorname | nachname | erstellt_am | geaendert_am |
|---|---|---|---|---|
| 00000000-0000-4000-8000-000000000001 | Mara | Muster | 2026-12-02 09:15:00+01 | 2026-12-02 09:15:00+01 |
| 00000000-0000-4000-8000-000000000002 | Jonas | Beispiel | 2026-12-03 08:20:00+01 | 2026-12-03 08:20:00+01 |


### admins (ein Admin)

| user_id | seit |
|---|---|
| 00000000-0000-4000-8000-000000000099 | 2026-12-01 08:00:00+01 |

Der Admin hat kein Kundenprofil und keine Bestellungen. Er besteht nur aus dem Konto in `auth.users` und dem Eintrag in `admins`.

### rechnungsadressen

| id | kunde_id | empfaenger | strasse | hausnummer | plz | ort | land |
|---|---|---|---|---|---|---|---|
| 1 | 00000000-0000-4000-8000-000000000001 | Mara Muster | Beispielweg | 12a | 00000 | Testhausen | DE |
| 2 | 00000000-0000-4000-8000-000000000002 | Jonas Beispiel | Probeallee | 7 | 00001 | Musterstadt | DE |


### bestellungen (drei Bestellungen)

| id | bestellnummer | kunde_id | status | versandkosten_cent | bestellt_am | status_geaendert_am |
|---|---|---|---|---|---|---|
| 1001 | W24-001001 | 00000000-0000-4000-8000-000000000001 | neu | 490 | 2026-12-03 18:30:00+01 | 2026-12-03 18:30:00+01 |
| 1002 | W24-001002 | 00000000-0000-4000-8000-000000000002 | versendet | 0 | 2026-12-04 09:10:00+01 | 2026-12-05 14:00:00+01 |
| 1003 | W24-001003 | 00000000-0000-4000-8000-000000000001 | storniert | 490 | 2026-12-05 11:45:00+01 | 2026-12-05 16:20:00+01 |


### lieferadressen

| bestellung_id | empfaenger | strasse | hausnummer | plz | ort | land |
|---|---|---|---|---|---|---|
| 1001 | Mara Muster | Beispielweg | 12a | 00000 | Testhausen | DE |
| 1002 | Jonas Beispiel | Probeallee | 7 | 00001 | Musterstadt | DE |
| 1003 | Erika Test | Werkstattgasse | 3 | 00000 | Testhausen | DE |

Bestellung 1003 geht an eine andere Person und Adresse als die Rechnungsadresse von Mara Muster. Das ist erlaubt, weil jede Bestellung ihre eigene Lieferadresse hat.

### bestellpositionen

| bestellung_id | produkt_id | produktname | einzelpreis_cent | mwst_prozent | menge |
|---|---|---|---|---|---|
| 1001 | 3 | Schrauben und Dübel-Set Universal W24, 150-teilig | 1490 | 19 | 2 |
| 1002 | 1 | Akkuschrauber W24 Compact 18V | 7990 | 19 | 1 |
| 1002 | 2 | Werkzeugkoffer W24 Basic, 45-teilig | 4990 | 19 | 1 |
| 1002 | 3 | Schrauben und Dübel-Set Universal W24, 150-teilig | 1490 | 19 | 1 |
| 1003 | 2 | Werkzeugkoffer W24 Basic, 45-teilig | 4990 | 19 | 1 |


## Summen und Versand (geprüft)

| Bestellung | Kunde | Status | Warenwert (Cent) | Versand (Cent) | Gesamt (Cent) | Darin MwSt. (Cent) | Netto (Cent) |
|---|---|---|---|---|---|---|---|
| W24-001001 | Mara Muster | neu | 2 × 1490 = 2980 | < 5000, also 490 | 3470 | 3470 × 19 / 119 = 554,03 → 554 | 2916 |
| W24-001002 | Jonas Beispiel | versendet | 1 × 7990 + 1 × 4990 + 1 × 1490 = 14470 | ≥ 5000, also 0 | 14470 | 14470 × 19 / 119 = 2310,34 → 2310 | 12160 |
| W24-001003 | Mara Muster | storniert | 1 × 4990 = 4990 | < 5000, also 490 | 5480 | 5480 × 19 / 119 = 874,96 → 875 | 4605 |


In Euro:

| Bestellung | Warenwert | Versand | Gesamt | Darin MwSt. 19 % | Netto |
|---|---|---|---|---|---|
| W24-001001 | 29,80 € | 4,90 € | 34,70 € | 5,54 € | 29,16 € |
| W24-001002 | 144,70 € | kostenlos | 144,70 € | 23,10 € | 121,60 € |
| W24-001003 | 49,90 € | 4,90 € | 54,80 € | 8,75 € | 46,05 € |


**Ergebnis der Prüfung (06.12.2026), alles per Rechnung nachvollzogen:**
- Bestellung 1001 stimmt mit dem Beispiel im PDF überein (2980 + 490 = 3470, MwSt. 554).
- Bestellung 1002: Warenwert 14470 Cent liegt über 5000, der Versand ist kostenlos.
- Bestellung 1003 ist ein **Grenzfall**: Der Warenwert (4990 Cent = 49,90 €) liegt knapp unter 5000, deshalb fallen 490 Cent Versand an. Die Gesamtsumme (5480 Cent) liegt über 5000, das ist aber nicht maßgeblich. Der Werkzeugkoffer allein bekommt also immer Versandkosten.
- Alle Mengen liegen zwischen 1 und 10, alle Preise sind ganze Cent über 0, `mwst_prozent` ist immer 19.
- Jedes Produkt kommt pro Bestellung höchstens einmal vor.
- Die Stornierung (1003) bucht den Bestand zurück: Werkzeugkoffer 40 − 1 (Bestellung 1002) − 1 + 1 (Bestellung 1003) = 39.
- Die Preise stimmen mit Startseite und Produktseiten überein (79,90 €, 49,90 €, 14,90 €). Der Abgleich ist automatisch gelaufen.
- Anzahl der Beispielzeilen: 3 Produkte, 30 Produktinfos, 13 Zeilen technische Daten, 3 Konten, 2 Kundenprofile, 1 Admin, 2 Rechnungsadressen, 3 Bestellungen, 3 Lieferadressen, 5 Positionen.

## Statistik: Beispieldaten und Kennzahlen (geprüft)
Erfundene Ereignisse aus drei Statistik-Sitzungen (Erweiterung Statistik, geplant). IDs sind gekürzt: `…0501` steht für `00000000-0000-4000-8000-000000000501`. Alle Zeitpunkte liegen am 06.12.2026. Spalten, die je Typ leer sein müssen, sind nicht aufgeführt.

| id | sitzung_id | folge | typ | Angaben | wert_cent |
|---|---|---|---|---|---|
| 1 | …0501 | 1 | page_view | seitenpfad `/index.html` | – |
| 2 | …0501 | 2 | add_to_cart | akkuschrauber-w24-compact-18v, menge 1 | 7990 (Server) |
| 3 | …0501 | 3 | view_cart | artikel_anzahl 1 | 7990 (ab 5000 kein Versand) |
| 4 | …0501 | 4 | purchase | bestell_id …06a1, slugs {akkuschrauber-w24-compact-18v}, mengen {1}, artikel_anzahl 1, wert_angezeigt_cent 7990 | 7990 (Server) |
| 5 | …0502 | 1 | page_view | seitenpfad `/produkte/schrauben-duebel-set-universal-w24-150-teilig.html` | – |
| 6 | …0502 | 2 | view_item | schrauben-duebel-set-universal-w24-150-teilig | 1490 (Server) |
| 7 | …0502 | 3 | add_to_cart | schrauben-duebel-set-universal-w24-150-teilig, menge 1 | 1490 (Server) |
| 8 | …0502 | 4 | view_cart | artikel_anzahl 1 | 1980 (1490 + 490 Versand) |
| 9 | …0503 | 1 | page_view | seitenpfad `/warenkorb.html` | – |
| 10 | …0503 | 2 | view_cart | artikel_anzahl 2 (Warenkorb von vorher) | 3470 |
| 11 | …0503 | 3 | purchase | bestell_id …06a2, slugs {schrauben-duebel-set-universal-w24-150-teilig}, mengen {2}, artikel_anzahl 2, wert_angezeigt_cent 3470 | 3470 (2980 + 490, Server) |

**Kennzahlen, von Hand nachgerechnet**

| Kennzahl | Rechnung | Ergebnis |
|---|---|---|
| Sitzungen | …0501, …0502, …0503 | 3 |
| Seitenaufrufe | Ereignisse 1, 5, 9 | 3 |
| Produktansichten | Ereignis 6 | 1 |
| Warenkorbquote | 2 Sitzungen mit add_to_cart (…0501, …0502) ÷ 3 | 66,7 % |
| Bestellquote | 2 Sitzungen mit purchase (…0501, …0503) ÷ 3 | 66,7 % |
| Warenkorbabbruchquote | 1 Sitzung mit add_to_cart ohne purchase (…0502) ÷ 2 | 50,0 % |
| Demo-Bestellungen | …06a1, …06a2 | 2 |
| Demo-Umsatz | 7990 + 3470 | 11460 Cent = 114,60 € (fiktiv) |
| Betragsabweichungen | angezeigter Betrag = Serverwert | 0 |

**Trichter:** Stufe 1 Besuch: 3. Stufe 2 In den Warenkorb: 2 (…0501, …0502; 66,7 % vom Start). Stufe 3 Warenkorb angesehen nach add_to_cart: 2 (100 % der Vorstufe). Stufe 4 Demo-Bestellung danach: 1 (…0501; 50 % der Vorstufe, 33,3 % vom Start). Sitzung …0503 hat bestellt, ohne in dieser Sitzung etwas in den Warenkorb zu legen. Sie zählt deshalb bei der Bestellquote, aber nicht ab Stufe 2 des Trichters.

**Gegenüberstellung (Ereignisse / Sitzungen):** page_view 3 / 3, view_item 1 / 1, add_to_cart 2 / 2, remove_from_cart 0 / 0, view_cart 3 / 3, purchase 2 / 2.

**Produkte (Ansichten / Sitzungen mit Ansicht / Warenkorbzugänge / hinzugefügte Stück / bestellte Stück):**
- Akkuschrauber W24 Compact 18V: 0 / 0 / 1 / 1 / 1
- Werkzeugkoffer W24 Basic, 45-teilig: 0 / 0 / 0 / 0 / 0
- Schrauben und Dübel-Set Universal W24, 150-teilig: 1 / 1 / 1 / 1 / 2

## Chat-Assistent: Beispieldaten und Kennzahlen (geprüft)
Erfundene Daten (Erweiterung Chat). Alle Zeitpunkte am 10.12.2026. Namen und Adressen sind ausgedacht.

**kontaktanfragen**

| id | name | email | anliegen | nachricht | status | erstellt_am | erledigt_am |
|---|---|---|---|---|---|---|---|
| 1 | Erika Beispiel | erika.beispiel@example.com | reklamation | Mein Akkuschrauber startet nicht mehr. | erledigt | 10:05 | 11:00 |
| 2 | Tom Test | tom.test@example.com | konto | Ich komme nicht in mein Kundenkonto. | neu | 10:20 | – |

**chat_protokoll**

| id | erfasst_am | ergebnis | fehlerart | eingabe_tokens | ausgabe_tokens | formular_angeboten |
|---|---|---|---|---|---|---|
| 1 | 10:00 | ok | – | 2400 | 120 | false |
| 2 | 10:04 | ok | – | 2500 | 150 | true |
| 3 | 10:10 | fehler | anfragelimit | 0 | 0 | false |
| 4 | 10:18 | ok | – | 2600 | 90 | true |
| 5 | 10:30 | fehler | sortiment | 0 | 0 | false |

**Kennzahlen, von Hand nachgerechnet**

| Kennzahl | Rechnung | Ergebnis |
|---|---|---|
| Anfragen | Zeilen 1–5 | 5 |
| Erfolgreich | Zeilen 1, 2, 4 | 3 |
| Fehler | Zeilen 3, 5 | 2 |
| Fehlerquote | 2 ÷ 5 | 40,0 % |
| Eingabe-Tokens | 2400 + 2500 + 2600 | 7500 |
| Ausgabe-Tokens | 120 + 150 + 90 | 360 |
| Geschätzte Kosten | 7500 × 0,10 $ ÷ 1.000.000 = 0,000750 $; 360 × 0,50 $ ÷ 1.000.000 = 0,000180 $ | 0,000930 $ |
| Formular angeboten | Zeilen 2, 4 | 2 |
| Kontaktanfragen neu / erledigt | Anfrage 2 / Anfrage 1 | 1 / 1 |

**Fehler nach Art:** anfragelimit 1, sortiment 1, alle anderen 0.

Zur Einordnung: Bei diesen Werten kostet eine erfolgreiche Chatantwort rund 0,0003 $. Tausend Antworten kosten also etwa 0,30 $ (Schätzung).

## CMS in Supabase (Erweiterung)
Freigegeben am 14.12.2026 (Plan „Admin-Bereich als kleines CMS“). **Noch nicht in Supabase angelegt.** Umsetzung in `supabase/cms.sql` (mit Selbstprüfung) und Test in `supabase/tests/cms-test.sql` (endet mit `rollback`). Ausgeführt wird beides nur vom Projektverantwortlichen.

**Ziel:** Admins legen Produkte im Admin-Bereich an. Neue Produkte starten als Entwurf. „Veröffentlichen“ macht sie sichtbar, „Zurückziehen“ wieder unsichtbar. Start- und Service-Texte der Startseite sind bearbeitbar. Bilder werden nur aus einem geprüften Katalog gewählt (kein Upload).

### bilder (Erweiterung CMS)
Katalog der dokumentierten Produktbilder. Jedes Bild liegt als Datei in `website/bilder/`, hat einen vollständigen Eintrag in `bildliste.md` und einen Abschnitt in `bildnachweis.html`. Erst danach bekommt es eine Zeile hier. Das Startfoto gehört nicht dazu.

| Spalte | Datentyp | Regel | Beispiel |
|---|---|---|---|
| datei | text | PK; nur Kleinbuchstaben, Ziffern, Bindestriche, Endung `.webp` (`^[a-z0-9]+(-[a-z0-9]+)*\.webp$`), höchstens 100 Zeichen | akkuschrauber-w24-compact-18v.webp |
| alt_text | text | nicht leer, höchstens 200 Zeichen, eine Zeile | Dunkelgrau-oranger Akkuschrauber mit Akku, Ladegerät und Bit-Set |
| breite | integer | 1 bis 4000, echte Pixelbreite | 1448 |
| hoehe | integer | 1 bis 4000, echte Pixelhöhe; Produktbilder 4:3 | 1086 |
| ki_generiert | boolean | `true` = Bildunterschrift „KI-generierte Produktabbildung (beispielhaft)“ | true |
| nachweis_anker | text | Sprungziel in `bildnachweis.html` ohne `#`, nur Kleinbuchstaben, Ziffern, Bindestriche | bild-akku |

Startwerte (aus dem HTML, Stand 14.12.2026):

| datei | breite × hoehe | ki_generiert | nachweis_anker |
|---|---|---|---|
| akkuschrauber-w24-compact-18v.webp | 1448 × 1086 | true | bild-akku |
| werkzeugkoffer-w24-basic-45-teilig.webp | 1448 × 1086 | true | bild-koffer |
| schrauben-duebel-set-universal-w24-150-teilig.webp | 1448 × 1086 | true | bild-set |

Die Alternativtexte werden wörtlich aus `index.html` übernommen. Die drei vorhandenen Produkte bekommen ihr Bild per SQL in `produkte.bild_datei`.

### seitentexte (Erweiterung CMS)
Bearbeitbare Texte der Startseite. Die Schlüssel sind fest, neue Texte entstehen nur per SQL (mit Code für die Anzeige). Das HTML behält die bisherigen Texte als Startwert: Lädt die Datenbank nicht, bleiben sie sichtbar.

| Spalte | Datentyp | Regel | Beispiel |
|---|---|---|---|
| schluessel | text | PK; nur die neun Schlüssel unten | start_unterzeile |
| inhalt | text | nicht leer und nicht nur Leerraum, eine Zeile, höchstens 200 Zeichen (Titel höchstens 120) | Passende Werkzeuge, klare Erklärungen. Das schaffst du! |
| geaendert_am | timestamptz | bei jeder Änderung neu (Trigger), für „zwischenzeitlich geändert“ | 2026-12-14 12:00:00+01 |

| schluessel | Ort | Startwert |
|---|---|---|
| start_titel | Startbereich, Überschrift (`h1`) | Alles, was du für dein Projekt brauchst – easy erklärt, easy gemacht. |
| start_unterzeile | Startbereich, Unterzeile | Passende Werkzeuge, klare Erklärungen. Das schaffst du! |
| service_titel | Service, Überschrift (`h2`) | Darauf kannst du dich verlassen |
| service_1_titel / service_1_text | Service, Block 1 | Einfach erklärt / Jedes Produkt kommt mit klaren Worten und Beispielen, wofür du es nutzen kannst. |
| service_2_titel / service_2_text | Service, Block 2 | Übersichtlich / Wenige, passende Produkte statt endloser Auswahl. |
| service_3_titel / service_3_text | Service, Block 3 | Fair / Faire Preise für kleine und große Projekte. |

Änderungen sind **sofort beim Speichern** sichtbar (beim nächsten Seitenaufruf). Es gibt keine Entwurfsfassung.

### Veröffentlichen (Prüfung in der Datenbank)
- `produkte.ist_aktiv` bekommt den Standardwert `false`. `seed.sql` setzt den Wert ausdrücklich und ist nicht betroffen.
- Ein Trigger `privat.pruefe_veroeffentlichung` (vor INSERT und UPDATE auf `produkte`) prüft, wenn eine Zeile mit `ist_aktiv = true` entsteht oder dorthin wechselt:
  - `bild_datei` ist gesetzt,
  - mindestens 1 Eintrag `lieferumfang`, **2 bis 3** Einträge `einsatz`, mindestens 1 Eintrag `hinweis` in `produkt_infos`,
  - mindestens 1 Zeile in `produkt_daten`.
  - Name, Kurzbeschreibung, Beschreibung und Preis prüfen die vorhandenen Regeln.
  - Fehlt etwas: Abbruch mit verständlicher Meldung, nichts wird gespeichert.
- Die Prüfung greift nur beim **Veröffentlichen** bzw. beim Speichern einer veröffentlichten Zeile. Das Löschen von Listeneinträgen eines veröffentlichten Produkts prüft die Datenbank nicht. Die Admin-Oberfläche verhindert das Unterschreiten der Mindestzahlen, solange das Produkt veröffentlicht ist (bewusst akzeptierte Grenze: per API direkt wäre es möglich, betrifft aber nur Admins).
- „Zurückziehen“ = `ist_aktiv = false`. Das Produkt bleibt erhalten (kein Löschen). Warenkorbseiten entfernen es wie bisher mit Hinweis.
- Der `slug` wird beim Anlegen vergeben (Vorschlag aus dem Namen, Umlaute ausgeschrieben) und ist danach fest.

### Rechte (GRANT) und RLS
| Tabelle | anon | authenticated (RLS: nur Admins schreiben) |
|---|---|---|
| produkte | lesen (nur aktive, unverändert) | zusätzlich `insert (bild_datei)` und `update (bild_datei)` |
| bilder | lesen | lesen; kein Schreibrecht für API-Rollen |
| seitentexte | lesen | lesen; `update (inhalt)` nur Admins (`privat.ist_admin()`); kein insert, kein delete |

- Entwürfe sehen nur Admins (unveränderte Regeln `produkte_lesen_besucher` und `produkte_lesen_angemeldet`, gilt auch für Infos und Daten).
- Regeln für `anon` rufen keine Funktion auf. `service_role` bekommt keine Rechte.
- Der Produktdaten-Client der Shopseiten läuft ohne Anmeldung. Deshalb zeigt der Shop auch einem angemeldeten Admin keine Entwürfe.

### Folgen
- Shopseiten lesen zusätzlich `bilder` (eingebettet über `produkte.bild_datei`) und `seitentexte`, beides als `anon`.
- Neue Produkte nutzen die gemeinsame Seite `produkt.html?slug=…`. Die Statistik meldet dort weiter den Pfad `/produkte/<slug>.html` (keine Änderung an `statistik.sql`).
- Die Funktion `chat` sieht Entwürfe nicht (sie liest nur `ist_aktiv = true`). Keine Änderung.

## Offene Punkte
- **Chat-Assistent:** `kontaktanfragen` und `chat_protokoll` sind in Supabase angelegt (10.12.2026). Offen sind Funktion `chat`, Chatfenster und `admin-chat.html`. Akzeptierte Grenzen: Beide Tabellen nehmen Zeilen vom öffentlichen Schlüssel an, deshalb sind erfundene Anfragen und Protokollzeilen möglich (Prüfregeln und Mengenbremsen begrenzen das). Die Kosten sind eine Schätzung, keine Abrechnung. Keine garantierte Löschung bei pausiertem Projekt.
- **Statistik (geplant):** Die Tabelle `statistik_ereignisse` ist hier beschrieben, aber noch nicht in Supabase angelegt. Die SQL-Dateien folgen nach eigener Freigabe. Es gelten die akzeptierten Grenzen aus `implementierungsplan.md`: ungefähre Mengenbremsen, keine garantierte Löschung bei pausiertem Projekt, nicht überprüfbare (möglicherweise erfundene) Ereignisse trotz korrekt berechneter Beträge, Einwilligung nicht auf dem Server prüfbar.
- Das Supabase-Projekt `werkstatt24` ist eingerichtet (kostenloser Tarif, Region Frankfurt). Die Shopseiten lesen nur (Produktdaten, Rolle `anon`). Der Warenkorb bleibt eine Demo ohne persönliche Daten. Konto- und Admin-Seiten (freigegeben am 06.12.2026) schreiben als angemeldeter Nutzer nur, was GRANT und RLS erlauben. Die Regeln dazu stehen in `CLAUDE.md` („Konto und Admin-Bereich“). Die Bestellfunktion braucht eine eigene Freigabe.
- Bewusst **nicht in der Oberfläche**, obwohl die Datenbank es berechtigten Admins erlaubt: den Status von Bestellungen ändern. Produkte anlegen kommt mit dem CMS (freigegeben am 14.12.2026, siehe „CMS in Supabase“).
- `lieferadressen` ist im Modell vorgesehen, wird aber erst mit der Bestellfunktion befüllt (je Bestellung eine Lieferadresse). Bis dahin gibt es kein Eingabeformular dafür.
- Security Advisor (06.12.2026, nach den Konto-Tests): 0 Fehler, 1 Warnung „Leaked Password Protection Disabled“ (Auth-Einstellung, im kostenlosen Tarif nicht verfügbar, für die Demo bewusst akzeptiert), 0 Hinweise.
- Der Lagerbestand ist nur ein Testwert. Echte Werte gibt es nicht, die Produkte sind fiktiv.
- Die Texte der Produktseiten (Beschreibung, technische Daten, Listenpunkte) und die Preise stehen nur noch in der Datenbank. Das HTML der drei festen Produktseiten enthält Gerüst, Bild, Alternativtext und den Produktnamen als Startwert. Mit dem CMS kommen Bild und Alternativtext neuer Produkte aus `bilder`.
- Konten dürfen nur mit erfundenen Daten angelegt werden. Die freie Registrierung ist außerhalb der Übungen ausgeschaltet und wird nur für Übungen kurz eingeschaltet (Entscheidung vom 06.12.2026).
- Öffentlich und für die Website erlaubt: die **Project URL** (`https://<projekt-ref>.supabase.co`) und der **Publishable Key**, aber nur bei eingeschalteten Zugriffsregeln. **Geheim und nie im Projekt** (auch nicht in einer `.env`-Datei): Secret Key (`service_role`), Datenbankpasswort und die **Datenbank-Verbindungs-URL** (`postgresql://…`, sie enthält das Passwort).
- Der Demo-Hinweis bleibt sichtbar. Es gibt weiterhin keine Zahlung.
