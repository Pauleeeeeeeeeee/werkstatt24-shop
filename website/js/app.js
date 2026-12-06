/* Verhalten der Seite: hier nur das mobile Menü. */
(function () {
  var html = document.documentElement;
  var knopf = document.querySelector(".menue-knopf");
  var nav = document.getElementById("hauptnavigation");
  if (!knopf || !nav) { return; }

  // Meldet dem CSS: "JavaScript läuft". Erst jetzt darf das Menü auf dem Handy einklappen.
  html.classList.add("js");

  // Menü öffnen (true) oder schließen (false) und aria-expanded für Screenreader mitführen
  function setzeMenue(offen) {
    html.classList.toggle("nav-offen", offen);
    knopf.setAttribute("aria-expanded", offen ? "true" : "false");
  }

  // Klick auf "Menü": wechselt zwischen auf und zu
  knopf.addEventListener("click", function () {
    setzeMenue(knopf.getAttribute("aria-expanded") !== "true");
  });

  // Klick auf einen Menülink: Menü wieder zuklappen
  nav.addEventListener("click", function (e) {
    if (e.target.closest("a")) { setzeMenue(false); }
  });

  // Escape: Menü zuklappen und Fokus zurück auf die Menü-Schaltfläche
  document.addEventListener("keydown", function (e) {
    if (e.key === "Escape" && knopf.getAttribute("aria-expanded") === "true") {
      setzeMenue(false);
      knopf.focus();
    }
  });

  // Fenster wird auf Desktopbreite vergrößert: Zustand zurücksetzen
  var desktop = window.matchMedia("(min-width: 801px)");
  desktop.addEventListener("change", function (e) {
    if (e.matches) { setzeMenue(false); }
  });
})();

/* ===== Warenkorb =====
   Name, Preis und Bestand kommen aus Supabase (W24Produktdaten aus produktdaten.js), nicht aus dem HTML-Text.
   Gespeichert wird im LocalStorage unter einem Schlüssel: [{id, name, preisCent, menge}].
   Die Warenkorbseite prüft Preise, Aktiv-Status und Bestand beim Öffnen und direkt vor der Demo-Bestellung.
   Ohne erfolgreiche Prüfung: kein Erhöhen, kein Absenden. Entfernt wird nur nach einer gültigen Antwort.
   Gerechnet wird nur in ganzen Cent, angezeigt wird im deutschen Euroformat. */
