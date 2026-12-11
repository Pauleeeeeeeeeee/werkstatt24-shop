/* ===== Einwilligung zur Statistik (Banner und "Datenschutz-Einstellungen") =====
   Läuft auf allen Seiten. Es wird nichts erfasst, solange keine gültige Zustimmung vorliegt.

   Gespeichert wird nur die Entscheidung, ohne Kennung, im LocalStorage:
     "werkstatt24-einwilligung" = {"version":1,"statistik":true|false,"bis":<Zeitpunkt in ms>}
   Gültig 30 Tage. Fehlt der Eintrag, ist er ungültig oder abgelaufen, gilt: keine Entscheidung,
   das Banner erscheint wieder.

   Ablehnen oder Widerruf: Die Statistik-Sitzung ("werkstatt24-statistik-sitzung") wird gelöscht.
   statistik.js verwirft dann seine Warteschlange und bricht laufende Anfragen ab.

   Andere Tabs erfahren Änderungen über das storage-Ereignis.

   Für statistik.js: window.W24Einwilligung = { statistikErlaubt(), beiAenderung(fn), oeffnen() }
     fn(erlaubt, ausDiesemTab) wird bei jeder Änderung aufgerufen.

   Das Banner besteht nur aus Text, einem Link und Buttons (keine Formularfelder).
   Ausgabe nur mit textContent. Keine Inline-Stile (CSP). */
