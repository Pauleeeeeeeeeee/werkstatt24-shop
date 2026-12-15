/* KI-Chat-Assistent (nur Shopseiten).
   - Baut das Chatfenster komplett per JavaScript auf. Ohne JavaScript gibt es keinen Chat.
   - Vor der ersten Frage steht ein Hinweis (KI, keine persönlichen Daten, keine Speicherung).
   - Fragt die Supabase-Funktion "chat" (nur Header apikey mit dem Publishable Key).
   - Der Verlauf liegt nur im Arbeitsspeicher dieser Seite: kein LocalStorage, kein SessionStorage.
   - Höchstens 500 Zeichen pro Frage, mitgeschickt werden die letzten 10 Nachrichten.
   - Gesprächs-ID: beim Start des Chats eine zufällige UUID (Version 4), nur im Arbeitsspeicher.
     Sie wird bei jeder Frage mitgeschickt, damit das Chat-Protokoll Anfragen eines Gesprächs
     zusammenzählen kann. Kein Bezug zu Konto, Statistik oder IP-Adresse. Neu laden = neues Gespräch.
   - Ausgabe nur mit textContent. Keine Statistikereignisse.
   - Meldet die Funktion kontaktformular: true, erscheint unter dem Verlauf ein Kontaktformular.
     Es sendet direkt an die Tabelle kontaktanfragen (nur anlegen, nur Header apikey,
     Prefer: return=minimal). Die Eingaben liegen nur im Formular, nicht im Chatverlauf,
     werden nicht an Claude geschickt und beim Verlassen der Seite gelöscht.
   - Spracheingabe (seit 15.12.2026): Knopf „Frage einsprechen“, nur wenn der Browser die
     Web Speech API anbietet. Der erkannte Text kommt nur ins Eingabefeld, gesendet wird nie
     automatisch. Die Aufnahme verarbeitet der Browser-Hersteller, die Seite erhält nur Text
     und speichert nichts. Ausführlich: docs/sprachfunktion.md */
