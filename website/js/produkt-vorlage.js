/* ===== Vorlagenseite produkt.html?slug=<slug> (CMS) =====
   Läuft vor produktdaten.js und statistik.js (Skriptreihenfolge mit defer).
   - Liest die Produktkennung (slug) aus der Adresse und prüft ihre Form.
   - Gültig: setzt data-produkt an .produkt-seite und data-produkt-id am Warenkorb-Knopf.
     Danach lädt produktdaten.js das Produkt (nur veröffentlichte), statistik.js meldet
     den Seitenpfad /produkte/<slug>.html.
   - Startprodukt mit eigener Seite: Weiterleitung dorthin (jedes Produkt hat genau eine Seite).
   - Ungültig oder fehlend: Hinweis "Dieses Produkt ist zurzeit nicht erhältlich."
   Ausgabe nur mit textContent, keine Anfrage an die Datenbank. */
(function () {
  "use strict";

  var SLUG_MUSTER = /^[a-z0-9]+(-[a-z0-9]+)*$/;
  // Wie FESTE_SEITEN in admin.js
  var FESTE_SEITEN = ["akkuschrauber-w24-compact-18v", "werkzeugkoffer-w24-basic-45-teilig",
                      "schrauben-duebel-set-universal-w24-150-teilig"];

  var seite = document.querySelector(".produkt-seite");
  if (!seite) { return; }

  var slug = null;
  try { slug = new URLSearchParams(window.location.search).get("slug"); } catch (e) { slug = null; }

  if (slug && FESTE_SEITEN.indexOf(slug) >= 0) {
    // Kein data-produkt: produktdaten.js und statistik.js bleiben auf dieser Seite untätig
    window.location.replace("produkte/" + slug + ".html");
    return;
  }

  if (typeof slug === "string" && slug.length <= 80 && SLUG_MUSTER.test(slug)) {
    seite.setAttribute("data-produkt", slug);
    var knopf = seite.querySelector("[data-produkt-id]");
    if (knopf) { knopf.setAttribute("data-produkt-id", slug); }
    return;
  }

  // Ungültig: Hinweis zeigen, Produktangaben ausblenden
  var nicht = document.getElementById("nicht-erhaeltlich");
  if (nicht) { nicht.hidden = false; }
  var teile = seite.querySelectorAll("[data-nur-verfuegbar]");
  for (var i = 0; i < teile.length; i++) { teile[i].hidden = true; }
})();
