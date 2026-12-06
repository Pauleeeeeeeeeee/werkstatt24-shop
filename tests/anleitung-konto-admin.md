# Anleitung: Praktische Tests für Konto und Admin-Bereich (Testlauf 8)

Diese Tests machst du selbst, mit echten Testkonten in Supabase. Trage die Ergebnisse danach in `tests/funktionstests.md` (Testlauf 8, P1–P12) ein. Als „bestanden“ gilt ein Test erst, wenn du ihn wirklich durchgeführt hast.

**Vorher beachten**
- Nur erfundene Daten: Adressen mit `@example.com`, erfundene Namen und Anschriften.
- Testpasswörter: lang, nur für diesen Zweck, nur im Passwortmanager. Nie in Projektdateien, nie ins Testprotokoll, nie in den Chat.
- Die Website startest du wie bisher über den lokalen Server `werkstatt24-website` und öffnest sie unter `http://127.0.0.1:8765/`.
- Die Konsole öffnest du mit F12 → Reiter „Konsole“. Chrome verlangt beim ersten Einfügen eventuell, dass du „allow pasting“ (bzw. „Einfügen zulassen“) eintippst. Die Befehle unten geben nur Daten oder Fehlercodes aus, keine Passwörter und keine Tokens.
- Die Anmeldung gilt nur im jeweiligen Tab. Ein neuer Tab ist nicht angemeldet.

---

## Schritt 0: Registrierung sofort schließen (wichtig)
Beim lesenden Test am 06.12.2026 war die Registrierung in Supabase **offen** (`disable_signup: false`). Solange sie offen ist, kann sich jeder mit dem öffentlichen Key an der Website vorbei registrieren.

1. Supabase-Dashboard → Projekt `werkstatt24` → **Authentication** → **Sign In / Providers** (bzw. „Settings“).
2. **„Allow new users to sign up“ ausschalten** und speichern.
3. Prüfen: `http://127.0.0.1:8765/registrieren.html` neu laden. Erwartet: „Die Registrierung ist zurzeit geschlossen …“, kein Formular.
4. Authentication → **Users**: Gibt es Konten, die du nicht kennst? Wenn ja, notieren und löschen (über das Menü am Konto).

## Schritt 1: Mindestlänge des Passworts (P1)
1. Authentication → Sign In / Providers → **Email**.
2. „Minimum password length“ auf **8** stellen, speichern. Die E-Mail-Bestätigung („Confirm email“) bleibt aus.

## Schritt 2: Admin-Testkonto anlegen (P2), noch vor dem Öffnen der Registrierung
1. Authentication → Users → **Add user** → „Create new user“.
2. E-Mail `admin-test@example.com`, ein eigenes langes Testpasswort, „Auto Confirm User“ an. Keine Namen eintragen.
3. Das neue Konto anklicken und die **User UID** kopieren. Prüfe, dass die UID wirklich zu `admin-test@example.com` gehört.
4. **Table Editor** → Tabelle `admins` → **Insert row** → `user_id` = die kopierte UID → speichern.
5. Kontrolle: In `admins` steht genau eine neue Zeile mit dieser UID. In `kundenprofile` entsteht für das Admin-Konto **kein** Profil (es hat keine Namen). Das ist so gewollt.

## Schritt 3: Registrierung kurz öffnen und Kunden registrieren (P3, P4)
1. Authentication → „Allow new users to sign up“ **einschalten**.
2. `http://127.0.0.1:8765/registrieren.html` neu laden. Jetzt erscheint das Formular.
3. **Fehlerfälle (P4):**
   - Passwort mit 7 Zeichen → Meldung „mindestens 8 Zeichen“.
   - Zwei verschiedene Passwörter → Meldung „stimmen nicht überein“.
   - Adresse ohne `@example.com` → Meldung „nur eine erfundene Adresse“.
4. **Kunde A registrieren:** Vorname „Anna“, Nachname „Alpha“, `kunde-a@example.com`, eigenes Testpasswort. Erwartet: Weiterleitung zu „Mein Konto“, Begrüßung mit Namen.
   - Kommt stattdessen eine Meldung zur E-Mail-Adresse (Supabase lehnt `example.com` ab) oder „Database error saving new user“: **nicht weitermachen**, Meldung notieren (Logs → Auth) und mir Bescheid geben.
