-- =====================================================================
-- WERKSTATT24 – KORREKTUR für public.rls_auto_enable()
-- STATUS: Teil A am 06.12.2026 vom Projektverantwortlichen ausgeführt.
--   Probe vorher und nachher: RLS automatisch aktiv = t.
--   Security Advisor danach: 0 Fehler, 0 Warnungen, 0 Hinweise.
--   Ergebnisse: tests/funktionstests.md, Abschnitt „Security Advisor“.
-- Ausführen nur durch den Projektverantwortlichen im SQL-Editor von
-- Supabase. Claude führt dieses Skript nicht aus.
--
-- Voraussetzung: rls-auto-enable-pruefen.sql wurde ausgeführt und zeigt
--   - Funktion public.rls_auto_enable(), Rückgabetyp event_trigger,
--   - Ausführrecht für PUBLIC bzw. anon/authenticated,
--   - einen aktiven Event-Trigger, der diese Funktion aufruft.
-- Liegt die Funktion in einem anderen Schema, Namen unten anpassen.
--
-- Was die Korrektur tut:
--   Sie nimmt nur das Ausführrecht (EXECUTE) für PUBLIC, anon und
--   authenticated zurück. Funktion und Event-Trigger bleiben unverändert
--   bestehen, nichts wird gelöscht, nichts ausgeschaltet.
--
-- Warum die automatische RLS-Aktivierung erhalten bleibt:
--   PostgreSQL prüft das EXECUTE-Recht nicht, wenn ein Event-Trigger
--   seine Funktion aufruft. Die Funktion läuft weiter bei jeder neuen
--   Tabelle, mit den Rechten ihres Eigentümers (SECURITY DEFINER).
--   Das EXECUTE-Recht wäre nur für einen direkten Aufruf nötig, und den
--   braucht niemand (eine event_trigger-Funktion lässt sich ohnehin nicht
--   direkt aufrufen).
--
-- Das Skript ist wiederholbar: Ein zweites REVOKE ändert nichts mehr.
--
-- WICHTIG: Nicht die ganze Datei auf einmal ausführen. Block B bricht
-- absichtlich ab, und der SQL-Editor würde dann auch A zurücknehmen.
-- Reihenfolge: B markieren und ausführen (Probe vorher), dann nur A,
-- dann B erneut (Probe nachher), dann C.
-- =====================================================================


-- A) Korrektur (eine Anweisung)
revoke execute on function public.rls_auto_enable() from public, anon, authenticated;


-- =====================================================================
-- B) Funktionsprobe: Wird RLS bei einer neuen Tabelle noch automatisch
--    eingeschaltet? Am besten VOR und NACH der Korrektur einzeln
--    ausführen (Block markieren, Strg+Enter).
--
--    Der Block legt eine Testtabelle an, liest ihren RLS-Status und
--    bricht dann ABSICHTLICH mit einer Meldung ab. Durch den Abbruch wird
--    alles zurückgenommen: Die Testtabelle bleibt nicht bestehen.
--    Die rote „Fehlermeldung“ ist hier das Ergebnis:
--      „... RLS automatisch aktiv = true“  -> alles in Ordnung
--      „... RLS automatisch aktiv = false“ -> nicht in Ordnung, melden
-- =====================================================================
do $$
declare
  rls_an boolean;
begin
  create table public.w24_rls_auto_probe (id int);
  select c.relrowsecurity into rls_an
  from pg_class c
  where c.oid = 'public.w24_rls_auto_probe'::regclass;
  raise exception 'Probe beendet, alles zurückgenommen. RLS automatisch aktiv = %', rls_an;
end
$$;


-- C) Danach: rls-auto-enable-pruefen.sql, Abfragen 2 und 3, erneut ausführen.
--    Erwartet: anon und authenticated -> darf_ausfuehren = false,
--    kein Eintrag mehr für PUBLIC. Event-Trigger (Abfrage 4) weiter aktiv.
--    Anschließend im Dashboard den Security Advisor neu laufen lassen.
