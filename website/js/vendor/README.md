# supabase-js (lokale Kopie)

Die Website nutzt die JavaScript-Bibliothek **supabase-js** als lokale Datei: ohne CDN, ohne npm, ohne Build-Schritt.

| Angabe | Wert |
|---|---|
| Paket | `@supabase/supabase-js` |
| Version | **2.120.0** (dist-tag `latest` am 06.12.2026, veröffentlicht am 30.11.2026) |
| Quelle | offizielle npm-Registry: `https://registry.npmjs.org/@supabase/supabase-js/-/supabase-js-2.120.0.tgz` |
| Prüfsumme des Pakets (SHA-512, wie in der Registry) | `sha512-OYTEJXaNElU3rx1lyIIsaA2kiGGN0yKDCWRhoYfL528hHyHAjiHaQw8Hulte+xRTaUkYLOCs2USyaGiL9xgRlA==` |
| Prüfung | Prüfsumme des heruntergeladenen Pakets selbst berechnet und mit dem Wert der Registry verglichen: stimmt überein (06.12.2026) |
| Verwendete Datei aus dem Paket | `package/dist/umd/supabase.js`, unverändert, umbenannt in `supabase-js-2.120.0.js` (222.811 Byte) |
| SHA-256 der Datei | `41d8bb734a812c41b876a55beb410fe817b5f3910effa2c0cae5199efdd1e474` |
| Lizenzdatei | `package/LICENSE`, unverändert, umbenannt in `supabase-js-LIZENZ.txt` (SHA-256 `334dd6820e2eaeab2064e7c59001b810566728a28a41a7c1dbf69bbee17d0936`) |
| Globale Variable | `supabase` (Funktion `supabase.createClient`) |

## Lizenzbedingungen
- **supabase-js:** MIT-Lizenz, Copyright (c) 2020 Supabase. Erlaubt Nutzung, Veränderung und Weitergabe (auch in diesem öffentlichen Repository). Bedingung: Der Copyright-Hinweis und der Lizenztext müssen bei jeder Kopie bleiben. Deshalb liegt `supabase-js-LIZENZ.txt` neben der Datei. Die Lizenzen der mitgebündelten Pakete stehen in `supabase-js-DRITTLIZENZEN.txt`. Die Software wird ohne Gewährleistung bereitgestellt.
- Die Browserdatei enthält zusätzlich diese Pakete (Angaben aus der npm-Registry für Version 2.120.0):

| Enthaltenes Paket | Version | Lizenz (laut Registry) |
|---|---|---|
| `@supabase/auth-js` | 2.120.0 | MIT |
| `@supabase/postgrest-js` | 2.120.0 | MIT |
| `@supabase/storage-js` | 2.120.0 | MIT |
| `@supabase/realtime-js` | 2.120.0 | MIT |
| `@supabase/functions-js` | 2.120.0 | MIT |
| `@supabase/phoenix` | 0.4.5 | MIT, Copyright (c) 2014 Chris McCord |
| `iceberg-js` | 0.8.1 | MIT, Copyright (c) 2025 Supabase |
| `tslib` | 2.8.1 | 0BSD (keine Bedingungen) |

### Geklärt am 06.12.2026: `@supabase/phoenix` und `iceberg-js`
- **Herkunft und Lizenz geprüft:** Beide Pakete aus der npm-Registry geladen, SHA-512-Prüfsumme mit der Registry verglichen (stimmt), Lizenzdatei im Paket gelesen. Beide stehen unter der **MIT-Lizenz**.
  - `@supabase/phoenix` 0.4.5: `sha512-aAn9H9ovVyeApKy11OWOrrOGq8DV68yWeH4ud2lN9fzn4aO8Zb5GLL9m1pUg9nLqIcT+ZDfAcsZe0E/nqdv2lw==`, Lizenzdatei `package/LICENSE.md` (SHA-256 `41a686069f0199ff369d7e5277d5267385cc54d9199f1efc960bacbe2e799255`).
  - `iceberg-js` 0.8.1: `sha512-1dhVQZXhcHje7798IVM+xoo/1ZdVfzOMIc8/rgVSijRK38EDqOJoGula9N/8ZI5RD8QTxNQtK/Gozpr+qUqRRA==`, Lizenzdatei `package/LICENSE` (SHA-256 `e6e972dba808fb9d80863fe90ca222a47710cb850f6e6e2af95cdc0d022f79bd`).
- **Wirklich enthalten?** Ja. Alle Textbausteine aus dem Code von phoenix 0.4.5 (7 von 7) und alle echten Textbausteine aus iceberg-js 0.8.1 kommen in der Browserdatei vor. Es fehlen nur Code-Kommentare, die beim Bündeln entfernt werden.
- **Genaue Version von iceberg-js:** `@supabase/storage-js` 2.120.0 verlangt `^0.8.1`, das heißt ab 0.8.1 und unter 0.9.0. Die Registry hat in diesem Bereich nur 0.8.1. Damit steht die Version fest.
- **Was die MIT-Lizenz verlangt:** Copyright-Hinweis und Lizenztext müssen jeder Kopie „oder wesentlichen Teilen“ beiliegen. Das gilt auch für gebündelten Code. Die Browserdatei selbst enthält diese Hinweise nicht. **Deshalb liegen beide Texte jetzt unverändert in `supabase-js-DRITTLIZENZEN.txt`** neben der Datei. Damit sind die Bedingungen erfüllt.
- `tslib` (0BSD) verlangt keinen Hinweis.

## Sicherheitsprüfung der Datei (06.12.2026)
- Kein `eval(` und kein `new Function` in der Datei. Damit passt sie zur strengen Content-Security-Policy (`script-src 'self'`).
- Die Datei enthält Code für Realtime (WebSocket, Web Worker), Storage und Auth. Die Website nutzt davon nur die Datenabfrage (PostgREST). Die CSP lässt nur Verbindungen zur eigenen Supabase-Instanz zu und keine Worker.

## Update
Nur nach Freigabe: neue Version aus der npm-Registry laden, Prüfsumme vergleichen, Datei mit neuer Versionsnummer ablegen, alle Seiten auf den neuen Dateinamen umstellen, diese Tabelle aktualisieren, Funktionstests (`tests/funktionstests.md`) wiederholen, alte Datei entfernen.
