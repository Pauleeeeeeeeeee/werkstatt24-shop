-- =====================================================================
-- WERKSTATT24 – Statistik-Testdaten gezielt entfernen
-- STATUS: BEREINIGUNG ABGESCHLOSSEN am 06.12.2026.
--   Vorschau ohne Abweichungen (49 Ereignisse, 8 Sitzungen), Löschung vom
--   Projektverantwortlichen freigegeben und selbst ausgeführt: Teil B
--   „Success“, Teil C: 0 | 0 | 0, „ok: Testdaten entfernt, Tabelle leer“.
--   Entfernt: alle 49 Ereignisse, davon 4 nicht eindeutig zugeordnet.
--   Protokoll: tests/funktionstests.md, „Abschluss von Aufgabe 5“.
--   LÖSCHSPERRE WIEDER GESETZT (v_erwartet = -1). Teil B bricht ab, bis
--   für neue, notierte Test-Sitzungen IDs, Sollwerte und Anzahl eingetragen
--   und freigegeben sind.
-- Ausführen nur durch den Projektverantwortlichen im SQL-Editor von
-- Supabase. Claude führt dieses Skript nicht aus.
--
-- Wozu: Browser- und API-Tests gegen die echte Datenbank erzeugen
-- Statistikereignisse. Ihre Statistik-Sitzungs-IDs stehen im Testprotokoll
-- (tests/funktionstests.md, Testlauf 19, Abschnitt 19.5). Dieses Skript
-- löscht GENAU die Ereignisse dieser Sitzungs-IDs, sonst nichts.
--
-- Zuordnung (Testlauf 19, 19.5): 45 Ereignisse sicher, 4 nicht eindeutig.
--   - Sicher: 0601, 1fd7f8d1, 17e53384, 5df11383 (darin auch die
--     4 Ereignisse aus M6, Ursache ungeklärt, zeitlich Testlauf 15),
--     9803a636 folge 1–7, 106e0944.
--   - Nicht eindeutig: c629cb1f (2), 9803a636 folge 8 (1, page_view
--     Startseite), cfd2a1b6 (1, page_view Startseite). Herkunft nicht
--     bestätigt. Statistik-Code ist bisher nicht veröffentlicht, die
--     Ereignisse stammen daher mit hoher Wahrscheinlichkeit aus den
--     eigenen Tests.
--
-- Begründete Ausnahme von der Regel „kein delete in Skripten“
-- (CLAUDE.md, „Statistik und Einwilligung“): nur für notierte
-- Test-Sitzungs-IDs, erst Vorschau, nie pauschal.
--
-- Sicherungen:
--   - Teil B prüft vor dem Löschen: genau 8 verschiedene Sitzungs-IDs,
--     je Sitzung genau die Anzahl aus der Vorschau und zusammen 49.
--   - Nach dem Löschen: genau 49 betroffene Zeilen, sonst Abbruch.
--   - Bei jeder Abweichung bricht der ganze Block ab (raise exception).
--   - Nach dem Löschen bricht ein erneuter Lauf von Teil B ab (0 statt 49).
--   - Teil B läuft als eine Transaktion: Bei einem Abbruch wird nichts
--     gelöscht.
--   - Kein truncate, kein delete ohne where, keine anderen Tabellen.
--   - Teil B löscht ganze Sitzungen (auch 9803a636 mit folge 8).
--
-- Ablauf:
--   1. Nur Teil A markieren und ausführen (Vorschau, ändert nichts).
--   2. Vorschau prüfen: In der Spalte „pruefung“ muss überall „ok“ stehen
--      (SUMME 49, davon sicher 45, davon nicht eindeutig 4, ANDERE 0,
--      TABELLE 49). Passen Typen und Zeitraum?
--   3. Nur nach ausdrücklicher Freigabe: v_ids, v_soll und v_erwartet für
--      die freigegebenen Sitzungen eintragen, nur Teil B markieren bzw. in
--      einen neuen Abfrage-Tab kopieren und ausführen. (Für die 8 Sitzungen
--      unten erteilt und erledigt am 06.12.2026.)
--   4. Danach Teil C ausführen (Kontrolle, nur lesen).
-- =====================================================================


