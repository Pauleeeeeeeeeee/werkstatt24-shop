# Anleitung: KI-Chat-Assistent einrichten und testen

Diese Schritte machst du selbst. Claude führt nichts in Supabase oder bei Anthropic aus.

**Wichtig:** Den Anthropic-API-Schlüssel trägst du nur im Supabase-Dashboard als Secret ein. Er gehört nie in eine Datei, einen Prompt, einen Chat, einen Screenshot oder auf GitHub. Wenn er doch einmal irgendwo sichtbar war, löschst du ihn sofort in der Anthropic Console und legst einen neuen an.

## Was gebaut ist

| Teil | Datei | Aufgabe |
|---|---|---|
| Systemanweisung | `chatbot-regeln.md` | Regeln für den Bot (Quelle) |
| Funktion | `supabase/functions/chat/index.ts` | enthält die Systemanweisung (gleicher Text wie `chatbot-regeln.md`), prüft die Anfrage, liest die aktiven Produkte aus Supabase (nur lesen, als Besucher) und fragt Claude Haiku 5.5 |

Produkte, Preise und Verfügbarkeit stehen seit dem 10.12.2026 nicht mehr in der Systemanweisung. Die Funktion liest sie aus der Datenbank, mit denselben Rechten wie jeder Besucher der Website. Dafür brauchst du nichts einzurichten: Project URL und Publishable Key stellt Supabase der Funktion automatisch bereit. Eine Änderung im Admin-Bereich kennt der Chat nach spätestens etwa 1 Minute.
| Chatfenster | `website/js/chat.js`, `website/css/style.css` | Knopf, Hinweis, Eingabe, Verlauf |

Feste Werte der Funktion:
- Modell `claude-haiku-5-5`
- höchstens 500 Zeichen pro Frage, nur die letzten 10 Nachrichten
- erlaubte Ursprünge `http://127.0.0.1:8765` und `https://pauleeeeeeeeeee.github.io`

Die Bibliothek ist fest auf `@anthropic-ai/sdk` Version 1.18.0 eingestellt. Laut npm-Registry ist die SHA-512-Prüfsumme dieser Version (abgerufen am 09.12.2026): `sha512-cnCZvaAgQy/Z4TPemno9sLqdt0MN9BEdEUx53ULrerYNpqtIWjGe+32f772zL+hJryxV18T4eK8MFXHc5qqNeQ==`. Ein Update nur nach deiner Freigabe.

## Schritt 1: Ausgabenlimit bei Anthropic setzen

1. In der Anthropic Console (console.anthropic.com) anmelden.
2. Unter den Einstellungen zu Limits bzw. Abrechnung ein niedriges monatliches Ausgabenlimit festlegen, zum Beispiel 5 USD.

**Warum?** Die Funktion nimmt nur Anfragen von deiner Website an. Ein Programm außerhalb des Browsers kann die Herkunft (`Origin`) aber fälschen. Das Limit ist deshalb der echte Schutz vor hohen Kosten.

## Schritt 2: API-Schlüssel als Secret in Supabase eintragen

1. In der Anthropic Console einen API-Schlüssel nur für WERKSTATT24 anlegen.
2. Im Supabase-Dashboard dein Projekt öffnen und dort **Edge Functions → Secrets** aufrufen.
3. Ein neues Secret anlegen:
   - Name: `ANTHROPIC_API_KEY`
   - Wert: der Schlüssel, direkt aus der Anthropic Console einfügen
4. Speichern. Den Schlüssel nirgends sonst ablegen, auch nicht in einer Notiz im Projektordner. Wenn du ihn aufbewahren willst, dann im Passwortmanager.

## Schritt 3: Funktion `chat` anlegen

1. Im Supabase-Dashboard: **Edge Functions → Deploy a new function → Via Editor**.
2. Name: `chat` (genau so, klein geschrieben).
3. Den Beispielcode im Editor löschen und den gesamten Inhalt von `supabase/functions/chat/index.ts` in die Datei `index.ts` kopieren. Die Systemanweisung steckt schon darin, eine zweite Datei ist nicht nötig.
4. Bereitstellen (Deploy).
5. In den Einstellungen der Funktion **„Verify JWT“ ausschalten**. Die Prüfung übernimmt die Funktion selbst (erlaubte Herkunft und Publishable Key).

Die Funktion ist danach unter `https://maqneymolmynclbamlbn.supabase.co/functions/v1/chat` erreichbar. Die Content-Security-Policy der Website erlaubt diese Adresse schon.

## Schritt 4: Testen

1. Lokalen Server starten und eine Shopseite öffnen (`http://127.0.0.1:8765`).
2. Unten rechts auf „Fragen? Chat-Assistent“ klicken. Prüfen, ob der Hinweis erscheint, und dann „Verstanden, Chat starten“ klicken.
3. Die sieben Fragen aus `tests/chatbot-testfragen.md` stellen. Bei jeder Antwort prüfen, ob die Pflichtpunkte drin sind und nichts aus „Darf nicht vorkommen“.
4. Die übrigen Tests aus `tests/funktionstests.md`, Testlauf 20, Abschnitt 20.2 durchgehen und die Ergebnisse dort eintragen.
5. Im Dashboard unter **Edge Functions → chat → Logs** prüfen, dass dort keine Fragen oder Antworten stehen.

Bitte nur erfundene Fragen stellen, keine echten persönlichen Daten.

## Wenn sich die Systemanweisung ändert

`chatbot-regeln.md` und die Konstante `SYSTEMANWEISUNG` in `supabase/functions/chat/index.ts` werden immer gemeinsam geändert. Danach kopierst du `index.ts` erneut in den Editor der Funktion und stellst sie neu bereit.

Mit diesem Befehl prüfst du im Projektordner, ob beide Texte übereinstimmen. Er gibt `gleich` oder `UNTERSCHIEDLICH` aus:

```bash
python3 -I -c "import pathlib,re; t=pathlib.Path('supabase/functions/chat/index.ts').read_text(encoding='utf-8'); m=re.search(r'const SYSTEMANWEISUNG = \x60(.*?)\x60;', t, re.S); print('gleich' if m and m.group(1)==pathlib.Path('chatbot-regeln.md').read_text(encoding='utf-8') else 'UNTERSCHIEDLICH')"
```

## Wenn etwas nicht klappt

| Meldung im Chat | Wahrscheinliche Ursache | Lösung |
|---|---|---|
| „Keine Verbindung zum Chat …“ | Funktion nicht bereitgestellt, falscher Name oder CORS abgelehnt | Name `chat` prüfen, „Verify JWT“ aus, Seite über `http://127.0.0.1:8765` öffnen (nicht `localhost`) |
| „Diese Anfrage ist nicht erlaubt.“ | fremde Herkunft oder falscher Publishable Key | Adresse der Seite und `supabase-config.js` prüfen |
| „Der Chat ist zurzeit nicht verfügbar.“ | Secret fehlt oder Schlüssel ungültig | Schritt 2 wiederholen, Logs der Funktion ansehen |
| „Der Chat ist zurzeit nicht verfügbar.“ und im Log `chat: Sortiment, …` | Produktdaten konnten nicht gelesen werden (Verbindung, Zeitlimit, kein gültiges aktives Produkt) | Website prüfen: Zeigt sie die Produkte? Im Log steht die Art des Fehlers |
| „Gerade gibt es viele Anfragen …“ | Anfragelimit bei Anthropic erreicht | kurz warten |
