/* ===== Rollenprüfung für die Statistik (nur lokale Vollversion) =====
   Wird nur auf Startseite, Produktseiten und Warenkorb der lokalen Fassung geladen, nach
   konto-basis.js und statistik.js. Beide Skript-Tags tragen data-nur-lokal und werden beim
   Bau der öffentlichen Fassung entfernt.

   Ablauf: W24Konto.bestaetigterNutzer() prüft die Anmeldung dieses Tabs beim Server.
   - kein Nutzer                 -> Rolle "besucher" (statistik.js sendet als anon)
   - Nutzer, kein Admin          -> Rolle "kunde" (Senden über den angemeldeten Client)
   - Nutzer ist Admin            -> Rolle "aus" (nichts wird erfasst)
   - Fehler oder Zeitlimit       -> Rolle "aus"
   Die Datenbank lehnt Admins zusätzlich selbst ab (RLS).

   Gespeichert wird von der Anmeldung nichts in der Statistik. Das Token schickt supabase-js
   nur im HTTP-Header mit, für die Prüfung der Zugriffsregeln.

   Abmeldung oder Benutzerwechsel: Rolle sofort "offen" (Warteschlange verworfen),
   neue Prüfung per setTimeout. Im onAuthStateChange-Callback stehen keine asynchronen
   Supabase-Aufrufe (Gefahr einer Blockade in supabase-js). */
(function () {
  "use strict";

  var S = window.W24Statistik;
  var K = window.W24Konto;
  if (!S) { return; }
  if (!K) { S.setzeRolle("aus"); return; }

  var client;
  try { client = K.holeClient(); } catch (e) { S.setzeRolle("aus"); return; }

  var pruefNr = 0;
  var bekannteId;            // undefined = noch nicht geprüft, null = Besucher, sonst Benutzer-ID
  var geplant = false;

  // Sendefunktion für Kunden: nur die Ereigniszeile, die Anmeldung steckt im Header
  function sender(zeile, signal) {
    return client.from("statistik_ereignisse").insert(zeile).abortSignal(signal);
  }

  function pruefe() {
    geplant = false;
    var meine = ++pruefNr;
    bekannteId = undefined;
    S.setzeRolle("offen");
    K.bestaetigterNutzer().then(function (user) {
      if (meine !== pruefNr) { return null; }
      if (!user) {
        bekannteId = null;
        S.setzeRolle("besucher");
        return null;
      }
      return K.istAdmin(user).then(function (admin) {
        if (meine !== pruefNr) { return; }
        bekannteId = user.id;
        if (admin) { S.setzeRolle("aus"); } else { S.setzeRolle("kunde", sender); }
      });
    }).catch(function () {
      if (meine === pruefNr) { S.setzeRolle("aus"); }
    });
  }

  function planePruefung() {
    if (geplant) { return; }
    geplant = true;
    window.setTimeout(pruefe, 0);
  }

  // Wichtig: keine asynchronen Supabase-Aufrufe in diesem Callback
  client.auth.onAuthStateChange(function (ereignis, sitzung) {
    if (bekannteId === undefined) { return; }        // Prüfung läuft ohnehin
    var neueId = sitzung && sitzung.user ? sitzung.user.id : null;
    if (ereignis === "SIGNED_OUT" || neueId !== bekannteId) {
      S.setzeRolle("offen");
      planePruefung();
    }
  });

  // Rückkehr aus dem Browser-Zwischenspeicher: Anmeldung kann sich geändert haben
  window.addEventListener("pageshow", function (e) {
    if (e.persisted) { planePruefung(); }
  });

  pruefe();
})();
