-- =====================================================================
-- WERKSTATT24 – Automatische Löschung alter Statistikereignisse (pg_cron)
-- Quelle: datenmodell.md ("Statistik in Supabase") und
-- implementierungsplan.md (Aufbewahrung 29 Tage, stündliche Löschung).
--
-- Was macht dieses Skript?
--   Es legt den Cron-Job "statistik-aufraeumen" an. Er läuft jede Stunde
--   (Minute 17, Zeitzone UTC) und
--     1. ruft privat.statistik_aufraeumen() auf. Das löscht Ereignisse,
--        die älter als 29 Tage sind;
--     2. löscht die eigenen Laufprotokolle dieses Jobs, die älter als
--        7 Tage sind (pg_cron räumt sie nicht selbst auf).
--
-- Voraussetzungen (prüfst du selbst, vorher):
--   1. statistik.sql wurde ausgeführt.
--   2. Die Erweiterung pg_cron ist eingeschaltet:
--      Dashboard → Integrations → Cron → einschalten.
--      Ob das im kostenlosen Tarif möglich ist, ist nicht ausdrücklich
--      dokumentiert. Fehlt pg_cron, bricht dieses Skript mit einem
--      Hinweis ab und ändert nichts. Dann stimmen wir das weitere
--      Vorgehen gesondert ab.
--
-- Grenzen (ehrlich formuliert):
--   * Ein pausiertes Projekt (kostenloser Tarif: nach etwa einer Woche
--     ohne Nutzung) führt keine Cron-Jobs aus. Dann wird erst beim ersten
--     Lauf nach dem Fortsetzen gelöscht. Deshalb nie "garantiert nach 30
--     Tagen gelöscht" versprechen, sondern "in der Regel nach 29 Tagen,
--     bei pausiertem Dienst später".
--   * Im laufenden Betrieb sind Ereignisse spätestens etwa 29 Tage und
--     1 Stunde (plus Laufzeit) nach dem Eintrag entfernt.
--   * Gelöschte Zeilen können noch eine Zeit lang in Datenbank-Backups
--     von Supabase enthalten sein.
--
-- Rechte:
--   * Der Job läuft als der Nutzer, der ihn anlegt (postgres im
--     SQL-Editor). Die Funktion privat.statistik_aufraeumen() hat kein
--     Ausführrecht für anon, authenticated oder service_role.
--   * Das Skript prüft, dass anon und authenticated keinen Zugriff auf
--     das Schema "cron" haben. Es vergibt selbst keine Rechte.
--
-- Mehrfach ausführbar: cron.schedule mit demselben Namen ersetzt den
-- vorhandenen Job, statt einen zweiten anzulegen. Am Ende prüft das
-- Skript, dass es genau einen Job mit diesem Namen gibt.
--
-- Job wieder entfernen (nur bei Bedarf, von Hand):
--   select cron.unschedule('statistik-aufraeumen');
--
-- Erfolgsmeldung: Sie erscheint nur, wenn alle Prüfungen durchgelaufen
-- sind und das COMMIT geklappt hat. Sonst lautet die letzte Zeile
-- "NICHT eingerichtet".
--
-- Ausführen: nur von Hand im SQL-Editor von Supabase, nach Freigabe.
-- =====================================================================

-- Merker für die Erfolgsmeldung (siehe statistik.sql): erst "nein".
select set_config('werkstatt24.statistik_loeschjob_ok', 'nein', false);

begin;

-- ---------------------------------------------------------------------
-- 1. Voraussetzungen prüfen
-- ---------------------------------------------------------------------
do $$
begin
  if not exists (select 1 from pg_extension where extname = 'pg_cron') then
    raise exception 'ABBRUCH: Die Erweiterung pg_cron ist nicht eingeschaltet (Dashboard → Integrations → Cron). Es wurde nichts geändert.';
  end if;
  if to_regprocedure('privat.statistik_aufraeumen()') is null then
    raise exception 'ABBRUCH: privat.statistik_aufraeumen() fehlt. Bitte zuerst statistik.sql ausführen.';
  end if;
  -- Die API-Rollen dürfen den Cron-Zeitplan weder sehen noch ändern.
  if has_schema_privilege('anon', 'cron', 'USAGE')
     or has_schema_privilege('authenticated', 'cron', 'USAGE') then
    raise exception 'ABBRUCH: anon oder authenticated hat Zugriff auf das Schema cron. Bitte zuerst klären.';
  end if;
  -- Die Löschfunktion darf über die API niemand ausführen.
  if has_function_privilege('anon', 'privat.statistik_aufraeumen()', 'EXECUTE')
     or has_function_privilege('authenticated', 'privat.statistik_aufraeumen()', 'EXECUTE')
     or has_function_privilege('service_role', 'privat.statistik_aufraeumen()', 'EXECUTE') then
    raise exception 'ABBRUCH: privat.statistik_aufraeumen() ist für eine API-Rolle ausführbar.';
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 2. Job anlegen bzw. ersetzen
--    Der Befehl löscht nur Laufprotokolle DIESES Jobs, keine fremden.
-- ---------------------------------------------------------------------
select cron.schedule(
  'statistik-aufraeumen',
  '17 * * * *',
  $job$
    select privat.statistik_aufraeumen();
    delete from cron.job_run_details
     where jobid in (select jobid from cron.job where jobname = 'statistik-aufraeumen')
       and end_time < now() - interval '7 days';
  $job$
);

-- ---------------------------------------------------------------------
-- 3. Prüfen: genau ein Job, richtiger Zeitplan, aktiv
-- ---------------------------------------------------------------------
do $$
begin
  if (select count(*) from cron.job where jobname = 'statistik-aufraeumen') <> 1 then
    raise exception 'ABBRUCH: Es gibt nicht genau einen Job "statistik-aufraeumen".';
  end if;
  if not exists (select 1 from cron.job
                  where jobname = 'statistik-aufraeumen'
                    and schedule = '17 * * * *'
                    and active
                    and command like '%privat.statistik_aufraeumen()%') then
    raise exception 'ABBRUCH: Der Job "statistik-aufraeumen" ist nicht wie erwartet eingerichtet.';
  end if;
  raise notice 'OK: Cron-Job statistik-aufraeumen eingerichtet.';
end $$;

-- Letzter Befehl in der Transaktion: Merker auf "ja". Nach einem Fehler
-- wird er nicht ausgeführt, und das COMMIT nimmt alles zurück.
select set_config('werkstatt24.statistik_loeschjob_ok', 'ja', false);

commit;

-- Ergebnis mit Kontrollanzeige (keine Änderung). Die Jobdaten erscheinen
-- nur bei Erfolg, damit ein älterer Job nicht wie ein Erfolg aussieht.
select case when current_setting('werkstatt24.statistik_loeschjob_ok', true) = 'ja'
            then 'Cron-Job statistik-aufraeumen eingerichtet und geprüft.'
            else 'FEHLER: Der Cron-Job wurde NICHT eingerichtet oder geändert. Bitte die Fehlermeldung weiter oben lesen.'
       end as ergebnis,
       j.jobid, j.jobname, j.schedule, j.active, j.username
  from (select 1) as x
  left join cron.job j
    on j.jobname = 'statistik-aufraeumen'
   and current_setting('werkstatt24.statistik_loeschjob_ok', true) = 'ja';

-- Später zur Kontrolle der Läufe (nur lesend, von Hand ausführen):
--   select status, start_time, end_time, return_message
--     from cron.job_run_details
--    where jobid in (select jobid from cron.job where jobname = 'statistik-aufraeumen')
--    order by start_time desc limit 10;
