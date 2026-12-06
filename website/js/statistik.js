/* ===== Statistik (nur mit Einwilligung) =====
   Läuft nur auf Startseite, Produktseiten und Warenkorb. Erfasst genau sechs Ereignisse:
   page_view, view_item, add_to_cart, remove_from_cart, view_cart, purchase.

   Grundregeln:
   - Ohne gültige Einwilligung (W24Einwilligung) entsteht kein Ereignis, keine Statistik-Sitzung,
     keine Anfrage. Die Einwilligung wird vor JEDEM Sendeversuch frisch geprüft.
   - Rolle ungeklärt ("offen"): Ereignisse warten nur im Arbeitsspeicher, es entsteht keine
     Statistik-Sitzung. Nach 8 Sekunden ohne Klärung wird alles verworfen.
     Öffentliche Fassung: Rolle sofort "besucher". Lokale Fassung (Seite hat Skripte mit
     data-nur-lokal): statistik-konto.js setzt die Rolle (besucher, kunde oder aus).
   - Besucher senden per fetch nur mit dem Publishable Key (Rolle anon), ohne Anmeldung.
     Kunden senden über die Sendefunktion von statistik-konto.js (angemeldeter Client).
   - Keine Personendaten: kein Name, keine E-Mail, keine Benutzer-ID, keine Formulareingaben,
     keine URL-Parameter. Der Seitenpfad wird aus der Seite bestimmt, nicht aus der Adresse.
   - Höchstens ein Wiederholungsversuch (Netzwerkfehler, Zeitlimit, Serverfehler 5xx) mit
     gleicher ereignis_id und folge. Ein Duplikat (409/23505) gilt als erfasst.
   - Fehler sind unsichtbar und ändern nichts am Shop.

   Für app.js: window.W24Statistik = { melde(typ, daten), setzeRolle(rolle, sender), zustand() } */