(function () {
  "use strict";

  var SCHLUESSEL = "werkstatt24-einwilligung";
  var SITZUNG = "werkstatt24-statistik-sitzung";
  var VERSION = 1;
  var DAUER_MS = 30 * 24 * 60 * 60 * 1000;      // 30 Tage
  var datumFormat = new Intl.DateTimeFormat("de-DE", { dateStyle: "long" });

  // ---- Speicher ----

  // Liest die Entscheidung frisch aus dem LocalStorage. Ergebnis: {statistik, bis} oder null.
  function lese() {
    try {
      var roh = window.localStorage.getItem(SCHLUESSEL);
      if (!roh) { return null; }
      var w = JSON.parse(roh);
      var jetzt = Date.now();
      if (!w || w.version !== VERSION || typeof w.statistik !== "boolean" ||
          typeof w.bis !== "number" || !isFinite(w.bis)) { return null; }
      // Abgelaufen oder unplausibel weit in der Zukunft (zum Beispiel falsch gestellte Uhr)
      if (w.bis <= jetzt || w.bis > jetzt + DAUER_MS + 60000) { return null; }
      return { statistik: w.statistik, bis: w.bis };
    } catch (e) { return null; }
  }

  function entferneSitzung() {
    try { window.localStorage.removeItem(SITZUNG); } catch (e) { /* nichts */ }
  }

  // Erlaubt ist die Statistik nur bei gültiger, nicht abgelaufener Zustimmung.
  // Ohne gültige Zustimmung darf auch keine alte Statistik-Sitzung liegen bleiben.
  function statistikErlaubt() {
    var w = lese();
    var erlaubt = !!(w && w.statistik === true);
    if (!erlaubt) { entferneSitzung(); }
    return erlaubt;
  }

  // Speichert die Entscheidung. Gibt false zurück, wenn der Browser das Speichern sperrt.
  function speichere(statistik) {
    try {
      window.localStorage.setItem(SCHLUESSEL, JSON.stringify({
        version: VERSION, statistik: statistik, bis: Date.now() + DAUER_MS
      }));
      return true;
    } catch (e) { return false; }
  }

  // ---- Benachrichtigung (statistik.js) ----

  var zuhoerer = [];
  var letzterStand = null;   // zuletzt gemeldeter Wert von statistikErlaubt()

  function melde(ausDiesemTab) {
    var erlaubt = statistikErlaubt();
    var geaendert = erlaubt !== letzterStand;
    letzterStand = erlaubt;
    // Aus diesem Tab wird immer gemeldet (auch eine erneute Zustimmung), aus anderen nur Änderungen
    if (!ausDiesemTab && !geaendert) { return; }
    zuhoerer.slice().forEach(function (fn) {
      try { fn(erlaubt, ausDiesemTab); } catch (e) { /* Fehler eines Zuhörers stören den Rest nicht */ }
    });
  }

  function beiAenderung(fn) {
    if (typeof fn === "function") { zuhoerer.push(fn); }
  }

  // ---- Banner ----

  var banner = null, titel = null, standText = null, schliessenKnopf = null, ansage = null;
  var ausgeloestVon = null;     // Fußzeilen-Knopf, der das Banner geöffnet hat
  var nurImSpeicher = null;     // Entscheidung, falls der Browser das Speichern sperrt (nur diese Seite)

  function neu(tag, text, klasse) {
    var el = document.createElement(tag);
    if (text) { el.textContent = text; }
    if (klasse) { el.className = klasse; }
    return el;
  }

  // Link zur Datenschutzerklärung: gleicher relativer Pfad wie in der Fußzeile dieser Seite
  function datenschutzPfad() {
    var links = document.querySelectorAll(".fuss a[href]");
    for (var i = 0; i < links.length; i++) {
      var h = links[i].getAttribute("href");
      if (/^(\.\.\/)?datenschutz\.html$/.test(h)) { return h; }
    }
    return "datenschutz.html";
  }

  function knopf(text, aktion) {
    var k = neu("button", text, "einwilligung-knopf");
    k.type = "button";
    k.setAttribute("data-einwilligung", aktion);
    return k;
  }

  function baueBanner() {
    banner = neu("div", "", "einwilligung");
    banner.setAttribute("role", "region");
    banner.setAttribute("aria-labelledby", "einwilligung-titel");
    banner.hidden = true;

    var innen = neu("div", "", "inhalt einwilligung-inhalt");
    titel = neu("h2", "Statistik nur mit deiner Zustimmung");
    titel.id = "einwilligung-titel";
    titel.tabIndex = -1;
    innen.appendChild(titel);

    innen.appendChild(neu("p", "Darf WERKSTATT24 zählen, wie der Demo-Shop genutzt wird? So sehen wir, welche " +
      "Produkte interessieren und wo Bestellungen abbrechen. Der Shop funktioniert auch ohne Zustimmung genauso."));

    var liste = neu("ul", "", "einwilligung-liste");
    [
      "Erfasst werden nur Aufrufe von Startseite, Produktseiten und Warenkorb, Warenkorb-Aktionen und " +
        "Demo-Bestellungen (Seite, Produkt, Menge, Betrag) mit einer zufälligen Statistik-Kennung. " +
        "Keine Namen, keine E-Mail-Adresse, keine IP-Adresse in der Statistik.",
      "Gespeichert in unserer Supabase-Datenbank (Region Frankfurt), in der Regel nach 29 Tagen gelöscht. " +
        "Auswerten kann nur die Shop-Verwaltung.",
      "Deine Wahl gilt 30 Tage. Du kannst sie jederzeit unter „Datenschutz-Einstellungen“ unten auf jeder Seite ändern."
    ].forEach(function (t) { liste.appendChild(neu("li", t)); });
    innen.appendChild(liste);

    var mehr = neu("p", "", "einwilligung-mehr");
    var link = neu("a", "Mehr dazu in der Datenschutzerklärung (Entwurf)");
    link.href = datenschutzPfad() + "#statistik";
    mehr.appendChild(link);
    innen.appendChild(mehr);

    standText = neu("p", "", "einwilligung-stand");
    standText.hidden = true;
    innen.appendChild(standText);

    // Beide Möglichkeiten gleichwertig: gleiche Klasse, gleiche Größe, nichts vorausgewählt
    var knoepfe = neu("div", "", "einwilligung-knoepfe");
    knoepfe.appendChild(knopf("Ablehnen", "ablehnen"));
    knoepfe.appendChild(knopf("Annehmen", "annehmen"));
    innen.appendChild(knoepfe);

    schliessenKnopf = neu("button", "Schließen, nichts ändern", "einwilligung-schliessen");
    schliessenKnopf.type = "button";
    schliessenKnopf.setAttribute("data-einwilligung", "schliessen");
    schliessenKnopf.hidden = true;
    innen.appendChild(schliessenKnopf);

    banner.appendChild(innen);

    // Ansage der Entscheidung für Screenreader (außerhalb des Banners, bleibt nach dem Schließen)
    ansage = neu("div", "", "nur-leser");
    ansage.setAttribute("role", "status");
    ansage.setAttribute("aria-live", "polite");

    banner.addEventListener("click", function (e) {
      var k = e.target.closest("button[data-einwilligung]");
      if (!k) { return; }
      var aktion = k.getAttribute("data-einwilligung");
      if (aktion === "schliessen") { schliesse(); return; }
      entscheide(aktion === "annehmen");
    });
    banner.addEventListener("keydown", function (e) {
      if (e.key === "Escape" && !schliessenKnopf.hidden) { schliesse(); }
    });

    // Im Quelltext früh (nach dem Sprunglink), damit man es mit der Tastatur schnell erreicht.
    // Optisch steht es unten (CSS position: fixed).
    var sprung = document.querySelector(".skip");
    if (sprung && sprung.parentNode === document.body) { sprung.after(banner); }
    else { document.body.insertBefore(banner, document.body.firstChild); }
    document.body.appendChild(ansage);

    // Platz unten freihalten, damit das fixierte Banner keinen Inhalt dauerhaft verdeckt
    if (window.ResizeObserver) {
      new ResizeObserver(passeAbstandAn).observe(banner);
    }
  }

  function passeAbstandAn() {
    if (!banner) { return; }
    var offen = !banner.hidden;
    document.documentElement.classList.toggle("einwilligung-offen", offen);
    document.documentElement.style.setProperty("--einwilligung-hoehe",
      offen ? Math.ceil(banner.getBoundingClientRect().height) + "px" : "0px");
  }

  function sage(text) {
    if (!ansage) { return; }
    ansage.textContent = "";
    window.setTimeout(function () { ansage.textContent = text; }, 60);
  }

  function zeigeStand() {
    var w = lese();
    if (w) {
      standText.textContent = "Aktuell: Statistik " + (w.statistik ? "erlaubt" : "abgelehnt") +
        ", gilt bis " + datumFormat.format(new Date(w.bis)) + ".";
      standText.hidden = false;
      schliessenKnopf.hidden = false;
    } else if (nurImSpeicher !== null) {
      standText.textContent = "Dein Browser erlaubt kein Speichern. Die Statistik ist deshalb ausgeschaltet.";
      standText.hidden = false;
      schliessenKnopf.hidden = false;
    } else {
      standText.textContent = "";
      standText.hidden = true;
      schliessenKnopf.hidden = true;
    }
  }

  function zeige() {
    if (!banner) { baueBanner(); }
    zeigeStand();
    banner.hidden = false;
    passeAbstandAn();
  }

  // Schließt das Banner. Der Fokus geht zurück zum auslösenden Knopf, sonst an den Seiteninhalt.
  function schliesse() {
    if (!banner || banner.hidden) { return; }
    var hatteFokus = banner.contains(document.activeElement);
    banner.hidden = true;
    passeAbstandAn();
    if (!hatteFokus) { ausgeloestVon = null; return; }
    if (ausgeloestVon && !ausgeloestVon.hidden) {
      ausgeloestVon.focus();
    } else {
      var main = document.getElementById("hauptinhalt");
      if (main) {
        if (!main.hasAttribute("tabindex")) { main.setAttribute("tabindex", "-1"); }
        main.focus({ preventScroll: true });
      }
    }
    ausgeloestVon = null;
  }

  function entscheide(statistik) {
    var gespeichert = speichere(statistik);
    if (!statistik) { entferneSitzung(); }
    nurImSpeicher = gespeichert ? null : statistik;
    schliesse();
    sage(gespeichert
      ? "Deine Wahl ist gespeichert: Statistik " + (statistik ? "erlaubt" : "abgelehnt") +
        ". Ändern kannst du sie jederzeit unter Datenschutz-Einstellungen."
      : "Dein Browser erlaubt kein Speichern. Die Statistik bleibt ausgeschaltet.");
    melde(true);
  }

  // Öffnet das Banner mit dem aktuellen Stand (Fußzeilen-Knopf). Fokus auf die Überschrift.
  function oeffnen(vonKnopf) {
    ausgeloestVon = vonKnopf || null;
    zeige();
    titel.focus();
  }

  // Ohne gültige Entscheidung: Banner zeigen (ohne den Fokus zu verschieben)
  function pruefeBanner() {
    if (lese() || nurImSpeicher !== null) {
      if (banner && !banner.hidden && schliessenKnopf.hidden) { schliesse(); }
      else if (banner && !banner.hidden) { zeigeStand(); }
      return;
    }
    zeige();
  }

  // ---- Start ----

  letzterStand = statistikErlaubt();

  function start() {
    document.querySelectorAll("[data-einwilligung-oeffnen]").forEach(function (k) {
      k.hidden = false;
      k.addEventListener("click", function () { oeffnen(k); });
    });
    pruefeBanner();
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", start);
  } else {
    start();
  }

  // Änderung in einem anderen Tab (oder dort gelöschter Speicher)
  window.addEventListener("storage", function (e) {
    if (e.key !== SCHLUESSEL && e.key !== null) { return; }
    pruefeBanner();
    melde(false);
  });

  // Tab wird wieder sichtbar: Ablauf prüfen (lange offene Tabs)
  document.addEventListener("visibilitychange", function () {
    if (document.hidden) { return; }
    pruefeBanner();
    melde(false);
  });
  // Rückkehr aus dem Browser-Zwischenspeicher
  window.addEventListener("pageshow", function (e) {
    if (!e.persisted) { return; }
    pruefeBanner();
    melde(false);
  });

  window.W24Einwilligung = {
    statistikErlaubt: statistikErlaubt,
    beiAenderung: beiAenderung,
    oeffnen: function () { oeffnen(null); }
  };
})();
