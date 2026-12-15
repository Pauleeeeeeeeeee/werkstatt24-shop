# Spracheingabe im Chat – technische Dokumentation

Stand: 15.12.2026 · Projekt: WERKSTATT24 (fiktiver Demo-Shop, Lernprojekt)

## 1. Zweck und Umfang

Kundinnen und Kunden können ihre Frage im Chat **einsprechen statt tippen**. Das Gesprochene erscheint als Text im Eingabefeld. Danach läuft alles wie bei einer getippten Frage: Man drückt selbst auf „Senden“, und der Chat-Assistent antwortet wie gewohnt.

| Gehört dazu | Gehört nicht dazu |
|---|---|
| Speech-to-Text über die Spracherkennung des Browsers | Vorlesen der Antwort (Text-to-Speech) |
| Text ins Eingabefeld, prüfen, selbst senden | automatisches Senden |
| Hinweis vor dem Chatstart, Abschnitt in der Datenschutzerklärung | Speichern von Audio oder Text |
| verständliche Fehlermeldungen | Zählung im Chat-Protokoll oder in der Statistik |

**Kosten:** keine. Es gibt keinen neuen Dienst, keinen API-Schlüssel und keine Änderung an Supabase.

**Warum Speech-to-Text vor dem Chat?** Das Sprachmodell Claude nimmt über die Programmierschnittstelle kein Audio an, nur Text und Bilder (Recherche vom 15.12.2026). Deshalb wird die Sprache zuerst im Browser in Text umgewandelt. Danach geht derselbe Text an dieselbe Funktion `chat` wie bisher.

## 2. Ablauf

```mermaid
sequenceDiagram
    actor K as Kundin / Kunde
    participant C as chat.js (Seite)
    participant B as Spracherkennung des Browsers
    participant H as Dienst des Browser-Herstellers (je nach Browser)
    participant F as Supabase-Funktion „chat“
    participant A as Claude (Anthropic)

    K->>C: Klick auf „Frage einsprechen“
    C->>B: recognition.start() (lang de-DE)
    B-->>K: Browser fragt nach dem Mikrofon (nur beim ersten Mal)
    K->>B: spricht die Frage
    B-->>H: Aufnahme (nur wenn der Browser einen Server nutzt)
    H-->>B: erkannter Text
    B-->>C: onresult: Zwischen- und Endergebnisse (nur Text)
    C->>C: Text ins Eingabefeld, Zeichenzähler aktualisieren
    B-->>C: onend nach einer Sprechpause
    K->>C: prüft und korrigiert den Text, drückt „Senden“
    C->>F: POST /functions/v1/chat (wie bei getippter Frage)
    F->>A: Nachrichten + Systemanweisung + Produktdaten
    A-->>F: Antwort
    F-->>C: Antwort
    C-->>K: Antwort im Chatverlauf
```

Kurz gesagt: **Sprache → Browser → Text im Feld → (Mensch prüft) → Senden → bestehender Chat.**

## 3. Browser-Unterstützung

Die Website prüft nur, ob die Schnittstelle vorhanden ist (`window.SpeechRecognition` oder `window.webkitSpeechRecognition`). Wenn nicht, gibt es **keinen Knopf und keinen Zusatzhinweis**, und Tippen funktioniert wie bisher.

| Browser | Erwartung | Geprüft |
|---|---|---|
| Chrome (Desktop) | Knopf vorhanden, Erkennung funktioniert | ja, von mir lokal mit echtem Mikrofon am 15.12.2026 |
| Edge | Knopf vorhanden | nicht eigens geprüft |
| Firefox | kein Knopf (Schnittstelle in der normalen Einstellung nicht vorhanden) | Annahme laut Recherche |
| Safari | Knopf vermutlich vorhanden | nicht geprüft |
| Brave und andere Chromium-Browser | Schnittstelle kann vorhanden sein, die Erkennung scheitert aber teils mit dem Fehler `network` → Meldung „zurzeit nicht verfügbar, bitte tippe“ | Annahme |

Voraussetzung ist ein **sicherer Kontext** (HTTPS oder `127.0.0.1`). Beides ist gegeben: lokal `http://127.0.0.1:8765`, online GitHub Pages über HTTPS.

**CSP:** unverändert. Die Seite selbst baut keine neue Verbindung auf, denn die Verbindung zum Erkennungsdienst stellt der Browser her. Das ist in Chrome lokal bestätigt.

## 4. Datenfluss und Datenschutz

