/* ===== Konto-Grundlage: Anmeldung, Sitzung und gemeinsame Hilfen =====
   Wird nur auf den Konto- und Admin-Seiten geladen (anmelden, registrieren, konto, admin-…).
   Die Shopseiten lesen ihre Produktdaten weiter ohne Sitzung (produktdaten.js).

   Sicherheitsregeln dieser Datei:
   - Die Sitzung liegt im sessionStorage unter genau einem Schlüssel ("werkstatt24-sitzung").
     Sie gilt nur in diesem Tab. Browser können Tabs samt sessionStorage wiederherstellen,
     darum wird jede Sitzung vor dem Anzeigen persönlicher Daten beim Server geprüft (getUser).
   - Geschützte Inhalte (data-geschuetzt) sind im HTML versteckt. Sie werden erst nach
     erfolgreicher Prüfung gezeigt. Schlägt eine Prüfung fehl, bleibt alles versteckt.
   - Bei Abmeldung, Benutzerwechsel, ungültiger Sitzung und beim Verlassen der Seite (pagehide)
     werden alle geschützten Inhalte sofort ausgeblendet und geleert. Laufende Anfragen werden
     abgebrochen, verspätete Antworten verworfen (Zähler "generation").
   - Im onAuthStateChange-Callback gibt es keine asynchronen Supabase-Aufrufe (Gefahr einer
     Blockade in supabase-js). Er blendet nur aus und plant die neue Prüfung mit setTimeout.
   - Abmelden: signOut({ scope: "local" }) beendet nur die Sitzung dieses Browsers.
   - Passwörter und Tokens erscheinen nie in URLs, in der Konsole oder in der Seite.
   - Ausgabe nur mit textContent. Die eigentliche Zugriffssperre sind GRANT und RLS in Supabase. */
