-- =====================================================================
-- WERKSTATT24 – Statistik-Testdaten gezielt entfernen
-- STATUS: geschrieben am 06.12.2026, noch nicht ausgeführt.
-- Ausführen nur durch den Projektverantwortlichen im SQL-Editor von
-- Supabase. Claude führt dieses Skript nicht aus.
--
-- Wozu: Browser- und API-Tests gegen die echte Datenbank erzeugen
-- Statistikereignisse. Ihre Statistik-Sitzungs-IDs stehen im Testprotokoll
-- (tests/funktionstests.md). Dieses Skript löscht GENAU die Ereignisse
-- dieser Sitzungs-IDs, sonst nichts.
--
-- Begründete Ausnahme von der Regel „kein delete in Skripten“
-- (CLAUDE.md, „Statistik und Einwilligung“): nur für notierte
-- Test-Sitzungs-IDs, erst Vorschau, nie pauschal.
--
-- Sicherungen:
--   - Die Liste darf nicht leer sein, höchstens 50 IDs, nur UUIDs.
--   - Teil B löscht nur, wenn die Anzahl der Zeilen genau der Zahl
--     entspricht, die du aus der Vorschau (Teil A) einträgst.
--   - Teil B läuft als eine Transaktion: Bei einem Abbruch wird nichts
--     gelöscht.
--   - Kein truncate, kein delete ohne where, keine anderen Tabellen.
--
-- Ablauf:
--   1. In Teil A die Sitzungs-IDs aus dem Testprotokoll eintragen,
--      nur Teil A markieren und ausführen (Vorschau, ändert nichts).
--   2. Vorschau prüfen: Passen Anzahl, Typen und Zeitraum zu den Tests?
--   3. In Teil B DIESELBEN IDs und die Gesamtzahl aus der Vorschau
--      eintragen, nur Teil B markieren und ausführen.
--   4. Teil A noch einmal ausführen: Es dürfen keine Zeilen mehr kommen.
-- =====================================================================


-- A) VORSCHAU (nur lesen) ---------------------------------------------
--    IDs hier eintragen (Beispiel-IDs sind Platzhalter aus dem SQL-Test,
--    die in der echten Datenbank nicht vorkommen sollten).
with test_sitzungen(id) as (
  select unnest(array[
    '00000000-0000-4000-8000-000000000599'
    -- , 'weitere-id-aus-dem-testprotokoll'
  ]::uuid[])
)
select e.sitzung_id,
       count(*)                          as ereignisse,
       string_agg(distinct e.typ, ', ')  as typen,
       min(e.erfasst_am)                 as erstes,
       max(e.erfasst_am)                 as letztes
from public.statistik_ereignisse e
join test_sitzungen t on t.id = e.sitzung_id
group by e.sitzung_id
union all
select null, count(*), 'GESAMT', min(e.erfasst_am), max(e.erfasst_am)
from public.statistik_ereignisse e
where e.sitzung_id in (select id from test_sitzungen)
order by 1 nulls last;


-- B) LÖSCHEN (nur nach geprüfter Vorschau) ----------------------------
--    v_ids: dieselben IDs wie in Teil A.
--    v_erwartet: die Zahl der Zeile GESAMT aus der Vorschau.
do $$
declare
  v_ids       uuid[]  := array[
    '00000000-0000-4000-8000-000000000599'
  ]::uuid[];
  v_erwartet  integer := -1;   -- HIER die Gesamtzahl aus der Vorschau eintragen
  v_anzahl    integer;
  v_geloescht integer;
begin
  if v_ids is null or cardinality(v_ids) = 0 then
    raise exception 'ABBRUCH: Keine Sitzungs-IDs eingetragen.';
  end if;
  if cardinality(v_ids) > 50 then
    raise exception 'ABBRUCH: Mehr als 50 Sitzungs-IDs. Bitte in kleineren Teilen löschen.';
  end if;
  if array_position(v_ids, null) is not null then
    raise exception 'ABBRUCH: Die Liste enthält einen leeren Eintrag.';
  end if;
  if v_erwartet < 0 then
    raise exception 'ABBRUCH: Bitte v_erwartet mit der Gesamtzahl aus der Vorschau füllen.';
  end if;

  select count(*) into v_anzahl
  from public.statistik_ereignisse
  where sitzung_id = any(v_ids);

  if v_anzahl <> v_erwartet then
    raise exception 'ABBRUCH: Vorschau sagte %, jetzt sind es % Zeilen. Nichts gelöscht. Vorschau wiederholen.',
      v_erwartet, v_anzahl;
  end if;

  delete from public.statistik_ereignisse
  where sitzung_id = any(v_ids);
  get diagnostics v_geloescht = row_count;

  if v_geloescht <> v_erwartet then
    raise exception 'ABBRUCH: % statt % Zeilen betroffen. Nichts gelöscht.', v_geloescht, v_erwartet;
  end if;

  raise notice 'Gelöscht: % Statistikereignisse aus % Test-Sitzungen.', v_geloescht, cardinality(v_ids);
end
$$;