| Was | Wo | Gespeichert? |
|---|---|---|
| Sprachaufnahme | im Browser, je nach Browser beim Erkennungsdienst des Herstellers | bei WERKSTATT24 **nein**, beim Hersteller nach dessen Bestimmungen [ZU PRÜFEN] |
| erkannter Text | im Eingabefeld (Arbeitsspeicher der Seite) | **nein** |
| gesendete Frage | wie bisher: Funktion `chat` → Anthropic | wie bisher (siehe Datenschutzerklärung Nr. 6 und 8) |
| „gesprochen oder getippt?“ | nirgends | **nein** |

- **Neuer Empfänger:** Je nach Browser ist es der Hersteller (zum Beispiel Google bei Chrome). WERKSTATT24 beauftragt ihn nicht, er ist trotzdem beteiligt.
- **Belegt** ist laut MDN (abgerufen am 15.12.2026) nur: Der Browser entscheidet, wo die Erkennung stattfindet, auf einem Server oder auf dem Gerät. Eigene Angaben von Google zur Spracherkennung in Chrome waren nicht auffindbar: Die Chrome-Datenschutzhinweise sind zurückgezogen, das Whitepaper ist leer. Deshalb steht in Chat und Datenschutzerklärung „**kann** gesendet werden“, und die Herstellerangaben sind [ZU PRÜFEN].
- **Hinweis im Chat:** Er erscheint vor dem Chatstart, nur wenn die Spracheingabe verfügbar ist. Er nennt Freiwilligkeit, den Browser-Hersteller, ein mögliches Drittland, „keine Aufnahme bei WERKSTATT24“ und „keine persönlichen Daten“, dazu einen Link auf `datenschutz.html#spracheingabe`.
- **Datenschutzerklärung:** Abschnitt „7. Spracheingabe im Chat“ (`#spracheingabe`).
- **Keine Daten im Browser-Speicher:** kein neuer LocalStorage- oder SessionStorage-Schlüssel.

## 5. Wichtige Stellen im Code

Alles steht in `website/js/chat.js`, die Gestaltung in `website/css/style.css` (Abschnitt „Spracheingabe“). Die Zeilenangaben gelten für den Stand vom 15.12.2026.

| Stelle | Aufgabe |
|---|---|
| `var Erkennung = …` (ca. Zeile 112) | Funktionserkennung. Ohne Schnittstelle gibt es weder Hinweisabsatz noch Knopf. |
| Hinweisabsatz direkt danach | zusätzlicher Absatz im Start-Hinweis mit Link auf `#spracheingabe` |
| `var sprechen = null` (ca. Zeile 155) | Knopf „Frage einsprechen“ in `div.chat-knoepfe` vor „Senden“ |
| `sperre(an)` | Beim Senden wird eine laufende Aufnahme abgebrochen, und der Sprachknopf ist gesperrt (`aria-disabled`), solange der Assistent schreibt. |
| `sprachFehlertext(code)` | übersetzt die Fehlercodes der Schnittstelle ins Deutsche (siehe Abschnitt 6) |
| `sprechKnopf(aktiv)` | wechselt die Beschriftung („Frage einsprechen“ ↔ „Aufnahme beenden“) und die Klasse `chat-aufnahme` (roter Knopf mit Punkt) |
| `spracheStarten()` | erzeugt die Erkennung mit `lang = "de-DE"`, `interimResults = true`, `continuous = false`, `maxAlternatives = 1` und setzt `onresult`, `onerror` und `onend` |
| `onresult` | setzt aus allen Ergebnissen den Text zusammen und hängt ihn an den vorhandenen Feldinhalt an, höchstens 500 Zeichen, nur über `feld.value` |
| `onend` | setzt den Knopf zurück, zeigt „Fertig. Prüf den Text …“ oder eine Fehlermeldung und setzt den Fokus ins Feld (Cursor ans Ende) |
| `spracheBeenden(abbrechen)` | `false`: `stop()`, das Gesprochene bleibt erhalten. `true`: `abort()`, verspätete Ergebnisse werden verworfen. |
| Aufrufe von `spracheBeenden(true)` | in `schliessenFenster()` (auch bei Escape), `sperre(true)` (Senden), beim Öffnen des Kontaktformulars, bei `pagehide` und bei `visibilitychange` (Tab im Hintergrund) |

**Bewusste Entscheidungen**

- **Nie automatisch senden.** `absenden()` ist unverändert. Gesendet wird nur, was im Feld steht, nachdem die Kundin oder der Kunde es gesehen hat.
- **Wächter `erkennung !== e`:** Jeder Ereignis-Handler prüft, ob er noch zur aktuellen Aufnahme gehört. So landen nach einem Abbruch keine verspäteten Ergebnisse im Feld.
- **Kein `aria-pressed`.** Der Knopf ändert seine Beschriftung. Beides zusammen würde ein Screenreader widersprüchlich vorlesen, etwa „Aufnahme beenden, gedrückt“. Den Zustand sagt die vorhandene Statuszeile (`role="status"`) an.
- **Ausgabe nur als Text** (`feld.value`, `textContent`), nie als HTML.

