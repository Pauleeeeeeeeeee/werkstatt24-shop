-- =====================================================================
-- WERKSTATT24 – Automatische Löschung alter Kontaktanfragen und
-- Chat-Protokollzeilen (pg_cron)
-- Quelle: datenmodell.md ("Chat-Assistent in Supabase", Aufbewahrung
-- 30 Tage, stündliche Löschung).
--
-- Was macht dieses Skript?
--   Es legt den Cron-Job "chat-aufraeumen" an. Er läuft jede Stunde
--   (Minute 47, Zeitzone UTC; versetzt zur Statistik in Minute 17) und
--     1. ruft privat.chat_aufraeumen() auf. Das löscht Kontaktanfragen und
--        Chat-Protokollzeilen, die älter als 30 Tage sind;
--     2. löscht die eigenen Laufprotokolle dieses Jobs, die älter als
--        7 Tage sind (pg_cron räumt sie nicht selbst auf).
--
-- Voraussetzungen (prüfst du selbst, vorher):
--   1. chat.sql wurde ausgeführt.
--   2. Die Erweiterung pg_cron ist eingeschaltet (bei uns seit der
--      Statistik der Fall, Dashboard → Integrations → Cron).
--      Fehlt pg_cron, bricht dieses Skript mit einem Hinweis ab und
--      ändert nichts.
--
-- Grenzen (ehrlich formuliert):
--   * Ein pausiertes Projekt (kostenloser Tarif: nach etwa einer Woche
--     ohne Nutzung) führt keine Cron-Jobs aus. Dann wird erst beim ersten
--     Lauf nach dem Fortsetzen gelöscht. Deshalb nie "garantiert nach 30
--     Tagen gelöscht" versprechen, sondern "in der Regel nach 30 Tagen,
--     bei pausiertem Dienst später".
--   * Im laufenden Betrieb sind Zeilen spätestens etwa 30 Tage und
--     1 Stunde (plus Laufzeit) nach dem Eintrag entfernt.
--   * Gelöschte Zeilen können noch eine Zeit lang in Datenbank-Backups
--     von Supabase enthalten sein.
--
-- Rechte:
--   * Der Job läuft als der Nutzer, der ihn anlegt (postgres im
--     SQL-Editor). Die Funktion privat.chat_aufraeumen() hat kein
--     Ausführrecht für anon, authenticated oder service_role.
--   * Das Skript prüft, dass anon und authenticated keinen Zugriff auf
--     das Schema "cron" haben. Es vergibt selbst keine Rechte.
--
-- Mehrfach ausführbar: cron.schedule mit demselben Namen ersetzt den
-- vorhandenen Job, statt einen zweiten anzulegen. Am Ende prüft das
-- Skript, dass es genau einen Job mit diesem Namen gibt.
-- Der Job "statistik-aufraeumen" bleibt unberührt.
--
-- Job wieder entfernen (nur bei Bedarf, von Hand):
--   select cron.unschedule('chat-aufraeumen');
--
-- Erfolgsmeldung: Sie erscheint nur, wenn alle Prüfungen durchgelaufen
-- sind und das COMMIT geklappt hat. Sonst lautet die letzte Zeile
-- "NICHT eingerichtet".
--
-- Ausführen: nur von Hand im SQL-Editor von Supabase, nach Freigabe.
-- =====================================================================

-- Merker für die Erfolgsmeldung (siehe chat.sql): erst "nein".
select set_config('werkstatt24.chat_loeschjob_ok', 'nein', false);

begin;

-- ---------------------------------------------------------------------
-- 1. Voraussetzungen prüfen
-- ---------------------------------------------------------------------
do $$
begin
  if not exists (select 1 from pg_extension where extname = 'pg_cron') then
    raise exception 'ABBRUCH: Die Erweiterung pg_cron ist nicht eingeschaltet (Dashboard → Integrations → Cron). Es wurde nichts geändert.';
  end if;
  if to_regprocedure('privat.chat_aufraeumen()') is null then
    raise exception 'ABBRUCH: privat.chat_aufraeumen() fehlt. Bitte zuerst chat.sql ausführen.';
  end if;
  -- Die API-Rollen dürfen den Cron-Zeitplan weder sehen noch ändern.
  if has_schema_privilege('anon', 'cron', 'USAGE')
     or has_schema_privilege('authenticated', 'cron', 'USAGE') then
    raise exception 'ABBRUCH: anon oder authenticated hat Zugriff auf das Schema cron. Bitte zuerst klären.';
  end if;
  -- Die Löschfunktion darf über die API niemand ausführen.
  if has_function_privilege('anon', 'privat.chat_aufraeumen()', 'EXECUTE')
     or has_function_privilege('authenticated', 'privat.chat_aufraeumen()', 'EXECUTE')
     or has_function_privilege('service_role', 'privat.chat_aufraeumen()', 'EXECUTE') then
    raise exception 'ABBRUCH: privat.chat_aufraeumen() ist für eine API-Rolle ausführbar.';
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 2. Job anlegen bzw. ersetzen
--    Der Befehl löscht nur Laufprotokolle DIESES Jobs, keine fremden.
-- ---------------------------------------------------------------------
select cron.schedule(
  'chat-aufraeumen',
  '47 * * * *',
  $job$
    select * from privat.chat_aufraeumen();
    delete from cron.job_run_details
     where jobid in (select jobid from cron.job where jobname = 'chat-aufraeumen')
       and end_time < now() - interval '7 days';
  $job$
);

-- ---------------------------------------------------------------------
-- 3. Prüfen: genau ein Job, richtiger Zeitplan, aktiv
-- ---------------------------------------------------------------------
do $$
begin
  if (select count(*) from cron.job where jobname = 'chat-aufraeumen') <> 1 then
    raise exception 'ABBRUCH: Es gibt nicht genau einen Job "chat-aufraeumen".';
  end if;
  if not exists (select 1 from cron.job
                  where jobname = 'chat-aufraeumen'
                    and schedule = '47 * * * *'
                    and active
                    and command like '%privat.chat_aufraeumen()%') then
    raise exception 'ABBRUCH: Der Job "chat-aufraeumen" ist nicht wie erwartet eingerichtet.';
  end if;
  raise notice 'OK: Cron-Job chat-aufraeumen eingerichtet.';
end $$;

-- Letzter Befehl in der Transaktion: Merker auf "ja". Nach einem Fehler
-- wird er nicht ausgeführt, und das COMMIT nimmt alles zurück.
select set_config('werkstatt24.chat_loeschjob_ok', 'ja', false);

commit;

-- Ergebnis mit Kontrollanzeige (keine Änderung). Die Jobdaten erscheinen
-- nur bei Erfolg, damit ein älterer Job nicht wie ein Erfolg aussieht.
select case when current_setting('werkstatt24.chat_loeschjob_ok', true) = 'ja'
            then 'Cron-Job chat-aufraeumen eingerichtet und geprüft.'
            else 'FEHLER: Der Cron-Job wurde NICHT eingerichtet oder geändert. Bitte die Fehlermeldung weiter oben lesen.'
       end as ergebnis,
       j.jobid, j.jobname, j.schedule, j.active, j.username
  from (select 1) as x
  left join cron.job j
    on j.jobname = 'chat-aufraeumen'
   and current_setting('werkstatt24.chat_loeschjob_ok', true) = 'ja';

-- Später zur Kontrolle der Läufe (nur lesend, von Hand ausführen):
--   select status, start_time, end_time, return_message
--     from cron.job_run_details
--    where jobid in (select jobid from cron.job where jobname = 'chat-aufraeumen')
--    order by start_time desc limit 10;
