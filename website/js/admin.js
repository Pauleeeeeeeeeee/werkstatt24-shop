/* ===== Admin-Bereich: Produkte, Neues Produkt, Produkt bearbeiten, Inhalte, Kunden, Bestellungen, Statistik, Chat-Assistent =====
   Zugang nur nach geprüfter Anmeldung UND Eintrag in der Tabelle admins (W24Konto.schuetzeSeite).
   Die eigentliche Sperre sind GRANT und RLS: Ein Kunde, der diese Seite irgendwie öffnet,
   bekommt von der Datenbank keine fremden Daten und kann nichts ändern.

   Bewusst NICHT in der Oberfläche (obwohl die Datenbank es berechtigten Admins erlauben würde):
   - den Status von Bestellungen ändern (kommt mit der Bestellfunktion).
   Neue Produkte (CMS) werden nur als Entwurf angelegt (ist_aktiv = false, Standardwert und Trigger in cms.sql).
   Ebenfalls nicht möglich: slug ändern, Produkte löschen, Admin-Rechte vergeben (keine Rechte in der Datenbank).

   Jede Änderung wird zurückgelesen (.select()). Kommt keine Zeile zurück, gilt sie als nicht gespeichert.
   Bei Produkten und Profilen wird nur gespeichert, wenn "geaendert_am" noch dem geladenen Stand entspricht. */
