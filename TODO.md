# TODO WERKSTATT24: Ideen für spätere Verbesserungen

Hier stehen Punkte, die bewusst **nicht** jetzt umgesetzt werden. Neue Funktionen und Änderungen an Produkten oder Preisen brauchen weiterhin die Freigabe des Projektverantwortlichen.

## Design-Feinschliff
- [ ] **Produktkarten:** Die Preise stehen nicht auf einer Linie, wenn eine Beschreibung drei statt zwei Zeilen hat. Ursache: Die Regel `.karte p { flex-grow: 1 }` in `website/css/style.css` dehnt jeden Absatz. Später prüfen, ob Preis und Buttons am unteren Kartenrand ausgerichtet werden können, ohne das übrige Layout zu ändern. (Aufgefallen am 30.11.2026, kein Fehler durch den Bildeinbau.)

## Sicherheit beim späteren Hosting
- [ ] **HTTP-Header statt nur Meta-Tag:** Die Content-Security-Policy steht derzeit als `<meta>` in jeder Seite. `frame-ancestors 'none'` (Schutz davor, dass fremde Seiten den Shop in einen Rahmen einbetten) wirkt nur als HTTP-Header. Beim Hosting die CSP samt `frame-ancestors` als Header setzen, falls der Anbieter das erlaubt. (Notiert am 06.12.2026.)

## Supabase-Anbindung
- [ ] **supabase-js aktualisieren:** Neue Versionen gelegentlich prüfen (Sicherheitsupdates). Ein Update nur nach Freigabe, mit Prüfsumme und angepasstem `website/js/vendor/README.md`.

## Bilder und Rechte (siehe auch `bildliste.md`, Abschnitt „Noch offen“)
Hinweis: `bildliste.md` liegt ausschließlich lokal und wird nicht im öffentlichen Repository veröffentlicht. Die öffentliche Dokumentation ist `website/bildnachweis.html`.

- [ ] Prompts der KI-Bilder ergänzen oder als „nicht vorhanden“ festhalten.
- [ ] Vor einem echten Shopbetrieb: gesetzliche Kennzeichnungspflichten und weitere OpenAI-Bedingungen prüfen.
