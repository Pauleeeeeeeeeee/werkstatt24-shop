# WERKSTATT24 – Datenmodell

Stand: 06.12.2026 · Entwurf, umgesetzt als SQL in `supabase/schema.sql` und `supabase/seed.sql` (siehe „Umsetzung in Supabase“) · Alle Beispiele sind erfundene Testdaten.

**Wichtig:** Diese Datei ist die Quelle für das Datenmodell. Änderungen am Datenmodell werden zuerst hier gemacht und erst danach in SQL, Code oder Seiten übernommen.

Das Modell stammt aus dem Entwurf „WERKSTATT24 – Datenmodell“ (PDF vom 06.12.2026): acht Tabellen in Supabase (PostgreSQL), bis zur 3. Normalform. Dazu kommen drei **Erweiterungen**, die im PDF nicht stehen (siehe Abschnitt „Erweiterungen gegenüber dem PDF“). Die Shopseiten lesen ihre Produktdaten seit dem 06.12.2026 nur lesend aus Supabase (Rolle `anon`, nur aktive Produkte). Der Warenkorb bleibt eine Demo ohne Konto und ohne persönliche Daten. Seit dem 06.12.2026 gibt es zusätzlich Registrierung, Anmeldung, Kundenkonto und Admin-Bereich. Diese Seiten nutzen als angemeldeter Nutzer (`authenticated`) nur die bestehenden Rechte und RLS-Regeln. Die Bestellfunktion braucht weiter eine eigene Freigabe. Am Datenmodell haben Anbindung, Konto und Admin-Bereich nichts geändert (keine neuen Tabellen, Spalten, Funktionen oder Regeln).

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
```

Lesehilfe: `||` = genau eins, `o|` = null oder eins, `o{` = null bis viele, `|{` = eins bis viele. Die Tabelle `auth_users` heißt in Supabase `auth.users` und wird von Supabase verwaltet (Mermaid erlaubt keinen Punkt im Namen). `char2` steht für `char(2)`. Zwischen Bestellungen und Produkten besteht eine n-zu-n-Beziehung. `bestellpositionen` löst sie auf.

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
| ist_aktiv | boolean | Standard true | true |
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

## Offene Punkte
- Das Supabase-Projekt `werkstatt24` ist eingerichtet (kostenloser Tarif, Region Frankfurt). Die Shopseiten lesen nur (Produktdaten, Rolle `anon`). Der Warenkorb bleibt eine Demo ohne persönliche Daten. Konto- und Admin-Seiten (freigegeben am 06.12.2026) schreiben als angemeldeter Nutzer nur, was GRANT und RLS erlauben. Die Regeln dazu stehen in `CLAUDE.md` („Konto und Admin-Bereich“). Die Bestellfunktion braucht eine eigene Freigabe.
- Bewusst **nicht in der Oberfläche**, obwohl die Datenbank es berechtigten Admins erlaubt: Produkte anlegen und den Status von Bestellungen ändern.
- `lieferadressen` ist im Modell vorgesehen, wird aber erst mit der Bestellfunktion befüllt (je Bestellung eine Lieferadresse). Bis dahin gibt es kein Eingabeformular dafür.
- Security Advisor (06.12.2026, nach den Konto-Tests): 0 Fehler, 1 Warnung „Leaked Password Protection Disabled“ (Auth-Einstellung, im kostenlosen Tarif nicht verfügbar, für die Demo bewusst akzeptiert), 0 Hinweise.
- Der Lagerbestand ist nur ein Testwert. Echte Werte gibt es nicht, die Produkte sind fiktiv.
- Die Texte der Produktseiten (Beschreibung, technische Daten, Listenpunkte) und die Preise stehen nur noch in der Datenbank. Das HTML enthält Gerüst, Bild, Alternativtext und den Produktnamen als Startwert.
- Konten dürfen nur mit erfundenen Daten angelegt werden. Die freie Registrierung ist außerhalb der Übungen ausgeschaltet und wird nur für Übungen kurz eingeschaltet (Entscheidung vom 06.12.2026).
- Öffentlich und für die Website erlaubt: die **Project URL** (`https://<projekt-ref>.supabase.co`) und der **Publishable Key**, aber nur bei eingeschalteten Zugriffsregeln. **Geheim und nie im Projekt** (auch nicht in einer `.env`-Datei): Secret Key (`service_role`), Datenbankpasswort und die **Datenbank-Verbindungs-URL** (`postgresql://…`, sie enthält das Passwort).
- Der Demo-Hinweis bleibt sichtbar. Es gibt weiterhin keine Zahlung.