(function () {
  var SCHLUESSEL = "werkstatt24-warenkorb";
  var MAX_MENGE = 10;
  var VERSAND_CENT = 490;          // 4,90 €
  var GRENZE_FREI_CENT = 5000;     // ab 50,00 € Warenwert versandkostenfrei
  var notKorb = null;              // Reserve im Arbeitsspeicher, falls der Browser das Speichern sperrt
  var bestellt = false;            // true, solange die Bestätigung der Demo-Bestellung gezeigt wird
  var daten = window.W24Produktdaten || null;   // fehlt, wenn produktdaten.js nicht geladen ist

  var euroFormat = new Intl.NumberFormat("de-DE", { style: "currency", currency: "EUR" });
  function formatEuro(cent) { return euroFormat.format(cent / 100); }

  function istGanzzahl(n) { return typeof n === "number" && isFinite(n) && Math.floor(n) === n; }

  // Prüft gelesene Daten: ungültige oder doppelte Einträge werden verworfen
  function bereinige(liste) {
    var ergebnis = [];
    if (!Array.isArray(liste)) { return ergebnis; }
    liste.forEach(function (z) {
      if (z && typeof z.id === "string" && z.id && typeof z.name === "string" &&
          istGanzzahl(z.preisCent) && z.preisCent >= 0 &&
          istGanzzahl(z.menge) && z.menge >= 1 && z.menge <= MAX_MENGE &&
          !ergebnis.some(function (e) { return e.id === z.id; })) {
        ergebnis.push({ id: z.id, name: z.name.slice(0, 200), preisCent: z.preisCent, menge: z.menge });
      }
    });
    return ergebnis;
  }

  // Nur LESEN: beim Seitenaufruf wird nie etwas gespeichert
  function ladeKorb() {
    if (notKorb) { return notKorb; }
    try {
      var roh = localStorage.getItem(SCHLUESSEL);
      return roh ? bereinige(JSON.parse(roh)) : [];
    } catch (fehler) { return []; }
  }

  // Ist der Warenkorb leer, wird der Eintrag ganz gelöscht. Gibt false zurück, wenn Speichern nicht geht.
  function speichereKorb(korb) {
    try {
      if (korb.length === 0) { localStorage.removeItem(SCHLUESSEL); }
      else { localStorage.setItem(SCHLUESSEL, JSON.stringify(korb)); }
      notKorb = null;
      return true;
    } catch (fehler) {
      notKorb = korb.length ? korb : null;
      return false;
    }
  }

  function zaehleArtikel(korb) {
    return korb.reduce(function (summe, z) { return summe + z.menge; }, 0);
  }

  function finde(korb, id) {
    for (var i = 0; i < korb.length; i++) { if (korb[i].id === id) { return i; } }
    return -1;
  }

  // Statistik (statistik.js, nur mit Einwilligung). Abgesichert: Fehler oder ein fehlendes
  // Skript ändern nichts am Warenkorb.
  function statistik(typ, daten) {
    try { if (window.W24Statistik) { window.W24Statistik.melde(typ, daten); } } catch (e) { /* nichts */ }
  }

  // Angezeigter Gesamtbetrag inkl. Versand in Cent (wie auf der Warenkorbseite)
  function gesamtCent(korb) {
    var zwischen = korb.reduce(function (s, z) { return s + z.preisCent * z.menge; }, 0);
    if (zwischen === 0) { return 0; }
    return zwischen + (zwischen >= GRENZE_FREI_CENT ? 0 : VERSAND_CENT);
  }

  // Zähler in der Kopfzeile (auf jeder Seite)
  function aktualisiereZaehler() {
    var link = document.querySelector(".warenkorb");
    if (link) { link.textContent = "Warenkorb (" + zaehleArtikel(ladeKorb()) + ")"; }
  }

  // Bestätigung unter dem Button: sichtbar und für Screenreader (role="status" im HTML).
  // Erst leeren, dann kurz später füllen, damit auch eine gleiche Meldung erneut vorgelesen wird.
  var meldungsUhr = null;          // nur die neueste Meldung anzeigen, auch bei schnellen Klicks
  function zeigeMeldung(feld, text, mitLink) {
    var alle = document.querySelectorAll(".korb-meldung");
    for (var i = 0; i < alle.length; i++) { alle[i].textContent = ""; }
    window.clearTimeout(meldungsUhr);
    meldungsUhr = window.setTimeout(function () {
      feld.appendChild(document.createTextNode(text + " "));
      if (!mitLink) { return; }
      var link = document.createElement("a");
      link.href = document.querySelector(".warenkorb").getAttribute("href");
      link.textContent = "Zum Warenkorb";
      feld.appendChild(link);
    }, 60);
  }

  // ---- In den Warenkorb legen (Startseite und Produktseiten) ----
  // Die Daten dieser Seite liefert produktdaten.js. Bis sie da sind, sind die Buttons gesperrt.
  var seitenDaten = null;
  if (daten && daten.seite) {
    daten.seite.then(function (ergebnis) { seitenDaten = ergebnis; }, function () {});
  }
  // Nach erneutem Laden (zum Beispiel per "Zurück" aus dem Browser-Zwischenspeicher)
  document.addEventListener("w24:produktdaten", function (e) { seitenDaten = e.detail || null; });

  document.addEventListener("click", function (e) {
    var knopf = e.target.closest("[data-produkt-id]");
    if (!knopf || knopf.disabled) { return; }
    var box = knopf.closest(".karte, .detail");
    var feld = box && box.querySelector(".korb-meldung");
    if (!feld) { return; }

    var id = knopf.getAttribute("data-produkt-id");
    var p = seitenDaten && seitenDaten.produkte.get(id);
    if (!p) {
      zeigeMeldung(feld, "Die Produktdaten sind gerade nicht verfügbar. Bitte versuche es später noch einmal.", false);
      return;
    }

    var grenze = daten.grenze(p);   // Bestand, aber nie mehr als 10
    var korb = ladeKorb();
    var pos = finde(korb, id);
    var text;
    var mitLink = true;

    if (grenze === 0) {
      text = p.name + " ist zurzeit nicht verfügbar.";
      mitLink = false;
    } else if (pos >= 0 && korb[pos].menge >= grenze) {
      text = grenze === MAX_MENGE
        ? "Maximal " + MAX_MENGE + " Stück pro Produkt: " + p.name + " liegt schon " + MAX_MENGE + "-mal im Warenkorb."
        : "Von " + p.name + " sind nur " + grenze + " Stück auf Lager. Alle liegen schon in deinem Warenkorb.";
    } else {
      var hinweis = "";
      if (pos >= 0) {
        korb[pos].menge += 1;
        // Gespeicherten Preis und Namen hier NICHT still überschreiben: Sonst fände die
        // Warenkorbseite keinen Unterschied mehr und könnte die Änderung nicht melden.
        // Die Warenkorbseite übernimmt die neuen Werte und zeigt die Änderung an.
        if (korb[pos].preisCent !== p.preisCent) {
          hinweis = " Hinweis: Der Preis hat sich geändert (" + formatEuro(korb[pos].preisCent) + " → " +
            formatEuro(p.preisCent) + "). Im Warenkorb siehst du den aktuellen Preis.";
        }
      } else {
        korb.push({ id: id, name: p.name, preisCent: p.preisCent, menge: 1 });
      }
      text = p.name + " wurde in den Warenkorb gelegt." + hinweis;
      if (!speichereKorb(korb)) {
        text += " Dein Browser erlaubt kein Speichern, der Warenkorb bleibt nur bis zum Seitenwechsel erhalten.";
      }
      statistik("add_to_cart", { produkt_slug: id, menge: 1 });
    }
    aktualisiereZaehler();
    zeigeMeldung(feld, text, mitLink);
  });

  // ---- Warenkorbseite (nur aktiv, wenn es #warenkorb-inhalt gibt) ----
  var inhalt = document.getElementById("warenkorb-inhalt");
  var pruefe = null;
  var pruefungAusstehend = false;   // Prüfung nachholen, sobald die Warenkorbseite sichtbar wird
  if (inhalt) {
    var leer = document.getElementById("korb-leer");
    var voll = document.getElementById("korb-voll");
    var fertig = document.getElementById("korb-fertig");
    var zeilen = document.getElementById("korb-zeilen");
    var status = document.getElementById("korb-status");
    var pruefHinweis = document.getElementById("korb-pruefung");
    var aenderungen = document.getElementById("korb-aenderungen");
    var aenderungsListe = document.getElementById("korb-aenderungen-liste");
    var bestellKnopf = document.getElementById("bestellen");

    var aktuell = null;          // Produkte aus der letzten erfolgreichen Prüfung (Map), sonst null
    // Zuletzt ANGEZEIGTE Namen und Preise (id -> {name, preisCent}). Die Prüfung vergleicht damit,
    // damit eine Änderung auch dann gemeldet wird, wenn der gespeicherte Preis zwischenzeitlich
    // schon aktualisiert wurde (zum Beispiel von einem anderen Tab).
    var angezeigt = new Map();
    var pruefungLaeuft = false;
    var pruefNr = 0;             // nur das Ergebnis der neuesten Prüfung zählt

    var FEHLER_PRUEFUNG = "Preise und Bestände konnten gerade nicht geprüft werden. Die angezeigten Preise " +
      "sind die zuletzt gespeicherten und nicht geprüft. Du kannst Artikel entfernen oder die Menge verringern. " +
      "Erhöhen und die Demo-Bestellung absenden geht erst wieder, wenn die Prüfung klappt. " +
      "Lade die Seite dazu später neu.";

    var neu = function (tag, text, klasse) {
      var element = document.createElement(tag);
      if (text) { element.textContent = text; }
      if (klasse) { element.className = klasse; }
      return element;
    };

    var sage = function (text) {
      status.textContent = "";
      window.setTimeout(function () { status.textContent = text; }, 60);
    };

    // Höchste erlaubte Menge laut letzter Prüfung (0 = nicht geprüft)
    var grenzeFuer = function (id) {
      var p = aktuell && aktuell.get(id);
      return p ? daten.grenze(p) : 0;
    };

    // Bestellen nur, wenn jeder Artikel geprüft ist
    var bereit = function (korb) {
      return !!aktuell && korb.every(function (z) { return aktuell.has(z.id); });
    };

    var knopfFuer = function (id, aktion) {
      var knoepfe = zeilen.querySelectorAll("button[data-aktion]");
      for (var i = 0; i < knoepfe.length; i++) {
        if (knoepfe[i].getAttribute("data-id") === id && knoepfe[i].getAttribute("data-aktion") === aktion) {
          return knoepfe[i];
        }
      }
      return null;
    };

    var neuerKnopf = function (text, klasse, aktion, id, beschriftung, gesperrt) {
      var k = neu("button", text, klasse);
      k.type = "button";
      k.setAttribute("data-aktion", aktion);
      k.setAttribute("data-id", id);
      k.setAttribute("aria-label", beschriftung);
      k.disabled = !!gesperrt;
      return k;
    };

    var zelle = function (beschriftung) {
      var td = document.createElement("td");
      if (beschriftung) { td.setAttribute("data-label", beschriftung); }
      return td;
    };

    var rendere = function () {
      var korb = ladeKorb();
      // Nur ergänzen, nie überschreiben: Der älteste noch nicht geprüfte Wert bleibt der Vergleichswert
      korb.forEach(function (z) {
        if (!angezeigt.has(z.id)) { angezeigt.set(z.id, { name: z.name, preisCent: z.preisCent }); }
      });
      // Nicht mehr im Warenkorb: vergessen (sonst später eine falsche Meldung)
      Array.from(angezeigt.keys()).forEach(function (id) {
        if (finde(korb, id) < 0) { angezeigt.delete(id); }
      });
      if (korb.length === 0) {
        leer.hidden = bestellt;
        fertig.hidden = !bestellt;
        voll.hidden = true;
        zeilen.textContent = "";
        return;
      }
      bestellt = false;
      leer.hidden = true;
      fertig.hidden = true;
      voll.hidden = false;
      zeilen.textContent = "";

      var zwischen = 0;
      korb.forEach(function (z) {
        var summe = z.preisCent * z.menge;
        zwischen += summe;
        var grenze = pruefungLaeuft ? 0 : grenzeFuer(z.id);
        var tr = document.createElement("tr");

        var th = neu("th", z.name);
        th.scope = "row";
        tr.appendChild(th);

        var tdPreis = zelle("Einzelpreis");
        tdPreis.textContent = formatEuro(z.preisCent);
        tr.appendChild(tdPreis);

        var tdMenge = zelle("Menge");
        var steuerung = neu("div", "", "menge-steuerung");
        steuerung.appendChild(neuerKnopf("−", "menge-knopf", "minus", z.id,
          "Menge von " + z.name + " um 1 verringern, aktuell " + z.menge, z.menge <= 1));
        var wert = neu("span", "", "menge-wert");
        wert.appendChild(neu("span", "Menge: ", "nur-leser"));
        wert.appendChild(document.createTextNode(String(z.menge)));
        steuerung.appendChild(wert);
        steuerung.appendChild(neuerKnopf("+", "menge-knopf", "plus", z.id,
          "Menge von " + z.name + " um 1 erhöhen, aktuell " + z.menge, z.menge >= grenze));
        tdMenge.appendChild(steuerung);
        tr.appendChild(tdMenge);

        var tdSumme = zelle("Summe");
        tdSumme.textContent = formatEuro(summe);
        tr.appendChild(tdSumme);

        var tdWeg = zelle("");
        tdWeg.appendChild(neuerKnopf("Entfernen", "entfernen-knopf", "entfernen", z.id,
          z.name + " aus dem Warenkorb entfernen", false));
        tr.appendChild(tdWeg);

        zeilen.appendChild(tr);
      });

      var versand = zwischen >= GRENZE_FREI_CENT ? 0 : VERSAND_CENT;
      document.getElementById("summe-zwischen").textContent = formatEuro(zwischen);
      document.getElementById("summe-versand").textContent = versand === 0 ? "kostenlos" : formatEuro(versand);
      document.getElementById("summe-gesamt").textContent = formatEuro(zwischen + versand);
      document.getElementById("korb-steuerhinweis").textContent = versand === 0
        ? "In der Gesamtsumme ist die Mehrwertsteuer bereits enthalten. Ab " + formatEuro(GRENZE_FREI_CENT) +
          " Warenwert ist der Versand kostenlos, deshalb fallen keine Versandkosten an."
        : "In der Gesamtsumme sind die Mehrwertsteuer und die Versandkosten von " + formatEuro(versand) +
          " bereits enthalten.";

      // Während einer laufenden Prüfung bleibt der Knopf fokussierbar, Klicks werden aber ignoriert
      if (pruefungLaeuft) {
        bestellKnopf.setAttribute("aria-disabled", "true");
      } else {
        bestellKnopf.removeAttribute("aria-disabled");
        bestellKnopf.disabled = !bereit(korb);
      }
    };

    // Fokus nach dem Neuzeichnen nicht verlieren
    var setzeFokus = function (id, aktion, pos) {
      if (aktion === "plus" || aktion === "minus") {
        var gleich = knopfFuer(id, aktion);
        var anderer = knopfFuer(id, aktion === "plus" ? "minus" : "plus");
        if (gleich && !gleich.disabled) { gleich.focus(); return; }
        if (anderer && !anderer.disabled) { anderer.focus(); return; }
      }
      var weg = knopfFuer(id, "entfernen");
      if (weg) { weg.focus(); return; }
      var rest = zeilen.querySelectorAll("button[data-aktion='entfernen']");
      if (rest.length) { rest[Math.min(pos || 0, rest.length - 1)].focus(); return; }
      if (!leer.hidden) { document.getElementById("korb-leer-titel").focus(); }
    };

    var rendereMitFokus = function () {
      var aktiv = document.activeElement;
      var id = null, aktion = null, pos = 0;
      if (aktiv && zeilen.contains(aktiv)) {
        id = aktiv.getAttribute("data-id");
        aktion = aktiv.getAttribute("data-aktion");
        pos = finde(ladeKorb(), id);
      }
      var vorher = bestellKnopf.disabled;
      rendere();
      if (id) { setzeFokus(id, aktion, pos); }
      else if (aktiv === bestellKnopf && bestellKnopf.disabled && !vorher) { pruefHinweis.focus(); }
    };

    var zeigePruefung = function (text, istFehler) {
      pruefHinweis.textContent = text;
      pruefHinweis.hidden = !text;
      pruefHinweis.classList.toggle("hinweis-fehler", !!istFehler);
    };

    var zeigeAenderungen = function (meldungen) {
      aenderungsListe.textContent = "";
      meldungen.forEach(function (m) { aenderungsListe.appendChild(neu("li", m)); });
      aenderungen.hidden = meldungen.length === 0;
    };

    // Gleicht den gespeicherten Warenkorb mit einer GÜLTIGEN Datenbankantwort ab.
    // Entfernt wird nur, was angefragt wurde und in der Antwort fehlt (inaktiv/gelöscht)
    // oder keinen Bestand mehr hat. Gibt die Meldungen zurück.
    var abgleichen = function (ergebnis, angefragt) {
      var vorher = angezeigt;
      var korb = ladeKorb();
      var meldungen = [];
      var neuerKorb = [];
      korb.forEach(function (z) {
        if (angefragt.indexOf(z.id) < 0) { neuerKorb.push(z); return; }   // inzwischen dazugekommen
        var p = ergebnis.produkte.get(z.id);
        if (!p) {
          meldungen.push(z.name + " ist nicht mehr erhältlich und wurde aus dem Warenkorb entfernt.");
          return;
        }
        if (p.bestand === 0) {
          meldungen.push(p.name + " ist zurzeit nicht auf Lager und wurde aus dem Warenkorb entfernt.");
          return;
        }
        // Vergleichswert: was zuletzt angezeigt wurde, sonst der gespeicherte Wert
        var alt = vorher.get(z.id) || z;
        if (p.name !== alt.name || p.name !== z.name) {
          var altName = alt.name !== p.name ? alt.name : z.name;
          meldungen.push("„" + altName + "“ heißt jetzt „" + p.name + "“.");
        }
        if (p.preisCent !== alt.preisCent || p.preisCent !== z.preisCent) {
          var altPreis = alt.preisCent !== p.preisCent ? alt.preisCent : z.preisCent;
          meldungen.push("Der Preis von " + p.name + " hat sich geändert: " + formatEuro(altPreis) +
            " → " + formatEuro(p.preisCent) + ".");
        }
        z.name = p.name;
        z.preisCent = p.preisCent;
        var grenze = daten.grenze(p);
        if (z.menge > grenze) {
          meldungen.push("Von " + p.name + " sind nur noch " + p.bestand + " Stück auf Lager. " +
            "Die Menge wurde auf " + grenze + " gesenkt.");
          z.menge = grenze;
        }
        neuerKorb.push(z);
      });
      speichereKorb(neuerKorb);
      // Jetzt sind die Werte geprüft und angezeigt: neuer Vergleichswert für die nächste Prüfung
      angezeigt = new Map();
      neuerKorb.forEach(function (z) { angezeigt.set(z.id, { name: z.name, preisCent: z.preisCent }); });
      return meldungen;
    };

    // Statistik view_cart nach einer erfolgreichen Prüfung. statistik.js zählt nur die erste
    // pro Seitenaufruf (nicht bei erneuten Prüfungen). Werte wie angezeigt: Artikel, Gesamtbetrag.
    var meldeKorbAnsicht = function () {
      var korb = ladeKorb();
      statistik("view_cart", { artikel_anzahl: zaehleArtikel(korb), wert_cent: gesamtCent(korb) });
    };

    // Prüft Preise, Aktiv-Status und Bestand. Ergebnis: {ok, meldungen} oder null (überholt)
    pruefe = function () {
      var nr = ++pruefNr;
      var korb = ladeKorb();
      if (korb.length === 0) {
        aktuell = new Map();
        pruefungLaeuft = false;
        zeigePruefung("");
        rendereMitFokus();
        meldeKorbAnsicht();
        return Promise.resolve({ ok: true, meldungen: [] });
      }
      var angefragt = korb.map(function (z) { return z.id; });
      pruefungLaeuft = true;
      zeigePruefung("Preise und Bestände werden geprüft …", false);
      rendereMitFokus();

      return Promise.resolve().then(function () {
        if (!daten) { throw new Error("produktdaten.js fehlt"); }
        return daten.laden(angefragt);
      }).then(function (ergebnis) {
        if (nr !== pruefNr) { return null; }
        // Unvollständige oder ungültige Antwort: nichts entfernen, nichts freigeben
        if (ergebnis.ungueltig.length) { throw new Error("ungültige Produktdaten"); }
        var meldungen = abgleichen(ergebnis, angefragt);
        aktuell = ergebnis.produkte;
        pruefungLaeuft = false;
        zeigePruefung("");
        if (meldungen.length) { zeigeAenderungen(meldungen); }
        rendereMitFokus();
        aktualisiereZaehler();
        if (meldungen.length) { sage("Dein Warenkorb wurde aktualisiert. " + meldungen.join(" ")); }
        // Inzwischen in einem anderen Tab dazugekommene Artikel ebenfalls prüfen
        if (!bereit(ladeKorb())) { return pruefe(); }
        meldeKorbAnsicht();
        return { ok: true, meldungen: meldungen };
      }).catch(function () {
        if (nr !== pruefNr) { return null; }
        aktuell = null;
        pruefungLaeuft = false;
        zeigePruefung(FEHLER_PRUEFUNG, true);
        rendereMitFokus();
        return { ok: false, meldungen: [] };
      });
    };

    // Plus, Minus, Entfernen
    zeilen.addEventListener("click", function (e) {
      var knopf = e.target.closest("button[data-aktion]");
      if (!knopf || knopf.disabled) { return; }
      var id = knopf.getAttribute("data-id");
      var aktion = knopf.getAttribute("data-aktion");
      var korb = ladeKorb();
      var pos = finde(korb, id);
      if (pos < 0) { return; }
      var z = korb[pos];
      var ansage;

      var meldung;   // Statistik: nur ausdrückliche Klicks, nie die automatische Bereinigung
      if (aktion === "plus" && !pruefungLaeuft && z.menge < grenzeFuer(id)) {
        z.menge += 1;
        ansage = z.name + ": Menge jetzt " + z.menge + ".";
        meldung = ["add_to_cart", 1];
      } else if (aktion === "minus" && z.menge > 1) {
        z.menge -= 1;
        ansage = z.name + ": Menge jetzt " + z.menge + ".";
        meldung = ["remove_from_cart", 1];
      } else if (aktion === "entfernen") {
        korb.splice(pos, 1);
        ansage = z.name + " wurde aus dem Warenkorb entfernt.";
        meldung = ["remove_from_cart", z.menge];
      } else { return; }

      speichereKorb(korb);
      statistik(meldung[0], { produkt_slug: id, menge: meldung[1] });
      rendere();
      aktualisiereZaehler();
      sage(ansage);
      setzeFokus(id, aktion, pos);
    });

    // Demo-Bestellung: direkt vorher Preise, Aktiv-Status und Bestand erneut prüfen.
    // Nichts wird gesendet, der Warenkorb wird nur geleert.
    bestellKnopf.addEventListener("click", function () {
      if (bestellKnopf.disabled || pruefungLaeuft) { return; }
      pruefe().then(function (ergebnis) {
        if (!ergebnis || !ergebnis.ok) { return; }      // Absenden bleibt gesperrt, Hinweis ist sichtbar
        if (ergebnis.meldungen.length) {
          sage("Dein Warenkorb wurde vor dem Absenden aktualisiert. " + ergebnis.meldungen.join(" ") +
            " Bitte prüfe die Änderungen und sende die Demo-Bestellung dann erneut ab.");
          return;
        }
        // Statistik purchase: Warenkorb VOR dem Leeren auslesen (angezeigter Gesamtbetrag inkl. Versand)
        var bestellKorb = ladeKorb();
        statistik("purchase", {
          bestell_slugs: bestellKorb.map(function (z) { return z.id; }),
          bestell_mengen: bestellKorb.map(function (z) { return z.menge; }),
          wert_angezeigt_cent: gesamtCent(bestellKorb)
        });
        bestellt = true;
        speichereKorb([]);
        zeigeAenderungen([]);
        rendere();
        aktualisiereZaehler();
        document.getElementById("korb-fertig-titel").focus();
      });
    });

    rendere();
    neuLaden();   // prüft sofort, im Hintergrund geöffnet erst beim Ansehen
  }

  aktualisiereZaehler();

  // Warenkorb wurde in einem anderen Tab geändert, oder Seite kommt aus dem Zwischenspeicher zurück.
  // Eine Warenkorbseite im Hintergrund prüft (und speichert) erst, wenn sie wieder sichtbar ist.
  // Sonst würde sie neue Preise still übernehmen, und die Meldung erschiene nur dort, wo niemand hinsieht.
  function neuLaden() {
    aktualisiereZaehler();
    if (!pruefe) { return; }
    if (document.hidden) { pruefungAusstehend = true; return; }
    pruefungAusstehend = false;
    pruefe();
  }
  document.addEventListener("visibilitychange", function () {
    if (!document.hidden && pruefungAusstehend) { neuLaden(); }
  });
  window.addEventListener("storage", function (e) {
    if (e.key === SCHLUESSEL || e.key === null) { neuLaden(); }
  });
  window.addEventListener("pageshow", function (e) { if (e.persisted) { neuLaden(); } });
})();
