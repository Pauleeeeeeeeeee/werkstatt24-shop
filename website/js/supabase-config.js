/* Verbindung zur eigenen Supabase-Instanz (nur Lesen der Produktdaten).
   Beide Werte sind ÖFFENTLICH und dürfen in der Website stehen:
   - url: die Project URL, Form https://<projekt-ref>.supabase.co
   - publishableKey: der Publishable Key, er beginnt mit "sb_publishable_"
   Sicher ist das nur, weil in der Datenbank GRANTs und Zugriffsregeln (RLS) greifen.

   NIE hier eintragen (und nirgends im Projekt): Secret Key ("sb_secret_…") bzw. service_role,
   Datenbankpasswort oder die Datenbank-Verbindungs-URL ("postgresql://…").

   Wird die Project URL geändert, muss auch die Content-Security-Policy (connect-src)
   im <head> aller Seiten angepasst werden. */
window.WERKSTATT24_SUPABASE = {
  url: "https://maqneymolmynclbamlbn.supabase.co",
  publishableKey: "sb_publishable_9t4LsJ5Cq_WV4mrmJXYzdg_vc2HIb8d"
};