(function () {
  "use strict";

  var MAX_ZEICHEN = 500;
  var MAX_NACHRICHTEN = 10;
  var ZEITLIMIT_MS = 20000;
  var KONTAKT_ZEITLIMIT_MS = 8000;
  // Gleiche Werte und Grenzen wie die Prüfregeln von kontaktanfragen in supabase/chat.sql
  var ANLIEGEN = [
    ["bestellung", "Bestellung"],
    ["reklamation", "Reklamation oder Defekt"],
    ["konto", "Anmeldung oder Konto"],
    ["sonstiges", "Sonstiges"]
  ];
  var NAME_MIN = 2, NAME_MAX = 100, EMAIL_MAX = 254, NACHRICHT_MIN = 10, NACHRICHT_MAX = 1000;
  var EMAIL_MUSTER = /^[a-z0-9._%+-]+@example\.com$/;

  var konfig = window.WERKSTATT24_SUPABASE;
  if (!konfig || typeof konfig.url !== "string" || typeof konfig.publishableKey !== "string" ||
      !/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(konfig.url) ||
      konfig.publishableKey.indexOf("sb_publishable_") !== 0) {
    return; // ohne gültige Konfiguration kein Chat
  }
  var ADRESSE = konfig.url + "/functions/v1/chat";
  var KONTAKT_ADRESSE = konfig.url + "/rest/v1/kontaktanfragen";

  // Link zur Datenschutzerklärung aus der Fußzeile übernehmen (Startseite: datenschutz.html, Produktseiten: ../datenschutz.html)
  var dsLink = document.querySelector('.fuss a[href$="datenschutz.html"]');
  var dsSeite = dsLink ? dsLink.getAttribute("href") : "datenschutz.html";
  var dsZiel = dsSeite + "#chat";

  var verlauf = []; // [{rolle: "user"|"assistant", text}]
  var gespraechId = null; // zufällige UUID v4, nur im Arbeitsspeicher

  // Zufällige UUID Version 4. crypto.randomUUID gibt es nur in sicheren Kontexten
  // (https, 127.0.0.1); sonst dieselbe Form aus crypto.getRandomValues.
  function neueGespraechId() {
    if (window.crypto && typeof window.crypto.randomUUID === "function") {
      return window.crypto.randomUUID();
    }
    var b = new Uint8Array(16);
    window.crypto.getRandomValues(b);
    b[6] = (b[6] & 0x0f) | 0x40; // Version 4
    b[8] = (b[8] & 0x3f) | 0x80; // Variante 10xx
    var h = [];
    for (var i = 0; i < 16; i++) { h.push((b[i] + 0x100).toString(16).slice(1)); }
    return h.slice(0, 4).join("") + "-" + h.slice(4, 6).join("") + "-" + h.slice(6, 8).join("") +
      "-" + h.slice(8, 10).join("") + "-" + h.slice(10, 16).join("");
  }
  var laeuft = false;
  var abbruch = null;

  function el(tag, klasse, text) {
    var e = document.createElement(tag);
    if (klasse) { e.className = klasse; }
    if (text) { e.textContent = text; }
    return e;
  }

  // ----- Aufbau -----
  var knopf = el("button", "chat-knopf", "Fragen? Chat-Assistent");
  knopf.type = "button";
  knopf.setAttribute("aria-expanded", "false");
  knopf.setAttribute("aria-controls", "chat-fenster");

  var fenster = el("section", "chat-fenster");
  fenster.id = "chat-fenster";
  fenster.setAttribute("role", "dialog");
  fenster.setAttribute("aria-labelledby", "chat-titel");
  fenster.hidden = true;

  var kopf = el("div", "chat-kopf");
  var titel = el("h2", "chat-titel", "Chat-Assistent");
  titel.id = "chat-titel";
  var schliessen = el("button", "chat-schliessen", "Schließen");
  schliessen.type = "button";
  kopf.appendChild(titel);
  kopf.appendChild(schliessen);

  // Hinweis vor der ersten Frage
  var hinweis = el("div", "chat-hinweis");
  hinweis.appendChild(el("p", null, "Du chattest mit einer KI (Claude von Anthropic). Ihre Antworten können Fehler enthalten."));
  hinweis.appendChild(el("p", null, "Gib keine persönlichen Daten ein, also keine Namen, Adressen, Passwörter oder Bestellnummern."));
  var speicher = el("p", null, "Dein Chat wird nicht gespeichert: Er ist weg, sobald du die Seite neu lädst oder wechselst. Zur Beantwortung werden deine Fragen an Supabase und Anthropic übermittelt, mehr dazu in der ");
  var dsA = el("a", null, "Datenschutzerklärung");
  dsA.href = dsZiel;
  speicher.appendChild(dsA);
  speicher.appendChild(document.createTextNode("."));
  hinweis.appendChild(speicher);

  // Spracheingabe nur, wenn der Browser eine Spracherkennung anbietet (Web Speech API).
  // Die Aufnahme verarbeitet der Browser bzw. dessen Hersteller, die Seite bekommt nur Text.
  // Ausführlich: docs/sprachfunktion.md
  var Erkennung = window.SpeechRecognition || window.webkitSpeechRecognition || null;
  if (typeof Erkennung !== "function") { Erkennung = null; }
  if (Erkennung) {
    var sprachHinweis = el("p", null, "Du kannst deine Frage auch einsprechen (freiwillig). Die Erkennung übernimmt dann dein Browser. Je nach Browser kann die Aufnahme dafür an einen Dienst des Herstellers gesendet werden (zum Beispiel Google bei Chrome), möglicherweise außerhalb der EU. WERKSTATT24 erhält und speichert keine Aufnahme. Bitte sprich keine persönlichen Daten ein. Mehr dazu in der ");
    var dsSprache = el("a", null, "Datenschutzerklärung");
    dsSprache.href = dsSeite + "#spracheingabe";
    sprachHinweis.appendChild(dsSprache);
    sprachHinweis.appendChild(document.createTextNode("."));
    hinweis.appendChild(sprachHinweis);
  }

  var starten = el("button", "button", "Verstanden, Chat starten");
  starten.type = "button";
  hinweis.appendChild(starten);

  // Chatbereich (erst nach dem Hinweis sichtbar)
  var chat = el("div", "chat-bereich");
  chat.hidden = true;
  var log = el("div", "chat-log");
  log.setAttribute("role", "log");
  log.setAttribute("aria-live", "polite");
  log.setAttribute("aria-label", "Chatverlauf");
  log.tabIndex = 0;

  var status = el("p", "chat-status");
  status.setAttribute("role", "status");

  var eingabeZeile = el("div", "chat-eingabe");
  var label = el("label", null, "Deine Frage");
  label.htmlFor = "chat-frage";
  var feld = document.createElement("textarea");
  feld.id = "chat-frage";
  feld.rows = 3;
  feld.maxLength = MAX_ZEICHEN;
  feld.setAttribute("aria-describedby", "chat-zaehler");
  var zaehler = el("p", "chat-zaehler", "0/" + MAX_ZEICHEN + " Zeichen");
  zaehler.id = "chat-zaehler";
  var senden = el("button", "button", "Senden");
  senden.type = "button";
  eingabeZeile.appendChild(label);
  eingabeZeile.appendChild(feld);
  eingabeZeile.appendChild(zaehler);
  var knoepfe = el("div", "chat-knoepfe");
  var sprechen = null; // Knopf „Frage einsprechen“, nur mit Spracherkennung
  if (Erkennung) {
    sprechen = el("button", "button-zweit chat-sprechen", "Frage einsprechen");
    sprechen.type = "button";
    knoepfe.appendChild(sprechen);
  }
  knoepfe.appendChild(senden);
  eingabeZeile.appendChild(knoepfe);

  // Platz für das Kontaktformular (wird erst bei Bedarf gefüllt)
  var kontaktPlatz = el("div", "chat-kontakt");
  kontaktPlatz.hidden = true;

  chat.appendChild(log);
  chat.appendChild(status);
  chat.appendChild(kontaktPlatz);
  chat.appendChild(eingabeZeile);

  fenster.appendChild(kopf);
  fenster.appendChild(hinweis);
  fenster.appendChild(chat);

  var huelle = el("div", "chat");
  huelle.appendChild(fenster);
  huelle.appendChild(knopf);
  document.body.appendChild(huelle);

  // ----- Verhalten -----
  function oeffnen() {
    fenster.hidden = false;
    knopf.setAttribute("aria-expanded", "true");
    if (chat.hidden) { starten.focus(); }
    else if (kontakt) { kontakt.name.focus(); }
    else { feld.focus(); }
  }

  function schliessenFenster() {
    spracheBeenden(true);
    fenster.hidden = true;
    knopf.setAttribute("aria-expanded", "false");
    knopf.focus();
  }

  knopf.addEventListener("click", function () {
    if (fenster.hidden) { oeffnen(); } else { schliessenFenster(); }
  });
  schliessen.addEventListener("click", schliessenFenster);
  fenster.addEventListener("keydown", function (e) {
    if (e.key === "Escape") { e.stopPropagation(); schliessenFenster(); }
  });

  starten.addEventListener("click", function () {
    if (!gespraechId) { gespraechId = neueGespraechId(); }
    hinweis.hidden = true;
    chat.hidden = false;
    feld.focus();
  });

  function zaehlerAktualisieren() {
    zaehler.textContent = feld.value.length + "/" + MAX_ZEICHEN + " Zeichen";
  }
  feld.addEventListener("input", zaehlerAktualisieren);

  // Enter sendet, Umschalt+Enter macht eine neue Zeile
  feld.addEventListener("keydown", function (e) {
    if (e.key === "Enter" && !e.shiftKey && !e.isComposing) {
      e.preventDefault();
      absenden();
    }
  });
  senden.addEventListener("click", absenden);

  function zeige(rolle, text) {
    var zeile = el("div", "chat-nachricht chat-" + (rolle === "user" ? "kunde" : "bot"));
    zeile.appendChild(el("span", "nur-leser", rolle === "user" ? "Du: " : "Assistent: "));
    zeile.appendChild(document.createTextNode(text));
    log.appendChild(zeile);
    log.scrollTop = log.scrollHeight;
  }

  function sperre(an) {
    if (an) { spracheBeenden(true); } // gesendet wird nur, was im Feld stand
    laeuft = an;
    senden.setAttribute("aria-disabled", an ? "true" : "false");
    if (sprechen) { sprechen.setAttribute("aria-disabled", an ? "true" : "false"); }
    status.textContent = an ? "Der Assistent schreibt …" : "";
  }

  // ----- Spracheingabe -----
  // Der erkannte Text kommt nur ins Eingabefeld. Gesendet wird nie automatisch, erst mit „Senden“.
  var erkennung = null; // laufende Spracherkennung oder null

  function sprachFehlertext(code) {
    switch (code) {
      case "not-allowed":
        return "Kein Zugriff auf das Mikrofon. Du kannst ihn in den Einstellungen deines Browsers erlauben oder deine Frage tippen.";
      case "service-not-allowed":
        return "Die Spracheingabe ist in diesem Browser nicht erlaubt. Bitte tippe deine Frage.";
      case "audio-capture":
        return "Kein Mikrofon gefunden. Bitte prüf dein Mikrofon oder tippe deine Frage.";
      case "no-speech":
        return "Ich habe nichts gehört. Versuch es noch einmal oder tippe deine Frage.";
      case "network":
        return "Die Spracheingabe ist zurzeit nicht verfügbar (keine Verbindung zum Erkennungsdienst deines Browsers). Bitte tippe deine Frage.";
      case "language-not-supported":
        return "Dein Browser kann hier kein Deutsch erkennen. Bitte tippe deine Frage.";
      default:
        return "Die Spracheingabe hat nicht geklappt. Versuch es noch einmal oder tippe deine Frage.";
    }
  }

  function sprechKnopf(aktiv) {
    if (!sprechen) { return; }
    sprechen.textContent = aktiv ? "Aufnahme beenden" : "Frage einsprechen";
    sprechen.classList.toggle("chat-aufnahme", aktiv);
  }

  function spracheStarten() {
    if (!Erkennung || erkennung || laeuft) { return; }
    var e;
    try { e = new Erkennung(); } catch (x) { status.textContent = sprachFehlertext(""); return; }
    e.lang = "de-DE";
    e.interimResults = true;   // Zwischenergebnisse live im Feld zeigen
    e.continuous = false;      // nach einer Sprechpause endet die Aufnahme von selbst
    e.maxAlternatives = 1;

    var basis = feld.value.replace(/\s+$/, ""); // vorhandener Text bleibt, Gesprochenes wird angehängt
    var fehlerCode = null;
    var erkannt = false;

    e.onresult = function (ev) {
      if (erkennung !== e) { return; }
      var text = "";
      for (var i = 0; i < ev.results.length; i++) {
        var t = ev.results[i] && ev.results[i][0] ? ev.results[i][0].transcript : "";
        if (typeof t === "string") { text += t; }
      }
      text = text.replace(/\s+/g, " ").trim();
      if (!text) { return; }
      erkannt = true;
      var neu = basis ? basis + " " + text : text;
      if (neu.length > MAX_ZEICHEN) {
        neu = neu.slice(0, MAX_ZEICHEN);
        status.textContent = "Deine Frage ist zu lang, sie wurde bei " + MAX_ZEICHEN + " Zeichen abgeschnitten.";
      }
      feld.value = neu; // nur als Wert, nie als HTML
      zaehlerAktualisieren();
    };
    e.onerror = function (ev) {
      if (erkennung !== e) { return; }
      fehlerCode = ev && typeof ev.error === "string" ? ev.error : "";
    };
    e.onend = function () {
      if (erkennung !== e) { return; }
      erkennung = null;
      sprechKnopf(false);
      if (fehlerCode && fehlerCode !== "aborted") {
        status.textContent = sprachFehlertext(fehlerCode);
      } else if (erkannt) {
        if (status.textContent.indexOf("abgeschnitten") < 0) {
          status.textContent = "Fertig. Prüf den Text und drück auf „Senden“.";
        }
      } else {
        status.textContent = sprachFehlertext("no-speech");
      }
      if (!fenster.hidden && !eingabeZeile.hidden) {
        feld.focus();
        feld.setSelectionRange(feld.value.length, feld.value.length);
      }
    };

    try {
      e.start();
    } catch (x) {
      status.textContent = sprachFehlertext("");
      return;
    }
    erkennung = e;
    sprechKnopf(true);
    status.textContent = "Ich höre zu … Sprich jetzt deine Frage.";
  }

  // abbrechen = true: sofort beenden, Ergebnis verwerfen (Senden, Schließen, Seitenwechsel)
  // abbrechen = false: Aufnahme beenden, das bisher Gesprochene bleibt im Feld
  function spracheBeenden(abbrechen) {
    if (!erkennung) { return; }
    var e = erkennung;
    if (abbrechen) {
      erkennung = null;
      sprechKnopf(false);
      if (status.textContent.indexOf("Ich höre zu") === 0) { status.textContent = ""; }
      try { e.abort(); } catch (x) { /* schon beendet */ }
    } else {
      try { e.stop(); } catch (x) { /* schon beendet */ }
    }
  }

  if (sprechen) {
    sprechen.addEventListener("click", function () {
      if (laeuft) { return; }
      if (erkennung) { spracheBeenden(false); } else { spracheStarten(); }
    });
    document.addEventListener("visibilitychange", function () {
      if (document.hidden) { spracheBeenden(true); }
    });
  }

  function absenden() {
    if (laeuft) { return; }
    var frage = feld.value.trim();
    if (!frage) {
      status.textContent = "Bitte schreib zuerst eine Frage.";
      feld.focus();
      return;
    }
    if (frage.length > MAX_ZEICHEN) {
      status.textContent = "Deine Frage ist zu lang. Erlaubt sind höchstens " + MAX_ZEICHEN + " Zeichen.";
      feld.focus();
      return;
    }

    verlauf.push({ rolle: "user", text: frage });
    zeige("user", frage);
    feld.value = "";
    zaehlerAktualisieren();
    sperre(true);

    abbruch = new AbortController();
    var timer = setTimeout(function () { abbruch.abort(); }, ZEITLIMIT_MS);

    fetch(ADRESSE, {
      method: "POST",
      headers: { "Content-Type": "application/json", "apikey": konfig.publishableKey },
      body: JSON.stringify({ nachrichten: verlauf.slice(-MAX_NACHRICHTEN), gespraech_id: gespraechId }),
      signal: abbruch.signal,
      credentials: "omit",
      cache: "no-store"
    })
      .then(function (r) {
        return r.json().catch(function () { return {}; }).then(function (daten) {
          return { ok: r.ok, daten: daten };
        });
      })
      .then(function (e) {
        var antwort = e.daten && typeof e.daten.antwort === "string" ? e.daten.antwort.trim() : "";
        if (e.ok && antwort) {
          verlauf.push({ rolle: "assistant", text: antwort.slice(0, 1000) });
          zeige("assistant", antwort);
          if (e.daten.kontaktformular === true) { zeigeKontaktformular(e.daten.anliegen); }
        } else {
          verlauf.pop(); // Frage ohne Antwort nicht im Verlauf behalten
          var meldung = e.daten && typeof e.daten.fehler === "string" ? e.daten.fehler : "Der Chat ist zurzeit nicht verfügbar.";
          zeige("assistant", meldung);
        }
      })
      .catch(function (fehler) {
        verlauf.pop();
        zeige("assistant", fehler && fehler.name === "AbortError"
          ? "Die Antwort hat zu lange gedauert. Bitte versuch es noch einmal."
          : "Keine Verbindung zum Chat. Bitte prüf deine Internetverbindung und versuch es noch einmal.");
      })
      .then(function () {
        clearTimeout(timer);
        abbruch = null;
        sperre(false);
        if (!fenster.hidden) { (kontakt ? kontakt.name : feld).focus(); }
      });
  }

  // ----- Kontaktformular -----
  var kontakt = null;        // Felder des offenen Formulars oder null
  var kontaktAbbruch = null; // laufende Sendung

  function feldBlock(id, text, eingabe, hinweisText) {
    var block = el("div", "feld");
    var lab = el("label", null, text);
    lab.htmlFor = id;
    block.appendChild(lab);
    var beschr = [];
    if (hinweisText) {
      var h = el("p", "feld-hinweis", hinweisText);
      h.id = id + "-hinweis";
      block.appendChild(h);
      beschr.push(h.id);
    }
    eingabe.id = id;
    if (beschr.length) { eingabe.setAttribute("aria-describedby", beschr.join(" ")); }
    block.appendChild(eingabe);
    return block;
  }

  function zeigeKontaktformular(anliegen) {
    if (kontakt) { return; } // schon offen: Eingaben nicht überschreiben
    var vorwahl = ANLIEGEN.some(function (a) { return a[0] === anliegen; }) ? anliegen : "sonstiges";

    var form = el("form", "chat-formular");
    form.method = "post";
    form.noValidate = true;
    form.setAttribute("aria-labelledby", "chat-kf-titel");

    var kfTitel = el("h3", "chat-kf-titel", "Kontaktformular");
    kfTitel.id = "chat-kf-titel";
    form.appendChild(kfTitel);
    form.appendChild(el("p", "chat-kf-hinweis",
      "Demo: Bitte trag nur erfundene Testdaten ein, zum Beispiel „Erika Beispiel“ und „erika@example.com“. Niemand bearbeitet die Anfrage wirklich."));

    var fehlerBox = el("div", "formular-fehler");
    fehlerBox.setAttribute("role", "alert");
    fehlerBox.tabIndex = -1;
    form.appendChild(fehlerBox);

    var name = document.createElement("input");
    name.type = "text";
    name.autocomplete = "name";
    name.maxLength = NAME_MAX;
    form.appendChild(feldBlock("chat-kf-name", "Name", name));

    var email = document.createElement("input");
    email.type = "email";
    email.autocomplete = "email";
    email.maxLength = EMAIL_MAX;
    email.setAttribute("inputmode", "email");
    form.appendChild(feldBlock("chat-kf-email", "E-Mail", email, "Nur erfundene Adressen mit @example.com."));

    var auswahl = document.createElement("select");
    ANLIEGEN.forEach(function (a) {
      var o = el("option", null, a[1]);
      o.value = a[0];
      if (a[0] === vorwahl) { o.selected = true; }
      auswahl.appendChild(o);
    });
    form.appendChild(feldBlock("chat-kf-anliegen", "Anliegen", auswahl));

    var nachricht = document.createElement("textarea");
    nachricht.rows = 4;
    nachricht.maxLength = NACHRICHT_MAX;
    var nZaehler = el("p", "chat-zaehler", "0/" + NACHRICHT_MAX + " Zeichen");
    nZaehler.id = "chat-kf-nachricht-zaehler";
    var nBlock = feldBlock("chat-kf-nachricht", "Nachricht", nachricht,
      "Mindestens " + NACHRICHT_MIN + " Zeichen.");
    nachricht.setAttribute("aria-describedby", nachricht.getAttribute("aria-describedby") + " " + nZaehler.id);
    nBlock.appendChild(nZaehler);
    form.appendChild(nBlock);
    nachricht.addEventListener("input", function () {
      nZaehler.textContent = nachricht.value.length + "/" + NACHRICHT_MAX + " Zeichen";
    });

    var zBlock = el("div", "feld");
    var zLabel = el("label", "kontrollfeld");
    var zustimmung = document.createElement("input");
    zustimmung.type = "checkbox";
    zustimmung.id = "chat-kf-zustimmung";
    zLabel.htmlFor = zustimmung.id;
    zLabel.appendChild(zustimmung);
    zLabel.appendChild(el("span", null, "Ich habe verstanden: Das ist ein Demo-Shop, ich gebe nur erfundene Testdaten ein. Die Anfrage wird gespeichert und in der Regel nach 30 Tagen gelöscht."));
    zBlock.appendChild(zLabel);
    var zMehr = el("p", "feld-hinweis");
    zMehr.id = "chat-kf-zustimmung-hinweis";
    zMehr.appendChild(document.createTextNode("Mehr dazu in der "));
    var zA = el("a", null, "Datenschutzerklärung");
    zA.href = dsSeite + "#kontaktformular";
    zMehr.appendChild(zA);
    zMehr.appendChild(document.createTextNode("."));
    zBlock.appendChild(zMehr);
    zustimmung.setAttribute("aria-describedby", zMehr.id);
    form.appendChild(zBlock);

    var knoepfe = el("div", "chat-kf-knoepfe");
    var absenden = el("button", "button", "Anfrage senden");
    absenden.type = "submit";
    var abbrechen = el("button", "chat-schliessen", "Abbrechen");
    abbrechen.type = "button";
    knoepfe.appendChild(absenden);
    knoepfe.appendChild(abbrechen);
    form.appendChild(knoepfe);

    var meldung = el("p", "formular-meldung");
    meldung.setAttribute("role", "status");
    form.appendChild(meldung);

    kontakt = {
      form: form, name: name, email: email, anliegen: auswahl, nachricht: nachricht,
      zustimmung: zustimmung, fehlerBox: fehlerBox, absenden: absenden, meldung: meldung,
      unklar: false // true, wenn ein Sendeversuch ohne eindeutige Antwort endete
    };

    form.addEventListener("submit", function (e) {
      e.preventDefault();
      sendeKontakt();
    });
    abbrechen.addEventListener("click", function () {
      var unklar = kontakt.unklar || kontaktAbbruch !== null;
      schliesseKontakt();
      zeige("assistant", unklar
        ? "Das Kontaktformular ist geschlossen. Ob die letzte Anfrage gespeichert wurde, ist unklar."
        : "Das Kontaktformular ist geschlossen. Es wurde nichts gesendet.");
      feld.focus();
    });

    spracheBeenden(true);
    kontaktPlatz.replaceChildren(form);
    kontaktPlatz.hidden = false;
    eingabeZeile.hidden = true;
    chat.classList.add("chat-mit-formular");
    if (!fenster.hidden) { name.focus(); }
  }

  // Formular entfernen, Eingaben löschen, laufende Sendung abbrechen
  function schliesseKontakt() {
    if (kontaktAbbruch) { kontaktAbbruch.abort(); kontaktAbbruch = null; }
    kontakt = null;
    kontaktPlatz.replaceChildren();
    kontaktPlatz.hidden = true;
    eingabeZeile.hidden = false;
    chat.classList.remove("chat-mit-formular");
  }

  function setzeFehler(eingabe, text) {
    var id = eingabe.id + "-fehler";
    var alt = document.getElementById(id);
    if (alt) { alt.remove(); }
    var beschr = (eingabe.getAttribute("aria-describedby") || "").split(" ").filter(function (x) { return x && x !== id; });
    if (text) {
      var f = el("p", "feld-fehler", text);
      f.id = id;
      var block = eingabe.closest(".feld");
      block.insertBefore(f, eingabe.type === "checkbox" ? block.children[1] || null : eingabe.nextSibling);
      beschr.push(id);
      eingabe.setAttribute("aria-invalid", "true");
    } else {
      eingabe.removeAttribute("aria-invalid");
    }
    if (beschr.length) { eingabe.setAttribute("aria-describedby", beschr.join(" ")); }
    else { eingabe.removeAttribute("aria-describedby"); }
  }

  // Gleiche Regeln wie in der Datenbank. Gibt die gesäuberten Werte oder null zurück.
  function pruefeKontakt() {
    var k = kontakt;
    var werte = {
      name: k.name.value.trim(),
      email: k.email.value.trim().toLowerCase(),
      anliegen: k.anliegen.value,
      nachricht: k.nachricht.value.trim()
    };
    var fehler = [];
    function pruefe(eingabe, text) {
      setzeFehler(eingabe, text);
      if (text) { fehler.push({ eingabe: eingabe, text: text }); }
    }
    pruefe(k.name, werte.name.length < NAME_MIN ? "Bitte gib einen Namen mit mindestens " + NAME_MIN + " Zeichen ein."
      : werte.name.length > NAME_MAX ? "Der Name darf höchstens " + NAME_MAX + " Zeichen haben." : "");
    pruefe(k.email, !werte.email ? "Bitte gib eine E-Mail-Adresse ein."
      : werte.email.length > EMAIL_MAX || !EMAIL_MUSTER.test(werte.email)
        ? "Bitte gib eine erfundene Adresse mit @example.com ein, zum Beispiel erika@example.com." : "");
    pruefe(k.anliegen, ANLIEGEN.some(function (a) { return a[0] === werte.anliegen; }) ? "" : "Bitte wähle ein Anliegen.");
    pruefe(k.nachricht, werte.nachricht.length < NACHRICHT_MIN ? "Bitte schreib eine Nachricht mit mindestens " + NACHRICHT_MIN + " Zeichen."
      : werte.nachricht.length > NACHRICHT_MAX ? "Die Nachricht darf höchstens " + NACHRICHT_MAX + " Zeichen haben." : "");
    pruefe(k.zustimmung, k.zustimmung.checked ? "" : "Bitte bestätige den Hinweis.");

    k.fehlerBox.replaceChildren();
    if (fehler.length) {
      k.fehlerBox.appendChild(el("p", null, fehler.length === 1 ? "Bitte korrigiere 1 Angabe:" : "Bitte korrigiere " + fehler.length + " Angaben:"));
      var ul = el("ul");
      fehler.forEach(function (f) { ul.appendChild(el("li", null, f.text)); });
      k.fehlerBox.appendChild(ul);
      fehler[0].eingabe.focus();
      return null;
    }
    return werte;
  }

  function sendeKontakt() {
    var k = kontakt;
    if (!k || kontaktAbbruch) { return; } // schon unterwegs
    k.meldung.textContent = "";
    var werte = pruefeKontakt();
    if (!werte) { return; }

    k.absenden.setAttribute("aria-disabled", "true");
    k.meldung.textContent = "Deine Anfrage wird gesendet …";
    var steuerung = new AbortController();
    kontaktAbbruch = steuerung;
    var zeitAbgelaufen = false;
    var timer = setTimeout(function () { zeitAbgelaufen = true; steuerung.abort(); }, KONTAKT_ZEITLIMIT_MS);

    fetch(KONTAKT_ADRESSE, {
      method: "POST", // nur anlegen
      headers: {
        "Content-Type": "application/json",
        "apikey": konfig.publishableKey,
        "Prefer": "return=minimal"
      },
      body: JSON.stringify(werte),
      signal: steuerung.signal,
      credentials: "omit",
      cache: "no-store"
    })
      .then(function (r) {
        if (r.status === 201) { return { ok: true }; }
        return r.json().catch(function () { return {}; }).then(function (d) {
          return { ok: false, status: r.status, code: d && d.code, text: d && typeof d.message === "string" ? d.message : "" };
        });
      })
      .then(function (e) {
        if (kontakt !== k) { return; } // inzwischen geschlossen
        if (e.ok) {
          schliesseKontakt();
          zeige("assistant", "Danke, deine Nachricht ist gespeichert. WERKSTATT24 ist ein Demo-Shop: Niemand bearbeitet sie wirklich. Sie wird in der Regel nach 30 Tagen gelöscht.");
          if (!fenster.hidden) { feld.focus(); }
          return;
        }
        var text = "Die Anfrage konnte nicht gespeichert werden. Bitte versuch es später noch einmal.";
        if (e.code === "23514" || e.code === "23502") {
          text = "Die Anfrage wurde nicht gespeichert, weil eine Angabe nicht passt. Bitte prüf Name, E-Mail und Nachricht.";
        } else if (e.code === "P0001" && e.text.indexOf("je Stunde") >= 0) {
          text = "Gerade gehen sehr viele Anfragen ein. Bitte versuch es später noch einmal. Die Anfrage wurde nicht gespeichert.";
        }
        k.meldung.textContent = text;
      })
      .catch(function () {
        if (kontakt !== k) { return; }
        if (zeitAbgelaufen) { k.unklar = true; }
        k.meldung.textContent = zeitAbgelaufen
          ? "Die Antwort hat zu lange gedauert. Ob die Anfrage gespeichert wurde, ist unklar. Bitte sende sie nicht sofort erneut."
          : "Keine Verbindung. Die Anfrage wurde nicht gespeichert. Bitte prüf deine Internetverbindung und versuch es noch einmal.";
      })
      .then(function () {
        clearTimeout(timer);
        if (kontaktAbbruch === steuerung) { kontaktAbbruch = null; }
        if (kontakt === k) { k.absenden.setAttribute("aria-disabled", "false"); }
      });
  }

  // Beim Verlassen der Seite laufende Anfragen abbrechen und Formulareingaben löschen,
  // damit sie nach der Zurück-Taste nicht wieder sichtbar sind.
  window.addEventListener("pagehide", function () {
    spracheBeenden(true);
    if (abbruch) { abbruch.abort(); }
    if (kontakt) { schliesseKontakt(); }
  });
})();