(function () {
  "use strict";

  var ZEITLIMIT_MS = 8000;
  var SITZUNG_SCHLUESSEL = "werkstatt24-sitzung";
  // Erlaubte Ziele nach der Anmeldung (Schutz vor Weiterleitung auf fremde Seiten)
  var ZIELE = ["konto.html", "admin.html", "admin-kunden.html", "admin-bestellungen.html", "admin-statistik.html", "admin-chat.html", "admin-inhalte.html", "admin-produkt-neu.html"];
  var SLUG_MUSTER = /^[a-z0-9]+(-[a-z0-9]+)*$/;

  var euroFormat = new Intl.NumberFormat("de-DE", { style: "currency", currency: "EUR" });
  var datumFormat = new Intl.DateTimeFormat("de-DE", { dateStyle: "medium", timeStyle: "short" });
  function formatEuro(cent) { return euroFormat.format(cent / 100); }
  function formatDatum(text) {
    var d = new Date(text);
    return isNaN(d.getTime()) ? "" : datumFormat.format(d);
  }
  function istGanzzahl(n) { return typeof n === "number" && Number.isSafeInteger(n); }

  // ---- Verbindung ----

  // Sicherheitsbremse wie in produktdaten.js: nur echte Project URL und Publishable Key
  function konfiguration() {
    var k = window.WERKSTATT24_SUPABASE;
    if (!k || typeof k.url !== "string" || typeof k.publishableKey !== "string") { return null; }
    if (!/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(k.url)) { return null; }
    if (!/^sb_publishable_[A-Za-z0-9_-]+$/.test(k.publishableKey)) { return null; }
    return k;
  }

  function sitzungsSpeicher() {
    try {
      var s = window.sessionStorage;
      s.getItem(SITZUNG_SCHLUESSEL);
      return s;
    } catch (e) { return null; }
  }

  var client = null;
  function holeClient() {
    if (client) { return client; }
    var k = konfiguration();
    if (!k) { throw fehler("konfiguration"); }
    if (!window.supabase || typeof window.supabase.createClient !== "function") { throw fehler("konfiguration"); }
    var speicher = sitzungsSpeicher();
    if (!speicher) { throw fehler("speicher"); }
    client = window.supabase.createClient(k.url, k.publishableKey, {
      auth: {
        storage: speicher,
        storageKey: SITZUNG_SCHLUESSEL,
        persistSession: true,
        autoRefreshToken: true,
        detectSessionInUrl: false
      }
    });
    client.auth.onAuthStateChange(beiSitzungsaenderung);
    return client;
  }

  // ---- Anfragen: Zeitlimit, Abbruch, verspätete Antworten verwerfen ----

  var generation = 0;
  var laufend = [];

  function fehler(code) { var e = new Error(code); e.code = code; return e; }

  function brichAlleAb() {
    generation++;
    laufend.forEach(function (c) { c.abort(); });
    laufend = [];
  }

  // fn(client, signal) liefert ein Promise mit { data, error } (supabase-js).
  // Ergebnis: data, oder Fehler. Antworten aus einer älteren "generation" werden verworfen.
  function anfrage(fn) {
    var gen = generation;
    var steuerung = new AbortController();
    laufend.push(steuerung);
    var uhr;
    var zeit = new Promise(function (_, nein) {
      uhr = setTimeout(function () { steuerung.abort(); nein(fehler("zeitlimit")); }, ZEITLIMIT_MS);
    });
    var arbeit = Promise.resolve().then(function () { return fn(holeClient(), steuerung.signal); });
    return Promise.race([arbeit, zeit]).then(function (r) {
      if (gen !== generation) { throw fehler("verworfen"); }
      if (!r) { throw fehler("antwort"); }
      if (r.error) { throw r.error; }
      return r.data;
    }, function (e) {
      if (gen !== generation) { throw fehler("verworfen"); }
      throw e;
    }).finally(function () {
      clearTimeout(uhr);
      laufend = laufend.filter(function (c) { return c !== steuerung; });
    });
  }

  // ---- Fehlertexte (verständlich, ohne technische Details oder Daten) ----

  function fehlertext(e) {
    var code = e && (e.code || "");
    var status = e && e.status;
    var meldung = (e && e.message) || "";
    if (code === "zeitlimit" || /abort/i.test(meldung) || e && e.name === "AbortError") {
      return "Die Verbindung hat zu lange gedauert. Bitte versuche es gleich noch einmal.";
    }
    if (code === "konfiguration") { return "Die Verbindung zur Datenbank ist nicht eingerichtet. Bitte melde das dem Shop-Team."; }
    if (code === "speicher") { return "Dein Browser erlaubt keine Anmeldung, weil der Sitzungsspeicher gesperrt ist. Prüfe die Datenschutz-Einstellungen."; }
    if (code === "invalid_credentials") { return "E-Mail-Adresse oder Passwort ist falsch."; }
    if (code === "user_already_exists" || code === "email_exists") { return "Mit dieser E-Mail-Adresse gibt es schon ein Konto. Melde dich an."; }
    if (code === "weak_password") { return "Das Passwort ist zu schwach. Nimm mindestens 8 Zeichen."; }
    if (code === "signup_disabled") { return "Die Registrierung ist zurzeit geschlossen. Sie wird nur während der Übungen geöffnet."; }
    if (code === "email_address_invalid") { return "Diese E-Mail-Adresse wird nicht angenommen. Bitte nimm eine erfundene Adresse mit @example.com."; }
    if (code === "over_request_rate_limit" || code === "over_email_send_rate_limit" || status === 429) {
      return "Zu viele Versuche in kurzer Zeit. Bitte warte einen Moment und versuche es dann erneut.";
    }
    if (code === "session_not_found" || code === "bad_jwt" || code === "refresh_token_not_found") {
      return "Deine Anmeldung ist abgelaufen. Bitte melde dich erneut an.";
    }
    if (code === "doppelt_slug") { return "Diese Produktkennung (slug) ist schon vergeben. Bitte wähle eine andere."; }
    if (code === "doppelt_name") { return "Diesen Produktnamen gibt es schon. Bitte wähle einen anderen."; }
    if (code === "23505") { return "Dieser Eintrag existiert schon (doppelter Wert). Bitte lade die Seite neu und prüfe die Angaben."; }
    if (code === "23514" || code === "22P02" || code === "23502") { return "Die Datenbank hat die Angaben abgelehnt, weil eine Regel nicht erfüllt ist. Bitte prüfe deine Eingaben."; }
    if (code === "23503") { return "Das geht noch nicht: Es fehlt ein zugehöriger Eintrag (zum Beispiel das Kundenprofil)."; }
    if (code === "42501" || status === 401 || status === 403) { return "Dafür fehlt die Berechtigung."; }
    if (code === "keine_zeile") { return "Nicht gespeichert: keine Berechtigung, oder die Daten wurden zwischenzeitlich geändert. Bitte lade die Seite neu."; }
    if (/fetch|network/i.test(meldung)) { return "Keine Verbindung zur Datenbank. Bitte prüfe deine Internetverbindung."; }
    return "Das hat leider nicht geklappt. Bitte versuche es später noch einmal.";
  }

  // ---- Geschützte Inhalte ----

  function $(id) { return document.getElementById(id); }

  // Blendet alle geschützten Bereiche aus und leert sie (sofort, ohne Netzwerk)
  var leerenRueckruf = null;
  function sperre() {
    brichAlleAb();
    document.querySelectorAll("[data-geschuetzt]").forEach(function (b) { b.hidden = true; });
    document.querySelectorAll("[data-geschuetzt] input, [data-geschuetzt] textarea").forEach(function (f) {
      if (f.type === "checkbox") { f.checked = false; } else { f.value = ""; }
      f.removeAttribute("aria-invalid");
    });
    document.querySelectorAll("[data-geschuetzt] [data-ausgabe]").forEach(function (a) { a.textContent = ""; });
    document.querySelectorAll("[data-geschuetzt] [data-liste]").forEach(function (l) { l.replaceChildren(); });
    document.querySelectorAll("[data-geschuetzt] .formular-fehler").forEach(function (f) { f.replaceChildren(); });
    document.querySelectorAll("[data-geschuetzt] .feld-fehler").forEach(function (f) { f.replaceChildren(); f.hidden = true; });
    document.querySelectorAll("[data-geschuetzt] .formular-meldung").forEach(function (m) { m.textContent = ""; });
    if (leerenRueckruf) { leerenRueckruf(); }
  }

  function zeigeStatus(text, istFehler) {
    var s = $("konto-status");
    if (!s) { return; }
    s.textContent = text || "";
    s.hidden = !text;
    s.classList.toggle("hinweis-fehler", !!istFehler);
  }

  function zeigeKasten(id, an) { var k = $(id); if (k) { k.hidden = !an; } }

  // ---- Sitzung prüfen ----

  var seite = null;            // { admin: bool, zeige(user, istAdmin), leeren() }
  var aktuellerNutzer = null;  // id des zuletzt bestätigten Nutzers
  var pruefungGeplant = false;

  function istAdmin(user) {
    return anfrage(function (c, signal) {
      return c.from("admins").select("user_id").eq("user_id", user.id).abortSignal(signal);
    }).then(function (zeilen) {
      if (!Array.isArray(zeilen)) { throw fehler("antwort"); }
      return zeilen.length === 1 && zeilen[0].user_id === user.id;
    });
  }

  // Liefert den beim Server bestätigten Nutzer oder null (nicht angemeldet / abgelaufen)
  function bestaetigterNutzer() {
    return anfrage(function (c) { return c.auth.getSession(); }).then(function (d) {
      if (!d || !d.session) { return null; }
      return anfrage(function (c) { return c.auth.getUser(); }).then(function (u) {
        return (u && u.user && u.user.id) ? u.user : null;
      }, function (e) {
        // Sitzung beim Server unbekannt oder Token ungültig: lokal aufräumen
        if (e && (e.status === 401 || e.status === 403 || e.code === "session_not_found" || e.code === "bad_jwt")) {
          entferneSitzungLokal();
          return null;
        }
        throw e;
      });
    });
  }

  function pruefeZugang() {
    pruefungGeplant = false;
    if (!seite) { return; }
    sperre();
    zeigeKasten("nicht-angemeldet", false);
    zeigeKasten("kein-zugriff", false);
    zeigeStatus(seite.admin ? "Anmeldung und Admin-Recht werden geprüft …" : "Anmeldung wird geprüft …");
    var gen = generation;
    var nutzer = null;
    bestaetigterNutzer().then(function (user) {
      if (gen !== generation) { return null; }
      if (!user) {
        aktuellerNutzer = null;
        zeigeStatus("");
        zeigeKasten("nicht-angemeldet", true);
        return null;
      }
      nutzer = user;
      return istAdmin(user).then(function (admin) {
        if (gen !== generation) { return; }
        if (seite.admin && !admin) {
          aktuellerNutzer = user.id;
          zeigeStatus("");
          zeigeKasten("kein-zugriff", true);
          return;
        }
        aktuellerNutzer = user.id;
        zeigeStatus("");
        seite.zeige(user, admin);
      });
    }).catch(function (e) {
      if (e && e.code === "verworfen") { return; }
      sperre();
      zeigeStatus((nutzer ? "Die Prüfung ist fehlgeschlagen. Geschützte Inhalte bleiben verborgen. " : "") + fehlertext(e), true);
    });
  }

  function planePruefung() {
    if (pruefungGeplant) { return; }
    pruefungGeplant = true;
    setTimeout(pruefeZugang, 0);
  }

  // Wichtig: keine asynchronen Supabase-Aufrufe in diesem Callback.
  function beiSitzungsaenderung(ereignis, sitzung) {
    if (!seite || abmeldenLaeuft) { return; }
    var neueId = sitzung && sitzung.user ? sitzung.user.id : null;
    if (ereignis === "SIGNED_OUT" || (aktuellerNutzer && neueId !== aktuellerNutzer)) {
      sperre();
      aktuellerNutzer = null;
      planePruefung();
    }
  }

  function entferneSitzungLokal() {
    var s = sitzungsSpeicher();
    if (!s) { return; }
    [SITZUNG_SCHLUESSEL, SITZUNG_SCHLUESSEL + "-code-verifier", SITZUNG_SCHLUESSEL + "-user"].forEach(function (k) {
      try { s.removeItem(k); } catch (e) { /* nichts */ }
    });
  }

  // Abmelden nur in diesem Browser (scope "local"). Persönliche Daten verschwinden sofort,
  // die lokale Sitzung wird auch bei einem Netzwerkfehler entfernt.
  var abmeldenLaeuft = false;
  function abmelden() {
    if (abmeldenLaeuft) { return Promise.resolve(); }
    abmeldenLaeuft = true;
    sperre();
    zeigeKasten("nicht-angemeldet", false);
    zeigeKasten("kein-zugriff", false);
    aktuellerNutzer = null;
    zeigeStatus("Du wirst abgemeldet …");
    var c;
    try { c = holeClient(); } catch (e) { c = null; }
    var arbeit = c ? c.auth.signOut({ scope: "local" }) : Promise.resolve();
    var zeit = new Promise(function (ja) { setTimeout(ja, ZEITLIMIT_MS); });
    return Promise.race([arbeit, zeit]).catch(function () { /* egal: lokal wird trotzdem aufgeräumt */ })
      .then(function () {
        entferneSitzungLokal();
        window.location.replace("anmelden.html?abgemeldet=1");
      });
  }

  // Seite schützen: einmal pro Seite aufrufen
  function schuetzeSeite(optionen) {
    seite = optionen;
    leerenRueckruf = optionen.leeren || null;
    document.querySelectorAll("[data-abmelden]").forEach(function (k) {
      k.addEventListener("click", function () { abmelden(); });
    });
    try { holeClient(); } catch (e) {
      sperre();
      zeigeStatus(fehlertext(e), true);
      return;
    }
    pruefeZugang();
  }

  // Beim Verlassen der Seite alles leeren, damit der Browser-Zwischenspeicher keine Daten enthält.
  // Kommt die Seite per "Zurück" wieder, wird erneut geprüft, bevor etwas sichtbar wird.
  // Passwortfelder werden auf jeder Seite geleert (auch auf Anmelde- und Registrierungsseite).
  window.addEventListener("pagehide", function () {
    document.querySelectorAll("input[type=password]").forEach(function (f) { f.value = ""; });
    if (seite) { sperre(); }
  });
  window.addEventListener("pageshow", function (e) {
    if (seite && e.persisted && !abmeldenLaeuft) { pruefeZugang(); }
  });

  // ---- Weiterleitungsziel ----

  function erlaubtesZiel(wert) {
    if (typeof wert !== "string") { return null; }
    var m = /^admin-produkt\.html\?slug=([a-z0-9-]+)$/.exec(wert);
    if (m && SLUG_MUSTER.test(m[1])) { return wert; }
    return ZIELE.indexOf(wert) >= 0 ? wert : null;
  }
  function zielAusUrl() {
    var p = new URLSearchParams(window.location.search);
    return erlaubtesZiel(p.get("ziel"));
  }
  // Link zur Anmeldung mit Rückkehr auf die aktuelle Seite (nur erlaubte Ziele)
  function setzeAnmeldeLinks() {
    var hier = window.location.pathname.split("/").pop() + window.location.search;
    var ziel = erlaubtesZiel(hier);
    document.querySelectorAll("a[data-anmelde-link]").forEach(function (a) {
      a.href = "anmelden.html" + (ziel ? "?ziel=" + encodeURIComponent(ziel) : "");
    });
  }

  // ---- Formulare: Fehleranzeige, Meldungen ----

  function feldFehlerElement(feld) {
    var id = feld.id + "-fehler";
    var el = $(id);
    if (!el) {
      el = document.createElement("p");
      el.id = id;
      el.className = "feld-fehler";
      el.hidden = true;
      feld.insertAdjacentElement("afterend", el);
    }
    return el;
  }

  function leereFehler(form) {
    form.querySelectorAll("[aria-invalid]").forEach(function (f) { f.removeAttribute("aria-invalid"); });
    form.querySelectorAll(".feld-fehler").forEach(function (f) { f.textContent = ""; f.hidden = true; });
    var liste = form.querySelector(".formular-fehler");
    if (liste) { liste.replaceChildren(); }
  }

  // fehlerListe: [{ feld: Element|null, text }]. Fokus auf das erste fehlerhafte Feld.
  function zeigeFehler(form, fehlerListe) {
    leereFehler(form);
    if (!fehlerListe.length) { return; }
    var box = form.querySelector(".formular-fehler");
    if (box) {
      var titel = document.createElement("p");
      titel.textContent = fehlerListe.length === 1 ? "Bitte prüfe deine Angabe:" : "Bitte prüfe deine Angaben:";
      var ul = document.createElement("ul");
      fehlerListe.forEach(function (f) {
        var li = document.createElement("li");
        li.textContent = f.text;
        ul.appendChild(li);
      });
      box.append(titel, ul);
    }
    fehlerListe.forEach(function (f) {
      if (!f.feld) { return; }
      f.feld.setAttribute("aria-invalid", "true");
      var el = feldFehlerElement(f.feld);
      el.textContent = f.text;
      el.hidden = false;
      var beschr = (f.feld.getAttribute("aria-describedby") || "").split(" ").filter(Boolean);
      if (beschr.indexOf(el.id) < 0) { beschr.push(el.id); f.feld.setAttribute("aria-describedby", beschr.join(" ")); }
    });
    var erstes = fehlerListe.filter(function (f) { return f.feld; })[0];
    if (erstes) { erstes.feld.focus(); } else if (box) { box.focus(); }
  }

  function meldung(form, text) {
    var m = form.querySelector(".formular-meldung");
    if (m) { m.textContent = text; }
  }

  // Senden sperren, ohne den Fokus zu verlieren (aria-disabled statt disabled)
  function beschaeftigt(form, an) {
    form.dataset.beschaeftigt = an ? "1" : "";
    form.querySelectorAll("button[type=submit]").forEach(function (b) {
      if (an) { b.setAttribute("aria-disabled", "true"); } else { b.removeAttribute("aria-disabled"); }
    });
  }
  function istBeschaeftigt(form) { return form.dataset.beschaeftigt === "1"; }

  // ---- Prüfregeln (wie in der Datenbank) ----

  function text(f) { return (f.value || "").trim(); }
  function pruefeName(feld, bezeichnung, liste) {
    var w = text(feld);
    if (!w) { liste.push({ feld: feld, text: bezeichnung + " fehlt." }); }
    else if (w.length > 100) { liste.push({ feld: feld, text: bezeichnung + " darf höchstens 100 Zeichen lang sein." }); }
    return w;
  }
  function pruefePflicht(feld, bezeichnung, liste, max) {
    var w = text(feld);
    if (!w) { liste.push({ feld: feld, text: bezeichnung + " fehlt." }); }
    else if (max && w.length > max) { liste.push({ feld: feld, text: bezeichnung + " darf höchstens " + max + " Zeichen lang sein." }); }
    return w;
  }
  function pruefePlz(feld, liste) {
    var w = text(feld);
    if (!/^[0-9]{5}$/.test(w)) { liste.push({ feld: feld, text: "Die Postleitzahl muss genau 5 Ziffern haben." }); }
    return w;
  }

  // Adressfelder lesen und prüfen. felder: { empfaenger, strasse, hausnummer, plz, ort }
  function leseAdresse(felder, liste) {
    return {
      empfaenger: pruefePflicht(felder.empfaenger, "Empfänger", liste, 200),
      strasse: pruefePflicht(felder.strasse, "Straße", liste, 200),
      hausnummer: pruefePflicht(felder.hausnummer, "Hausnummer", liste, 20),
      plz: pruefePlz(felder.plz, liste),
      ort: pruefePflicht(felder.ort, "Ort", liste, 200),
      land: "DE"
    };
  }

  // Eine Zeile aus einer 1:1-Einbettung (PostgREST liefert Objekt oder Liste)
  function einzeln(wert) {
    if (Array.isArray(wert)) { return wert.length ? wert[0] : null; }
    return wert || null;
  }

  // ---- Bestellungen anzeigen (Konto und Admin, nur lesen) ----

  var STATUS = { neu: "Neu", versendet: "Versendet", storniert: "Storniert" };

  // Summen wie in datenmodell.md: Warenwert + gespeicherte Versandkosten, MwSt. = Gesamt × 19/119
  function summen(b) {
    var waren = 0;
    (b.bestellpositionen || []).forEach(function (p) { waren += p.einzelpreis_cent * p.menge; });
    var gesamt = waren + b.versandkosten_cent;
    var mwst = Math.floor((gesamt * 19 * 2 + 119) / 238);   // kaufmännisch gerundet, nur ganze Zahlen
    return { waren: waren, versand: b.versandkosten_cent, gesamt: gesamt, mwst: mwst };
  }

  function pruefeBestellung(b) {
    if (!b || typeof b.bestellnummer !== "string" || !STATUS[b.status]) { return false; }
    if (!istGanzzahl(b.versandkosten_cent) || b.versandkosten_cent < 0) { return false; }
    if (!Array.isArray(b.bestellpositionen)) { return false; }
    return b.bestellpositionen.every(function (p) {
      return p && typeof p.produktname === "string" && istGanzzahl(p.einzelpreis_cent) && istGanzzahl(p.menge);
    });
  }

  function neu(tag, inhalt, klasse) {
    var el = document.createElement(tag);
    if (inhalt !== undefined && inhalt !== null) { el.textContent = inhalt; }
    if (klasse) { el.className = klasse; }
    return el;
  }

  function adressZeilen(a) {
    if (!a) { return []; }
    return [a.empfaenger, a.strasse + " " + a.hausnummer, a.plz + " " + a.ort, a.land === "DE" ? "Deutschland" : a.land];
  }

  // Liefert ein <article> für eine Bestellung. kunde: optionaler Text (nur Admin)
  function bestellKarte(b, kunde) {
    var art = neu("article", null, "bestell-karte");
    var kopf = neu("h3", "Bestellung " + b.bestellnummer);
    art.appendChild(kopf);
    var meta = neu("p", null, "bestell-meta");
    meta.textContent = "Bestellt am " + formatDatum(b.bestellt_am) + " · Status: " + STATUS[b.status] +
      (kunde ? " · Kunde: " + kunde : "");
    art.appendChild(meta);

    var tab = neu("table", null, "admin-tabelle");
    var cap = neu("caption", "Positionen der Bestellung " + b.bestellnummer, "nur-leser");
    tab.appendChild(cap);
    var thead = neu("thead");
    var tr = neu("tr");
    ["Produkt", "Einzelpreis", "Menge", "Summe"].forEach(function (t) {
      var th = neu("th", t); th.scope = "col"; tr.appendChild(th);
    });
    thead.appendChild(tr);
    tab.appendChild(thead);
    var tbody = neu("tbody");
    b.bestellpositionen.forEach(function (p) {
      var z = neu("tr");
      var th = neu("th", p.produktname); th.scope = "row"; z.appendChild(th);
      var t1 = neu("td", formatEuro(p.einzelpreis_cent)); t1.dataset.label = "Einzelpreis"; z.appendChild(t1);
      var t2 = neu("td", String(p.menge)); t2.dataset.label = "Menge"; z.appendChild(t2);
      var t3 = neu("td", formatEuro(p.einzelpreis_cent * p.menge)); t3.dataset.label = "Summe"; z.appendChild(t3);
      tbody.appendChild(z);
    });
    tab.appendChild(tbody);
    art.appendChild(tab);

    var s = summen(b);
    var dl = neu("dl", null, "summen");
    [["Warenwert", formatEuro(s.waren)],
     ["Versandkosten", s.versand === 0 ? "kostenlos" : formatEuro(s.versand)],
     ["Gesamtsumme (inkl. MwSt. und Versand)", formatEuro(s.gesamt)],
     ["Darin enthaltene MwSt. (19 %)", formatEuro(s.mwst)]].forEach(function (paar, i) {
      var d = neu("div", null, i === 2 ? "gesamt" : "");
      d.append(neu("dt", paar[0]), neu("dd", paar[1]));
      dl.appendChild(d);
    });
    art.appendChild(dl);

    var lief = einzeln(b.lieferadressen);
    art.appendChild(neu("h4", "Lieferadresse"));
    var adr = neu("p", null, "adresse");
    adressZeilen(lief).forEach(function (zeile, i) {
      if (i) { adr.appendChild(document.createElement("br")); }
      adr.appendChild(document.createTextNode(zeile));
    });
    if (!lief) { adr.textContent = "Keine Lieferadresse gespeichert."; }
    art.appendChild(adr);
    return art;
  }

  var BESTELL_SPALTEN = "id, bestellnummer, status, versandkosten_cent, bestellt_am, " +
    "bestellpositionen(produkt_id, produktname, einzelpreis_cent, mwst_prozent, menge), " +
    "lieferadressen(empfaenger, strasse, hausnummer, plz, ort, land)";

  // ---- Euro-Eingabe ("14,90" -> 1490 Cent), ohne Rundungsfehler ----
  function euroZuCent(eingabe) {
    var w = String(eingabe || "").trim().replace(/\s|€/g, "");
    var m = /^(\d{1,6})(?:[.,](\d{1,2}))?$/.exec(w);
    if (!m) { return null; }
    var cent = parseInt(m[1], 10) * 100 + (m[2] ? parseInt((m[2] + "0").slice(0, 2), 10) : 0);
    return cent;
  }
  function centZuEingabe(cent) {
    return Math.floor(cent / 100) + "," + String(cent % 100).padStart(2, "0");
  }

  window.W24Konto = {
    anfrage: anfrage,
    holeClient: holeClient,
    fehler: fehler,
    fehlertext: fehlertext,
    schuetzeSeite: schuetzeSeite,
    bestaetigterNutzer: bestaetigterNutzer,
    istAdmin: istAdmin,
    abmelden: abmelden,
    sperre: sperre,
    zeigeStatus: zeigeStatus,
    konfiguration: konfiguration,
    zielAusUrl: zielAusUrl,
    setzeAnmeldeLinks: setzeAnmeldeLinks,
    leereFehler: leereFehler,
    zeigeFehler: zeigeFehler,
    meldung: meldung,
    beschaeftigt: beschaeftigt,
    istBeschaeftigt: istBeschaeftigt,
    pruefeName: pruefeName,
    pruefePflicht: pruefePflicht,
    leseAdresse: leseAdresse,
    einzeln: einzeln,
    bestellKarte: bestellKarte,
    pruefeBestellung: pruefeBestellung,
    BESTELL_SPALTEN: BESTELL_SPALTEN,
    formatEuro: formatEuro,
    formatDatum: formatDatum,
    euroZuCent: euroZuCent,
    centZuEingabe: centZuEingabe,
    SLUG_MUSTER: SLUG_MUSTER,
    neu: neu
  };
})();