(function () {
  "use strict";

  var TYPEN = ["page_view", "view_item", "add_to_cart", "remove_from_cart", "view_cart", "purchase"];
  var ROLLEN = ["offen", "besucher", "kunde", "aus"];
  var SITZUNG = "werkstatt24-statistik-sitzung";
  var INAKTIV_MS = 30 * 60 * 1000;       // 30 Minuten ohne Ereignis = neue Statistik-Sitzung
  var ZEITLIMIT_MS = 8000;               // je Sendeversuch
  var ROLLE_WARTEN_MS = 8000;            // so lange dürfen Ereignisse auf die Rollenprüfung warten
  var WIEDERHOLEN_NACH_MS = 1000;
  var MAX_WARTESCHLANGE = 50;
  var MAX_FOLGE = 100000;
  var UUID_MUSTER = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
  var SLUG_MUSTER = /^[a-z0-9]+(-[a-z0-9]+)*$/;

  var einwilligung = window.W24Einwilligung || null;

  function istGanzzahl(n) { return typeof n === "number" && Number.isSafeInteger(n); }
  function istSlug(s) { return typeof s === "string" && s.length <= 100 && SLUG_MUSTER.test(s); }

  function erlaubt() {
    try { return !!(einwilligung && einwilligung.statistikErlaubt()); } catch (e) { return false; }
  }

  // Sicherheitsbremse wie in produktdaten.js: nur eine echte Project URL und ein Publishable Key
  function konfiguration() {
    var k = window.WERKSTATT24_SUPABASE;
    if (!k || typeof k.url !== "string" || typeof k.publishableKey !== "string") { return null; }
    if (!/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(k.url)) { return null; }
    if (!/^sb_publishable_[A-Za-z0-9_-]+$/.test(k.publishableKey)) { return null; }
    return k;
  }

  // Zufällige UUID (Version 4). Ohne sichere Zufallsquelle: null (dann keine Statistik).
  function uuid() {
    var c = window.crypto;
    if (!c) { return null; }
    if (typeof c.randomUUID === "function") { return c.randomUUID(); }
    if (typeof c.getRandomValues !== "function") { return null; }
    var b = c.getRandomValues(new Uint8Array(16));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    var h = Array.prototype.map.call(b, function (x) { return (x + 0x100).toString(16).slice(1); }).join("");
    return h.slice(0, 8) + "-" + h.slice(8, 12) + "-" + h.slice(12, 16) + "-" + h.slice(16, 20) + "-" + h.slice(20);
  }

  // ---- Seite bestimmen (aus dem Seiteninhalt, nicht aus der Adresse) ----

  var detail = document.querySelector(".produkt-seite[data-produkt]");
  var detailSlug = detail && istSlug(detail.getAttribute("data-produkt")) ? detail.getAttribute("data-produkt") : null;
  var seitenpfad = null;
  if (detailSlug) { seitenpfad = "/produkte/" + detailSlug + ".html"; }
  else if (document.getElementById("warenkorb-inhalt")) { seitenpfad = "/warenkorb.html"; }
  else if (document.querySelector(".karte[data-produkt]")) { seitenpfad = "/index.html"; }

  // ---- Rolle ----

  var lokal = !!document.querySelector("script[data-nur-lokal]");
  var rolle = lokal ? "offen" : "besucher";
  var kundenSender = null;
  var warteschlange = [];
  var rollenUhr = null;
  var epoche = 0;        // steigt bei Widerruf und Rollenwechsel: alte Wiederholungen entfallen
  var laufend = [];      // AbortController laufender Anfragen

  function brichAb() {
    epoche++;
    laufend.forEach(function (s) { try { s.abort(); } catch (e) { /* nichts */ } });
    laufend = [];
  }

  function starteRollenUhr() {
    window.clearTimeout(rollenUhr);
    rollenUhr = window.setTimeout(function () {
      if (rolle !== "offen") { return; }
      warteschlange = [];
      rolle = "aus";
    }, ROLLE_WARTEN_MS);
  }

  function setzeRolle(neueRolle, sender) {
    if (ROLLEN.indexOf(neueRolle) < 0) { neueRolle = "aus"; }
    if (neueRolle === "kunde" && typeof sender !== "function") { neueRolle = "aus"; }
    if (neueRolle === "offen") {
      if (rolle === "offen") { return; }       // Prüfung läuft schon: wartende Ereignisse behalten
      epoche++;                                // keine Wiederholung mit der alten Rolle
      warteschlange = [];
      kundenSender = null;
      rolle = "offen";
      starteRollenUhr();
      return;
    }
    window.clearTimeout(rollenUhr);
    if (neueRolle !== rolle || sender !== kundenSender) { epoche++; }
    rolle = neueRolle;
    kundenSender = neueRolle === "kunde" ? sender : null;
    var wartend = warteschlange;
    warteschlange = [];
    if (rolle === "aus") { return; }
    // Wartende Ereignisse in der Reihenfolge ihres Entstehens senden
    wartend.forEach(function (zeile) { sendeNeu(zeile); });
  }

  // ---- Statistik-Sitzung im LocalStorage: {id, zuletzt, folge} ----

  // Wird nur aufgerufen, wenn Einwilligung UND Rolle geklärt sind. Vergibt die nächste folge.
  function naechsteFolge() {
    var jetzt = Date.now();
    var s = null;
    try {
      var roh = window.localStorage.getItem(SITZUNG);
      if (roh) {
        var w = JSON.parse(roh);
        if (w && typeof w.id === "string" && UUID_MUSTER.test(w.id) &&
            istGanzzahl(w.zuletzt) && istGanzzahl(w.folge) && w.folge >= 0 && w.folge < MAX_FOLGE &&
            w.zuletzt <= jetzt + 60000 && jetzt - w.zuletzt < INAKTIV_MS) {
          s = { id: w.id, zuletzt: w.zuletzt, folge: w.folge };
        }
      }
    } catch (e) { return null; }
    if (!s) {
      var id = uuid();
      if (!id) { return null; }
      s = { id: id, zuletzt: jetzt, folge: 0 };
    }
    s.folge += 1;
    s.zuletzt = jetzt;
    try { window.localStorage.setItem(SITZUNG, JSON.stringify(s)); } catch (e) { return null; }
    return { id: s.id, folge: s.folge };
  }

  // ---- Ereignis bauen (nur erlaubte Felder je Typ, Rest setzt der Server) ----

  function baueZeile(typ, d) {
    d = d || {};
    var z = { typ: typ };
    switch (typ) {
      case "page_view":
        if (!seitenpfad) { return null; }
        z.seitenpfad = seitenpfad;
        return z;
      case "view_item":
        if (!istSlug(d.produkt_slug)) { return null; }
        z.produkt_slug = d.produkt_slug;
        return z;
      case "add_to_cart":
      case "remove_from_cart":
        if (!istSlug(d.produkt_slug) || !istGanzzahl(d.menge) || d.menge < 1 || d.menge > 10) { return null; }
        z.produkt_slug = d.produkt_slug;
        z.menge = d.menge;
        return z;
      case "view_cart":
        if (!istGanzzahl(d.artikel_anzahl) || d.artikel_anzahl < 0 || d.artikel_anzahl > 30) { return null; }
        if (!istGanzzahl(d.wert_cent) || d.wert_cent < 0 || d.wert_cent > 1000000) { return null; }
        z.artikel_anzahl = d.artikel_anzahl;
        z.wert_cent = d.wert_cent;
        return z;
      case "purchase":
        var slugs = d.bestell_slugs, mengen = d.bestell_mengen;
        if (!Array.isArray(slugs) || !Array.isArray(mengen) || slugs.length < 1 || slugs.length > 3 ||
            slugs.length !== mengen.length) { return null; }
        var summe = 0;
        for (var i = 0; i < slugs.length; i++) {
          if (!istSlug(slugs[i]) || slugs.indexOf(slugs[i]) !== i) { return null; }
          if (!istGanzzahl(mengen[i]) || mengen[i] < 1 || mengen[i] > 10) { return null; }
          summe += mengen[i];
        }
        if (summe > 30) { return null; }
        if (!istGanzzahl(d.wert_angezeigt_cent) || d.wert_angezeigt_cent < 0 || d.wert_angezeigt_cent > 1000000) { return null; }
        var bestellId = uuid();
        if (!bestellId) { return null; }
        z.wert_angezeigt_cent = d.wert_angezeigt_cent;
        z.bestell_id = bestellId;
        z.bestell_slugs = slugs.slice();
        z.bestell_mengen = mengen.slice();
        return z;
    }
    return null;
  }

  // ---- Senden ----

  // Ergebnis eines Versuchs: "ok", "wiederholen" oder "verwerfen"
  function bewerte(status, code) {
    if (status === 201 || status === 204 || (status >= 200 && status < 300)) { return "ok"; }
    if (status === 409 || code === "23505") { return "ok"; }          // schon erfasst
    if (!status || status >= 500) { return "wiederholen"; }           // Netzwerk oder Server
    return "verwerfen";                                               // abgelehnt (Regel, Bremse, Rechte)
  }

  // Besucher: fetch mit Publishable Key, ohne Anmeldung (Rolle anon)
  function sendeAlsBesucher(zeile, signal) {
    var k = konfiguration();
    if (!k) { return Promise.resolve("verwerfen"); }
    return window.fetch(k.url + "/rest/v1/statistik_ereignisse", {
      method: "POST",
      headers: { "apikey": k.publishableKey, "Content-Type": "application/json", "Prefer": "return=minimal" },
      body: JSON.stringify(zeile),
      keepalive: true,
      credentials: "omit",
      cache: "no-store",
      referrerPolicy: "no-referrer",
      signal: signal
    }).then(function (antwort) {
      return bewerte(antwort.status, null);
    });
  }

  // Kunde: Sendefunktion aus statistik-konto.js (supabase-js, Antwort {error, status})
  function sendeAlsKunde(zeile, signal) {
    var sender = kundenSender;
    if (!sender) { return Promise.resolve("verwerfen"); }
    return Promise.resolve().then(function () { return sender(zeile, signal); }).then(function (r) {
      if (!r) { return "wiederholen"; }
      if (!r.error) { return bewerte(r.status || 201, null); }
      return bewerte(r.status, r.error.code);
    });
  }

  function versuche(zeile, nr, ep) {
    // Vor jedem Versuch: Einwilligung frisch prüfen, Rolle und Epoche unverändert?
    if (ep !== epoche || !erlaubt() || (rolle !== "besucher" && rolle !== "kunde")) { return; }
    var steuerung = new AbortController();
    laufend.push(steuerung);
    var uhr = window.setTimeout(function () { steuerung.abort(); }, ZEITLIMIT_MS);
    var weg = rolle === "kunde" ? sendeAlsKunde : sendeAlsBesucher;
    var arbeit;
    try { arbeit = weg(zeile, steuerung.signal); } catch (e) { arbeit = Promise.resolve("wiederholen"); }
    arbeit.catch(function () { return "wiederholen"; }).then(function (ergebnis) {
      window.clearTimeout(uhr);
      laufend = laufend.filter(function (s) { return s !== steuerung; });
      if (ergebnis === "wiederholen" && nr === 0 && ep === epoche) {
        window.setTimeout(function () { versuche(zeile, 1, ep); }, WIEDERHOLEN_NACH_MS);
      }
    });
  }

  // Erst hier entstehen Statistik-Sitzung, folge und ereignis_id
  function sendeNeu(zeile) {
    if (!erlaubt() || (rolle !== "besucher" && rolle !== "kunde")) { return; }
    var s = naechsteFolge();
    var id = uuid();
    if (!s || !id) { return; }
    zeile.ereignis_id = id;
    zeile.sitzung_id = s.id;
    zeile.folge = s.folge;
    versuche(zeile, 0, epoche);
  }

  // ---- Öffentliche Schnittstelle ----

  function melde(typ, daten) {
    try {
      if (TYPEN.indexOf(typ) < 0) { return; }
      if (!erlaubt()) { return; }              // keine Einwilligung: nichts, auch nicht im Speicher
      if (rolle === "aus") { return; }
      var zeile = baueZeile(typ, daten);
      if (!zeile) { return; }
      if (rolle === "offen") {
        if (warteschlange.length < MAX_WARTESCHLANGE) { warteschlange.push(zeile); }
        return;
      }
      sendeNeu(zeile);
    } catch (e) { /* Statistikfehler bleiben unsichtbar */ }
  }

  // ---- Ereignisse dieser Seite: page_view, view_item, view_cart (je einmal pro Seitenaufruf) ----

  var pageViewGesendet = false;
  var viewItemErledigt = false;
  var viewCartErledigt = false;

  function pageView() {
    if (pageViewGesendet || !seitenpfad || !erlaubt()) { return; }
    pageViewGesendet = true;
    melde("page_view");
  }

  function produktdatenGeladen(ergebnis) {
    if (!detailSlug || viewItemErledigt || !ergebnis || !ergebnis.produkte) { return; }
    if (!ergebnis.produkte.get(detailSlug)) { return; }
    viewItemErledigt = true;   // auch ohne Einwilligung: es wird nichts nachträglich gemeldet
    melde("view_item", { produkt_slug: detailSlug });
  }

  // view_cart: app.js meldet jede erfolgreiche Prüfung, gezählt wird nur die erste pro Aufruf
  function meldeVonAussen(typ, daten) {
    if (typ === "page_view" || typ === "view_item") { return; }   // bestimmt diese Datei selbst
    if (typ === "view_cart") {
      if (viewCartErledigt) { return; }
      viewCartErledigt = true;
    }
    melde(typ, daten);
  }

  document.addEventListener("w24:produktdaten", function (e) { produktdatenGeladen(e.detail); });
  if (window.W24Produktdaten && window.W24Produktdaten.seite) {
    window.W24Produktdaten.seite.then(produktdatenGeladen, function () {});
  }

  // Rückkehr aus dem Browser-Zwischenspeicher = neuer Seitenaufruf.
  // Lokal wird die Rolle neu geprüft (statistik-konto.js), bis dahin wartet das page_view.
  window.addEventListener("pageshow", function (e) {
    if (!e.persisted) { return; }
    pageViewGesendet = false;
    viewItemErledigt = false;
    viewCartErledigt = false;
    if (lokal) { setzeRolle("offen"); }
    pageView();
  });

  if (einwilligung) {
    einwilligung.beiAenderung(function (istErlaubt, ausDiesemTab) {
      if (!istErlaubt) {
        // Ablehnung oder Widerruf: Warteschlange weg, laufende Anfragen abbrechen
        warteschlange = [];
        brichAb();
        return;
      }
      // Zustimmung in diesem Tab: ab dem Aufruf der aktuell geöffneten Seite erfassen
      if (ausDiesemTab) { pageView(); }
    });
  }

  if (rolle === "offen") { starteRollenUhr(); }
  pageView();

  window.W24Statistik = {
    melde: meldeVonAussen,
    setzeRolle: setzeRolle,
    zustand: function () { return { rolle: rolle, wartend: warteschlange.length }; }
  };
})();