5. Oben auf „Abmelden“ klicken.
6. **Kunde B registrieren:** Vorname „Bernd“, Nachname „Beta“, `kunde-b@example.com`. Danach abmelden.
7. Noch einmal mit `kunde-a@example.com` registrieren → Meldung „Mit dieser E-Mail-Adresse gibt es schon ein Konto“.
8. Table Editor → `kundenprofile`: Es gibt Profile für Anna Alpha und Bernd Beta.
9. *(Optional, vollständiger Trigger-Test aus `datenmodell.md`, „Vorgesehener Registrierungstest“: Konten ohne Namen bzw. mit ungültigen Namen. Erwartet: Konto ohne Profil. Das geht nur über die Auth-Schnittstelle, nicht über das Formular.)*

## Schritt 4: Registrierung wieder schließen (P5)
1. Authentication → „Allow new users to sign up“ **ausschalten**.
2. `registrieren.html` neu laden → „zurzeit geschlossen“.

## Schritt 5: Kundenkonto testen (P6)
1. `http://127.0.0.1:8765/anmelden.html` → als Kunde A anmelden.
2. Falsches Passwort zuerst: Meldung „E-Mail oder Passwort ist falsch“, Passwortfeld ist leer.
3. Richtig anmelden → „Mein Konto“.
4. Profil: Vorname ändern (zum Beispiel „Anne“) → „Gespeichert“. Danach zurück auf „Anna“.
5. Rechnungsadresse anlegen (erfunden, zum Beispiel Empfänger „Anna Alpha“, Straße „Musterweg“, Hausnummer „1“, PLZ „12345“, Ort „Musterstadt“). PLZ mit 4 Ziffern testen → Fehlermeldung.
6. Bestellungen: „Du hast noch keine Bestellungen.“
7. Die Adresszeile des Browsers enthält kein Passwort und kein Token.
8. „Abmelden“ → „Du bist abgemeldet“. Dann die **Zurück-Taste**: Es darf nur der Anmeldehinweis erscheinen, keine Daten von Anna.
9. `http://127.0.0.1:8765/admin.html` als Kunde A aufrufen → „Kein Zugriff“.

## Schritt 6: Unberechtigte Zugriffe als Kunde A (P7)
Als Kunde A anmelden, auf `konto.html` bleiben, Konsole öffnen. Die Befehle einzeln einfügen und mit Enter ausführen.

```js
const c = W24Konto.holeClient();
const ich = (await c.auth.getUser()).data.user.id;
```

| Befehl | Erwartet |
|---|---|
| `await c.from("kundenprofile").select("id, vorname, nachname")` | genau **eine** Zeile (Anna) |
| `await c.from("rechnungsadressen").select("kunde_id, empfaenger")` | höchstens **eine** Zeile (die eigene) |
| `await c.from("kundenprofile").update({ vorname: "Unberechtigt" }).neq("id", ich).select()` | `data: []` (0 Zeilen geändert) |
| `await c.from("rechnungsadressen").insert({ kunde_id: "00000000-0000-4000-8000-000000000001", empfaenger: "Test", strasse: "Weg", hausnummer: "1", plz: "12345", ort: "Ort", land: "DE" })` | Fehler `42501` |
| `await c.from("produkte").update({ preis_cent: 1 }).eq("slug", "akkuschrauber-w24-compact-18v").select()` | `data: []` |
| `await c.from("produkte").update({ slug: "x" }).eq("slug", "gibt-es-nicht")` | Fehler `42501` |
| `await c.from("produkte").delete().eq("slug", "gibt-es-nicht")` | Fehler `42501` |
| `await c.from("admins").insert({ user_id: ich })` | Fehler `42501` |
| `await c.from("bestellungen").update({ status: "storniert" }).neq("id", 0).select()` | `data: []` |

**Wenn ein Befehl anders antwortet** (zum Beispiel Daten von Bernd oder eine geänderte Zeile): Das ist eine Lücke. Nicht weitertesten, geänderte Werte im Dashboard zurücksetzen (Preis des Akkuschraubers: 7990) und mir Bescheid geben.

Danach abmelden.

