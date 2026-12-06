-- =====================================================================
-- WERKSTATT24 – Prüfung der Funktion public.rls_auto_enable()
-- REIN LESEND: nur SELECT auf Systemkataloge. Es wird nichts geändert.
--
-- Anlass: Security Advisor meldet zwei Warnungen
--   „Public Can Execute SECURITY DEFINER Function“ und
--   „Signed-In Users Can Execute SECURITY DEFINER Function“
-- für public.rls_auto_enable(). Die Funktion stammt nicht aus schema.sql,
-- sondern von Supabase selbst (Option „RLS für neue Tabellen automatisch
-- aktivieren“). Ein Event-Trigger ruft sie bei neuen Tabellen auf.
--
-- So ausführen (SQL-Editor in Supabase):
--   Der SQL-Editor zeigt nur das Ergebnis der LETZTEN Abfrage.
--   Deshalb jede Abfrage einzeln markieren und mit „Run“ (Strg+Enter)
--   ausführen: erst 1, dann 2, 3, 4, 5.
-- =====================================================================


-- 1) Die Funktion: Schema, Eigentümer, Rückgabetyp, SECURITY DEFINER,
--    feste Einstellungen (z. B. search_path), Sprache, Rechte (Rohform)
select
  n.nspname                     as schema,
  p.proname                     as funktion,
  pg_get_userbyid(p.proowner)   as eigentuemer,
  p.prorettype::regtype         as rueckgabetyp,      -- erwartet: event_trigger
  p.prosecdef                   as security_definer,  -- true = läuft mit den Rechten des Eigentümers
  p.proconfig                   as einstellungen,     -- z. B. {search_path=...}
  l.lanname                     as sprache,
  p.proacl                      as rechte_roh         -- leer (null) = Standardrechte, d. h. PUBLIC darf ausführen
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
join pg_language  l on l.oid = p.prolang
where p.proname = 'rls_auto_enable';


-- 2) Wer hat welches Recht an der Funktion? (aufgeschlüsselt)
--    Empfänger „PUBLIC“ bedeutet: jede Rolle, auch anon.
select
  n.nspname || '.' || p.proname as funktion,
  case a.grantee when 0 then 'PUBLIC (alle Rollen)'
                 else pg_get_userbyid(a.grantee) end as empfaenger,
  pg_get_userbyid(a.grantor)    as vergeben_von,
  a.privilege_type              as recht,
  a.is_grantable                as darf_weitergeben
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
cross join lateral aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) a
where p.proname = 'rls_auto_enable'
order by empfaenger;


-- 3) Wirksames Ausführrecht je Rolle (berücksichtigt auch PUBLIC und Rollenmitgliedschaften)
select
  v.rolname                                              as rolle,
  has_function_privilege(v.rolname, p.oid, 'EXECUTE')    as darf_ausfuehren
from pg_proc p
cross join (values ('anon'), ('authenticated'), ('service_role'), ('postgres')) as v(rolname)
join pg_roles r on r.rolname = v.rolname
where p.proname = 'rls_auto_enable'
order by v.rolname;


-- 4) Der zugehörige Event-Trigger: Name, Ereignis, Status, betroffene Befehle
select
  e.evtname                      as event_trigger,
  e.evtevent                     as ereignis,          -- z. B. ddl_command_end
  case e.evtenabled
    when 'O' then 'aktiv (O)'
    when 'A' then 'immer aktiv (A)'
    when 'R' then 'nur Replica (R)'
    when 'D' then 'AUSGESCHALTET (D)'
  end                            as status,
  e.evttags                      as befehle,           -- z. B. {CREATE TABLE, ...}; leer = alle
  pg_get_userbyid(e.evtowner)    as eigentuemer,
  n.nspname || '.' || p.proname  as funktion
from pg_event_trigger e
join pg_proc p      on p.oid = e.evtfoid
join pg_namespace n on n.oid = p.pronamespace
where p.proname = 'rls_auto_enable';


-- 5) Quelltext der Funktion (nur anzeigen)
select pg_get_functiondef(p.oid) as quelltext
from pg_proc p
where p.proname = 'rls_auto_enable';
