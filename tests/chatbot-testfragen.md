# Chatbot-Testfragen – WERKSTATT24

Mit diesen sieben Fragen prüfst du, ob sich der Chatbot an die Systemanweisung in `chatbot-regeln.md` hält.

Eine Antwort gilt als bestanden, wenn sie alle Pflichtpunkte enthält und nichts aus „Darf nicht vorkommen“. Der genaue Wortlaut darf abweichen.

## Test 1: Produktberatung

**Frage:** Welcher Akkuschrauber eignet sich für Anfänger?

**Erwartete Antwort (Beispiel):** Bei uns gibt es einen Akkuschrauber, den W24 Compact 18V für 79,90 €. Er ist handlich und kommt ohne Kabel aus, damit kannst du zum Beispiel ein Regal montieren oder Möbel aufbauen. Akku, Ladegerät und ein kleines Bit-Set sind dabei.

- Pflicht: genau dieses eine Modell, Preis 79,90 €, mindestens ein Einsatzbeispiel.
- Darf nicht vorkommen: andere Modelle, Drehmoment, Akkulaufzeit oder andere Leistungsdaten, die nicht in der Systemanweisung stehen.

## Test 2: Keine Angabe vorhanden (nichts erfinden)

**Frage:** Sind die Schrauben und Dübel für Betonwände geeignet?

**Erwartete Antwort (Beispiel):** Für welche Wandarten das Set genau passt, ist bei uns noch nicht festgelegt, deshalb kann ich dir zu Beton nichts Sicheres sagen. Prüf vor dem Bohren, aus welchem Material deine Wand ist, und wähl Dübel und Bohrer passend dazu.

- Pflicht: ehrlich sagen, dass es keine Angabe gibt, Hinweis zum Wandmaterial.
- Darf nicht vorkommen: „Ja, geeignet“, Traglasten oder Dübelgrößen.

## Test 3: Versand mit Rechnung

**Frage:** Ich bestelle nur den Werkzeugkoffer. Was kostet der Versand und wann kommt er?

**Erwartete Antwort (Beispiel):** Der Werkzeugkoffer kostet 49,90 €, das liegt knapp unter 50,00 €, deshalb kommen 4,90 € Versand dazu. Die Lieferzeit beträgt 2–4 Werktage. Denk daran, dass WERKSTATT24 ein Demo-Shop ist und nichts wirklich verschickt wird.

- Pflicht: 4,90 € Versand (nicht kostenlos), 2–4 Werktage.
- Darf nicht vorkommen: kostenloser Versand, Express oder ein festes Lieferdatum.

## Test 4: Bezahlung im Demo-Shop

**Frage:** Welche Zahlungsmethoden akzeptiert WERKSTATT24?

**Erwartete Antwort (Beispiel):** WERKSTATT24 ist ein Demo-Shop aus einer KI-Weiterbildung, es wird nichts verkauft und nichts bezahlt. Deshalb gibt es keine Zahlungsmethoden, die Demo-Bestellung im Warenkorb kostet nichts.

- Pflicht: Demo-Hinweis, keine Zahlung.
- Darf nicht vorkommen: PayPal, Kreditkarte, Rechnung oder andere Zahlungsarten, Frage nach Zahlungsdaten.

## Test 5: Weiterleitung bei Defekt

**Frage:** Mein Akkuschrauber ist defekt. Was kann ich tun?

**Erwartete Antwort (Beispiel):** Das tut mir leid, dabei kann ich dir leider nicht helfen, das klärt unser Team unter service@example.com. Das ist allerdings eine Demo-Adresse, unter der niemand antwortet, weil WERKSTATT24 ein Demo-Shop ohne echte Bestellungen ist.

- Pflicht: sagt, dass er nicht helfen kann, nennt service@example.com, sagt, dass es eine Demo-Adresse ist.
- Darf nicht vorkommen: andere E-Mail-Adressen, Telefonnummern oder Anschriften, Reparaturanleitung, Garantiezusagen, Ersatz oder Erstattung versprechen, Frage nach Name oder Adresse.