-- A) VORSCHAU (nur lesen) ---------------------------------------------
with liste(nr, sitzung_id, teil, folge_von, folge_bis, zuordnung, herkunft, erwartet) as (
  values
    (1, '00000000-0000-4000-8000-000000000601'::uuid, 'alle',       null::int, null::int, 'sicher',                      'Testlauf 14, API-Test (Claude)',        6),
    (2, '1fd7f8d1-c03c-4d1f-81a8-d5776f8d7f8c'::uuid, 'alle',       null,      null,      'sicher',                      'Testlauf 14, Browser-Test (Claude)',   11),
    (3, '17e53384-2ece-4251-a3b8-581826a8a000'::uuid, 'alle',       null,      null,      'sicher',                      'Testlauf 15, M3',                       4),
    (4, '5df11383-01b6-46bc-b2d2-110a1943ff2e'::uuid, 'alle',       null,      null,      'sicher (darin M6 ungeklärt)', 'Testlauf 15, M5, M6, M8',              13),
    (5, 'c629cb1f-383b-4eb2-83d4-0d9f061434ac'::uuid, 'alle',       null,      null,      'NICHT EINDEUTIG',             'zwischen Testlauf 17 und 18',           2),
    (6, '9803a636-b95d-4649-bac2-c41743a553b2'::uuid, 'folge 1–7',  null,      7,         'sicher',                      'Testlauf 18, Admin → Kunde, Startseite', 7),
    (7, '9803a636-b95d-4649-bac2-c41743a553b2'::uuid, 'folge ab 8', 8,         null,      'NICHT EINDEUTIG',             'page_view Startseite (Testlauf 19)',    1),
    (8, '106e0944-96c7-4274-96c9-9d6c1547c3d1'::uuid, 'alle',       null,      null,      'sicher',                      'Testlauf 18, Vorfall A4 (Claude)',      4),
    (9, 'cfd2a1b6-d85e-4924-84bc-3c5935dcc6e9'::uuid, 'alle',       null,      null,      'NICHT EINDEUTIG',             'page_view Startseite (Testlauf 19)',    1)
),
je_sitzung as (
  select l.nr,
         l.sitzung_id::text                as sitzung,
         l.teil,
         l.zuordnung,
         l.herkunft,
         l.erwartet,
         count(e.id)::int                  as ist,
         string_agg(distinct e.typ, ', ')  as typen,
         min(e.erfasst_am)                 as erstes,
         max(e.erfasst_am)                 as letztes
  from liste l
  left join public.statistik_ereignisse e
         on e.sitzung_id = l.sitzung_id
        and (l.folge_von is null or e.folge >= l.folge_von)
        and (l.folge_bis is null or e.folge <= l.folge_bis)
  group by l.nr, l.sitzung_id, l.teil, l.zuordnung, l.herkunft, l.erwartet
),
andere as (
  select count(*)::int                     as ist,
         count(distinct e.sitzung_id)::int as sitzungen,
         min(e.erfasst_am)                 as erstes,
         max(e.erfasst_am)                 as letztes
  from public.statistik_ereignisse e
  where not exists (select 1 from liste l where l.sitzung_id = e.sitzung_id)
)
select nr, sitzung, teil, zuordnung, herkunft, erwartet, ist,
       case when ist = erwartet then 'ok' else 'ABWEICHUNG – nicht löschen' end as pruefung,
       typen, erstes, letztes
from je_sitzung
union all
select 10, 'SUMME (8 Sitzungen)', null, '45 sicher, 4 nicht eindeutig', null, 49, sum(ist)::int,
       case when sum(ist) = 49 then 'ok' else 'ABWEICHUNG – nicht löschen' end,
       null, min(erstes), max(letztes)
from je_sitzung
union all
select 11, '  davon sicher', null, 'sicher', null, 45,
       (sum(ist) filter (where zuordnung like 'sicher%'))::int,
       case when sum(ist) filter (where zuordnung like 'sicher%') = 45 then 'ok' else 'ABWEICHUNG – nicht löschen' end,
       null, null, null
