/* ===== Produktdaten aus Supabase =====
   Supabase ist die führende Quelle für Name, Preis, Texte, technische Daten, Bestand und Aktiv-Status.
   Das HTML enthält nur das Gerüst, feste Überschriften und (bei den drei Startprodukten) das Bild.
   CMS: Bild und Alternativtext der übrigen Produkte kommen aus der Tabelle bilder. Auf der Startseite
   entstehen Karten für Produkte ohne feste Karte aus <template id="karte-vorlage">, auf produkt.html
   wird das Bild gesetzt.
   Die Website liest nur (Rolle anon mit dem Publishable Key). Ausgabe nur mit textContent.

   Für app.js (Warenkorb) stellt diese Datei bereit:
   - W24Produktdaten.laden(slugs)  -> Promise mit { produkte: Map(slug -> Produkt), ungueltig: [slugs] }
                                      oder Fehler (Verbindung, Zeitlimit, ungültige Antwort)
   - W24Produktdaten.seite         -> Promise der Daten dieser Seite (Startseite/Detailseite), sonst null
   - W24Produktdaten.grenze(p)     -> höchste Menge im Warenkorb: Bestand, aber nie mehr als 10 */
(function () {
  "use strict";

  var ZEITLIMIT_MS = 8000;   // danach gilt die Datenbank als nicht erreichbar
  var KNAPP_BIS = 5;         // Projektregel: 1 bis 5 Stück = "Nur noch X Stück auf Lager"
  var MAX_MENGE = 10;        // höchstens 10 Stück pro Produkt im Warenkorb
  var ARTEN = ["lieferumfang", "einsatz", "hinweis"];
  var SPALTEN = "slug, name, kurzbeschreibung, beschreibung, lieferumfang_anmerkung, preis_cent, " +
                "lagerbestand, ist_aktiv, produkt_infos(art, position, inhalt), " +
                "produkt_daten(position, bezeichnung, wert), bilder(datei, alt_text, breite, hoehe, ki_generiert)";
  var BILD_MUSTER = /^[a-z0-9]+(-[a-z0-9]+)*\.webp$/;

  var euroFormat = new Intl.NumberFormat("de-DE", { style: "currency", currency: "EUR" });
  function formatEuro(cent) { return euroFormat.format(cent / 100); }

  function istGanzzahl(n) { return typeof n === "number" && Number.isSafeInteger(n); }
  function istText(t) { return typeof t === "string" && t.trim() !== ""; }

  // ---- Verbindung ----

  // Sicherheitsbremse: nur eine echte Project URL und ein Publishable Key werden verwendet
  function konfiguration() {
    var k = window.WERKSTATT24_SUPABASE;
    if (!k || typeof k.url !== "string" || typeof k.publishableKey !== "string") { return null; }
    if (!/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(k.url)) { return null; }
    if (!/^sb_publishable_[A-Za-z0-9_-]+$/.test(k.publishableKey)) { return null; }
    return k;
  }

  var client = null;
  function holeClient() {
    if (client) { return client; }
    var k = konfiguration();
    if (!k) { throw new Error("Supabase-Konfiguration fehlt oder ist ungültig."); }
    if (!window.supabase || typeof window.supabase.createClient !== "function") {
      throw new Error("supabase-js wurde nicht geladen.");
    }
    // Kein Login in diesem Schritt: keine Sitzung speichern (kein zusätzlicher LocalStorage-Eintrag)
    client = window.supabase.createClient(k.url, k.publishableKey, {
      auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false }
    });
    return client;
  }

  // ---- Prüfung der Antwort ----

  function nachPosition(a, b) { return a.position - b.position; }

  // Bild aus dem Katalog (bilder). Ein veröffentlichtes Produkt hat immer eines (Prüfung in cms.sql).
  function pruefeBild(b) {
    if (!b || typeof b.datei !== "string" || !BILD_MUSTER.test(b.datei)) { return null; }
    if (!istText(b.alt_text) || typeof b.ki_generiert !== "boolean") { return null; }
    if (!istGanzzahl(b.breite) || !istGanzzahl(b.hoehe) || b.breite < 1 || b.hoehe < 1 ||
        b.breite > 4000 || b.hoehe > 4000) { return null; }
    return { datei: b.datei, alt: b.alt_text, breite: b.breite, hoehe: b.hoehe, ki: b.ki_generiert };
  }

  // Gibt das geprüfte Produkt zurück oder null, wenn etwas fehlt oder nicht passt
  function pruefeProdukt(z) {
    if (!z || typeof z.slug !== "string" || !/^[a-z0-9-]+$/.test(z.slug)) { return null; }
    if (!istText(z.name) || !istText(z.kurzbeschreibung) || !istText(z.beschreibung)) { return null; }
    if (z.lieferumfang_anmerkung !== null && !istText(z.lieferumfang_anmerkung)) { return null; }
    if (!istGanzzahl(z.preis_cent) || z.preis_cent <= 0) { return null; }        // Preis größer als 0
    if (!istGanzzahl(z.lagerbestand) || z.lagerbestand < 0) { return null; }
    if (z.ist_aktiv !== true) { return null; }
    if (!Array.isArray(z.produkt_infos) || !Array.isArray(z.produkt_daten)) { return null; }
    var bild = pruefeBild(z.bilder);
    if (!bild) { return null; }

    var infos = { lieferumfang: [], einsatz: [], hinweis: [] };
    for (var i = 0; i < z.produkt_infos.length; i++) {
      var info = z.produkt_infos[i];
      if (!info || ARTEN.indexOf(info.art) < 0 || !istGanzzahl(info.position) || !istText(info.inhalt)) { return null; }
      infos[info.art].push({ position: info.position, inhalt: info.inhalt });
    }
    ARTEN.forEach(function (art) { infos[art].sort(nachPosition); });

    var daten = [];
    for (var j = 0; j < z.produkt_daten.length; j++) {
      var d = z.produkt_daten[j];
      if (!d || !istGanzzahl(d.position) || !istText(d.bezeichnung) || !istText(d.wert)) { return null; }
      daten.push({ position: d.position, bezeichnung: d.bezeichnung, wert: d.wert });
    }
    daten.sort(nachPosition);

    return {
      slug: z.slug,
      name: z.name.trim(),
      kurzbeschreibung: z.kurzbeschreibung,
      beschreibung: z.beschreibung,
      anmerkung: z.lieferumfang_anmerkung,
      preisCent: z.preis_cent,
      bestand: z.lagerbestand,
      infos: infos,
      daten: daten,
      bild: bild
    };
  }

  // Gültige Produkte kommen in die Map. Ungültige Zeilen werden gemerkt, aber NICHT als
  // "nicht vorhanden" behandelt: So entfernt der Warenkorb nichts wegen einer fehlerhaften Antwort.
  function pruefeAntwort(zeilen, slugs) {
    var produkte = new Map();
    var ungueltig = [];
    zeilen.forEach(function (z) {
      var slug = z && typeof z.slug === "string" ? z.slug : "(ohne slug)";
      if (slugs && slugs.indexOf(slug) < 0) { return; }        // nicht angefragt: ignorieren
      var p = pruefeProdukt(z);
      if (!p || produkte.has(p.slug)) { ungueltig.push(slug); return; }
      produkte.set(p.slug, p);
    });
    return { produkte: produkte, ungueltig: ungueltig };
  }

  // ---- Laden ----

  // slugs: Liste von Produktkennungen oder null (= alle aktiven Produkte)
  function laden(slugs) {
    return new Promise(function (erfolg, fehler) {
      var c;
      try { c = holeClient(); } catch (f) { fehler(f); return; }

      var fertig = false;
      var abbruch = new AbortController();
      var uhr = window.setTimeout(function () {
        abbruch.abort();
        if (!fertig) { fertig = true; fehler(new Error("Zeitlimit überschritten.")); }
      }, ZEITLIMIT_MS);

      // ist_aktiv wird zusätzlich gefiltert: RLS zeigt Besuchern nur aktive Produkte,
      // ein später angemeldeter Admin sähe aber auch inaktive.
      // Reihenfolge nach Anlagedatum (id): neue Produkte stehen hinten
      var abfrage = c.from("produkte").select(SPALTEN).eq("ist_aktiv", true).order("id");
      if (slugs) { abfrage = abfrage.in("slug", slugs); }

      abfrage.abortSignal(abbruch.signal).then(function (antwort) {
        if (fertig) { return; }
        fertig = true;
        window.clearTimeout(uhr);
        if (!antwort || antwort.error || !Array.isArray(antwort.data)) {
          fehler(new Error("Ungültige Antwort der Datenbank."));
          return;
        }
        erfolg(pruefeAntwort(antwort.data, slugs));
      }, function (f) {
        if (fertig) { return; }
        fertig = true;
        window.clearTimeout(uhr);
        fehler(f);
      });
    });
  }

  function grenze(p) { return Math.min(MAX_MENGE, p.bestand); }

  // ---- Anzeige ----

  function feld(box, name) { return box.querySelector("[data-feld='" + name + "']"); }

  function setzeText(box, name, text) {
    var el = feld(box, name);
    if (el) { el.textContent = text; }
  }

  function setzeBestand(box, p) {
    var el = feld(box, "bestand");
    if (!el) { return; }
    el.classList.remove("bestand-ok", "bestand-knapp", "bestand-leer");
    if (p.bestand === 0) {
      el.textContent = "Zurzeit nicht verfügbar";
      el.classList.add("bestand-leer");
    } else if (p.bestand <= KNAPP_BIS) {
      el.textContent = "Nur noch " + p.bestand + " Stück auf Lager";
      el.classList.add("bestand-knapp");
    } else {
      el.textContent = "Auf Lager";
      el.classList.add("bestand-ok");
    }
  }

  function setzeKnopf(box, p) {
    var knopf = box.querySelector("[data-produkt-id]");
    if (knopf) { knopf.disabled = !p || p.bestand === 0; }
  }

  function fuelleListe(box, art, eintraege) {
    var block = box.querySelector("[data-block='" + art + "']");
    var liste = box.querySelector("[data-liste='" + art + "']");
    if (!liste) { return; }
    liste.textContent = "";
    eintraege.forEach(function (e) {
      var li = document.createElement("li");
      li.textContent = e.inhalt;
      liste.appendChild(li);
    });
    if (block) { block.hidden = eintraege.length === 0; }
  }

  function fuelleTechnik(box, daten) {
    var tbody = box.querySelector("[data-liste='daten']");
    if (!tbody) { return; }
    tbody.textContent = "";
    daten.forEach(function (d) {
      var tr = document.createElement("tr");
      var th = document.createElement("th");
      th.scope = "row";
      th.textContent = d.bezeichnung;
      var td = document.createElement("td");
      td.textContent = d.wert;
      tr.appendChild(th);
      tr.appendChild(td);
      tbody.appendChild(tr);
    });
    var block = box.querySelector("[data-block='technik']");
    if (block) { block.hidden = daten.length === 0; }
  }

  // Bild aus dem Katalog in einen Rahmen [data-feld='bild'] setzen (Vorlagenseite und neue Karten).
  // sofort = Hauptbild einer Produktseite (kein Lazy Loading), sonst lazy.
  function setzeBild(box, p, sofort) {
    var rahmen = feld(box, "bild");
    if (!rahmen) { return; }
    var img = rahmen.querySelector("img");
    if (!img) {
      img = document.createElement("img");
      if (sofort) { img.setAttribute("fetchpriority", "high"); }
      else { img.loading = "lazy"; img.decoding = "async"; }
      rahmen.appendChild(img);
    }
    img.alt = p.bild.alt;
    img.width = p.bild.breite;
    img.height = p.bild.hoehe;
    var pfad = "bilder/" + p.bild.datei;   // Startseite und produkt.html liegen im Hauptordner
    if (img.getAttribute("src") !== pfad) { img.setAttribute("src", pfad); }
    var ki = feld(box, "ki-hinweis");
    if (ki) { ki.hidden = !p.bild.ki; }
    var figur = feld(box, "bild-figur");
    if (figur) { figur.hidden = false; }
  }

  var statusFeld = document.getElementById("daten-status");
  var fehlerFeld = document.getElementById("daten-fehler");

  function zeigeLaden() {
    if (statusFeld) { statusFeld.textContent = "Produktdaten werden geladen …"; }
  }

  function zeigeFehler(text) {
    if (statusFeld) { statusFeld.textContent = ""; }
    if (fehlerFeld) {
      fehlerFeld.hidden = false;
      fehlerFeld.textContent = text;
    }
  }

  function versteckeFehler() {
    if (fehlerFeld) {
      fehlerFeld.hidden = true;
      fehlerFeld.textContent = "";
    }
  }

  // Alle "In den Warenkorb"-Buttons sperren (vor jedem Laden und bei Fehlern)
  function sperreAlleKnoepfe() {
    var knoepfe = document.querySelectorAll("[data-produkt-id]");
    for (var i = 0; i < knoepfe.length; i++) { knoepfe[i].disabled = true; }
  }

  var FEHLER_TEXT = "Die Produktdaten können gerade nicht geladen werden. Bitte versuche es später noch einmal. " +
                    "Bis dahin kannst du nichts in den Warenkorb legen.";
  var FEHLER_TEIL = "Die Angaben zu einzelnen Produkten sind gerade fehlerhaft und werden nicht angezeigt. " +
                    "Diese Produkte kannst du zurzeit nicht in den Warenkorb legen.";

  // Startseite, CMS: Karten für veröffentlichte Produkte ohne feste Karte (aus <template id="karte-vorlage">).
  // Vorhandene neue Karten werden wiederverwendet, nicht mehr gelieferte entfernt.
  var vorlage = document.getElementById("karte-vorlage");
  var kartenListe = document.querySelector(".karten");
  var neueKarten = new Map();   // slug -> Karte

  function zeigeNeueKarten(feste, ergebnis) {
    if (!vorlage || !kartenListe || !vorlage.content) { return 0; }
    var festeSlugs = feste.map(function (k) { return k.getAttribute("data-produkt"); });
    var gesehen = [];
    ergebnis.produkte.forEach(function (p, slug) {
      if (festeSlugs.indexOf(slug) >= 0) { return; }
      gesehen.push(slug);
      var karte = neueKarten.get(slug);
      if (!karte) {
        karte = vorlage.content.querySelector(".karte").cloneNode(true);
        karte.setAttribute("data-produkt", slug);
        karte.setAttribute("data-neu", "");
        var link = karte.querySelector("[data-feld='link']");
        if (link) { link.setAttribute("href", "produkt.html?slug=" + encodeURIComponent(slug)); }
        var knopf = karte.querySelector("[data-produkt-id]");
        if (knopf) { knopf.setAttribute("data-produkt-id", slug); }
        neueKarten.set(slug, karte);
      }
      kartenListe.appendChild(karte);   // auch bei vorhandener Karte: Reihenfolge wie geliefert
      setzeBild(karte, p, false);
      setzeText(karte, "name", p.name);
      setzeText(karte, "kurzbeschreibung", p.kurzbeschreibung);
      setzeText(karte, "preis", formatEuro(p.preisCent));
      setzeBestand(karte, p);
      setzeKnopf(karte, p);
      karte.hidden = false;
    });
    neueKarten.forEach(function (karte, slug) {
      if (gesehen.indexOf(slug) < 0) { karte.remove(); neueKarten.delete(slug); }
    });
    return gesehen.length;
  }

  // Startseite: Karten mit data-produkt="<slug>"
  function zeigeKarten(karten, ergebnis) {
    var sichtbar = zeigeNeueKarten(karten, ergebnis);
    karten.forEach(function (karte) {
      var slug = karte.getAttribute("data-produkt");
      var p = ergebnis.produkte.get(slug);
      if (!p) {
        // Ungültige Daten: Karte bleibt ohne Angaben, Button gesperrt. Nicht vorhanden/inaktiv: ausblenden.
        karte.hidden = ergebnis.ungueltig.indexOf(slug) < 0;
        if (!karte.hidden) { sichtbar++; }
        setzeKnopf(karte, null);
        // Keine alten Angaben stehen lassen (zum Beispiel nach erneutem Laden)
        setzeText(karte, "kurzbeschreibung", "");
        setzeText(karte, "preis", "");
        setzeText(karte, "bestand", "");
        return;
      }
      setzeText(karte, "name", p.name);
      setzeText(karte, "kurzbeschreibung", p.kurzbeschreibung);
      setzeText(karte, "preis", formatEuro(p.preisCent));
      setzeBestand(karte, p);
      setzeKnopf(karte, p);
      karte.hidden = false;
      sichtbar++;
    });
    var keine = document.getElementById("keine-produkte");
    if (keine) { keine.hidden = sichtbar > 0; }
  }

  // Detailseite: .produkt-seite mit data-produkt="<slug>"
  function zeigeDetail(seite, ergebnis) {
    var slug = seite.getAttribute("data-produkt");
    var p = ergebnis.produkte.get(slug);
    var verfuegbar = seite.querySelectorAll("[data-nur-verfuegbar]");
    var nicht = document.getElementById("nicht-erhaeltlich");
    var i;

    if (!p) {
      // Zuerst den Hinweis zeigen (mit Rücklink), erst danach die Produktangaben ausblenden.
      // Bei fehlerhaften Daten zeigt stattdessen der Fehlerhinweis den Grund.
      if (nicht && ergebnis.ungueltig.indexOf(slug) < 0) { nicht.hidden = false; }
      setzeKnopf(seite, null);
      for (i = 0; i < verfuegbar.length; i++) { verfuegbar[i].hidden = true; }
      var figur = feld(seite, "bild-figur");   // nur produkt.html: kein Bild ohne Produkt
      if (figur) { figur.hidden = true; }
      return;
    }

    // Produkt (wieder) erhältlich: Hinweis aus-, Produktangaben einblenden
    if (nicht) { nicht.hidden = true; }
    for (i = 0; i < verfuegbar.length; i++) { verfuegbar[i].hidden = false; }

    setzeText(seite, "name", p.name);
    setzeBild(seite, p, true);   // nur auf produkt.html vorhanden (feste Seiten haben das Bild im HTML)
    setzeText(seite, "preis", formatEuro(p.preisCent));
    setzeText(seite, "kurzbeschreibung", p.kurzbeschreibung);
    setzeText(seite, "beschreibung", p.beschreibung);
    setzeBestand(seite, p);
    fuelleListe(seite, "lieferumfang", p.infos.lieferumfang);
    fuelleListe(seite, "einsatz", p.infos.einsatz);
    fuelleListe(seite, "hinweis", p.infos.hinweis);
    var anmerkung = feld(seite, "anmerkung");
    if (anmerkung) {
      anmerkung.textContent = p.anmerkung || "";
      anmerkung.hidden = !p.anmerkung;
    }
    fuelleTechnik(seite, p.daten);
    setzeKnopf(seite, p);

    // Name auch in Brotkrumen und Fenstertitel aktuell halten
    var krume = document.querySelector(".brotkrumen [aria-current='page']");
    if (krume) { krume.textContent = p.name; }
    document.title = p.name + " – WERKSTATT24";
  }

  // ---- Start ----

  // Feste Karten aus dem HTML (neue Karten aus der Vorlage tragen data-neu und zählen nicht dazu)
  var karten = Array.prototype.slice.call(document.querySelectorAll(".karte[data-produkt]:not([data-neu])"));
  var detail = document.querySelector(".produkt-seite[data-produkt]");
  var seite = null;
  var ladeNr = 0;

  // Meldet app.js die aktuellen Daten dieser Seite (oder null bei einem Fehler)
  function melde(ergebnis) {
    document.dispatchEvent(new CustomEvent("w24:produktdaten", { detail: ergebnis }));
  }

  // Lädt die Daten dieser Seite und zeigt sie an. Gibt ein Promise zurück.
  function ladeUndZeige() {
    var nr = ++ladeNr;
    sperreAlleKnoepfe();
    zeigeLaden();
    var slugs = detail ? [detail.getAttribute("data-produkt")] : null;
    var p = laden(slugs).then(function (ergebnis) {
      if (nr !== ladeNr) { return ergebnis; }        // inzwischen neu geladen
      if (statusFeld) { statusFeld.textContent = ""; }
      versteckeFehler();
      if (karten.length) { zeigeKarten(karten, ergebnis); }
      if (detail) { zeigeDetail(detail, ergebnis); }
      if (ergebnis.ungueltig.length) { zeigeFehler(FEHLER_TEIL); }
      melde(ergebnis);
      return ergebnis;
    }, function (f) {
      if (nr === ladeNr) {
        // Buttons bleiben gesperrt
        zeigeFehler(FEHLER_TEXT);
        melde(null);
      }
      throw f;
    });
    // Fehler ist oben behandelt; verhindert eine zusätzliche Konsolenmeldung
    p.catch(function () {});
    return p;
  }

  if (karten.length || detail) {
    seite = ladeUndZeige();
    // Seite kommt per "Zurück"/"Vor" aus dem Zwischenspeicher des Browsers (bfcache):
    // Daten neu laden, damit nie ein veralteter Stand (Preis, Bestand, Aktiv-Status) stehen bleibt.
    window.addEventListener("pageshow", function (e) {
      if (e.persisted) { ladeUndZeige(); }
    });
  }

  window.W24Produktdaten = {
    laden: laden,
    seite: seite,
    grenze: grenze,
    formatEuro: formatEuro
  };
})();