(function () {
  "use strict";
  var K = window.W24Konto;
  if (!K) { return; }
  function $(id) { return document.getElementById(id); }
  var neu = K.neu;

  K.setzeAnmeldeLinks();

  if ($("produkt-zeilen")) { K.schuetzeSeite({ admin: true, zeige: produktListe }); }
  else if ($("text-formular")) { produktSeite(); }
  else if ($("neu-formular")) { K.schuetzeSeite({ admin: true, zeige: neuSeite }); }
  else if ($("kunden-liste")) { K.schuetzeSeite({ admin: true, zeige: kundenListe }); }
  else if ($("bestell-liste")) { K.schuetzeSeite({ admin: true, zeige: bestellListe }); }
  else if ($("statistik-kacheln")) { statistikSeite(); }
  else if ($("chat-kacheln")) { chatSeite(); }
  else if ($("inhalte-formulare")) { K.schuetzeSeite({ admin: true, zeige: inhalteSeite }); }

  function istText(t) { return typeof t === "string" && t.trim() !== ""; }
  function istGanzzahl(n) { return typeof n === "number" && Number.isSafeInteger(n); }

  function ladeFehler(e) {
    if (e && e.code === "verworfen") { return; }
    K.sperre();
    K.zeigeStatus("Die Daten konnten nicht geladen werden. " + K.fehlertext(e), true);
  }

  // Ein Eingabefeld mit Beschriftung (für dynamisch erzeugte Formulare)
  function feldElement(id, beschriftung, wert, optionen) {
    optionen = optionen || {};
    var div = neu("div", null, "feld");
    var label = neu("label", beschriftung);
    label.htmlFor = id;
    var eingabe = document.createElement(optionen.textarea ? "textarea" : "input");
    eingabe.id = id;
    eingabe.name = id;
    if (!optionen.textarea) { eingabe.type = optionen.typ || "text"; }
    if (optionen.textarea) { eingabe.rows = optionen.zeilen || 2; }
    if (optionen.max) { eingabe.maxLength = optionen.max; }
    if (optionen.auto) { eingabe.autocomplete = optionen.auto; }
    if (optionen.modus) { eingabe.inputMode = optionen.modus; }
    if (optionen.pflicht) { eingabe.required = true; }
    eingabe.value = wert == null ? "" : String(wert);
    div.append(label, eingabe);
    return div;
  }

  function formularGeruest(knopfText) {
    var form = neu("form", null, "formular");
    form.method = "post";
    form.noValidate = true;
    var fehler = neu("div", null, "formular-fehler");
    fehler.setAttribute("role", "alert");
    fehler.tabIndex = -1;
    form.appendChild(fehler);
    var knopf = neu("button", knopfText, "button");
    knopf.type = "submit";
    var meldung = neu("p", null, "formular-meldung");
    meldung.setAttribute("role", "status");
    meldung.setAttribute("aria-live", "polite");
    return { form: form, knopf: knopf, meldung: meldung };
  }

  // Speichern-Ablauf für ein Formular: prüfen -> senden -> zurücklesen -> Meldung
  function speichern(form, pruefen, senden, fertig) {
    if (K.istBeschaeftigt(form)) { return; }
    var fehler = [];
    var werte = pruefen(fehler);
    if (fehler.length) { K.meldung(form, ""); K.zeigeFehler(form, fehler); return; }
    K.leereFehler(form);
    K.beschaeftigt(form, true);
    K.meldung(form, "Wird gespeichert …");
    K.anfrage(function (c, s) { return senden(c, s, werte); }).then(function (zeilen) {
      if (!Array.isArray(zeilen) || zeilen.length !== 1) { throw K.fehler("keine_zeile"); }
      K.meldung(form, fertig(zeilen[0]));
    }).catch(function (err) {
      if (err && err.code === "verworfen") { return; }
      K.meldung(form, "");
      K.zeigeFehler(form, [{ feld: null, text: K.fehlertext(err) }]);
    }).finally(function () { K.beschaeftigt(form, false); });
  }

  // ================================================================ Produkte (Liste)

  var PRODUKT_LISTE = "id, slug, name, preis_cent, lagerbestand, ist_aktiv, geaendert_am";

  function pruefeListenProdukt(p) {
    return p && istGanzzahl(p.id) && typeof p.slug === "string" && K.SLUG_MUSTER.test(p.slug) && istText(p.name) &&
      istGanzzahl(p.preis_cent) && istGanzzahl(p.lagerbestand) && typeof p.ist_aktiv === "boolean" &&
      typeof p.geaendert_am === "string";
  }

  function produktListe() {
    K.anfrage(function (c, s) {
      return c.from("produkte").select(PRODUKT_LISTE).order("id").abortSignal(s);
    }).then(function (zeilen) {
      if (!Array.isArray(zeilen) || !zeilen.every(pruefeListenProdukt)) { throw K.fehler("antwort"); }
      var tbody = $("produkt-zeilen");
      tbody.replaceChildren();
      zeilen.forEach(function (p) { tbody.appendChild(produktZeile(p)); });
      if (!zeilen.length) { $("admin-meldung").textContent = "Es sind keine Produkte vorhanden."; }
      $("admin-bereich").hidden = false;
    }).catch(ladeFehler);
  }

  function produktZeile(p) {
    var tr = neu("tr");
    var kopf = neu("th");
    kopf.scope = "row";
    var name = neu("span", p.name, "produkt-name");
    var info = neu("span", null, "produkt-info");
    kopf.append(name, info);
    tr.appendChild(kopf);

    var idBasis = "prod-" + p.id;
    var preisTd = neu("td"); preisTd.dataset.label = "Preis in €";
    var preis = document.createElement("input");
    preis.type = "text"; preis.inputMode = "decimal"; preis.id = idBasis + "-preis"; preis.className = "eingabe-kurz";
    preis.setAttribute("aria-label", "Preis von " + p.name + " in Euro");
    preisTd.appendChild(preis);

    var bestandTd = neu("td"); bestandTd.dataset.label = "Bestand";
    var bestand = document.createElement("input");
    bestand.type = "number"; bestand.min = "0"; bestand.step = "1"; bestand.inputMode = "numeric";
    bestand.id = idBasis + "-bestand"; bestand.className = "eingabe-kurz";
    bestand.setAttribute("aria-label", "Lagerbestand von " + p.name);
    bestandTd.appendChild(bestand);

    // Status nur anzeigen. Veröffentlichen und Zurückziehen gibt es auf "Bearbeiten" (mit Prüfung der Pflichtangaben).
    var aktivTd = neu("td"); aktivTd.dataset.label = "Status";

    var aktionTd = neu("td", null, "aktionen");
    var knopf = neu("button", "Speichern", "button");
    knopf.type = "button";
    knopf.setAttribute("aria-label", "Änderungen an " + p.name + " speichern");
    var bearbeiten = neu("a", "Bearbeiten", "button-zweit");
    bearbeiten.href = "admin-produkt.html?slug=" + encodeURIComponent(p.slug);
    bearbeiten.setAttribute("aria-label", p.name + " bearbeiten, veröffentlichen oder zurückziehen");
    aktionTd.append(knopf, bearbeiten);
    tr.append(preisTd, bestandTd, aktivTd, aktionTd);

    var stand = p;
    function zeigeStand() {
      name.textContent = stand.name;
      info.textContent = stand.slug;
      aktivTd.textContent = stand.ist_aktiv ? "Veröffentlicht" : "Entwurf";
      preis.value = K.centZuEingabe(stand.preis_cent);
      bestand.value = String(stand.lagerbestand);
      [preis, bestand].forEach(function (f) { f.removeAttribute("aria-invalid"); });
    }
    zeigeStand();

    var beschaeftigt = false;
    var meldung = $("admin-meldung");
    knopf.addEventListener("click", function () {
      if (beschaeftigt) { return; }
      [preis, bestand].forEach(function (f) { f.removeAttribute("aria-invalid"); });
      var cent = K.euroZuCent(preis.value);
      if (cent === null || cent <= 0) {
        preis.setAttribute("aria-invalid", "true");
        meldung.textContent = stand.name + ": Der Preis muss größer als 0 sein, zum Beispiel 14,90.";
        preis.focus();
        return;
      }
      var b = bestand.value.trim();
      if (!/^\d{1,9}$/.test(b)) {
        bestand.setAttribute("aria-invalid", "true");
        meldung.textContent = stand.name + ": Der Bestand muss eine ganze Zahl ab 0 sein.";
        bestand.focus();
        return;
      }
      var werte = { preis_cent: cent, lagerbestand: parseInt(b, 10) };
      if (werte.preis_cent === stand.preis_cent && werte.lagerbestand === stand.lagerbestand) {
        meldung.textContent = stand.name + ": Keine Änderung.";
        return;
      }
      beschaeftigt = true;
      knopf.setAttribute("aria-disabled", "true");
      meldung.textContent = stand.name + ": wird gespeichert …";
      K.anfrage(function (c, s) {
        return c.from("produkte").update(werte).eq("id", stand.id).eq("geaendert_am", stand.geaendert_am)
          .select(PRODUKT_LISTE).abortSignal(s);
      }).then(function (zeilen) {
        if (!Array.isArray(zeilen) || zeilen.length !== 1 || !pruefeListenProdukt(zeilen[0])) { throw K.fehler("keine_zeile"); }
        stand = zeilen[0];
        zeigeStand();
        meldung.textContent = stand.name + ": gespeichert (Preis " + K.formatEuro(stand.preis_cent) + ", Bestand " +
          stand.lagerbestand + (stand.ist_aktiv ? ", im Shop sichtbar" : ", Entwurf") + ").";
      }).catch(function (err) {
        if (err && err.code === "verworfen") { return; }
        meldung.textContent = stand.name + ": " + K.fehlertext(err);
      }).finally(function () {
        beschaeftigt = false;
        knopf.removeAttribute("aria-disabled");
      });
    });
    return tr;
  }

  // ================================================================ Neues Produkt (CMS)
  // Legt nur einen Entwurf an (ist_aktiv wird nicht mitgeschickt, Standardwert false).
  // Listen und technische Daten folgen auf der Seite "Produkt bearbeiten".

  var BILD_MUSTER = /^[a-z0-9]+(-[a-z0-9]+)*\.webp$/;
  // Startprodukte mit eigener Seite in produkte/ (alle weiteren nutzen produkt.html?slug=…)
  var FESTE_SEITEN = ["akkuschrauber-w24-compact-18v", "werkzeugkoffer-w24-basic-45-teilig",
                      "schrauben-duebel-set-universal-w24-150-teilig"];

  function pruefeBild(b) {
    return b && typeof b.datei === "string" && BILD_MUSTER.test(b.datei) && istText(b.alt_text) &&
      istGanzzahl(b.breite) && b.breite > 0 && istGanzzahl(b.hoehe) && b.hoehe > 0 && typeof b.ki_generiert === "boolean";
  }

  // slug-Vorschlag: Kleinbuchstaben, Umlaute und ß ausgeschrieben, alles andere wird zu Bindestrichen
  function slugVorschlag(name) {
    return name.toLowerCase()
      .replace(/ä/g, "ae").replace(/ö/g, "oe").replace(/ü/g, "ue").replace(/ß/g, "ss")
      .normalize("NFD").replace(/[̀-ͯ]/g, "")
      .replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "")
      .slice(0, 80).replace(/-+$/, "");
  }

  // Auswahlliste der Katalogbilder (Radioknöpfe), zuerst "noch kein Bild"
  function bildAuswahl(ziel, name, bilder, gewaehlt) {
    ziel.replaceChildren();
    var optionen = [{ datei: "", text: "Noch kein Bild (zum Veröffentlichen nötig)" }].concat(bilder.map(function (b) {
      return { datei: b.datei, text: b.alt_text + (b.ki_generiert ? " (KI-generiert)" : ""), bild: b };
    }));
    optionen.forEach(function (o, i) {
      var label = neu("label", null, "bild-option");
      var radio = document.createElement("input");
      radio.type = "radio";
      radio.name = name;
      radio.value = o.datei;
      radio.id = name + "-" + i;
      radio.checked = o.datei === (gewaehlt || "");
      label.htmlFor = radio.id;
      label.appendChild(radio);
      if (o.bild) {
        var img = document.createElement("img");
        img.src = "bilder/" + o.bild.datei;
        img.alt = "";                       // Beschreibung steht im Text daneben
        img.width = o.bild.breite;
        img.height = o.bild.hoehe;
        img.loading = "lazy";
        img.className = "bild-vorschau";
        label.appendChild(img);
      }
      label.appendChild(neu("span", o.text));
      ziel.appendChild(label);
    });
  }

  function neuSeite() {
    var form = $("neu-formular");
    var f = { name: $("n-name"), slug: $("n-slug"), kurz: $("n-kurz"), beschreibung: $("n-beschreibung"),
              anmerkung: $("n-anmerkung"), preis: $("n-preis"), bestand: $("n-bestand") };
    var slugVonHand = false;

    K.anfrage(function (c, s) {
      return c.from("bilder").select("datei, alt_text, breite, hoehe, ki_generiert").order("datei").abortSignal(s);
    }).then(function (bilder) {
      if (!Array.isArray(bilder) || !bilder.every(pruefeBild)) { throw K.fehler("antwort"); }
      bildAuswahl($("n-bilder"), "n-bild", bilder, "");
      f.bestand.value = "0";
      slugVonHand = false;
      $("admin-bereich").hidden = false;
    }).catch(ladeFehler);

    if (form.dataset.verbunden) { return; }   // Ereignisse nur einmal anhängen (neue Prüfung nach Sitzungswechsel)
    form.dataset.verbunden = "1";

    f.name.addEventListener("input", function () {
      if (!slugVonHand) { f.slug.value = slugVorschlag(f.name.value); }
    });
    f.slug.addEventListener("input", function () { slugVonHand = f.slug.value.trim() !== ""; });

    form.addEventListener("submit", function (e) {
      e.preventDefault();
      var name, slug;
      speichern(form, function (fehler) {
        name = K.pruefePflicht(f.name, "Der Produktname", fehler, 200);
        slug = f.slug.value.trim();
        if (!slug) { fehler.push({ feld: f.slug, text: "Die Produktkennung (slug) fehlt." }); }
        else if (!K.SLUG_MUSTER.test(slug) || slug.length > 80) {
          fehler.push({ feld: f.slug, text: "Die Produktkennung darf nur Kleinbuchstaben, Ziffern und einzelne Bindestriche enthalten (höchstens 80 Zeichen), zum Beispiel test-produkt-w24." });
        }
        var kurz = K.pruefePflicht(f.kurz, "Die Kurzbeschreibung", fehler, 300);
        var beschreibung = K.pruefePflicht(f.beschreibung, "Die Beschreibung", fehler);
        var anm = f.anmerkung.value.trim();
        var cent = K.euroZuCent(f.preis.value);
        if (cent === null || cent <= 0) { fehler.push({ feld: f.preis, text: "Der Preis muss größer als 0 sein, zum Beispiel 19,90." }); }
        var b = f.bestand.value.trim();
        if (!/^\d{1,9}$/.test(b)) { fehler.push({ feld: f.bestand, text: "Der Bestand muss eine ganze Zahl ab 0 sein." }); }
        var bild = form.querySelector('input[name="n-bild"]:checked');
        return {
          slug: slug, name: name, kurzbeschreibung: kurz, beschreibung: beschreibung,
          lieferumfang_anmerkung: anm === "" ? null : anm,
          preis_cent: cent, lagerbestand: parseInt(b, 10),
          bild_datei: bild && bild.value ? bild.value : null
        };
      }, function (c, s, werte) {
        // Erst prüfen, ob slug oder Name schon vergeben sind (Admins sehen auch Entwürfe),
        // damit die Meldung verständlich ist. Die Datenbank prüft das ohnehin (unique).
        return Promise.all([
          c.from("produkte").select("id").eq("slug", werte.slug).abortSignal(s),
          c.from("produkte").select("id").eq("name", werte.name).abortSignal(s)
        ]).then(function (r) {
          var fehlerhaft = r.filter(function (x) { return x.error; })[0];
          if (fehlerhaft) { return fehlerhaft; }
          if (!Array.isArray(r[0].data) || !Array.isArray(r[1].data)) { return { data: null, error: K.fehler("antwort") }; }
          if (r[0].data.length) { return { data: null, error: K.fehler("doppelt_slug") }; }
          if (r[1].data.length) { return { data: null, error: K.fehler("doppelt_name") }; }
          return c.from("produkte").insert(werte).select("id, slug, ist_aktiv").abortSignal(s);
        });
      }, function (z) {
        if (z.ist_aktiv !== false) { throw K.fehler("antwort"); }
        K.meldung(form, "Entwurf angelegt. Weiter zu „Produkt bearbeiten“ …");
        window.location.href = "admin-produkt.html?slug=" + encodeURIComponent(z.slug);
        return "Entwurf angelegt.";
      });
    });

  }

  // ================================================================ Produkt bearbeiten

  var ARTEN = [
    { art: "lieferumfang", titel: "Das ist dabei" },
    { art: "einsatz", titel: "Dafür eignet es sich" },
    { art: "hinweis", titel: "Gut zu wissen" }
  ];
  var PRODUKT_VOLL = "id, slug, name, kurzbeschreibung, beschreibung, lieferumfang_anmerkung, preis_cent, bild_datei, ist_aktiv, geaendert_am, " +
    "produkt_infos(id, art, position, inhalt), produkt_daten(id, position, bezeichnung, wert)";

  function produktSeite() {
    var slug = new URLSearchParams(window.location.search).get("slug");
    if (!slug || !K.SLUG_MUSTER.test(slug)) {
      K.zeigeStatus("Ungültige oder fehlende Produktkennung. Bitte öffne das Produkt über die Produktliste.", true);
      return;
    }
    var produkt = null;
    var form = $("text-formular");
    var f = { name: $("p-name"), kurz: $("p-kurz"), beschreibung: $("p-beschreibung"), anmerkung: $("p-anmerkung") };

    // Mindest- und Höchstzahlen nach dem Produktschema (wie privat.produkt_fehlende_angaben in cms.sql)
    var GRENZEN = {
      "info-lieferumfang": { min: 1, text: "mindestens 1 Eintrag „Das ist dabei“" },
      "info-einsatz": { min: 2, max: 3, text: "2 bis 3 Einträge „Dafür eignet es sich“" },
      "info-hinweis": { min: 1, text: "mindestens 1 Eintrag „Gut zu wissen“" },
      "daten": { min: 1, text: "mindestens 1 technische Angabe" }
    };
    var anzahl = {};   // je Liste: Funktion, die die aktuelle Zahl der Einträge liefert

    function zeigeKopf() {
      $("produkt-slug").textContent = produkt.slug;
      $("produkt-aktiv").textContent = produkt.ist_aktiv ? "Veröffentlicht (im Shop sichtbar)" : "Entwurf (nicht im Shop)";
      $("shop-link").href = FESTE_SEITEN.indexOf(produkt.slug) >= 0 ? "produkte/" + produkt.slug + ".html"
        : "produkt.html?slug=" + encodeURIComponent(produkt.slug);
      $("shop-link-zeile").hidden = !produkt.ist_aktiv;
      $("veroeffentlichen").hidden = produkt.ist_aktiv;
      $("zurueckziehen").hidden = !produkt.ist_aktiv;
      document.title = "Admin: " + produkt.name + " – WERKSTATT24";
    }

    // Was fehlt noch zum Veröffentlichen? (Die Datenbank prüft dasselbe noch einmal.)
    function fehlendeAngaben() {
      var fehlt = [];
      if (!produkt.bild_datei) { fehlt.push("ein gespeichertes Bild aus dem Bildkatalog"); }
      Object.keys(GRENZEN).forEach(function (id) {
        var g = GRENZEN[id], n = anzahl[id] ? anzahl[id]() : 0;
        if (n < g.min || (g.max && n > g.max)) { fehlt.push(g.text + " (zurzeit " + n + ")"); }
      });
      return fehlt;
    }

    function zeigeStatusFehler(titel, punkte) {
      var box = $("status-fehler");
      box.replaceChildren();
      if (!titel) { return; }
      box.appendChild(neu("p", titel));
      if (punkte && punkte.length) {
        var ul = neu("ul");
        punkte.forEach(function (p) { ul.appendChild(neu("li", p)); });
        box.appendChild(ul);
      }
      box.focus();
    }

    function zeige() {
      Promise.all([
        K.anfrage(function (c, s) {
          return c.from("produkte").select(PRODUKT_VOLL).eq("slug", slug).abortSignal(s);
        }),
        K.anfrage(function (c, s) {
          return c.from("bilder").select("datei, alt_text, breite, hoehe, ki_generiert").order("datei").abortSignal(s);
        })
      ]).then(function (r) {
        var zeilen = r[0], bilder = r[1];
        if (!Array.isArray(zeilen) || !Array.isArray(bilder) || !bilder.every(pruefeBild)) { throw K.fehler("antwort"); }
        if (!zeilen.length) {
          K.sperre();
          K.zeigeStatus("Dieses Produkt gibt es nicht. Bitte öffne es über die Produktliste.", true);
          return;
        }
        produkt = zeilen[0];
        if (!Array.isArray(produkt.produkt_infos) || !Array.isArray(produkt.produkt_daten)) { throw K.fehler("antwort"); }
        zeigeKopf();
        f.name.value = produkt.name;
        f.kurz.value = produkt.kurzbeschreibung;
        f.beschreibung.value = produkt.beschreibung;
        f.anmerkung.value = produkt.lieferumfang_anmerkung || "";
        anzahl = {};
        baueInfos();
        baueDaten();
        bildAuswahl($("p-bilder"), "p-bild", bilder, produkt.bild_datei);
        zeigeStatusFehler("");
        $("admin-bereich").hidden = false;
      }).catch(ladeFehler);
    }

    form.addEventListener("submit", function (e) {
      e.preventDefault();
      if (!produkt) { return; }
      speichern(form, function (fehler) {
        var anm = f.anmerkung.value.trim();
        return {
          name: K.pruefePflicht(f.name, "Der Produktname", fehler, 200),
          kurzbeschreibung: K.pruefePflicht(f.kurz, "Die Kurzbeschreibung", fehler, 300),
          beschreibung: K.pruefePflicht(f.beschreibung, "Die Beschreibung", fehler),
          lieferumfang_anmerkung: anm === "" ? null : anm
        };
      }, function (c, s, werte) {
        return c.from("produkte").update(werte).eq("id", produkt.id).eq("geaendert_am", produkt.geaendert_am)
          .select("id, slug, name, kurzbeschreibung, beschreibung, lieferumfang_anmerkung, ist_aktiv, geaendert_am").abortSignal(s);
      }, function (z) {
        produkt.name = z.name; produkt.kurzbeschreibung = z.kurzbeschreibung; produkt.beschreibung = z.beschreibung;
        produkt.lieferumfang_anmerkung = z.lieferumfang_anmerkung; produkt.geaendert_am = z.geaendert_am;
        zeigeKopf();
        return "Die Texte sind gespeichert und im Shop sichtbar.";
      });
    });

    // ---- Status: Veröffentlichen und Zurückziehen ----
    var statusBeschaeftigt = false;
    function setzeStatus(aktiv, knopf) {
      if (!produkt || statusBeschaeftigt) { return; }
      zeigeStatusFehler("");
      var meldung = $("status-meldung");
      if (aktiv) {
        var fehlt = fehlendeAngaben();
        if (fehlt.length) {
          meldung.textContent = "";
          zeigeStatusFehler("Veröffentlichen ist noch nicht möglich. Es fehlt:", fehlt);
          return;
        }
        if (!window.confirm("„" + produkt.name + "“ wird veröffentlicht. Es erscheint sofort im Shop: auf der Startseite, als eigene Produktseite, im Warenkorb und im Chat. Fortfahren?")) {
          meldung.textContent = "Nicht veröffentlicht.";
          return;
        }
      } else if (!window.confirm("„" + produkt.name + "“ wird zurückgezogen. Es verschwindet sofort aus dem Shop und beim nächsten Öffnen aus den Warenkörben. Gelöscht wird nichts. Fortfahren?")) {
        meldung.textContent = "Nicht zurückgezogen.";
        return;
      }
      statusBeschaeftigt = true;
      knopf.setAttribute("aria-disabled", "true");
      meldung.textContent = aktiv ? "Wird veröffentlicht …" : "Wird zurückgezogen …";
      K.anfrage(function (c, s) {
        return c.from("produkte").update({ ist_aktiv: aktiv }).eq("id", produkt.id).eq("geaendert_am", produkt.geaendert_am)
          .select("id, ist_aktiv, bild_datei, geaendert_am").abortSignal(s);
      }).then(function (zeilen) {
        if (!Array.isArray(zeilen) || zeilen.length !== 1 || zeilen[0].ist_aktiv !== aktiv) { throw K.fehler("keine_zeile"); }
        produkt.ist_aktiv = zeilen[0].ist_aktiv;
        produkt.geaendert_am = zeilen[0].geaendert_am;
        zeigeKopf();
        meldung.textContent = aktiv ? "Veröffentlicht. Das Produkt ist ab dem nächsten Seitenaufruf im Shop sichtbar."
          : "Zurückgezogen. Das Produkt ist wieder ein Entwurf und nicht mehr im Shop.";
        (aktiv ? $("zurueckziehen") : $("veroeffentlichen")).focus();
      }).catch(function (err) {
        if (err && err.code === "verworfen") { return; }
        meldung.textContent = "";
        // Die Meldungen der Veröffentlichungsprüfung (cms.sql) sind verständlich und enthalten keine Daten
        var text = err && err.code === "23514" && /^(Veröffentlichen nicht möglich|Ein veröffentlichtes Produkt braucht)/.test(err.message || "")
          ? err.message : K.fehlertext(err);
        zeigeStatusFehler(aktiv ? "Nicht veröffentlicht." : "Nicht zurückgezogen.", [text]);
      }).finally(function () {
        statusBeschaeftigt = false;
        knopf.removeAttribute("aria-disabled");
      });
    }
    $("veroeffentlichen").addEventListener("click", function () { setzeStatus(true, $("veroeffentlichen")); });
    $("zurueckziehen").addEventListener("click", function () { setzeStatus(false, $("zurueckziehen")); });

    // ---- Bild ----
    var bildForm = $("bild-formular");
    bildForm.addEventListener("submit", function (e) {
      e.preventDefault();
      if (!produkt) { return; }
      var gewaehlt = bildForm.querySelector('input[name="p-bild"]:checked');
      var datei = gewaehlt && gewaehlt.value ? gewaehlt.value : null;
      if (datei === produkt.bild_datei) { K.leereFehler(bildForm); K.meldung(bildForm, "Keine Änderung, nichts gespeichert."); return; }
      speichern(bildForm, function (fehler) {
        if (!datei && produkt.ist_aktiv) {
          fehler.push({ feld: null, text: "Ein veröffentlichtes Produkt braucht ein Bild. Wähle ein Bild aus oder ziehe das Produkt zuerst zurück." });
        }
        return { bild_datei: datei };
      }, function (c, s, w) {
        return c.from("produkte").update(w).eq("id", produkt.id).eq("geaendert_am", produkt.geaendert_am)
          .select("id, bild_datei, geaendert_am").abortSignal(s);
      }, function (z) {
        produkt.bild_datei = z.bild_datei;
        produkt.geaendert_am = z.geaendert_am;
        return z.bild_datei ? (produkt.ist_aktiv ? "Bild gespeichert und im Shop sichtbar." : "Bild gespeichert.") : "Bild entfernt.";
      });
    });

    // ---- Listen (produkt_infos) ----
    function baueInfos() {
      var ziel = $("info-gruppen");
      ziel.replaceChildren();
      ARTEN.forEach(function (a) {
        var eintraege = produkt.produkt_infos.filter(function (i) { return i.art === a.art; })
          .sort(function (x, y) { return x.position - y.position; });
        ziel.appendChild(listenGruppe({
          id: "info-" + a.art,
          titel: a.titel,
          eintraege: eintraege,
          felder: [{ name: "inhalt", label: "Text", max: 500 }],
          tabelle: "produkt_infos",
          spalten: "id, art, position, inhalt",
          neueZeile: function (werte, position) {
            return { produkt_id: produkt.id, art: a.art, position: position, inhalt: werte.inhalt };
          }
        }));
      });
    }

    // ---- Technische Daten (produkt_daten) ----
    function baueDaten() {
      var ziel = $("daten-gruppe");
      ziel.replaceChildren();
      var eintraege = produkt.produkt_daten.slice().sort(function (x, y) { return x.position - y.position; });
      ziel.appendChild(listenGruppe({
        id: "daten",
        titel: "Zeilen der Tabelle „Technische Daten“",
        eintraege: eintraege,
        felder: [{ name: "bezeichnung", label: "Bezeichnung", max: 100 }, { name: "wert", label: "Wert", max: 300 }],
        tabelle: "produkt_daten",
        spalten: "id, position, bezeichnung, wert",
        neueZeile: function (werte, position) {
          return { produkt_id: produkt.id, position: position, bezeichnung: werte.bezeichnung, wert: werte.wert };
        }
      }));
    }

    // Eine Liste mit Einträgen: ändern, löschen, am Ende anfügen
    function listenGruppe(cfg) {
      var box = neu("section", null, "listen-gruppe");
      var h = neu("h3", cfg.titel);
      h.id = cfg.id + "-titel";
      box.setAttribute("aria-labelledby", h.id);
      box.appendChild(h);
      var meldung = neu("p", null, "formular-meldung");
      meldung.setAttribute("role", "status");
      meldung.setAttribute("aria-live", "polite");
      var liste = neu("ol", null, "eintrag-liste");
      var leer = neu("p", "Noch keine Einträge.", "demo-hinweis-klein");
      box.append(liste, leer);
      var eintraege = cfg.eintraege.slice();
      var grenze = GRENZEN[cfg.id] || {};
      anzahl[cfg.id] = function () { return eintraege.length; };

      function aktualisiereLeer() { leer.hidden = eintraege.length > 0; }

      function eintragElement(eintrag) {
        var li = neu("li", null, "eintrag");
        var g = formularGeruest("Speichern");
        var nr = eintraege.indexOf(eintrag) + 1;
        cfg.felder.forEach(function (fd) {
          g.form.appendChild(feldElement(cfg.id + "-" + eintrag.id + "-" + fd.name, fd.label + " (Eintrag " + nr + ")",
            eintrag[fd.name], { max: fd.max, pflicht: true }));
        });
        var loeschen = neu("button", "Löschen", "entfernen-knopf");
        loeschen.type = "button";
        var knoepfe = neu("div", null, "karte-knoepfe");
        knoepfe.append(g.knopf, loeschen);
        g.form.append(knoepfe, g.meldung);
        li.appendChild(g.form);

        g.form.addEventListener("submit", function (e) {
          e.preventDefault();
          speichern(g.form, function (fehler) {
            var w = {};
            cfg.felder.forEach(function (fd) {
              w[fd.name] = K.pruefePflicht($(cfg.id + "-" + eintrag.id + "-" + fd.name), fd.label, fehler, fd.max);
            });
            return w;
          }, function (c, s, w) {
            return c.from(cfg.tabelle).update(w).eq("id", eintrag.id).select(cfg.spalten).abortSignal(s);
          }, function (z) {
            cfg.felder.forEach(function (fd) { eintrag[fd.name] = z[fd.name]; });
            return "Gespeichert.";
          });
        });

        loeschen.addEventListener("click", function () {
          if (K.istBeschaeftigt(g.form)) { return; }
          // Solange das Produkt veröffentlicht ist, nicht unter die Mindestzahl löschen (die Datenbank prüft das hier nicht)
          if (produkt && produkt.ist_aktiv && grenze.min && eintraege.length <= grenze.min) {
            K.zeigeFehler(g.form, [{ feld: null, text: "Nicht gelöscht: Ein veröffentlichtes Produkt braucht " + grenze.text +
              ". Füge zuerst einen neuen Eintrag hinzu oder ziehe das Produkt zurück." }]);
            return;
          }
          if (!window.confirm("Diesen Eintrag wirklich löschen? Das lässt sich nicht rückgängig machen.")) { return; }
          K.beschaeftigt(g.form, true);
          K.anfrage(function (c, s) {
            return c.from(cfg.tabelle).delete().eq("id", eintrag.id).select("id").abortSignal(s);
          }).then(function (zeilen) {
            if (!Array.isArray(zeilen) || zeilen.length !== 1) { throw K.fehler("keine_zeile"); }
            eintraege = eintraege.filter(function (x) { return x !== eintrag; });
            li.remove();
            aktualisiereLeer();
            meldung.textContent = "Eintrag gelöscht.";
            neuFeldErstes().focus();
          }).catch(function (err) {
            if (err && err.code === "verworfen") { return; }
            K.zeigeFehler(g.form, [{ feld: null, text: K.fehlertext(err) }]);
          }).finally(function () { K.beschaeftigt(g.form, false); });
        });
        return li;
      }

      eintraege.forEach(function (e) { liste.appendChild(eintragElement(e)); });
      aktualisiereLeer();

      // Neuer Eintrag am Ende
      var neuG = formularGeruest("Eintrag hinzufügen");
      var neuTitel = neu("h4", "Neuer Eintrag");
      neuG.form.appendChild(neuTitel);
      cfg.felder.forEach(function (fd) {
        neuG.form.appendChild(feldElement(cfg.id + "-neu-" + fd.name, fd.label + " (neuer Eintrag)", "", { max: fd.max, pflicht: true }));
      });
      neuG.form.append(neuG.knopf, neuG.meldung);
      function neuFeldErstes() { return $(cfg.id + "-neu-" + cfg.felder[0].name); }
      neuG.form.addEventListener("submit", function (e) {
        e.preventDefault();
        var position = eintraege.reduce(function (m, x) { return Math.max(m, x.position); }, 0) + 1;
        speichern(neuG.form, function (fehler) {
          if (grenze.max && eintraege.length >= grenze.max) {
            fehler.push({ feld: null, text: "Nicht hinzugefügt: Hier sind höchstens " + grenze.max + " Einträge vorgesehen. Ändere oder lösche zuerst einen vorhandenen Eintrag." });
          }
          var w = {};
          cfg.felder.forEach(function (fd) {
            w[fd.name] = K.pruefePflicht($(cfg.id + "-neu-" + fd.name), fd.label, fehler, fd.max);
          });
          return w;
        }, function (c, s, w) {
          return c.from(cfg.tabelle).insert(cfg.neueZeile(w, position)).select(cfg.spalten).abortSignal(s);
        }, function (z) {
          eintraege.push(z);
          liste.appendChild(eintragElement(z));
          aktualisiereLeer();
          cfg.felder.forEach(function (fd) { $(cfg.id + "-neu-" + fd.name).value = ""; });
          neuFeldErstes().focus();
          return "Eintrag hinzugefügt (am Ende der Liste).";
        });
      });
      box.append(neuG.form, meldung);
      return box;
    }

    K.schuetzeSeite({ admin: true, zeige: zeige, leeren: function () { produkt = null; } });
  }

  // ================================================================ Inhalte (Seitentexte, CMS)
  // Neun feste Texte der Startseite (Tabelle seitentexte). Admins ändern nur "inhalt" (GRANT + RLS).
  // Gespeichert wird nur nach Rückfrage und nur, wenn geaendert_am noch dem geladenen Stand entspricht.

  var SEITENTEXTE = [
    { titel: "Startseite: Kopfbereich", texte: [
      { schluessel: "start_titel", label: "Überschrift", max: 120 },
      { schluessel: "start_unterzeile", label: "Unterzeile", max: 200, lang: true }
    ] },
    { titel: "Startseite: Abschnitt „Service“", texte: [
      { schluessel: "service_titel", label: "Überschrift des Abschnitts", max: 120 },
      { schluessel: "service_1_titel", label: "Block 1: Titel", max: 120 },
      { schluessel: "service_1_text", label: "Block 1: Text", max: 200, lang: true },
      { schluessel: "service_2_titel", label: "Block 2: Titel", max: 120 },
      { schluessel: "service_2_text", label: "Block 2: Text", max: 200, lang: true },
      { schluessel: "service_3_titel", label: "Block 3: Titel", max: 120 },
      { schluessel: "service_3_text", label: "Block 3: Text", max: 200, lang: true }
    ] }
  ];

  function inhalteSeite() {
    K.anfrage(function (c, s) {
      return c.from("seitentexte").select("schluessel, inhalt, geaendert_am").abortSignal(s);
    }).then(function (zeilen) {
      if (!Array.isArray(zeilen)) { throw K.fehler("antwort"); }
      var stand = {};
      zeilen.forEach(function (z) {
        if (z && typeof z.schluessel === "string" && istText(z.inhalt) && istText(z.geaendert_am)) { stand[z.schluessel] = z; }
      });
      var fehlt = SEITENTEXTE.some(function (g) {
        return g.texte.some(function (t) { return !stand[t.schluessel]; });
      });
      if (fehlt) { throw K.fehler("antwort"); }
      var ziel = $("inhalte-formulare");
      ziel.replaceChildren();
      SEITENTEXTE.forEach(function (g) {
        var abschnitt = neu("section", null, "statistik-abschnitt");
        var h = neu("h2", g.titel);
        h.id = "inhalte-" + g.texte[0].schluessel;
        abschnitt.setAttribute("aria-labelledby", h.id);
        abschnitt.appendChild(h);
        g.texte.forEach(function (t) { abschnitt.appendChild(textFormular(t, stand[t.schluessel])); });
        ziel.appendChild(abschnitt);
      });
      $("admin-bereich").hidden = false;
    }).catch(ladeFehler);
  }

  function textFormular(t, zeile) {
    var g = formularGeruest("Speichern");
    var feldId = "text-" + t.schluessel;
    g.form.appendChild(feldElement(feldId, t.label + " (höchstens " + t.max + " Zeichen)", zeile.inhalt,
      { textarea: !!t.lang, zeilen: 2, max: t.max, pflicht: true }));
    g.form.append(g.knopf, g.meldung);

    g.form.addEventListener("submit", function (e) {
      e.preventDefault();
      if (K.istBeschaeftigt(g.form)) { return; }
      var feld = $(feldId);
      var fehler = [];
      var wert = K.pruefePflicht(feld, t.label, fehler, t.max);
      if (!fehler.length && /[\r\n\t]/.test(wert)) {
        fehler.push({ feld: feld, text: t.label + ": bitte ohne Zeilenumbruch schreiben." });
      }
      if (fehler.length) { K.zeigeFehler(g.form, fehler); return; }
      K.leereFehler(g.form);
      if (wert === zeile.inhalt) { K.meldung(g.form, "Keine Änderung, nichts gespeichert."); return; }
      if (!window.confirm("„" + t.label + "“ wird geändert. Der neue Text ist sofort für alle Besucher der Startseite sichtbar. Speichern?")) {
        K.meldung(g.form, "Nicht gespeichert.");
        return;
      }
      speichern(g.form, function () { return { inhalt: wert }; }, function (c, s, w) {
        return c.from("seitentexte").update(w).eq("schluessel", t.schluessel).eq("geaendert_am", zeile.geaendert_am)
          .select("schluessel, inhalt, geaendert_am").abortSignal(s);
      }, function (z) {
        zeile.inhalt = z.inhalt;
        zeile.geaendert_am = z.geaendert_am;
        feld.value = z.inhalt;
        return "Gespeichert. Der Text ist ab dem nächsten Aufruf der Startseite sichtbar.";
      });
    });
    return g.form;
  }

  // ================================================================ Kunden

  var ADRESS_SPALTEN = "id, empfaenger, strasse, hausnummer, plz, ort, land";

  function kundenListe() {
    K.anfrage(function (c, s) {
      return c.from("kundenprofile")
        .select("id, vorname, nachname, erstellt_am, geaendert_am, rechnungsadressen(" + ADRESS_SPALTEN + "), bestellungen(id)")
        .order("nachname").order("vorname").abortSignal(s);
    }).then(function (zeilen) {
      if (!Array.isArray(zeilen)) { throw K.fehler("antwort"); }
      var ziel = $("kunden-liste");
      ziel.replaceChildren();
      zeilen.forEach(function (k, i) { ziel.appendChild(kundenKarte(k, i)); });
      $("keine-kunden").hidden = zeilen.length > 0;
      $("admin-bereich").hidden = false;
    }).catch(ladeFehler);
  }

  function kundenKarte(kunde, i) {
    var adresse = K.einzeln(kunde.rechnungsadressen);
    var anzahl = Array.isArray(kunde.bestellungen) ? kunde.bestellungen.length : 0;
    var det = neu("details", null, "kunden-karte");
    var sum = neu("summary");
    function zeigeKopf() {
      sum.textContent = kunde.nachname + ", " + kunde.vorname + " · Adresse: " + (adresse ? "ja" : "nein") +
        " · Bestellungen: " + anzahl;
    }
    zeigeKopf();
    det.appendChild(sum);
    det.appendChild(neu("p", "Kunde seit " + K.formatDatum(kunde.erstellt_am), "demo-hinweis-klein"));

    // Profil ändern
    var idb = "kunde-" + i;
    var pg = formularGeruest("Profil speichern");
    pg.form.appendChild(neu("h3", "Profil"));
    pg.form.appendChild(feldElement(idb + "-vorname", "Vorname", kunde.vorname, { max: 100, pflicht: true }));
    pg.form.appendChild(feldElement(idb + "-nachname", "Nachname", kunde.nachname, { max: 100, pflicht: true }));
    pg.form.append(pg.knopf, pg.meldung);
    pg.form.addEventListener("submit", function (e) {
      e.preventDefault();
      speichern(pg.form, function (fehler) {
        return {
          vorname: K.pruefeName($(idb + "-vorname"), "Der Vorname", fehler),
          nachname: K.pruefeName($(idb + "-nachname"), "Der Nachname", fehler)
        };
      }, function (c, s, w) {
        return c.from("kundenprofile").update(w).eq("id", kunde.id).eq("geaendert_am", kunde.geaendert_am)
          .select("id, vorname, nachname, geaendert_am").abortSignal(s);
      }, function (z) {
        kunde.vorname = z.vorname; kunde.nachname = z.nachname; kunde.geaendert_am = z.geaendert_am;
        zeigeKopf();
        return "Profil gespeichert.";
      });
    });
    det.appendChild(pg.form);

    // Rechnungsadresse anlegen oder ändern
    var ag = formularGeruest(adresse ? "Adresse speichern" : "Adresse anlegen");
    ag.form.appendChild(neu("h3", "Rechnungsadresse"));
    var a = adresse || {};
    var felder = {};
    [["empfaenger", "Empfänger", 200], ["strasse", "Straße", 200], ["hausnummer", "Hausnummer", 20],
     ["plz", "Postleitzahl (5 Ziffern)", 5], ["ort", "Ort", 200]].forEach(function (d) {
      var el = feldElement(idb + "-" + d[0], d[1], a[d[0]], { max: d[2], pflicht: true, modus: d[0] === "plz" ? "numeric" : null });
      ag.form.appendChild(el);
      felder[d[0]] = el.querySelector("input");
    });
    ag.form.appendChild(neu("p", "Land: Deutschland", "feld-info"));
    ag.form.append(ag.knopf, ag.meldung);
    ag.form.addEventListener("submit", function (e) {
      e.preventDefault();
      var vorhanden = !!adresse;
      speichern(ag.form, function (fehler) { return K.leseAdresse(felder, fehler); }, function (c, s, w) {
        if (vorhanden) {
          return c.from("rechnungsadressen").update(w).eq("kunde_id", kunde.id).select(ADRESS_SPALTEN).abortSignal(s);
        }
        return c.from("rechnungsadressen").insert(Object.assign({ kunde_id: kunde.id }, w)).select(ADRESS_SPALTEN).abortSignal(s);
      }, function (z) {
        adresse = z;
        ag.knopf.textContent = "Adresse speichern";
        zeigeKopf();
        return vorhanden ? "Adresse gespeichert." : "Adresse angelegt.";
      });
    });
    det.appendChild(ag.form);
    return det;
  }

  // ================================================================ Bestellungen (nur lesen)

  function bestellListe() {
    K.anfrage(function (c, s) {
      return c.from("bestellungen").select(K.BESTELL_SPALTEN + ", kundenprofile(vorname, nachname)")
        .order("bestellt_am", { ascending: false }).abortSignal(s);
    }).then(function (zeilen) {
      if (!Array.isArray(zeilen)) { throw K.fehler("antwort"); }
      var ziel = $("bestell-liste");
      ziel.replaceChildren();
      var gueltig = zeilen.filter(K.pruefeBestellung);
      gueltig.forEach(function (b) {
        var k = K.einzeln(b.kundenprofile);
        ziel.appendChild(K.bestellKarte(b, k ? k.vorname + " " + k.nachname : "unbekannt"));
      });
      if (gueltig.length < zeilen.length) {
        ziel.appendChild(neu("p", "Eine oder mehrere Bestellungen konnten nicht angezeigt werden.", "korb-hinweis"));
      }
      $("keine-bestellungen").hidden = zeilen.length > 0;
      $("admin-bereich").hidden = false;
    }).catch(ladeFehler);
  }

  // ================================================================ Statistik (nur lesen)
  // Alle Kennzahlen berechnet die Datenbank (vier Auswertungsfunktionen, nur für Admins).
  // Hier wird nur geprüft und formatiert, nichts nachgerechnet. Die Seite lädt kein statistik.js
  // und löst deshalb selbst keine Statistikereignisse aus.

  function statistikSeite() {
    var zahlFormat = new Intl.NumberFormat("de-DE");
    var quotenFormat = new Intl.NumberFormat("de-DE", { minimumFractionDigits: 1, maximumFractionDigits: 1 });
    var knopf = $("statistik-aktualisieren");
    var laedt = false;
    var nr = 0;   // verspätete Antworten eines älteren Ladevorgangs verwerfen

    var EREIGNIS_NAMEN = {
      page_view: "Seitenaufruf",
      view_item: "Produktansicht",
      add_to_cart: "In den Warenkorb (auch „Plus“)",
      remove_from_cart: "Aus dem Warenkorb (auch „Minus“, „Entfernen“)",
      view_cart: "Warenkorb angesehen",
      purchase: "Demo-Bestellung"
    };

    function istZahl(n) { return istGanzzahl(n) && n >= 0; }
    // Quoten kommen als numeric (Prozent, eine Nachkommastelle) oder NULL, wenn der Nenner 0 ist
    function istQuote(q) {
      if (q === null) { return true; }
      if (typeof q === "string" && /^\d{1,3}(\.\d+)?$/.test(q)) { q = Number(q); }
      return typeof q === "number" && isFinite(q) && q >= 0 && q <= 100;
    }
    function zahl(n) { return zahlFormat.format(n); }
    function quote(q) { return q === null ? "–" : quotenFormat.format(Number(q)) + " %"; }

    function pruefeKennzahlen(z) {
      if (!Array.isArray(z) || z.length !== 1) { return null; }
      var k = z[0];
      var zahlen = ["sitzungen", "seitenaufrufe", "produktansichten", "sitzungen_mit_warenkorb", "sitzungen_mit_bestellung",
        "sitzungen_mit_abbruch", "demo_bestellungen", "demo_umsatz_cent", "bestellungen_mit_abweichung"];
      var ok = k && zahlen.every(function (f) { return istZahl(k[f]); }) &&
        ["warenkorbquote", "bestellquote", "abbruchquote"].every(function (f) { return istQuote(k[f]); }) &&
        typeof k.zeitraum_von === "string" && typeof k.zeitraum_bis === "string";
      return ok ? k : null;
    }
    function pruefeTrichter(z) {
      if (!Array.isArray(z) || z.length !== 4) { return null; }
      var ok = z.every(function (s, i) {
        return s && s.stufe === i + 1 && istText(s.bezeichnung) && istZahl(s.sitzungen) &&
          istQuote(s.anteil_start) && istQuote(s.anteil_vorstufe);
      });
      return ok ? z : null;
    }
    function pruefeEreignisse(z) {
      if (!Array.isArray(z) || z.length !== 6) { return null; }
      var ok = z.every(function (e) {
        return e && Object.prototype.hasOwnProperty.call(EREIGNIS_NAMEN, e.ereignistyp) && istZahl(e.ereignisse) && istZahl(e.sitzungen);
      });
      return ok ? z : null;
    }
    function pruefeProdukte(z) {
      if (!Array.isArray(z)) { return null; }
      var ok = z.every(function (p) {
        return p && typeof p.kennung === "string" && K.SLUG_MUSTER.test(p.kennung) && istText(p.produktname) &&
          typeof p.aktiv === "boolean" && istZahl(p.ansichten) && istZahl(p.sitzungen_mit_ansicht) &&
          istZahl(p.warenkorb_zugaenge) && istZahl(p.hinzugefuegte_stueck) && istZahl(p.bestellte_stueck);
      });
      return ok ? z : null;
    }

    function rpc(name) {
      return K.anfrage(function (c, s) { return c.rpc(name).abortSignal(s); });
    }

    // Eine Tabellenzelle; auf dem Handy erscheint die Spaltenüberschrift als Beschriftung (data-label)
    function zelle(text, label) {
      var td = neu("td", text);
      td.dataset.label = label;
      return td;
    }
    function kopfzelle(text, zusatz) {
      var th = neu("th");
      th.scope = "row";
      th.appendChild(neu("span", text, "produkt-name"));
      if (zusatz) { th.appendChild(neu("span", zusatz, "produkt-info")); }
      return th;
    }

    function kachel(titel, wert, zusatz) {
      var li = neu("li", null, "kpi-kachel");
      li.append(neu("span", titel, "kpi-titel"), neu("span", wert, "kpi-wert"));
      if (zusatz) { li.appendChild(neu("span", zusatz, "kpi-zusatz")); }
      return li;
    }

    function zeigeKennzahlen(k) {
      $("statistik-zeitraum").textContent = "Zeitraum: " + K.formatDatum(k.zeitraum_von) + " bis " +
        K.formatDatum(k.zeitraum_bis) + " (die letzten 29 Tage bis zum Zeitpunkt der Abfrage).";
      $("statistik-leer").hidden = k.sitzungen > 0;
      var ziel = $("statistik-kacheln");
      ziel.replaceChildren(
        kachel("Sitzungen", zahl(k.sitzungen), "mit mindestens einem Ereignis"),
        kachel("Seitenaufrufe", zahl(k.seitenaufrufe), "Startseite, Produktseiten, Warenkorb"),
        kachel("Produktansichten", zahl(k.produktansichten), "Aufrufe von Produktseiten"),
        kachel("Warenkorbquote", quote(k.warenkorbquote),
          k.warenkorbquote === null ? "noch keine Daten" : zahl(k.sitzungen_mit_warenkorb) + " von " + zahl(k.sitzungen) + " Sitzungen"),
        kachel("Bestellquote", quote(k.bestellquote),
          k.bestellquote === null ? "noch keine Daten" : zahl(k.sitzungen_mit_bestellung) + " von " + zahl(k.sitzungen) + " Sitzungen"),
        kachel("Warenkorbabbruchquote", quote(k.abbruchquote),
          k.abbruchquote === null ? "noch keine Sitzung mit Warenkorb" :
            zahl(k.sitzungen_mit_abbruch) + " von " + zahl(k.sitzungen_mit_warenkorb) + " Sitzungen mit Warenkorb"),
        kachel("Demo-Bestellungen", zahl(k.demo_bestellungen), "fiktiv, keine echten Bestellungen"),
        kachel("Demo-Umsatz (fiktiv)", K.formatEuro(k.demo_umsatz_cent), "brutto inkl. Versand, von der Datenbank berechnet")
      );
      $("statistik-abweichung").textContent = "Demo-Bestellungen mit Betragsabweichung (angezeigter Betrag ≠ Serverwert): " +
        zahl(k.bestellungen_mit_abweichung) + ". In den Demo-Umsatz geht immer der Serverwert ein.";
    }

    function zeigeTrichter(stufen) {
      var balken = $("statistik-trichter");
      var tbody = $("trichter-zeilen");
      balken.replaceChildren();
      tbody.replaceChildren();
      stufen.forEach(function (s) {
        var name = s.stufe + ". " + s.bezeichnung;
        var anteilText = quote(s.anteil_start);
        // Balken: nur Darstellung. Die Breite ist der Anteil am Start, den die Datenbank liefert.
        var li = neu("li", null, "trichter-stufe");
        var kopf = neu("span", name, "trichter-name");
        var rahmen = neu("span", null, "trichter-balken");
        var fuellung = neu("span", null, "trichter-fuellung");
        fuellung.style.setProperty("--anteil", (s.anteil_start === null ? 0 : Number(s.anteil_start)) + "%");
        rahmen.appendChild(fuellung);
        var wert = neu("span", zahl(s.sitzungen) + " Sitzungen · " + anteilText, "trichter-wert");
        li.append(kopf, rahmen, wert);
        balken.appendChild(li);

        var tr = neu("tr");
        tr.appendChild(kopfzelle(name));
        tr.append(zelle(zahl(s.sitzungen), "Sitzungen"), zelle(anteilText, "Anteil am Start"),
          zelle(s.stufe === 1 ? "–" : quote(s.anteil_vorstufe), "Anteil an der Vorstufe"));
        tbody.appendChild(tr);
      });
    }

    function zeigeEreignisse(zeilen) {
      var tbody = $("ereignis-zeilen");
      tbody.replaceChildren();
      zeilen.forEach(function (e) {
        var tr = neu("tr");
        tr.appendChild(kopfzelle(EREIGNIS_NAMEN[e.ereignistyp], e.ereignistyp));
        tr.append(zelle(zahl(e.ereignisse), "Anzahl"), zelle(zahl(e.sitzungen), "Sitzungen"));
        tbody.appendChild(tr);
      });
    }

    function zeigeProdukte(zeilen) {
      var tbody = $("produkt-statistik-zeilen");
      tbody.replaceChildren();
      if (!zeilen.length) {
        var tr = neu("tr");
        var td = neu("td", "Es sind keine Produkte vorhanden.");
        td.colSpan = 5;
        tr.appendChild(td);
        tbody.appendChild(tr);
        return;
      }
      zeilen.forEach(function (p) {
        var tr = neu("tr");
        tr.appendChild(kopfzelle(p.produktname, p.aktiv ? null : "inaktiv (nicht im Shop)"));
        tr.append(zelle(zahl(p.ansichten), "Produktansichten"), zelle(zahl(p.sitzungen_mit_ansicht), "Sitzungen mit Ansicht"),
          zelle(zahl(p.hinzugefuegte_stueck), "In den Warenkorb (Stück)"), zelle(zahl(p.bestellte_stueck), "Demo-bestellt (Stück)"));
        tbody.appendChild(tr);
      });
    }

    // Angezeigte Zahlen ausblenden UND löschen (bei Fehlern, Abmeldung, Verlassen der Seite)
    function leereDaten() {
      $("statistik-daten").hidden = true;
      $("statistik-leer").hidden = true;
      ["statistik-kacheln", "statistik-trichter", "trichter-zeilen", "ereignis-zeilen", "produkt-statistik-zeilen"].forEach(function (id) {
        $(id).replaceChildren();
      });
      $("statistik-zeitraum").textContent = "";
      $("statistik-abweichung").textContent = "";
    }

    function leeren() {
      nr++;
      laedt = false;
      knopf.removeAttribute("aria-disabled");
      leereDaten();
      $("statistik-fehler").hidden = true;
      $("statistik-fehler").textContent = "";
    }

    function lade(manuell) {
      if (laedt) { return; }
      laedt = true;
      var meine = ++nr;
      knopf.setAttribute("aria-disabled", "true");
      $("statistik-fehler").hidden = true;
      $("statistik-meldung").textContent = manuell ? "Statistik wird aktualisiert …" : "Statistik wird geladen …";
      if (!manuell) { $("admin-bereich").hidden = false; }
      Promise.all([rpc("statistik_kennzahlen"), rpc("statistik_trichter"), rpc("statistik_ereignisse_uebersicht"), rpc("statistik_produkte")])
        .then(function (r) {
          if (meine !== nr) { return; }
          var k = pruefeKennzahlen(r[0]), t = pruefeTrichter(r[1]), e = pruefeEreignisse(r[2]), p = pruefeProdukte(r[3]);
          if (!k || !t || !e || !p) { throw K.fehler("antwort"); }
          zeigeKennzahlen(k);
          zeigeTrichter(t);
          zeigeEreignisse(e);
          zeigeProdukte(p);
          $("statistik-daten").hidden = false;
          $("statistik-meldung").textContent = manuell ? "Statistik aktualisiert." : "";
        })
        .catch(function (err) {
          if (meine !== nr || (err && err.code === "verworfen")) { return; }
          var code = err && err.code, status = err && err.status;
          if (code === "42501" || status === 401 || status === 403) {
            // Keine Berechtigung (mehr): alles sperren, keine Statistik zeigen
            K.sperre();
            K.zeigeStatus("Die Statistik ist nur für Admins sichtbar. " + K.fehlertext(err), true);
            return;
          }
          // Datenbank- oder Verbindungsfehler: keine (alten) Zahlen zeigen, erneuter Versuch möglich
          leereDaten();
          $("statistik-meldung").textContent = "";
          var box = $("statistik-fehler");
          box.textContent = (code === "antwort" ? "Die Antwort der Datenbank war unvollständig oder ungültig. " :
            "Die Statistik konnte nicht geladen werden. ") + K.fehlertext(err) + " Mit „Aktualisieren“ kannst du es erneut versuchen.";
          box.hidden = false;
        })
        .finally(function () {
          if (meine !== nr) { return; }
          laedt = false;
          knopf.removeAttribute("aria-disabled");
        });
    }

    knopf.addEventListener("click", function () { lade(true); });
    K.schuetzeSeite({ admin: true, zeige: function () { lade(false); }, leeren: leeren });
  }

  // ================================================================ Chat-Assistent
  // Kennzahlen und Fehler nach Art berechnet die Datenbank (chat_kennzahlen, chat_fehler, nur für Admins).
  // Kontaktanfragen werden gelesen; geändert wird nur der Status (Spaltenrecht und RLS: nur Admins).
  // Hier wird nur geprüft und formatiert, nichts nachgerechnet.

  function chatSeite() {
    var zahlFormat = new Intl.NumberFormat("de-DE");
    var quotenFormat = new Intl.NumberFormat("de-DE", { minimumFractionDigits: 1, maximumFractionDigits: 1 });
    var dollarFormat = new Intl.NumberFormat("de-DE", { minimumFractionDigits: 2, maximumFractionDigits: 6 });
    var knopf = $("chat-aktualisieren");
    var laedt = false;
    var nr = 0;   // verspätete Antworten eines älteren Ladevorgangs verwerfen

    var KONTAKT_SPALTEN = "id, name, email, anliegen, nachricht, status, erstellt_am, erledigt_am";
    var FEHLERARTEN = {
      sortiment: "Sortiment (Produktdaten nicht ladbar)",
      zeitlimit: "Zeitlimit oder keine Verbindung",
      anfragelimit: "Anfragelimit bei Anthropic",
      schluessel: "API-Schlüssel fehlt oder ungültig",
      api: "Sonstiger Fehler bei Anthropic",
      abgelehnt: "Antwort von Claude abgelehnt",
      leer: "Keine Antwort",
      unbekannt: "Unbekannter Fehler"
    };
    var ANLIEGEN = {
      bestellung: "Bestellung",
      reklamation: "Reklamation oder Defekt",
      konto: "Anmeldung oder Konto",
      sonstiges: "Sonstiges"
    };

    function istZahl(n) { return istGanzzahl(n) && n >= 0; }
    // numeric kommt als Zahl (oder als Text); NULL nur bei der Fehlerquote ohne Anfragen
    function alsZahl(q) {
      if (typeof q === "string" && /^\d+(\.\d+)?$/.test(q)) { q = Number(q); }
      return typeof q === "number" && isFinite(q) && q >= 0 ? q : null;
    }
    function zahl(n) { return zahlFormat.format(n); }
    var sekundenFormat = new Intl.NumberFormat("de-DE", { minimumFractionDigits: 1, maximumFractionDigits: 1 });
    function sekunden(ms) { return sekundenFormat.format(ms / 1000) + " s"; }

    function pruefeKennzahlen(z) {
      if (!Array.isArray(z) || z.length !== 1) { return null; }
      var k = z[0];
      var zahlen = ["anfragen", "erfolgreich", "fehler", "eingabe_tokens", "ausgabe_tokens",
        "formular_angeboten", "kontakt_neu", "kontakt_erledigt", "gespraeche"];
      // Antwortzeit: null, solange es keine Zeilen mit Antwortzeit gibt; sonst 0 bis 60000 ms.
      function istZeit(ms) { return ms === null || (istZahl(ms) && ms <= 60000); }
      var ok = k && zahlen.every(function (f) { return istZahl(k[f]); }) &&
        (k.fehlerquote === null || (alsZahl(k.fehlerquote) !== null && alsZahl(k.fehlerquote) <= 100)) &&
        alsZahl(k.kosten_usd) !== null &&
        k.erfolgreich + k.fehler === k.anfragen &&
        istZeit(k.antwortzeit_mittel_ms) && istZeit(k.antwortzeit_max_ms) &&
        (k.antwortzeit_mittel_ms === null) === (k.antwortzeit_max_ms === null) &&
        (k.antwortzeit_mittel_ms === null || k.antwortzeit_mittel_ms <= k.antwortzeit_max_ms) &&
        typeof k.zeitraum_von === "string" && typeof k.zeitraum_bis === "string";
      return ok ? k : null;
    }
    function pruefeFehler(z) {
      var arten = Object.keys(FEHLERARTEN);
      if (!Array.isArray(z) || z.length !== arten.length) { return null; }
      var ok = z.every(function (f, i) { return f && f.fehlerart === arten[i] && istZahl(f.anzahl); });
      return ok ? z : null;
    }
    function pruefeKontakt(k) {
      return k && istGanzzahl(k.id) && istText(k.name) && typeof k.email === "string" && /@example\.com$/.test(k.email) &&
        Object.prototype.hasOwnProperty.call(ANLIEGEN, k.anliegen) && istText(k.nachricht) &&
        (k.status === "neu" || k.status === "erledigt") && typeof k.erstellt_am === "string" &&
        (k.status === "erledigt") === (typeof k.erledigt_am === "string");
    }

    function zelle(text, label) {
      var td = neu("td", text);
      td.dataset.label = label;
      return td;
    }
    function kachel(titel, wert, zusatz) {
      var li = neu("li", null, "kpi-kachel");
      li.append(neu("span", titel, "kpi-titel"), neu("span", wert, "kpi-wert"));
      if (zusatz) { li.appendChild(neu("span", zusatz, "kpi-zusatz")); }
      return li;
    }

    function zeigeKennzahlen(k) {
      $("chat-zeitraum").textContent = "Zeitraum: " + K.formatDatum(k.zeitraum_von) + " bis " +
        K.formatDatum(k.zeitraum_bis) + " (die letzten 30 Tage bis zum Zeitpunkt der Abfrage).";
      $("chat-leer").hidden = k.anfragen > 0;
      var quote = k.fehlerquote === null ? "–" : quotenFormat.format(alsZahl(k.fehlerquote)) + " %";
      $("chat-kacheln").replaceChildren(
        kachel("Anfragen", zahl(k.anfragen), zahl(k.erfolgreich) + " erfolgreich, " + zahl(k.fehler) + " mit Fehler"),
        kachel("Fehlerquote", quote, k.fehlerquote === null ? "noch keine Anfragen" : "Anteil der Anfragen mit Fehler"),
        kachel("Eingabe-Tokens", zahl(k.eingabe_tokens), "Systemanweisung, Sortiment, Verlauf"),
        kachel("Ausgabe-Tokens", zahl(k.ausgabe_tokens), "Antworten"),
        kachel("Geschätzte Kosten", "≈ " + dollarFormat.format(alsZahl(k.kosten_usd)) + " US-$", "Schätzung, keine Abrechnung"),
        kachel("Formular angeboten", zahl(k.formular_angeboten), "so oft hat Claude das Kontaktformular angefordert"),
        kachel("Kontaktanfragen neu", zahl(k.kontakt_neu), zahl(k.kontakt_erledigt) + " erledigt"),
        kachel("Gespräche", zahl(k.gespraeche), "verschiedene Gesprächs-IDs (erfasst seit 14.12.2026)"),
        kachel("Mittlere Antwortzeit",
          k.antwortzeit_mittel_ms === null ? "–" : sekunden(k.antwortzeit_mittel_ms),
          k.antwortzeit_max_ms === null ? "noch keine Messwerte" : "längste: " + sekunden(k.antwortzeit_max_ms))
      );
    }

    function zeigeFehlerarten(zeilen) {
      var tbody = $("chat-fehler-zeilen");
      tbody.replaceChildren();
      zeilen.forEach(function (f) {
        var tr = neu("tr");
        var th = neu("th");
        th.scope = "row";
        th.append(neu("span", FEHLERARTEN[f.fehlerart], "produkt-name"), neu("span", f.fehlerart, "produkt-info"));
        tr.append(th, zelle(zahl(f.anzahl), "Anzahl"));
        tbody.appendChild(tr);
      });
    }

    function kontaktKarte(kontakt) {
      var stand = kontakt;
      var li = neu("li", null, "kontakt-karte");
      var titel = neu("h3", stand.name);
      var meta = neu("p", null, "kontakt-meta");
      var email = neu("p", null, "kontakt-email");
      var text = neu("p", stand.nachricht, "kontakt-nachricht");
      var knopfStatus = neu("button", null, "button-zweit");
      knopfStatus.type = "button";
      var meldung = neu("p", null, "formular-meldung");
      meldung.setAttribute("role", "status");
      var beschaeftigt = false;

      function zeigeStand() {
        li.classList.toggle("kontakt-erledigt", stand.status === "erledigt");
        meta.textContent = K.formatDatum(stand.erstellt_am) + " · " + ANLIEGEN[stand.anliegen] + " · Status: " +
          (stand.status === "erledigt" ? "erledigt am " + K.formatDatum(stand.erledigt_am) : "neu");
        email.textContent = "E-Mail: " + stand.email;
        knopfStatus.textContent = stand.status === "erledigt" ? "Wieder auf „neu“ setzen" : "Als erledigt markieren";
        knopfStatus.setAttribute("aria-label", knopfStatus.textContent + ": Anfrage von " + stand.name);
      }

      knopfStatus.addEventListener("click", function () {
        if (beschaeftigt) { return; }
        var alt = stand.status;
        var ziel = alt === "erledigt" ? "neu" : "erledigt";
        beschaeftigt = true;
        knopfStatus.setAttribute("aria-disabled", "true");
        meldung.textContent = "Wird gespeichert …";
        K.anfrage(function (c, s) {
          // Nur speichern, wenn der Status noch dem angezeigten entspricht; erledigt_am setzt die Datenbank.
          return c.from("kontaktanfragen").update({ status: ziel }).eq("id", stand.id).eq("status", alt)
            .select(KONTAKT_SPALTEN).abortSignal(s);
        }).then(function (zeilen) {
          if (!Array.isArray(zeilen) || zeilen.length !== 1 || !pruefeKontakt(zeilen[0]) || zeilen[0].status !== ziel) {
            throw K.fehler("keine_zeile");
          }
          stand = zeilen[0];
          zeigeStand();
          meldung.textContent = ziel === "erledigt" ? "Als erledigt gespeichert." : "Wieder auf „neu“ gesetzt.";
        }).catch(function (err) {
          if (err && err.code === "verworfen") { return; }
          meldung.textContent = (err && err.code === "keine_zeile")
            ? "Nicht gespeichert. Die Anfrage wurde vielleicht zwischenzeitlich geändert oder gelöscht. Bitte „Aktualisieren“."
            : "Nicht gespeichert. " + K.fehlertext(err);
        }).finally(function () {
          beschaeftigt = false;
          knopfStatus.removeAttribute("aria-disabled");
        });
      });

      zeigeStand();
      li.append(titel, meta, email, text, knopfStatus, meldung);
      return li;
    }

    function zeigeKontakte(zeilen) {
      var ziel = $("kontakt-liste");
      ziel.replaceChildren();
      var gueltig = zeilen.filter(pruefeKontakt);
      gueltig.forEach(function (k) { ziel.appendChild(kontaktKarte(k)); });
      if (gueltig.length < zeilen.length) {
        ziel.appendChild(neu("li", "Eine oder mehrere Kontaktanfragen konnten nicht angezeigt werden.", "korb-hinweis"));
      }
      $("keine-kontaktanfragen").hidden = zeilen.length > 0;
    }

    // Angezeigte Daten ausblenden UND löschen (bei Fehlern, Abmeldung, Verlassen der Seite)
    function leereDaten() {
      $("chat-daten").hidden = true;
      $("chat-leer").hidden = true;
      $("keine-kontaktanfragen").hidden = true;
      ["chat-kacheln", "chat-fehler-zeilen", "kontakt-liste"].forEach(function (id) { $(id).replaceChildren(); });
      $("chat-zeitraum").textContent = "";
    }

    function leeren() {
      nr++;
      laedt = false;
      knopf.removeAttribute("aria-disabled");
      leereDaten();
      $("chat-fehler").hidden = true;
      $("chat-fehler").textContent = "";
    }

    function lade(manuell) {
      if (laedt) { return; }
      laedt = true;
      var meine = ++nr;
      knopf.setAttribute("aria-disabled", "true");
      $("chat-fehler").hidden = true;
      $("chat-meldung").textContent = manuell ? "Daten werden aktualisiert …" : "Daten werden geladen …";
      if (!manuell) { $("admin-bereich").hidden = false; }
      Promise.all([
        K.anfrage(function (c, s) { return c.rpc("chat_kennzahlen").abortSignal(s); }),
        K.anfrage(function (c, s) { return c.rpc("chat_fehler").abortSignal(s); }),
        K.anfrage(function (c, s) {
          return c.from("kontaktanfragen").select(KONTAKT_SPALTEN).order("erstellt_am", { ascending: false }).abortSignal(s);
        })
      ]).then(function (r) {
        if (meine !== nr) { return; }
        var k = pruefeKennzahlen(r[0]), f = pruefeFehler(r[1]);
        if (!k || !f || !Array.isArray(r[2])) { throw K.fehler("antwort"); }
        zeigeKennzahlen(k);
        zeigeFehlerarten(f);
        zeigeKontakte(r[2]);
        $("chat-daten").hidden = false;
        $("chat-meldung").textContent = manuell ? "Daten aktualisiert." : "";
      }).catch(function (err) {
        if (meine !== nr || (err && err.code === "verworfen")) { return; }
        var code = err && err.code, status = err && err.status;
        if (code === "42501" || status === 401 || status === 403) {
          K.sperre();
          K.zeigeStatus("Diese Seite ist nur für Admins sichtbar. " + K.fehlertext(err), true);
          return;
        }
        leereDaten();
        $("chat-meldung").textContent = "";
        var box = $("chat-fehler");
        box.textContent = (code === "antwort" ? "Die Antwort der Datenbank war unvollständig oder ungültig. " :
          "Die Daten konnten nicht geladen werden. ") + K.fehlertext(err) + " Mit „Aktualisieren“ kannst du es erneut versuchen.";
        box.hidden = false;
      }).finally(function () {
        if (meine !== nr) { return; }
        laedt = false;
        knopf.removeAttribute("aria-disabled");
      });
    }

    knopf.addEventListener("click", function () { lade(true); });
    K.schuetzeSeite({ admin: true, zeige: function () { lade(false); }, leeren: leeren });
  }
})();
