/* KI-Chat-Assistent (nur Shopseiten).
   - Baut das Chatfenster komplett per JavaScript auf. Ohne JavaScript gibt es keinen Chat.
   - Vor der ersten Frage steht ein Hinweis (KI, keine persönlichen Daten, keine Speicherung).
   - Fragt die Supabase-Funktion "chat" (nur Header apikey mit dem Publishable Key).
   - Der Verlauf liegt nur im Arbeitsspeicher dieser Seite: kein LocalStorage, kein SessionStorage.
   - Höchstens 500 Zeichen pro Frage, mitgeschickt werden die letzten 10 Nachrichten.
   - Ausgabe nur mit textContent. Keine Statistikereignisse. */
(function () {
  "use strict";

  var MAX_ZEICHEN = 500;
  var MAX_NACHRICHTEN = 10;
  var ZEITLIMIT_MS = 20000;

  var konfig = window.WERKSTATT24_SUPABASE;
  if (!konfig || typeof konfig.url !== "string" || typeof konfig.publishableKey !== "string" ||
      !/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(konfig.url) ||
      konfig.publishableKey.indexOf("sb_publishable_") !== 0) {
    return; // ohne gültige Konfiguration kein Chat
  }
  var ADRESSE = konfig.url + "/functions/v1/chat";

  // Link zum Datenschutzhinweis aus der Fußzeile übernehmen (Startseite: datenschutz.html, Produktseiten: ../datenschutz.html)
  var dsLink = document.querySelector('.fuss a[href$="datenschutz.html"]');
  var dsZiel = (dsLink ? dsLink.getAttribute("href") : "datenschutz.html") + "#chat";

  var verlauf = []; // [{rolle: "user"|"assistant", text}]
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
  var speicher = el("p", null, "Dein Chat wird nicht gespeichert: Er ist weg, sobald du die Seite neu lädst oder wechselst. Zur Beantwortung werden deine Fragen an Supabase und Anthropic übermittelt, mehr dazu im ");
  var dsA = el("a", null, "Datenschutzhinweis");
  dsA.href = dsZiel;
  speicher.appendChild(dsA);
  speicher.appendChild(document.createTextNode("."));
  hinweis.appendChild(speicher);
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
  eingabeZeile.appendChild(senden);

  chat.appendChild(log);
  chat.appendChild(status);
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
    (chat.hidden ? starten : feld).focus();
  }

  function schliessenFenster() {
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
    laeuft = an;
    senden.setAttribute("aria-disabled", an ? "true" : "false");
    status.textContent = an ? "Der Assistent schreibt …" : "";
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
      body: JSON.stringify({ nachrichten: verlauf.slice(-MAX_NACHRICHTEN) }),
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
        if (!fenster.hidden) { feld.focus(); }
      });
  }

  // Beim Verlassen der Seite laufende Anfrage abbrechen
  window.addEventListener("pagehide", function () {
    if (abbruch) { abbruch.abort(); }
  });
})();