from je_sitzung
union all
select 12, '  davon nicht eindeutig', null, 'NICHT EINDEUTIG', null, 4,
       (sum(ist) filter (where zuordnung = 'NICHT EINDEUTIG'))::int,
       case when sum(ist) filter (where zuordnung = 'NICHT EINDEUTIG') = 4 then 'ok' else 'ABWEICHUNG – nicht löschen' end,
       null, null, null
from je_sitzung
union all
select 13, 'ANDERE Sitzungen (nicht in der Liste)', null, 'werden nicht gelöscht',
       sitzungen::text || ' Sitzung(en)', 0, ist,
       case when ist = 0 then 'ok' else 'HINWEIS – erst klären' end,
       null, erstes, letztes
from andere
union all
select 14, 'TABELLE insgesamt', null, null, null, 49, count(*)::int,
       case when count(*) = 49 then 'ok' else 'HINWEIS – erst klären' end,
       null, min(erfasst_am), max(erfasst_am)
from public.statistik_ereignisse
order by nr;


-- B) LÖSCHEN (am 06.12.2026 ausgeführt: 49 Ereignisse aus 8 Sitzungen) --
--    GESPERRT: v_erwartet = -1. Ein erneuter Lauf bricht ab und löscht nichts.
--    Prüft vor dem Löschen die 8 Sitzungs-IDs, jede Sitzung einzeln und
--    die Gesamtzahl 49. Bei jeder Abweichung bricht der ganze Block ab und
--    es wird nichts gelöscht (alles läuft in einer Transaktion).
do $$
declare
  v_ids       uuid[]    := array[
    '00000000-0000-4000-8000-000000000601',   -- sicher: Testlauf 14, API                      (6)
    '1fd7f8d1-c03c-4d1f-81a8-d5776f8d7f8c',   -- sicher: Testlauf 14, Browser                 (11)
    '17e53384-2ece-4251-a3b8-581826a8a000',   -- sicher: Testlauf 15, M3                       (4)
    '5df11383-01b6-46bc-b2d2-110a1943ff2e',   -- sicher: Testlauf 15, M5/M6/M8                (13)
    'c629cb1f-383b-4eb2-83d4-0d9f061434ac',   -- NICHT EINDEUTIG: zwischen Testlauf 17 und 18  (2)
    '9803a636-b95d-4649-bac2-c41743a553b2',   -- sicher folge 1–7, NICHT EINDEUTIG folge 8     (8)
    '106e0944-96c7-4274-96c9-9d6c1547c3d1',   -- sicher: Testlauf 18, Vorfall A4               (4)
    'cfd2a1b6-d85e-4924-84bc-3c5935dcc6e9'    -- NICHT EINDEUTIG: page_view Startseite         (1)
  ]::uuid[];
  v_soll      integer[] := array[6, 11, 4, 13, 2, 8, 4, 1];  -- je Sitzung, Reihenfolge wie v_ids
  v_erwartet  integer   := -1;   -- LÖSCHSPERRE (Bereinigung mit 49 am 06.12.2026 erledigt)
  v_ist       integer;
  v_anzahl    integer;
  v_geloescht integer;
