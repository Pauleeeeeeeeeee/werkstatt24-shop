/* ===== Kundenseiten: Anmelden, Registrieren, Mein Konto =====
   Nutzt W24Konto aus konto-basis.js. Eine Datei für drei Seiten: Welche Seite gemeint ist,
   erkennt das Skript am vorhandenen Formular bzw. Bereich.
   Alles, was ein Kunde lesen oder ändern darf, begrenzen GRANT und RLS in Supabase.
   Passwörter werden nur an Supabase Auth übergeben und nie gespeichert oder ausgegeben. */
(function () {
  "use strict";
  var K = window.W24Konto;
  if (!K) { return; }
  function $(id) { return document.getElementById(id); }

  K.setzeAnmeldeLinks();

  if ($("anmelde-formular")) { anmeldeSeite(); }
  if ($("registrier-formular")) { registrierSeite(); }
  if ($("konto-bereich")) { kontoSeite(); }

  // ---------------------------------------------------------------- Anmelden

  function anmeldeSeite() {
    var form = $("anmelde-formular");
    var email = $("anmelden-email");
    var passwort = $("anmelden-passwort");

    if (new URLSearchParams(window.location.search).get("abgemeldet") === "1") {
      K.zeigeStatus("Du bist abgemeldet.");
    }
    try { K.holeClient(); } catch (e) {
      K.zeigeStatus(K.fehlertext(e), true);
      form.hidden = true;
      return;
    }

    // Schon angemeldet? (Sitzung beim Server geprüft)
    K.bestaetigterNutzer().then(function (user) {
      if (user) { $("bereits-angemeldet").hidden = false; }
    }).catch(function () { /* dann einfach das Formular zeigen */ });
    $("bereits-abmelden").addEventListener("click", function () { K.abmelden(); });

    form.addEventListener("submit", function (e) {
      e.preventDefault();
      if (K.istBeschaeftigt(form)) { return; }
      var fehler = [];
      var mail = email.value.trim();
      if (!mail) { fehler.push({ feld: email, text: "Die E-Mail-Adresse fehlt." }); }
      else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(mail)) { fehler.push({ feld: email, text: "Die E-Mail-Adresse ist nicht gültig." }); }
      if (!passwort.value) { fehler.push({ feld: passwort, text: "Das Passwort fehlt." }); }
      if (fehler.length) { K.zeigeFehler(form, fehler); return; }

      K.leereFehler(form);
      K.beschaeftigt(form, true);
      K.meldung(form, "Anmeldung läuft …");
      var pw = passwort.value;
      K.anfrage(function (c) {
        return c.auth.signInWithPassword({ email: mail, password: pw });
      }).then(function (d) {
        if (!d || !d.session) { throw K.fehler("antwort"); }
        passwort.value = "";
        K.meldung(form, "Angemeldet. Du wirst weitergeleitet …");
        window.location.replace(K.zielAusUrl() || "konto.html");
      }).catch(function (err) {
        passwort.value = "";
        K.meldung(form, "");
        K.zeigeFehler(form, [{ feld: null, text: K.fehlertext(err) }]);
      }).finally(function () {
        pw = "";
        K.beschaeftigt(form, false);
      });
    });
  }

  // ---------------------------------------------------------------- Registrieren

  function registrierSeite() {
    var form = $("registrier-formular");
    var f = {
      vorname: $("reg-vorname"), nachname: $("reg-nachname"), email: $("reg-email"),
      passwort: $("reg-passwort"), passwort2: $("reg-passwort2")
    };

    try { K.holeClient(); } catch (e) {
      K.zeigeStatus(K.fehlertext(e), true);
      form.hidden = true;
      return;
    }

    K.bestaetigterNutzer().then(function (user) {
      if (user) { form.hidden = true; $("registrierung-angemeldet").hidden = false; }
    }).catch(function () { /* Formular bleibt */ });

    // Ist die Registrierung offen? Öffentliche Einstellung von Supabase Auth (nur lesen).
    var k = K.konfiguration();
    K.anfrage(function (c, signal) {
      return fetch(k.url + "/auth/v1/settings", { headers: { apikey: k.publishableKey }, signal: signal })
        .then(function (r) {
          if (!r.ok) { return { error: { status: r.status } }; }
          return r.json().then(function (j) { return { data: j }; });
        });
    }).then(function (einstellungen) {
      if (einstellungen && einstellungen.disable_signup === true) {
        form.hidden = true;
        $("registrierung-geschlossen").hidden = false;
      }
    }).catch(function () { /* unbekannt: Formular bleibt, Supabase meldet es beim Absenden */ });

    form.addEventListener("submit", function (e) {
      e.preventDefault();
      if (K.istBeschaeftigt(form)) { return; }
      var fehler = [];
      var vorname = K.pruefeName(f.vorname, "Der Vorname", fehler);
      var nachname = K.pruefeName(f.nachname, "Der Nachname", fehler);
      var mail = f.email.value.trim().toLowerCase();
      if (!mail) { fehler.push({ feld: f.email, text: "Die E-Mail-Adresse fehlt." }); }
      else if (!/^[^\s@]+@example\.com$/.test(mail)) {
        fehler.push({ feld: f.email, text: "Bitte nur eine erfundene Adresse, die auf @example.com endet." });
      }
      if (f.passwort.value.length < 8) { fehler.push({ feld: f.passwort, text: "Das Passwort muss mindestens 8 Zeichen haben." }); }
      if (f.passwort2.value !== f.passwort.value) { fehler.push({ feld: f.passwort2, text: "Die beiden Passwörter stimmen nicht überein." }); }
      if (fehler.length) { K.zeigeFehler(form, fehler); return; }

      K.leereFehler(form);
      K.beschaeftigt(form, true);
      K.meldung(form, "Konto wird angelegt …");
      var pw = f.passwort.value;
      K.anfrage(function (c) {
        return c.auth.signUp({ email: mail, password: pw, options: { data: { vorname: vorname, nachname: nachname } } });
      }).then(function (d) {
        f.passwort.value = ""; f.passwort2.value = "";
        if (d && d.session) {
          K.meldung(form, "Konto angelegt. Du wirst zu deinem Konto weitergeleitet …");
          window.location.replace("konto.html");
        } else {
          K.meldung(form, "Das Konto wurde angelegt, aber nicht direkt angemeldet. Bitte melde dich an.");
        }
      }).catch(function (err) {
        f.passwort.value = ""; f.passwort2.value = "";
        K.meldung(form, "");
        K.zeigeFehler(form, [{ feld: null, text: K.fehlertext(err) }]);
      }).finally(function () {
        pw = "";
        K.beschaeftigt(form, false);
      });
    });
  }

  // ---------------------------------------------------------------- Mein Konto

  function kontoSeite() {
    var zustand = { user: null, profil: null, adresse: null };
    var profilForm = $("profil-formular");
    var adresseForm = $("adresse-formular");
    var pf = { vorname: $("profil-vorname"), nachname: $("profil-nachname") };
    var af = {
      empfaenger: $("adresse-empfaenger"), strasse: $("adresse-strasse"), hausnummer: $("adresse-hausnummer"),
      plz: $("adresse-plz"), ort: $("adresse-ort")
    };
    var ADRESS_SPALTEN = "id, empfaenger, strasse, hausnummer, plz, ort, land";
    var PROFIL_SPALTEN = "id, vorname, nachname, geaendert_am";

    function leeren() {
      zustand = { user: null, profil: null, adresse: null };
      $("admin-link-box").hidden = true;
      $("profil-fehlt").hidden = true;
      $("adresse-gesperrt").hidden = true;
      $("keine-bestellungen").hidden = true;
      adresseForm.hidden = false;
    }

    function zeigeProfil() {
      var p = zustand.profil;
      $("profil-fehlt").hidden = !!p;
      $("profil-knopf").textContent = p ? "Profil speichern" : "Profil anlegen";
      $("adresse-gesperrt").hidden = !!p;
      adresseForm.hidden = !p;
      if (p) { pf.vorname.value = p.vorname; pf.nachname.value = p.nachname; }
    }

    function zeigeAdresse() {
      var a = zustand.adresse;
      $("adresse-knopf").textContent = a ? "Adresse speichern" : "Adresse anlegen";
      if (a) {
        af.empfaenger.value = a.empfaenger; af.strasse.value = a.strasse; af.hausnummer.value = a.hausnummer;
        af.plz.value = a.plz; af.ort.value = a.ort;
      } else if (zustand.profil && !af.empfaenger.value) {
        af.empfaenger.value = zustand.profil.vorname + " " + zustand.profil.nachname;
      }
    }

    function zeigeBestellungen(liste) {
      var ziel = $("bestellungen");
      ziel.replaceChildren();
      var gueltig = liste.filter(K.pruefeBestellung);
      gueltig.forEach(function (b) { ziel.appendChild(K.bestellKarte(b)); });
      $("keine-bestellungen").hidden = gueltig.length > 0;
      if (gueltig.length < liste.length) {
        ziel.appendChild(K.neu("p", "Eine oder mehrere Bestellungen konnten nicht angezeigt werden.", "korb-hinweis"));
      }
    }

    function zeige(user, admin) {
      Promise.all([
        K.anfrage(function (c, s) { return c.from("kundenprofile").select(PROFIL_SPALTEN).eq("id", user.id).abortSignal(s); }),
        K.anfrage(function (c, s) { return c.from("rechnungsadressen").select(ADRESS_SPALTEN).eq("kunde_id", user.id).abortSignal(s); }),
        K.anfrage(function (c, s) {
          return c.from("bestellungen").select(K.BESTELL_SPALTEN).eq("kunde_id", user.id)
            .order("bestellt_am", { ascending: false }).abortSignal(s);
        })
      ]).then(function (r) {
        if (!Array.isArray(r[0]) || !Array.isArray(r[1]) || !Array.isArray(r[2])) { throw K.fehler("antwort"); }
        zustand.user = user;
        zustand.profil = r[0][0] || null;
        zustand.adresse = r[1][0] || null;
        $("konto-email").textContent = user.email || "";
        $("admin-link-box").hidden = !admin;
        // Profil fehlt: Namen aus der Registrierung als Vorschlag (nur Vorbelegung, keine Rechte daraus)
        if (!zustand.profil && user.user_metadata) {
          if (typeof user.user_metadata.vorname === "string") { pf.vorname.value = user.user_metadata.vorname.trim(); }
          if (typeof user.user_metadata.nachname === "string") { pf.nachname.value = user.user_metadata.nachname.trim(); }
        }
        zeigeProfil();
        zeigeAdresse();
        zeigeBestellungen(r[2]);
        $("konto-bereich").hidden = false;
      }).catch(function (e) {
        if (e && e.code === "verworfen") { return; }
        K.sperre();
        K.zeigeStatus("Deine Kontodaten konnten nicht geladen werden. " + K.fehlertext(e), true);
      });
    }

    profilForm.addEventListener("submit", function (e) {
      e.preventDefault();
      if (K.istBeschaeftigt(profilForm) || !zustand.user) { return; }
      var fehler = [];
      var werte = {
        vorname: K.pruefeName(pf.vorname, "Der Vorname", fehler),
        nachname: K.pruefeName(pf.nachname, "Der Nachname", fehler)
      };
      if (fehler.length) { K.zeigeFehler(profilForm, fehler); return; }
      K.leereFehler(profilForm);
      K.beschaeftigt(profilForm, true);
      K.meldung(profilForm, "Wird gespeichert …");
      var uid = zustand.user.id;
      var p = zustand.profil;
      K.anfrage(function (c, s) {
        if (p) {
          return c.from("kundenprofile").update(werte).eq("id", uid).eq("geaendert_am", p.geaendert_am)
            .select(PROFIL_SPALTEN).abortSignal(s);
        }
        return c.from("kundenprofile").insert({ id: uid, vorname: werte.vorname, nachname: werte.nachname })
          .select(PROFIL_SPALTEN).abortSignal(s);
      }).then(function (zeilen) {
        if (!Array.isArray(zeilen) || zeilen.length !== 1) { throw K.fehler("keine_zeile"); }
        var neuAngelegt = !p;
        zustand.profil = zeilen[0];
        zeigeProfil();
        zeigeAdresse();
        K.meldung(profilForm, neuAngelegt ? "Dein Profil ist angelegt. Jetzt kannst du auch eine Rechnungsadresse speichern."
                                          : "Deine Profildaten sind gespeichert.");
      }).catch(function (err) {
        if (err && err.code === "verworfen") { return; }
        K.meldung(profilForm, "");
        K.zeigeFehler(profilForm, [{ feld: null, text: K.fehlertext(err) }]);
      }).finally(function () { K.beschaeftigt(profilForm, false); });
    });

    adresseForm.addEventListener("submit", function (e) {
      e.preventDefault();
      if (K.istBeschaeftigt(adresseForm) || !zustand.user || !zustand.profil) { return; }
      var fehler = [];
      var adr = K.leseAdresse(af, fehler);
      if (fehler.length) { K.zeigeFehler(adresseForm, fehler); return; }
      K.leereFehler(adresseForm);
      K.beschaeftigt(adresseForm, true);
      K.meldung(adresseForm, "Wird gespeichert …");
      var uid = zustand.user.id;
      var vorhanden = !!zustand.adresse;
      K.anfrage(function (c, s) {
        if (vorhanden) {
          return c.from("rechnungsadressen").update(adr).eq("kunde_id", uid).select(ADRESS_SPALTEN).abortSignal(s);
        }
        var neueAdresse = Object.assign({ kunde_id: uid }, adr);
        return c.from("rechnungsadressen").insert(neueAdresse).select(ADRESS_SPALTEN).abortSignal(s);
      }).then(function (zeilen) {
        if (!Array.isArray(zeilen) || zeilen.length !== 1) { throw K.fehler("keine_zeile"); }
        zustand.adresse = zeilen[0];
        zeigeAdresse();
        K.meldung(adresseForm, vorhanden ? "Deine Rechnungsadresse ist gespeichert." : "Deine Rechnungsadresse ist angelegt.");
      }).catch(function (err) {
        if (err && err.code === "verworfen") { return; }
        K.meldung(adresseForm, "");
        K.zeigeFehler(adresseForm, [{ feld: null, text: K.fehlertext(err) }]);
      }).finally(function () { K.beschaeftigt(adresseForm, false); });
    });

    K.schuetzeSeite({ admin: false, zeige: zeige, leeren: leeren });
  }
})();
