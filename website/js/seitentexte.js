/* ===== Seitentexte der Startseite aus Supabase (CMS) =====
   Lädt die Start- und Service-Texte aus der Tabelle "seitentexte" und ersetzt damit die Texte
   der Elemente mit data-text="<schluessel>". Nur auf index.html.

   - Nur lesen, als anon mit dem Publishable Key (fetch nur mit dem Header "apikey", ohne Anmelde-Header).
   - Die Texte im HTML sind der Ersatz: Bei Fehler, Zeitlimit (8 Sekunden) oder ungültiger
     Antwort bleiben sie stehen, ohne Fehlermeldung.
   - Ersetzt wird nur, was gültig ist: bekannter Schlüssel, nicht leer, eine Zeile, nicht zu lang.
   - Ausgabe nur mit textContent. Keine Statistikereignisse, kein Speicher im Browser. */
(function () {
  "use strict";

  var ZEITLIMIT_MS = 8000;
  // Erlaubte Schlüssel mit Höchstlänge (wie die Prüfregel in supabase/cms.sql)
  var SCHLUESSEL = {
    start_titel: 120, start_unterzeile: 200, service_titel: 120,
    service_1_titel: 120, service_1_text: 200,
    service_2_titel: 120, service_2_text: 200,
    service_3_titel: 120, service_3_text: 200
  };

  function konfiguration() {
    var k = window.WERKSTATT24_SUPABASE;
    if (!k || typeof k.url !== "string" || typeof k.publishableKey !== "string") { return null; }
    if (!/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(k.url)) { return null; }
    if (!/^sb_publishable_[A-Za-z0-9_-]+$/.test(k.publishableKey)) { return null; }
    return k;
  }

  function gueltig(z) {
    if (!z || typeof z.schluessel !== "string" || typeof z.inhalt !== "string") { return false; }
    if (!Object.prototype.hasOwnProperty.call(SCHLUESSEL, z.schluessel)) { return false; }
    var t = z.inhalt;
    return t.trim() !== "" && t === t.trim() && !/[\r\n\t]/.test(t) && t.length <= SCHLUESSEL[z.schluessel];
  }

  function zeige(zeilen) {
    zeilen.filter(gueltig).forEach(function (z) {
      document.querySelectorAll('[data-text="' + z.schluessel + '"]').forEach(function (el) {
        if (el.textContent !== z.inhalt) { el.textContent = z.inhalt; }
      });
    });
  }

  function laden() {
    var k = konfiguration();
    if (!k || typeof fetch !== "function" || !document.querySelector("[data-text]")) { return; }
    var steuerung = typeof AbortController === "function" ? new AbortController() : null;
    var uhr = setTimeout(function () { if (steuerung) { steuerung.abort(); } }, ZEITLIMIT_MS);
    fetch(k.url + "/rest/v1/seitentexte?select=schluessel,inhalt", {
      method: "GET",
      headers: { apikey: k.publishableKey, Accept: "application/json" },
      credentials: "omit",
      cache: "no-store",
      signal: steuerung ? steuerung.signal : undefined
    }).then(function (antwort) {
      if (!antwort.ok) { throw new Error("HTTP " + antwort.status); }
      return antwort.json();
    }).then(function (zeilen) {
      if (Array.isArray(zeilen)) { zeige(zeilen); }
    }).catch(function () {
      // Ersatztexte aus dem HTML bleiben sichtbar. Kein Hinweis: Der Shop funktioniert auch so.
    }).finally(function () { clearTimeout(uhr); });
  }

  laden();
  // Rückkehr aus dem Zwischenspeicher des Browsers (Zurück-Taste): neu laden
  window.addEventListener("pageshow", function (e) { if (e.persisted) { laden(); } });
})();
