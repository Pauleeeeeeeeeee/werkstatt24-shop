/* ===== Admin-Bereich: Produkte, Produkt bearbeiten, Kunden, Bestellungen =====
   Zugang nur nach geprüfter Anmeldung UND Eintrag in der Tabelle admins (W24Konto.schuetzeSeite).
   Die eigentliche Sperre sind GRANT und RLS: Ein Kunde, der diese Seite irgendwie öffnet,
   bekommt von der Datenbank keine fremden Daten und kann nichts ändern.

   Bewusst NICHT in der Oberfläche (obwohl die Datenbank es berechtigten Admins erlauben würde):
   - neue Produkte anlegen (dafür braucht es auch Karte, Detailseite und Bild im HTML),
   - den Status von Bestellungen ändern (kommt mit der Bestellfunktion).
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
  else if ($("kunden-liste")) { K.schuetzeSeite({ admin: true, zeige: kundenListe }); }
  else if ($("bestell-liste")) { K.schuetzeSeite({ admin: true, zeige: bestellListe }); }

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
    if (fehler.length) { K.zeigeFehler(form, fehler); return; }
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

    var aktivTd = neu("td"); aktivTd.dataset.label = "Aktiv";
    var aktivLabel = neu("label", null, "kontrollfeld");
    var aktiv = document.createElement("input");
    aktiv.type = "checkbox"; aktiv.id = idBasis + "-aktiv";
    aktivLabel.append(aktiv, document.createTextNode(" im Shop"), neu("span", " (" + p.name + ")", "nur-leser"));
    aktivTd.appendChild(aktivLabel);

    var aktionTd = neu("td", null, "aktionen");
    var knopf = neu("button", "Speichern", "button");
    knopf.type = "button";
    knopf.setAttribute("aria-label", "Änderungen an " + p.name + " speichern");
    var bearbeiten = neu("a", "Bearbeiten", "button-zweit");
    bearbeiten.href = "admin-produkt.html?slug=" + encodeURIComponent(p.slug);
    bearbeiten.setAttribute("aria-label", "Texte und Listen von " + p.name + " bearbeiten");
    aktionTd.append(knopf, bearbeiten);
    tr.append(preisTd, bestandTd, aktivTd, aktionTd);

    var stand = p;
    function zeigeStand() {
      name.textContent = stand.name;
      info.textContent = stand.slug + (stand.ist_aktiv ? "" : " · inaktiv (nicht im Shop)");
      preis.value = K.centZuEingabe(stand.preis_cent);
      bestand.value = String(stand.lagerbestand);
      aktiv.checked = stand.ist_aktiv;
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
      var werte = { preis_cent: cent, lagerbestand: parseInt(b, 10), ist_aktiv: aktiv.checked };
      if (werte.preis_cent === stand.preis_cent && werte.lagerbestand === stand.lagerbestand && werte.ist_aktiv === stand.ist_aktiv) {
        meldung.textContent = stand.name + ": Keine Änderung.";
        return;
      }
      if (stand.ist_aktiv && !werte.ist_aktiv &&
          !window.confirm(stand.name + " wird deaktiviert. Es verschwindet aus dem Shop und aus den Warenkörben. Fortfahren?")) {
        aktiv.checked = stand.ist_aktiv;
        meldung.textContent = stand.name + ": Deaktivieren abgebrochen, nichts gespeichert.";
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
          stand.lagerbestand + ", " + (stand.ist_aktiv ? "aktiv" : "inaktiv") + ").";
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

  // ================================================================ Produkt bearbeiten

  var ARTEN = [
    { art: "lieferumfang", titel: "Das ist dabei" },
    { art: "einsatz", titel: "Dafür eignet es sich" },
    { art: "hinweis", titel: "Gut zu wissen" }
  ];
  var PRODUKT_VOLL = "id, slug, name, kurzbeschreibung, beschreibung, lieferumfang_anmerkung, ist_aktiv, geaendert_am, " +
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

    function zeigeKopf() {
      $("produkt-slug").textContent = produkt.slug;
      $("produkt-aktiv").textContent = produkt.ist_aktiv ? "aktiv (im Shop sichtbar)" : "inaktiv (nicht im Shop)";
      $("shop-link").href = "produkte/" + produkt.slug + ".html";
      document.title = "Admin: " + produkt.name + " – WERKSTATT24";
    }

    function zeige() {
      K.anfrage(function (c, s) {
        return c.from("produkte").select(PRODUKT_VOLL).eq("slug", slug).abortSignal(s);
      }).then(function (zeilen) {
        if (!Array.isArray(zeilen)) { throw K.fehler("antwort"); }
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
        baueInfos();
        baueDaten();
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
})();