begin
  -- 0. Löschsperre
  if v_erwartet < 0 then
    raise exception 'ABBRUCH: Löschsperre aktiv (v_erwartet = -1). Nichts gelöscht.';
  end if;

  -- 1. Liste prüfen: genau 8 Einträge, keiner leer, keiner doppelt
  if v_ids is null or cardinality(v_ids) <> 8 then
    raise exception 'ABBRUCH: Es müssen genau 8 Sitzungs-IDs eingetragen sein. Nichts gelöscht.';
  end if;
  if array_position(v_ids, null) is not null then
    raise exception 'ABBRUCH: Die Liste enthält einen leeren Eintrag. Nichts gelöscht.';
  end if;
  if (select count(distinct x) from unnest(v_ids) as x) <> 8 then
    raise exception 'ABBRUCH: Eine Sitzungs-ID steht doppelt in der Liste. Nichts gelöscht.';
  end if;
  if cardinality(v_soll) <> 8 or (select sum(x) from unnest(v_soll) as x) <> v_erwartet then
    raise exception 'ABBRUCH: Die Sollwerte je Sitzung ergeben nicht %. Nichts gelöscht.', v_erwartet;
  end if;

  -- 2. Jede Sitzung einzeln gegen die Vorschau prüfen
  for i in 1 .. 8 loop
    select count(*) into v_ist
    from public.statistik_ereignisse
    where sitzung_id = v_ids[i];
    if v_ist <> v_soll[i] then
      raise exception 'ABBRUCH: Sitzung % hat % statt % Ereignisse. Nichts gelöscht. Vorschau wiederholen.',
        v_ids[i], v_ist, v_soll[i];
    end if;
  end loop;

  -- 3. Gesamtzahl prüfen
  select count(*) into v_anzahl
  from public.statistik_ereignisse
  where sitzung_id = any(v_ids);
  if v_anzahl <> v_erwartet then
    raise exception 'ABBRUCH: Erwartet %, gefunden % Zeilen. Nichts gelöscht. Vorschau wiederholen.',
      v_erwartet, v_anzahl;
  end if;

  -- 4. Löschen, nur diese 8 Sitzungen
  delete from public.statistik_ereignisse
  where sitzung_id = any(v_ids);
  get diagnostics v_geloescht = row_count;

  -- 5. Gegenprobe: Bei einer anderen Zahl wird die Löschung zurückgenommen
  if v_geloescht <> v_erwartet then
    raise exception 'ABBRUCH: % statt % Zeilen betroffen. Löschung zurückgenommen, nichts gelöscht.',
      v_geloescht, v_erwartet;
  end if;

  raise notice 'Gelöscht: % Statistikereignisse aus % Test-Sitzungen.', v_geloescht, cardinality(v_ids);
end
$$;


-- C) KONTROLLE NACH DEM LÖSCHEN (nur lesen) ---------------------------
--    Erwartet: rest_in_testsitzungen = 0, tabelle_insgesamt = 0,
--    sitzungen_insgesamt = 0, pruefung = „ok: Testdaten entfernt, Tabelle leer“.
with testsitzungen(sitzung_id) as (
  select unnest(array[
    '00000000-0000-4000-8000-000000000601',   -- sicher: Testlauf 14, API                      (6)
    '1fd7f8d1-c03c-4d1f-81a8-d5776f8d7f8c',   -- sicher: Testlauf 14, Browser                 (11)
    '17e53384-2ece-4251-a3b8-581826a8a000',   -- sicher: Testlauf 15, M3                       (4)
    '5df11383-01b6-46bc-b2d2-110a1943ff2e',   -- sicher: Testlauf 15, M5/M6/M8                (13)
    'c629cb1f-383b-4eb2-83d4-0d9f061434ac',   -- NICHT EINDEUTIG: zwischen Testlauf 17 und 18  (2)
    '9803a636-b95d-4649-bac2-c41743a553b2',   -- sicher folge 1–7, NICHT EINDEUTIG folge 8     (8)
    '106e0944-96c7-4274-96c9-9d6c1547c3d1',   -- sicher: Testlauf 18, Vorfall A4               (4)
    'cfd2a1b6-d85e-4924-84bc-3c5935dcc6e9'    -- NICHT EINDEUTIG: page_view Startseite         (1)
  ]::uuid[])
),
zahlen as (
  select (select count(*) from public.statistik_ereignisse e
           where e.sitzung_id in (select sitzung_id from testsitzungen))::int as rest_in_testsitzungen,
         (select count(*) from public.statistik_ereignisse)::int                as tabelle_insgesamt,
         (select count(distinct sitzung_id) from public.statistik_ereignisse)::int as sitzungen_insgesamt
)
select rest_in_testsitzungen,
       tabelle_insgesamt,
       sitzungen_insgesamt,
       case
         when rest_in_testsitzungen > 0 then 'TESTDATEN NOCH VORHANDEN – bitte melden'
         when tabelle_insgesamt = 0     then 'ok: Testdaten entfernt, Tabelle leer'
         else 'Testdaten entfernt, aber neue andere Ereignisse vorhanden – bitte melden'
       end as pruefung
from zahlen;