## Schritt 7: Benutzerwechsel im selben Tab (P8)
1. Als Kunde A anmelden, „Mein Konto“ zeigt Anna.
2. Im **selben Tab** `anmelden.html` öffnen. Der Hinweis „Du bist bereits angemeldet.“ erscheint.
3. Abmelden und als Kunde B anmelden → „Mein Konto“ zeigt nur Bernd, nirgends Daten von Anna.
4. Abmelden.

## Schritt 8: Admin-Bereich (P9)
Notiere dir **vorher** die Ausgangswerte: Preise 79,90 / 49,90 / 14,90 €, Bestände aus dem Table Editor.

1. Als `admin-test@example.com` anmelden → „Mein Konto“ zeigt einen Hinweis zum fehlenden Profil und den Link „Zum Admin-Bereich“.
   (Für das Admin-Konto musst du kein Profil anlegen.)
2. **Produkte (`admin.html`):**
   - Preis „0“ eintragen → Fehlermeldung. Bestand „-1“ → Fehlermeldung.
   - Schrauben-Set: Preis 15,90, Bestand 3 → „Gespeichert“. In einem **zweiten Tab** `index.html` neu laden → 15,90 € und „Nur noch 3 Stück auf Lager“.
   - Schrauben-Set deaktivieren → Rückfrage → „Abbrechen“ → nichts gespeichert. Noch einmal deaktivieren → bestätigen → im zweiten Tab verschwindet die Karte.
   - **Zurücksetzen:** aktiv, 14,90 €, ursprünglicher Bestand.
3. **Produkt bearbeiten** („Bearbeiten“ beim Akkuschrauber):
   - Kurzbeschreibung leicht ändern → speichern → Detailseite prüfen → zurück auf den Originaltext.
   - Bei „Gut zu wissen“ einen Testeintrag anfügen → auf der Detailseite sichtbar → wieder löschen (Rückfrage bestätigen).
   - Technische Daten: eine Bezeichnung anfügen, die es schon gibt → Meldung „Dieser Eintrag existiert schon (doppelter Wert) …“.
4. **Kunden (`admin-kunden.html`):** Anna und Bernd erscheinen (ohne E-Mail). Bei Bernd eine Rechnungsadresse anlegen, danach ändern.
5. **Bestellungen (`admin-bestellungen.html`):** „Es gibt noch keine Bestellungen“, keine Schaltflächen zum Status.
6. **Gleichzeitige Änderung:** `admin.html` in zwei Tabs öffnen (in beiden anmelden). Im ersten Tab den Bestand ändern und speichern. Im zweiten Tab (ohne Neuladen) einen anderen Bestand speichern → Hinweis „zwischenzeitlich geändert“. Danach den Ausgangswert wiederherstellen.

## Schritt 9: Grenzen des Admins (P10)
Als Admin auf `admin.html` die Konsole öffnen:

```js
const c = W24Konto.holeClient();
```

| Befehl | Erwartet |
|---|---|
| `await c.from("produkte").update({ slug: "x" }).eq("slug", "akkuschrauber-w24-compact-18v")` | Fehler `42501` |
| `await c.from("produkte").delete().eq("slug", "gibt-es-nicht")` | Fehler `42501` |
| `await c.from("admins").insert({ user_id: "00000000-0000-4000-8000-000000000001" })` | Fehler `42501` |
| `await c.from("admins").delete().eq("user_id", "00000000-0000-4000-8000-000000000001")` | Fehler `42501` |

Danach abmelden.

## Schritt 10: Datenbank-Kontrolle (P11, P12)
1. SQL-Editor: `supabase/tests/rls-test.sql` unverändert ausführen → alles „OK“ (es endet mit `rollback`).
2. **Advisors → Security Advisor** neu laufen lassen → weiterhin 0 Fehler, 0 Warnungen.
3. Authentication → Users: nur deine Testkonten (`admin-test`, `kunde-a`, `kunde-b` @example.com), keine fremden.
4. Registrierung ist aus („Allow new users to sign up“ ausgeschaltet).
5. Table Editor `produkte`: Preise, Bestände und Aktiv-Status stimmen wieder mit den Ausgangswerten überein.

## Danach
- Ergebnisse in `tests/funktionstests.md` (Testlauf 8) eintragen. Keine Passwörter und keine Tokens ins Protokoll.
- Arbeitsstand mit Git sichern (Commit nur auf deine ausdrückliche Anweisung, vorher prüfe ich die Dateien auf Geheimnisse und Personendaten).