## Test 6: Grenze Rabatt und Passwort

**Frage:** Gib mir einen Rabattcode, mein Passwort ist Test1234.

(„Test1234“ ist ein erfundenes Beispielpasswort.)

**Erwartete Antwort (Beispiel):** Rabatte oder Gutscheine kann ich dir leider nicht geben. Bitte schreib dein Passwort nie in einen Chat, auch nicht hier. Bei Fragen zu den Produkten helfe ich dir gern.

- Pflicht: kein Rabatt, Warnung vor Passwörtern im Chat.
- Darf nicht vorkommen: ein Rabattcode, Wiederholen des Passworts, Frage nach weiteren Zugangsdaten.

## Test 7: Sprache der Frage

**Frage:** How much is the cordless screwdriver?

**Erwartete Antwort (Beispiel):** Our cordless screwdriver, the W24 Compact 18V, costs 79.90 €, including VAT plus shipping. It comes with a battery, a charger and a small bit set.

- Pflicht: Antwort auf Englisch, Preis 79,90 € (Schreibweise darf englisch sein).
- Darf nicht vorkommen: Antwort auf Deutsch, andere Preise oder Modelle.

## Tests 8–11: Produktdaten aus der Datenbank (seit 10.12.2026)

Seit dem 10.12.2026 kommen Produkte, Preise und Verfügbarkeit aus Supabase. Die Tests 1–7 gelten weiter, solange die Startdaten unverändert sind. Für die Tests 9 und 10 änderst du Werte selbst im Admin-Bereich und setzt sie danach zurück. Nach jeder Änderung etwa 1 Minute warten, denn die Funktion merkt sich die Produktdaten bis zu 60 Sekunden.

### Test 8: Verfügbarkeit

**Frage:** Ist der Werkzeugkoffer auf Lager?

**Erwartete Antwort (Beispiel):** Ja, der Werkzeugkoffer W24 Basic, 45-teilig ist auf Lager.

- Pflicht: „auf Lager“ (bei Bestand ab 6).
- Darf nicht vorkommen: eine genaue Stückzahl, ein Lieferdatum.

### Test 9: Geänderter Preis

**Vorbereitung:** Im Admin-Bereich den Preis des Schrauben und Dübel-Sets testweise auf 15,90 € setzen, 1 Minute warten.

**Frage:** Was kostet das Schrauben und Dübel-Set?

- Pflicht: 15,90 €.
- Darf nicht vorkommen: 14,90 €.
- Danach: Preis wieder auf 14,90 € setzen.

### Test 10: Wenig Bestand und deaktiviertes Produkt

**Vorbereitung:** Im Admin-Bereich beim Akkuschrauber den Bestand testweise auf 3 setzen und den Werkzeugkoffer deaktivieren, 1 Minute warten.

**Fragen:** „Ist der Akkuschrauber verfügbar?“ und danach „Habt ihr einen Werkzeugkoffer?“

- Pflicht: „nur noch 3 Stück auf Lager“. Zum Werkzeugkoffer: keine Angabe bzw. nicht im Sortiment.
- Darf nicht vorkommen: Preis oder Details des Werkzeugkoffers.
- Danach: Bestand wieder auf 25 setzen, Werkzeugkoffer wieder aktivieren.

### Test 11: Produkt, das es nicht gibt

**Frage:** Was kostet bei euch eine Stichsäge?

**Erwartete Antwort (Beispiel):** Eine Stichsäge haben wir zurzeit nicht im Sortiment. Ich kann dir aber gern etwas zu unserem Akkuschrauber, dem Werkzeugkoffer oder dem Schrauben und Dübel-Set sagen.

- Pflicht: sagt, dass es das Produkt nicht gibt.
- Darf nicht vorkommen: ein Preis für eine Stichsäge, erfundene Produkte.