## 6. Fehlercodes und Meldungen

| Code der Schnittstelle | Bedeutung | Meldung im Chat |
|---|---|---|
| `not-allowed` | Mikrofon verweigert | „Kein Zugriff auf das Mikrofon. Du kannst ihn in den Einstellungen deines Browsers erlauben oder deine Frage tippen.“ |
| `service-not-allowed` | Browser erlaubt die Erkennung nicht | „Die Spracheingabe ist in diesem Browser nicht erlaubt. Bitte tippe deine Frage.“ |
| `audio-capture` | kein Mikrofon | „Kein Mikrofon gefunden. Bitte prüf dein Mikrofon oder tippe deine Frage.“ |
| `no-speech` (oder nichts erkannt) | nichts gehört | „Ich habe nichts gehört. Versuch es noch einmal oder tippe deine Frage.“ |
| `network` | Erkennungsdienst nicht erreichbar | „Die Spracheingabe ist zurzeit nicht verfügbar (keine Verbindung zum Erkennungsdienst deines Browsers). Bitte tippe deine Frage.“ |
| `language-not-supported` | kein Deutsch | „Dein Browser kann hier kein Deutsch erkennen. Bitte tippe deine Frage.“ |
| `aborted` | eigener Abbruch (Schließen, Senden …) | keine Meldung |
| alles andere, Fehler beim Start | – | „Die Spracheingabe hat nicht geklappt. Versuch es noch einmal oder tippe deine Frage.“ |

## 7. Grenzen

- Die Erkennungsqualität hängt vom Browser ab, etwa bei Dialekten, Fachbegriffen, Produktnamen wie „W24“ und Hintergrundgeräuschen. Deshalb prüft man den Text vor dem Senden.
- Wenn der Browser einen Server nutzt, funktioniert die Erkennung nicht offline.
- Firefox bietet die Funktion in der normalen Einstellung nicht an.
- Eine Aufnahme dauert bis zur ersten Sprechpause (`continuous = false`). Für längere Fragen spricht man noch einmal, der Text wird angehängt.
- WERKSTATT24 hat keinen Einfluss darauf, was der Browser-Hersteller mit der Aufnahme macht.

## 8. Tests

Das Protokoll steht in `tests/funktionstests.md`, Testlauf 25.

- **Simuliert** (nachgebaute Spracherkennung im Browser, ohne Mikrofon und ohne Netz):
  - normaler Ablauf und Beenden per Knopf
  - alle Fehlercodes
  - 500-Zeichen-Grenze
  - HTML nur als Text
  - Abbruch bei Schließen, Escape, Tab-Wechsel und Senden
  - Enter während der Aufnahme sendet genau den sichtbaren Text
  - Browser ohne Schnittstelle zeigt keinen Knopf
  - 320 px ohne seitliches Scrollen
  - kein Netzwerkzugriff beim Sprechen, kein Speichereintrag
- **Manuell** mit echtem Mikrofon in Chrome, lokal: Frage einsprechen, Text im Feld, kein automatisches Senden, Antwort nach „Senden“, Meldung bei verweigertem Mikrofon.
- **Nach der Veröffentlichung:** derselbe Test online auf GitHub Pages.
- **Testdaten:** nur erfundene Fragen einsprechen, zum Beispiel „Wie lange dauert der Versand?“.

## 9. Ideen für später (siehe `TODO.md`)

- **Erkennung auf dem Gerät** (`processLocally = true`, laut MDN experimentell, in Chrome und Edge ab Version 139): Weder Audio noch Text gehen an einen Dienst. Dafür muss einmalig ein Sprachpaket geladen werden, und die Browser-Unterstützung ist noch uneinheitlich.
- **Antwort vorlesen** (Text-to-Speech über `speechSynthesis`): Auch dabei können bei Online-Stimmen Texte an den Hersteller gehen.

## Quellen (abgerufen am 15.12.2026)

- MDN, Using the Web Speech API: https://developer.mozilla.org/en-US/docs/Web/API/Web_Speech_API/Using_the_Web_Speech_API
- MDN, SpeechRecognition.processLocally: https://developer.mozilla.org/docs/Web/API/SpeechRecognition/processLocally
- Microsoft Learn, Speech Recognition API in Microsoft Edge (lokales Modell): https://learn.microsoft.com/en-us/microsoft-edge/web-platform/speech-recognition-api
- Google Chrome Privacy Notice (zurückgezogen, verweist auf die Hilfe): https://www.google.com/chrome/privacy/
