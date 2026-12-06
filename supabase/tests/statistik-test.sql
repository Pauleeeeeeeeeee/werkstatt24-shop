-- =====================================================================
-- WERKSTATT24 – Test der Statistik (Tabelle, Trigger, Rechte, RLS,
-- Auswertungsfunktionen, Mengenbremsen, Löschfunktion)
-- Quelle: datenmodell.md ("statistik_ereignisse", "Statistik in Supabase",
-- Beispieldaten) und implementierungsplan.md.
--
-- Was macht dieses Skript?
--   Es arbeitet in EINER Transaktion und nimmt am Ende alles zurück
--   (ROLLBACK). Es prüft:
--     * alle sechs Ereignistypen mit gültigen Daten (als anon),
--     * ungültige Typen, Felder, Pfade, Produkte, Mengen, Arrays, NULLs,
--     * vom Server überschriebene (manipulierte) Beträge,
--     * doppelte ereignis_id und bestell_id,
--     * Rechte von anon, Kunde und Admin (eintragen, lesen, ändern, löschen),
--     * unberechtigte Aufrufe aller Auswertungs- und Hilfsfunktionen,
--     * die acht Kennzahlen, den Trichter, die Gegenüberstellung und die
--       Produktauswertung mit festen Testdaten (Sollwerte aus datenmodell.md),
--     * Bestellungen mit und ohne Versand, leere Daten, Bestellung ohne
--       add_to_cart, Reihenfolge der Ereignisse, Fenstergrenzen,
--     * die Mengenbremsen und die Löschfunktion.
--
-- Ergebnis:
--   * Alles in Ordnung: Am Ende erscheint "Alle Statistik-Tests bestanden".
--   * Ein Test schlägt fehl: Abbruch mit "TEST FEHLGESCHLAGEN: …".
--
-- Hinweise zum Ablauf:
--   * Voraussetzung: schema.sql, seed.sql und statistik.sql wurden
--     ausgeführt. Der Löschjob (pg_cron) wird hier NICHT gebraucht.
--   * Immer das GANZE Skript ausführen, nie nur einen markierten Teil.
--   * Am Ende steht ROLLBACK. Alle Testdaten werden zurückgenommen, auch
--     wenn ein Test fehlschlägt (dann wird nie "commit" erreicht).
--   * Die "OK: …"-Meldungen (NOTICE) zeigt der SQL-Editor eventuell nicht
--     an. Maßgeblich sind die Schlussmeldung oder die Fehlermeldung.
--   * Nach einem Fehler meldet der Editor eventuell "current transaction
--     is aborted". Dann einmal nur "rollback;" ausführen.
--   * Zähler für neue ids laufen trotz ROLLBACK weiter (akzeptiert). Ein
--     Lauf verbraucht je nach Füllstand bis zu etwa 1100 ids von
--     statistik_ereignisse (vor allem durch den Test der Stundenbremse).
--     Lücken in den ids sind akzeptiert (siehe datenmodell.md).
--   * Während des Tests sind die drei Testprodukte und die Statistiktabelle
--     kurz gesperrt (Zeilensperren). Nicht ausführen, während andere die
--     Datenbank benutzen. Das Werkzeugkoffer-Produkt wird innerhalb des
--     Tests kurz auf inaktiv gesetzt (zurückgenommen).
--   * Für den Test der Löschfunktion löscht das Skript vorübergehend auch
--     echte Ereignisse, die älter als 29 Tage sind. Das ROLLBACK stellt sie
--     wieder her.
--   * Für den Test der Stundenbremse füllt das Skript die Ereignisse der
--     letzten Stunde vollständig bis zur Grenze von 1000 auf und prüft,
--     dass das 1001. Ereignis abgelehnt wird. Das sind bis zu etwa 800
--     kleine Zeilen, nur in dieser Transaktion. Vorübergehende Belastung:
--     je Zeile laufen der Trigger und einige kleine Indexabfragen, die
--     Tabelle wächst kurz, bis das ROLLBACK alles zurücknimmt (erwartet:
--     wenige Sekunden). Andere Nutzer sehen diese Zeilen nicht und werden
--     nicht blockiert. Gibt es schon mehr als 700 Ereignisse in der
--     letzten Stunde, bricht der Test vorher ab. Dann später wiederholen.
--   * Erfolgsmeldung: "Alle Statistik-Tests bestanden" erscheint nur, wenn
--     der letzte Test erreicht wurde. Dafür setzt das Skript ganz am Ende
--     eine Sitzungssperre (advisory lock) als Merker. Ein ROLLBACK hebt
--     sie laut PostgreSQL-Dokumentation nicht auf; die Schlussabfrage gibt
--     sie wieder frei. Fehlt der Merker, lautet die Meldung "FEHLER".
--   * Reihenfolge beim Eintragen in PostgreSQL: erst der Trigger, dann die
--     RLS-Regel (with check), dann NOT NULL, CHECK und Fremdschlüssel. Ein
--     unbekannter oder leerer Typ scheitert deshalb an der RLS-Regel (42501),
--     nicht an der CHECK-Regel. Die CHECK-Regel wird zusätzlich als
--     postgres (ohne RLS) geprüft.
--
-- Feste, erkennbare Testdaten:
--   * Sitzungs-IDs   00000000-0000-4000-8000-0000000005xx
--   * Bestell-IDs    00000000-0000-4000-9000-0000000005xx
--   * Ereignis-IDs   00000000-0000-4000-a000-0000000005xx (wo nötig fest)
--   * Testkonten     00000000-0000-4000-8000-000000000591 (Kunde),
--                    00000000-0000-4000-8000-000000000599 (Admin),
--                    E-Mails statistik-test-…@example.com
--   * Zeitpunkte der Kennzahlen-Testdaten im Jahr 2099 (echte Daten
--     liegen nie dort). Die Auswertung läuft mit p_bis im Jahr 2099.
--
-- Was dieser Test NICHT prüft (erst nach Ausführung in Supabase bzw.
-- später im Browser):
--   * echte Anfragen über die REST-Schnittstelle (PostgREST) mit
--     Publishable Key und Anmelde-Token; hier werden die Rollen nur mit
--     "set local role" und request.jwt.claims nachgestellt,
--   * den Cron-Job selbst (nur die Funktion, die er aufruft),
--   * gleichzeitige Anfragen (eine Transaktion kann das nicht nachstellen),
--   * Meldungen des Security Advisors.
--
-- Annahme: Der SQL-Editor (Rolle postgres) darf in auth.users einfügen
-- und mit "set local role" die Rollen anon und authenticated annehmen
-- (wie in rls-test.sql).
-- Alle Testdaten sind erfunden.
-- =====================================================================

-- Merker für die Erfolgsmeldung: Reste früherer Läufe in derselben
-- Sitzung freigeben (Sitzungssperre 24/505, siehe Kopf).
do $$
begin
  while exists (select 1 from pg_locks
                 where locktype = 'advisory' and pid = pg_backend_pid()
                   and classid = 24 and objid = 505 and objsubid = 2) loop
    perform pg_advisory_unlock(24, 505);
  end loop;
end $$;

begin;

-- =====================================================================
-- 0. Vorbereitung als postgres
-- =====================================================================

do $$
declare
  v_letzte_stunde integer;
begin
  if to_regclass('public.statistik_ereignisse') is null
     or to_regprocedure('public.statistik_kennzahlen(timestamptz)') is null
     or to_regprocedure('privat.statistik_aufraeumen()') is null then
    raise exception 'TEST FEHLGESCHLAGEN: Bitte zuerst statistik.sql ausführen.';
  end if;

  if (select count(*) from public.produkte
       where slug in ('akkuschrauber-w24-compact-18v',
                      'werkzeugkoffer-w24-basic-45-teilig',
                      'schrauben-duebel-set-universal-w24-150-teilig')) <> 3 then
    raise exception 'TEST FEHLGESCHLAGEN: Die drei Startprodukte fehlen. Bitte zuerst seed.sql ausführen.';
  end if;

  if (select count(*) from public.produkte
       where slug in ('akkuschrauber-w24-compact-18v', 'schrauben-duebel-set-universal-w24-150-teilig')
         and ist_aktiv) <> 2 then
    raise exception 'TEST FEHLGESCHLAGEN: Akkuschrauber und Schrauben-Set müssen für den Test aktiv sein.';
  end if;

  -- Keine Reste früherer Testläufe und keine Daten in den Testzeiträumen.
  if exists (select 1 from public.statistik_ereignisse
              where sitzung_id::text like '00000000-0000-4000-8000-0000000005%'
                 or erfasst_am >= timestamptz '2098-01-01 00:00+00') then
    raise exception 'TEST FEHLGESCHLAGEN: Es gibt schon Ereignisse mit Test-IDs oder in den Jahren 2098/2099.';
  end if;
  if exists (select 1 from auth.users
              where id in ('00000000-0000-4000-8000-000000000591', '00000000-0000-4000-8000-000000000599')
                 or email like 'statistik-test-%@example.com') then
    raise exception 'TEST FEHLGESCHLAGEN: Die Testkonten gibt es schon.';
  end if;

  select count(*) into v_letzte_stunde
    from public.statistik_ereignisse
   where erfasst_am > now() - interval '1 hour' and erfasst_am <= now();
  if v_letzte_stunde > 700 then
    raise exception 'TEST FEHLGESCHLAGEN: Schon % Ereignisse in der letzten Stunde. Bitte später wiederholen.', v_letzte_stunde;
  end if;

  -- Aktuelle Preise merken. Die Sollwerte werden daraus berechnet, damit
  -- der Test auch nach Preisänderungen stimmt. Die Versandregel ist hier
  -- absichtlich unabhängig von privat.statistik_versand_cent() nachgebaut.
  perform set_config('test.pa', (select preis_cent from public.produkte where slug = 'akkuschrauber-w24-compact-18v')::text, true);
  perform set_config('test.pk', (select preis_cent from public.produkte where slug = 'werkzeugkoffer-w24-basic-45-teilig')::text, true);
  perform set_config('test.ps', (select preis_cent from public.produkte where slug = 'schrauben-duebel-set-universal-w24-150-teilig')::text, true);
  perform set_config('test.koffer_aktiv', (select ist_aktiv from public.produkte where slug = 'werkzeugkoffer-w24-basic-45-teilig')::text, true);
end $$;

do $$
declare
  pa integer := current_setting('test.pa')::integer;
  pk integer := current_setting('test.pk')::integer;
  ps integer := current_setting('test.ps')::integer;
begin
  -- Sollwerte (Warenwert + Versand: 490 unter 5000 Cent, sonst 0)
  perform set_config('test.w1',   (pa         + case when pa         < 5000 then 490 else 0 end)::text, true);  -- 1 x Akku
  perform set_config('test.w2',   (2 * ps     + case when 2 * ps     < 5000 then 490 else 0 end)::text, true);  -- 2 x Schrauben
  perform set_config('test.w3',   (pk         + case when pk         < 5000 then 490 else 0 end)::text, true);  -- 1 x Koffer
  perform set_config('test.w510', (pa + 2 * ps + case when pa + 2 * ps < 5000 then 490 else 0 end)::text, true);
  raise notice 'Sollwerte: w1=%, w2=%, w3=%, w510=% (Seed-Preise: 7990, 3470, 5480, 10970)',
    current_setting('test.w1'), current_setting('test.w2'), current_setting('test.w3'), current_setting('test.w510');
end $$;

-- Testkonten: ein Kunde und ein Admin (erfundene Daten).
insert into auth.users (instance_id, id, aud, role, email,
                        raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000'::uuid, v.id::uuid,
       'authenticated', 'authenticated', v.email, '{}'::jsonb, v.meta, now(), now()
  from (values
    ('00000000-0000-4000-8000-000000000591', 'statistik-test-kunde@example.com',
       jsonb_build_object('vorname', 'Test', 'nachname', 'Kundin')),
    ('00000000-0000-4000-8000-000000000599', 'statistik-test-admin@example.com',
       '{}'::jsonb)
  ) as v (id, email, meta);

insert into public.admins (user_id) values ('00000000-0000-4000-8000-000000000599');

-- =====================================================================
-- 1. anon: alle sechs Typen gültig, mit manipulierten Beträgen
-- =====================================================================
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

insert into public.statistik_ereignisse
  (ereignis_id, sitzung_id, folge, typ, seitenpfad, produkt_slug, menge,
   artikel_anzahl, wert_cent, wert_angezeigt_cent, bestell_id, bestell_slugs, bestell_mengen)
values
  ('00000000-0000-4000-a000-000000000510', '00000000-0000-4000-8000-000000000510', 1,
   'page_view', '/index.html', null, null, null, null, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000510', 2,
   'page_view', '/produkte/akkuschrauber-w24-compact-18v.html', null, null, null, null, null, null, null, null),
  -- view_item mit falschem Preis 1: der Server setzt den echten Preis
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000510', 3,
   'view_item', null, 'akkuschrauber-w24-compact-18v', null, null, 1, null, null, null, null),
  -- add_to_cart mit falschem Wert 1: der Server rechnet Preis x Menge
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000510', 4,
   'add_to_cart', null, 'schrauben-duebel-set-universal-w24-150-teilig', 3, null, 1, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000510', 5,
   'remove_from_cart', null, 'werkzeugkoffer-w24-basic-45-teilig', 2, null, null, null, null, null, null),
  -- view_cart: Werte vom Browser, werden nur auf Bereiche geprüft
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000510', 6,
   'view_cart', null, null, null, 4, 12345, null, null, null, null),
  -- purchase mit falschem Wert 1 und falscher Anzahl 99: der Server rechnet
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000510', 7,
   'purchase', null, null, null, 99, 1, 5, '00000000-0000-4000-9000-000000000510',
   array['akkuschrauber-w24-compact-18v', 'schrauben-duebel-set-universal-w24-150-teilig'],
   array[1, 2]::smallint[]);

reset role;

do $$
declare
  pa integer := current_setting('test.pa')::integer;
  ps integer := current_setting('test.ps')::integer;
  s  constant uuid := '00000000-0000-4000-8000-000000000510';
begin
  if (select count(*) from public.statistik_ereignisse where sitzung_id = s) <> 7 then
    raise exception 'TEST FEHLGESCHLAGEN: Nicht alle sieben gültigen Ereignisse wurden gespeichert.';
  end if;
  if exists (select 1 from public.statistik_ereignisse where sitzung_id = s and erfasst_am <> now()) then
    raise exception 'TEST FEHLGESCHLAGEN: erfasst_am wurde nicht vom Server gesetzt.';
  end if;
  if (select wert_cent from public.statistik_ereignisse where sitzung_id = s and typ = 'view_item') <> pa then
    raise exception 'TEST FEHLGESCHLAGEN: view_item: Preis wurde nicht vom Server gesetzt.';
  end if;
  if (select wert_cent from public.statistik_ereignisse where sitzung_id = s and typ = 'add_to_cart') <> 3 * ps then
    raise exception 'TEST FEHLGESCHLAGEN: add_to_cart: Wert wurde nicht vom Server berechnet.';
  end if;
  if not exists (select 1 from public.statistik_ereignisse
                  where sitzung_id = s and typ = 'purchase'
                    and wert_cent = current_setting('test.w510')::integer
                    and artikel_anzahl = 3 and wert_angezeigt_cent = 5) then
    raise exception 'TEST FEHLGESCHLAGEN: purchase: Bestellwert oder Artikelanzahl nicht vom Server berechnet.';
  end if;
  if not exists (select 1 from public.statistik_ereignisse
                  where sitzung_id = s and typ = 'view_cart' and artikel_anzahl = 4 and wert_cent = 12345) then
    raise exception 'TEST FEHLGESCHLAGEN: view_cart: Browserwerte wurden nicht übernommen.';
  end if;
  if exists (select 1 from public.statistik_ereignisse
              where sitzung_id = s and typ = 'remove_from_cart' and wert_cent is not null) then
    raise exception 'TEST FEHLGESCHLAGEN: remove_from_cart hat einen Wert.';
  end if;
  raise notice 'OK: anon trägt alle sechs Typen ein; Zeitpunkt und Beträge setzt der Server (Bestellung mit und ohne Versand je nach Preis).';
end $$;

-- =====================================================================
-- 2. anon: ungültige Ereignisse werden abgelehnt
--    23514 = Prüfregel bzw. Trigger, 23503 = Fremdschlüssel,
--    42501 = RLS-Regel (bei unbekanntem oder leerem Typ, sie greift vor
--    den CHECK-Regeln)
-- =====================================================================
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
declare
  f record;
begin
  for f in
    select * from (values
      ('unbekannter Typ', 'login'::text, '/index.html'::text, null::text, null::smallint, null::smallint, null::integer, null::integer, null::uuid, null::text[], null::smallint[], '42501'::text),
      ('page_view ohne Pfad', 'page_view', null, null, null, null, null, null, null, null, null, '23514'),
      ('page_view mit Menge', 'page_view', '/index.html', null, 1::smallint, null, null, null, null, null, null, '23514'),
      ('page_view mit Bestell-ID', 'page_view', '/index.html', null, null, null, null, null, '00000000-0000-4000-9000-0000000005f1'::uuid, null, null, '23514'),
      ('Pfad Admin-Seite', 'page_view', '/admin.html', null, null, null, null, null, null, null, null, '23514'),
      ('Pfad Kontoseite', 'page_view', '/konto.html', null, null, null, null, null, null, null, null, '23514'),
      ('Pfad mit Parameter', 'page_view', '/index.html?utm=x', null, null, null, null, null, null, null, null, '23514'),
      ('Pfad mit Sprungmarke', 'page_view', '/index.html#produkte', null, null, null, null, null, null, null, null, '23514'),
      ('Pfad ohne Schrägstrich', 'page_view', 'index.html', null, null, null, null, null, null, null, null, '23514'),
      ('Pfad mit Großbuchstaben', 'page_view', '/Index.html', null, null, null, null, null, null, null, null, '23514'),
      ('Pfad mit ..', 'page_view', '/produkte/../admin.html', null, null, null, null, null, null, null, null, '23514'),
      ('Pfad mit Unterverzeichnis', 'page_view', '/werkstatt24-shop/index.html', null, null, null, null, null, null, null, null, '23514'),
      ('Pfad mit Zeilenumbruch', 'page_view', E'/index.html\n', null, null, null, null, null, null, null, null, '23514'),
      ('Pfad mit E-Mail', 'page_view', '/index.html?mail=test@example.com', null, null, null, null, null, null, null, null, '23514'),
      ('Pfad überlang', 'page_view', '/produkte/' || repeat('a', 300) || '.html', null, null, null, null, null, null, null, null, '23514'),
      ('Produkt überlang', 'remove_from_cart', null, repeat('a', 300), 1::smallint, null, null, null, null, null, null, '23514'),
      ('Pfad unbekanntes Produkt', 'page_view', '/produkte/gibt-es-nicht.html', null, null, null, null, null, null, null, null, '23514'),
      ('view_item unbekanntes Produkt', 'view_item', null, 'gibt-es-nicht', null, null, null, null, null, null, null, '23514'),
      ('view_item slug-Format', 'view_item', null, 'Akku Schrauber', null, null, null, null, null, null, null, '23514'),
      ('view_item ohne Produkt', 'view_item', null, null, null, null, 100, null, null, null, null, '23514'),
      ('view_item mit Menge', 'view_item', null, 'akkuschrauber-w24-compact-18v', 1::smallint, null, null, null, null, null, null, '23514'),
      ('view_item mit Pfad', 'view_item', '/index.html', 'akkuschrauber-w24-compact-18v', null, null, null, null, null, null, null, '23514'),
      ('add_to_cart Menge 0', 'add_to_cart', null, 'akkuschrauber-w24-compact-18v', 0::smallint, null, null, null, null, null, null, '23514'),
      ('add_to_cart Menge 11', 'add_to_cart', null, 'akkuschrauber-w24-compact-18v', 11::smallint, null, null, null, null, null, null, '23514'),
      ('add_to_cart Menge negativ', 'add_to_cart', null, 'akkuschrauber-w24-compact-18v', -1::smallint, null, null, null, null, null, null, '23514'),
      ('add_to_cart ohne Menge', 'add_to_cart', null, 'akkuschrauber-w24-compact-18v', null, null, null, null, null, null, null, '23514'),
      ('add_to_cart mit Bestellfeldern', 'add_to_cart', null, 'akkuschrauber-w24-compact-18v', 1::smallint, null, null, null, null, array['akkuschrauber-w24-compact-18v'], array[1]::smallint[], '23514'),
      ('remove_from_cart unbekanntes Produkt', 'remove_from_cart', null, 'gibt-es-nicht', 1::smallint, null, null, null, null, null, null, '23503,23514'),
      ('remove_from_cart mit Wert', 'remove_from_cart', null, 'akkuschrauber-w24-compact-18v', 1::smallint, null, 100, null, null, null, null, '23514'),
      ('remove_from_cart ohne Menge', 'remove_from_cart', null, 'akkuschrauber-w24-compact-18v', null, null, null, null, null, null, null, '23514'),
      ('view_cart Anzahl 31', 'view_cart', null, null, null, 31::smallint, 100, null, null, null, null, '23514'),
      ('view_cart Anzahl negativ', 'view_cart', null, null, null, -1::smallint, 100, null, null, null, null, '23514'),
      ('view_cart Wert negativ', 'view_cart', null, null, null, 1::smallint, -1, null, null, null, null, '23514'),
      ('view_cart Wert zu hoch', 'view_cart', null, null, null, 1::smallint, 1000001, null, null, null, null, '23514'),
      ('view_cart ohne Wert', 'view_cart', null, null, null, 1::smallint, null, null, null, null, null, '23514'),
      ('view_cart ohne Anzahl', 'view_cart', null, null, null, null, 100, null, null, null, null, '23514'),
      ('view_cart mit Produkt', 'view_cart', null, 'akkuschrauber-w24-compact-18v', null, 1::smallint, 100, null, null, null, null, '23514'),
      ('view_cart mit angezeigtem Wert', 'view_cart', null, null, null, 1::smallint, 100, 100, null, null, null, '23514'),
      ('purchase ohne Bestell-ID', 'purchase', null, null, null, null, null, 100, null, array['akkuschrauber-w24-compact-18v'], array[1]::smallint[], '23514'),
      ('purchase ohne angezeigten Wert', 'purchase', null, null, null, null, null, null, '00000000-0000-4000-9000-0000000005f2'::uuid, array['akkuschrauber-w24-compact-18v'], array[1]::smallint[], '23514'),
      ('purchase angezeigter Wert zu hoch', 'purchase', null, null, null, null, null, 1000001, '00000000-0000-4000-9000-0000000005f3'::uuid, array['akkuschrauber-w24-compact-18v'], array[1]::smallint[], '23514'),
      ('purchase angezeigter Wert negativ', 'purchase', null, null, null, null, null, -1, '00000000-0000-4000-9000-0000000005f4'::uuid, array['akkuschrauber-w24-compact-18v'], array[1]::smallint[], '23514'),
      ('purchase ohne Positionen', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005f5'::uuid, null, null, '23514'),
      ('purchase nur Mengen', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005f6'::uuid, null, array[1]::smallint[], '23514'),
      ('purchase leere Arrays', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005f7'::uuid, '{}'::text[], '{}'::smallint[], '23514'),
      ('purchase ungleich lang', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005f8'::uuid, array['akkuschrauber-w24-compact-18v'], array[1, 1]::smallint[], '23514'),
      ('purchase NULL-Element Produkt', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005f9'::uuid, array['akkuschrauber-w24-compact-18v', null], array[1, 1]::smallint[], '23514'),
      ('purchase NULL-Element Menge', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005fa'::uuid, array['akkuschrauber-w24-compact-18v'], array[null]::smallint[], '23514'),
      ('purchase Menge 0', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005fb'::uuid, array['akkuschrauber-w24-compact-18v'], array[0]::smallint[], '23514'),
      ('purchase Menge 11', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005fc'::uuid, array['akkuschrauber-w24-compact-18v'], array[11]::smallint[], '23514'),
      ('purchase Produkt doppelt', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005fd'::uuid, array['akkuschrauber-w24-compact-18v', 'akkuschrauber-w24-compact-18v'], array[1, 1]::smallint[], '23514'),
      ('purchase unbekanntes Produkt', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005fe'::uuid, array['gibt-es-nicht'], array[1]::smallint[], '23514'),
      ('purchase slug-Format', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005ff'::uuid, array['AKKU; drop table x'], array[1]::smallint[], '23514'),
      ('purchase zweidimensional', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005e1'::uuid, '{{akkuschrauber-w24-compact-18v},{schrauben-duebel-set-universal-w24-150-teilig}}'::text[], '{{1},{1}}'::smallint[], '23514'),
      ('purchase Index ab 0', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005e2'::uuid, '[0:0]={akkuschrauber-w24-compact-18v}'::text[], '[0:0]={1}'::smallint[], '23514'),
      ('purchase 4 Positionen', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005e3'::uuid,
         array['akkuschrauber-w24-compact-18v', 'werkzeugkoffer-w24-basic-45-teilig',
               'schrauben-duebel-set-universal-w24-150-teilig', 'weiteres-produkt-w24'], array[1, 1, 1, 1]::smallint[], '23514'),
      ('purchase 21 Positionen', 'purchase', null, null, null, null, null, 100, '00000000-0000-4000-9000-0000000005e8'::uuid,
         (select array_agg('produkt-' || g) from generate_series(1, 21) g), array_fill(1::smallint, array[21]), '23514'),
      ('purchase mit Pfad', 'purchase', '/warenkorb.html', null, null, null, null, 100, '00000000-0000-4000-9000-0000000005e4'::uuid, array['akkuschrauber-w24-compact-18v'], array[1]::smallint[], '23514'),
      ('purchase Bestell-ID nicht v4', 'purchase', null, null, null, null, null, 100, '00000000-0000-1000-8000-0000000005e5'::uuid, array['akkuschrauber-w24-compact-18v'], array[1]::smallint[], '23514')
    ) as v (name, typ, pfad, slug, menge, anzahl, wert, angezeigt, bid, slugs, mengen, codes)
  loop
    begin
      execute 'insert into public.statistik_ereignisse
                 (ereignis_id, sitzung_id, folge, typ, seitenpfad, produkt_slug, menge,
                  artikel_anzahl, wert_cent, wert_angezeigt_cent, bestell_id, bestell_slugs, bestell_mengen)
               values (gen_random_uuid(), ''00000000-0000-4000-8000-0000000005f0'', 1,
                       $1, $2, $3, $4, $5, $6, $7, $8, $9, $10)'
        using f.typ, f.pfad, f.slug, f.menge, f.anzahl, f.wert, f.angezeigt, f.bid, f.slugs, f.mengen;
      raise exception 'TEST FEHLGESCHLAGEN: "%" wurde angenommen.', f.name;
    exception when others then
      if sqlerrm like 'TEST FEHLGESCHLAGEN%' then raise; end if;
      if not (sqlstate = any (string_to_array(f.codes, ','))) then
        raise exception 'TEST FEHLGESCHLAGEN: "%" – unerwarteter Fehler % (%).', f.name, sqlstate, sqlerrm;
      end if;
      raise notice 'OK: % abgelehnt (%)', f.name, sqlstate;
    end;
  end loop;
end $$;

-- Pflichtfelder, IDs, gesperrte Spalten und Rechte (anon).
-- 23502 = Pflichtfeld leer, 22P02 = kein gültiger Wert, 42501 = keine Berechtigung
do $$
declare
  f record;
begin
  for f in
    select * from (values
      ('Typ NULL',            $q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005f0', 1, null, '/index.html')$q$, '42501'),
      ('Sitzung NULL',        $q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values (gen_random_uuid(), null, 1, 'page_view', '/index.html')$q$, '23502'),
      ('Ereignis-ID NULL',    $q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values (null, '00000000-0000-4000-8000-0000000005f0', 1, 'page_view', '/index.html')$q$, '23502'),
      ('Ereignis-ID fehlt',   $q$insert into public.statistik_ereignisse (sitzung_id, folge, typ, seitenpfad) values ('00000000-0000-4000-8000-0000000005f0', 1, 'page_view', '/index.html')$q$, '23502'),
      ('folge NULL',          $q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005f0', null, 'page_view', '/index.html')$q$, '23502'),
      ('folge 0',             $q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005f0', 0, 'page_view', '/index.html')$q$, '23514'),
      ('folge 100001',        $q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005f0', 100001, 'page_view', '/index.html')$q$, '23514'),
      ('Sitzung nicht v4',    $q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values (gen_random_uuid(), '00000000-0000-1000-8000-0000000005f0', 1, 'page_view', '/index.html')$q$, '23514'),
      ('Ereignis-ID nicht v4',$q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values ('00000000-0000-4000-0000-0000000005f0', '00000000-0000-4000-8000-0000000005f0', 1, 'page_view', '/index.html')$q$, '23514'),
      ('Text statt UUID',     $q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values (gen_random_uuid(), 'keine-uuid', 1, 'page_view', '/index.html')$q$, '22P02'),
      ('Spalte id setzen',    $q$insert into public.statistik_ereignisse (id, ereignis_id, sitzung_id, folge, typ, seitenpfad) values (1, gen_random_uuid(), '00000000-0000-4000-8000-0000000005f0', 1, 'page_view', '/index.html')$q$, '42501,428C9'),
      ('Spalte erfasst_am setzen', $q$insert into public.statistik_ereignisse (erfasst_am, ereignis_id, sitzung_id, folge, typ, seitenpfad) values ('2000-01-01', gen_random_uuid(), '00000000-0000-4000-8000-0000000005f0', 1, 'page_view', '/index.html')$q$, '42501'),
      ('Eintragen mit Rückgabe (returning)', $q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005f0', 1, 'page_view', '/index.html') returning id$q$, '42501'),
      ('Lesen',               $q$select count(*) from public.statistik_ereignisse$q$, '42501'),
      ('Ändern',              $q$update public.statistik_ereignisse set wert_cent = 0$q$, '42501'),
      ('Löschen',             $q$delete from public.statistik_ereignisse$q$, '42501'),
      ('Leeren (truncate)',   $q$truncate public.statistik_ereignisse$q$, '42501'),
      ('statistik_kennzahlen',            $q$select * from public.statistik_kennzahlen()$q$, '42501'),
      ('statistik_trichter',              $q$select * from public.statistik_trichter()$q$, '42501'),
      ('statistik_ereignisse_uebersicht', $q$select * from public.statistik_ereignisse_uebersicht()$q$, '42501'),
      ('statistik_produkte',              $q$select * from public.statistik_produkte()$q$, '42501'),
      ('privat.statistik_aufraeumen',     $q$select privat.statistik_aufraeumen()$q$, '42501'),
      ('privat.statistik_versand_cent',   $q$select privat.statistik_versand_cent(1)$q$, '42501')
    ) as v (name, befehl, codes)
  loop
    begin
      execute f.befehl;
      raise exception 'TEST FEHLGESCHLAGEN: anon: "%" war erlaubt.', f.name;
    exception when others then
      if sqlerrm like 'TEST FEHLGESCHLAGEN%' then raise; end if;
      if not (sqlstate = any (string_to_array(f.codes, ','))) then
        raise exception 'TEST FEHLGESCHLAGEN: anon: "%" – unerwarteter Fehler % (%).', f.name, sqlstate, sqlerrm;
      end if;
      raise notice 'OK: anon: % abgelehnt (%)', f.name, sqlstate;
    end;
  end loop;
end $$;

-- Doppelte IDs (23505).
do $$
begin
  begin
    insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad)
    values ('00000000-0000-4000-a000-000000000510', '00000000-0000-4000-8000-000000000510', 8, 'page_view', '/index.html');
    raise exception 'TEST FEHLGESCHLAGEN: Doppelte ereignis_id wurde angenommen.';
  exception when unique_violation then
    raise notice 'OK: doppelte ereignis_id abgelehnt';
  end;
  begin
    insert into public.statistik_ereignisse
      (ereignis_id, sitzung_id, folge, typ, wert_angezeigt_cent, bestell_id, bestell_slugs, bestell_mengen)
    values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005f0', 1, 'purchase', 100,
            '00000000-0000-4000-9000-000000000510', array['akkuschrauber-w24-compact-18v'], array[1]::smallint[]);
    raise exception 'TEST FEHLGESCHLAGEN: Doppelte bestell_id wurde angenommen.';
  exception when unique_violation then
    raise notice 'OK: doppelte bestell_id abgelehnt';
  end;
end $$;

reset role;

-- Keine einzige ungültige Zeile darf gespeichert sein.
do $$
begin
  if exists (select 1 from public.statistik_ereignisse where sitzung_id = '00000000-0000-4000-8000-0000000005f0') then
    raise exception 'TEST FEHLGESCHLAGEN: Ein ungültiges Ereignis wurde gespeichert.';
  end if;
  raise notice 'OK: keine ungültigen Ereignisse gespeichert';
end $$;

-- =====================================================================
-- 2b. Gezielte Tests: Fehlercodes und Bestellgrenzen
-- =====================================================================

-- Als postgres (ohne RLS): Die CHECK-Regel bzw. NOT NULL greift auch
-- dann, wenn die RLS-Regel nicht geprüft wird.
do $$
begin
  begin
    insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad)
    values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005f0', 1, 'login', '/index.html');
    raise exception 'TEST FEHLGESCHLAGEN: CHECK-Regel lässt einen unbekannten Typ zu.';
  exception when check_violation then
    raise notice 'OK: CHECK-Regel lehnt unbekannten Typ ab (ohne RLS)';
  end;
  begin
    insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad)
    values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005f0', 1, null, '/index.html');
    raise exception 'TEST FEHLGESCHLAGEN: NOT NULL lässt einen leeren Typ zu.';
  exception when not_null_violation then
    raise notice 'OK: NOT NULL lehnt leeren Typ ab (ohne RLS)';
  end;
end $$;

set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
begin
  -- Vier verschiedene Produkte: abgelehnt mit der Meldung zur Grenze von drei.
  begin
    insert into public.statistik_ereignisse
      (ereignis_id, sitzung_id, folge, typ, wert_angezeigt_cent, bestell_id, bestell_slugs, bestell_mengen)
    values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005e7', 1, 'purchase', 100,
            '00000000-0000-4000-9000-0000000005e9',
            array['akkuschrauber-w24-compact-18v', 'werkzeugkoffer-w24-basic-45-teilig',
                  'schrauben-duebel-set-universal-w24-150-teilig', 'weiteres-produkt-w24'],
            array[1, 1, 1, 1]::smallint[]);
    raise exception 'TEST FEHLGESCHLAGEN: Bestellung mit vier verschiedenen Produkten wurde angenommen.';
  exception when check_violation then
    if sqlerrm not like '%drei verschiedene Produkte%' then
      raise exception 'TEST FEHLGESCHLAGEN: Vier Produkte aus falschem Grund abgelehnt: %', sqlerrm;
    end if;
    raise notice 'OK: vier verschiedene Produkte abgelehnt (%)', sqlerrm;
  end;

  -- Obergrenze genau erreicht: 3 Produkte x 10 Stück = 30 Stück.
  insert into public.statistik_ereignisse
    (ereignis_id, sitzung_id, folge, typ, artikel_anzahl, wert_cent, wert_angezeigt_cent, bestell_id, bestell_slugs, bestell_mengen)
  values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005e7', 2, 'purchase', 1, 1, 100,
          '00000000-0000-4000-9000-0000000005e7',
          array['akkuschrauber-w24-compact-18v', 'werkzeugkoffer-w24-basic-45-teilig',
                'schrauben-duebel-set-universal-w24-150-teilig'],
          array[10, 10, 10]::smallint[]);
  raise notice 'OK: Bestellung mit 3 Produkten zu je 10 Stück angenommen';
end $$;

reset role;

do $$
declare
  v_waren bigint := 10 * (current_setting('test.pa')::bigint + current_setting('test.pk')::bigint
                          + current_setting('test.ps')::bigint);
begin
  if not exists (select 1 from public.statistik_ereignisse
                  where bestell_id = '00000000-0000-4000-9000-0000000005e7'
                    and artikel_anzahl = 30
                    and wert_cent = v_waren + case when v_waren < 5000 then 490 else 0 end) then
    raise exception 'TEST FEHLGESCHLAGEN: Bestellung mit 30 Stück falsch berechnet.';
  end if;
  raise notice 'OK: 30 Stück, Bestellwert vom Server berechnet';
end $$;

-- =====================================================================
-- 3. Inaktives Produkt: Ansicht und Warenkorb nein, Entfernen und
--    Bestellung ja (das Produkt kann zwischendurch deaktiviert worden sein).
-- =====================================================================
update public.produkte set ist_aktiv = false where slug = 'werkzeugkoffer-w24-basic-45-teilig';

set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
begin
  begin
    insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, produkt_slug)
    values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005e0', 1, 'view_item', 'werkzeugkoffer-w24-basic-45-teilig');
    raise exception 'TEST FEHLGESCHLAGEN: view_item für ein inaktives Produkt wurde angenommen.';
  exception when check_violation then
    raise notice 'OK: view_item inaktives Produkt abgelehnt';
  end;
  begin
    insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, produkt_slug, menge)
    values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005e0', 1, 'add_to_cart', 'werkzeugkoffer-w24-basic-45-teilig', 1);
    raise exception 'TEST FEHLGESCHLAGEN: add_to_cart für ein inaktives Produkt wurde angenommen.';
  exception when check_violation then
    raise notice 'OK: add_to_cart inaktives Produkt abgelehnt';
  end;
  begin
    insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad)
    values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005e0', 1, 'page_view', '/produkte/werkzeugkoffer-w24-basic-45-teilig.html');
    raise exception 'TEST FEHLGESCHLAGEN: page_view für ein inaktives Produkt wurde angenommen.';
  exception when check_violation then
    raise notice 'OK: page_view inaktives Produkt abgelehnt';
  end;

  insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, produkt_slug, menge)
  values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005e0', 2, 'remove_from_cart', 'werkzeugkoffer-w24-basic-45-teilig', 1);
  insert into public.statistik_ereignisse
    (ereignis_id, sitzung_id, folge, typ, wert_angezeigt_cent, bestell_id, bestell_slugs, bestell_mengen)
  values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005e0', 3, 'purchase', current_setting('test.w3')::integer,
          '00000000-0000-4000-9000-0000000005e0', array['werkzeugkoffer-w24-basic-45-teilig'], array[1]::smallint[]);
  raise notice 'OK: remove_from_cart und purchase mit inaktivem Produkt angenommen';
end $$;

reset role;

do $$
begin
  if not exists (select 1 from public.statistik_ereignisse
                  where sitzung_id = '00000000-0000-4000-8000-0000000005e0' and typ = 'purchase'
                    and wert_cent = current_setting('test.w3')::integer and artikel_anzahl = 1) then
    raise exception 'TEST FEHLGESCHLAGEN: Bestellwert mit inaktivem Produkt falsch.';
  end if;
end $$;

update public.produkte set ist_aktiv = current_setting('test.koffer_aktiv')::boolean
 where slug = 'werkzeugkoffer-w24-basic-45-teilig';

-- =====================================================================
-- 4. Kunde: eintragen ja; lesen, ändern, löschen, auswerten nein
-- =====================================================================
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000591", "role": "authenticated"}', true);

do $$
declare
  n integer;
  f record;
begin
  insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad)
  values (gen_random_uuid(), '00000000-0000-4000-8000-000000000511', 1, 'page_view', '/warenkorb.html');
  raise notice 'OK: Kunde darf ein Ereignis eintragen';

  select count(*) into n from public.statistik_ereignisse;
  if n <> 0 then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde sieht % Statistikzeilen.', n;
  end if;
  raise notice 'OK: Kunde sieht keine Statistikzeilen (auch nicht die eigene)';

  delete from public.statistik_ereignisse;
  get diagnostics n = row_count;
  if n <> 0 then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde konnte % Statistikzeilen löschen.', n;
  end if;
  raise notice 'OK: Kunde kann nichts löschen';

  for f in
    select * from (values
      ('Eintragen mit Rückgabe (returning)', $q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values (gen_random_uuid(), '00000000-0000-4000-8000-000000000511', 2, 'page_view', '/index.html') returning id$q$),
      ('unbekannter Typ (RLS)',           $q$insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad) values (gen_random_uuid(), '00000000-0000-4000-8000-000000000511', 3, 'login', '/index.html')$q$),
      ('Ändern',                          $q$update public.statistik_ereignisse set wert_cent = 0$q$),
      ('Leeren (truncate)',               $q$truncate public.statistik_ereignisse$q$),
      ('statistik_kennzahlen',            $q$select * from public.statistik_kennzahlen()$q$),
      ('statistik_trichter',              $q$select * from public.statistik_trichter()$q$),
      ('statistik_ereignisse_uebersicht', $q$select * from public.statistik_ereignisse_uebersicht()$q$),
      ('statistik_produkte',              $q$select * from public.statistik_produkte()$q$),
      ('privat.statistik_aufraeumen',     $q$select privat.statistik_aufraeumen()$q$),
      ('privat.statistik_versand_cent',   $q$select privat.statistik_versand_cent(1)$q$)
    ) as v (name, befehl)
  loop
    begin
      execute f.befehl;
      raise exception 'TEST FEHLGESCHLAGEN: Kunde: "%" war erlaubt.', f.name;
    exception when others then
      if sqlerrm like 'TEST FEHLGESCHLAGEN%' then raise; end if;
      if sqlstate <> '42501' then
        raise exception 'TEST FEHLGESCHLAGEN: Kunde: "%" – unerwarteter Fehler % (%).', f.name, sqlstate, sqlerrm;
      end if;
      raise notice 'OK: Kunde: % abgelehnt (%)', f.name, sqlstate;
    end;
  end loop;
end $$;

reset role;

do $$
begin
  if (select count(*) from public.statistik_ereignisse where sitzung_id = '00000000-0000-4000-8000-000000000511') <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Das Ereignis des Kunden fehlt.';
  end if;
  if (select count(*) from public.statistik_ereignisse where sitzung_id = '00000000-0000-4000-8000-000000000510') <> 7 then
    raise exception 'TEST FEHLGESCHLAGEN: Der Kunde hat fremde Statistikzeilen verändert.';
  end if;
end $$;

-- =====================================================================
-- 5. Testdaten für die Auswertung (Beispieldaten aus datenmodell.md)
--    Eingetragen als anon, danach als postgres ins Jahr 2099 verschoben.
--    Fenster A: p_bis = 2099-01-31 00:00 UTC, also (2099-01-02, 2099-01-31]
--      501: page_view, add_to_cart Akku, view_cart, purchase 1 x Akku
--      502: page_view Produktseite, view_item, add_to_cart Schrauben, view_cart
--      503: page_view Warenkorb, view_cart, purchase 2 x Schrauben (ohne add_to_cart)
--      504: page_view genau an der unteren Grenze (gehört NICHT dazu)
--      505: page_view eine Sekunde nach p_bis (gehört NICHT dazu)
--    Fenster B (Reihenfolge): p_bis = 2099-06-30
--      506: view_cart, add_to_cart, purchase (Warenkorb vor dem Hinzufügen)
--      507: in umgekehrter Reihenfolge eingetragen, folge stimmt
--    Fenster C (Betragsabweichung): p_bis = 2099-03-31
--      508: purchase 1 x Koffer mit falsch angezeigtem Betrag
-- =====================================================================
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

insert into public.statistik_ereignisse
  (ereignis_id, sitzung_id, folge, typ, seitenpfad, produkt_slug, menge,
   artikel_anzahl, wert_cent, wert_angezeigt_cent, bestell_id, bestell_slugs, bestell_mengen)
values
  -- 501
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000501', 1, 'page_view', '/index.html', null, null, null, null, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000501', 2, 'add_to_cart', null, 'akkuschrauber-w24-compact-18v', 1, null, null, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000501', 3, 'view_cart', null, null, null, 1, current_setting('test.w1')::integer, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000501', 4, 'purchase', null, null, null, null, null, current_setting('test.w1')::integer,
   '00000000-0000-4000-9000-000000000501', array['akkuschrauber-w24-compact-18v'], array[1]::smallint[]),
  -- 502
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000502', 1, 'page_view', '/produkte/schrauben-duebel-set-universal-w24-150-teilig.html', null, null, null, null, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000502', 2, 'view_item', null, 'schrauben-duebel-set-universal-w24-150-teilig', null, null, null, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000502', 3, 'add_to_cart', null, 'schrauben-duebel-set-universal-w24-150-teilig', 1, null, null, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000502', 4, 'view_cart', null, null, null, 1, 1980, null, null, null, null),
  -- 503
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000503', 1, 'page_view', '/warenkorb.html', null, null, null, null, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000503', 2, 'view_cart', null, null, null, 2, current_setting('test.w2')::integer, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000503', 3, 'purchase', null, null, null, null, null, current_setting('test.w2')::integer,
   '00000000-0000-4000-9000-000000000503', array['schrauben-duebel-set-universal-w24-150-teilig'], array[2]::smallint[]),
  -- 504, 505
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000504', 1, 'page_view', '/index.html', null, null, null, null, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000505', 1, 'page_view', '/index.html', null, null, null, null, null, null, null, null),
  -- 506
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000506', 1, 'view_cart', null, null, null, 0, 0, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000506', 2, 'add_to_cart', null, 'akkuschrauber-w24-compact-18v', 1, null, null, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000506', 3, 'purchase', null, null, null, null, null, current_setting('test.w1')::integer,
   '00000000-0000-4000-9000-000000000506', array['akkuschrauber-w24-compact-18v'], array[1]::smallint[]),
  -- 507: umgekehrte Eintragsreihenfolge (id), richtige folge
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000507', 4, 'purchase', null, null, null, null, null, current_setting('test.w1')::integer,
   '00000000-0000-4000-9000-000000000507', array['akkuschrauber-w24-compact-18v'], array[1]::smallint[]),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000507', 3, 'view_cart', null, null, null, 1, current_setting('test.w1')::integer, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000507', 2, 'add_to_cart', null, 'akkuschrauber-w24-compact-18v', 1, null, null, null, null, null, null),
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000507', 1, 'page_view', '/index.html', null, null, null, null, null, null, null, null),
  -- 508: angezeigter Betrag weicht um 100 Cent ab
  (gen_random_uuid(), '00000000-0000-4000-8000-000000000508', 1, 'purchase', null, null, null, null, null, current_setting('test.w3')::integer + 100,
   '00000000-0000-4000-9000-000000000508', array['werkzeugkoffer-w24-basic-45-teilig'], array[1]::smallint[]);

reset role;

-- Zeitpunkte setzen (nur hier, als postgres; über die API unmöglich).
update public.statistik_ereignisse
   set erfasst_am = timestamptz '2099-01-15 10:00+00' + folge * interval '1 minute'
 where sitzung_id in ('00000000-0000-4000-8000-000000000501',
                      '00000000-0000-4000-8000-000000000502',
                      '00000000-0000-4000-8000-000000000503');
-- Grenzen: knapp innerhalb und genau auf p_bis gehören dazu.
update public.statistik_ereignisse set erfasst_am = timestamptz '2099-01-02 00:00:01+00'
 where sitzung_id = '00000000-0000-4000-8000-000000000501' and folge = 1;
update public.statistik_ereignisse set erfasst_am = timestamptz '2099-01-31 00:00+00'
 where sitzung_id = '00000000-0000-4000-8000-000000000503' and folge = 2;
-- Grenzen: genau auf der unteren Grenze und nach p_bis gehören nicht dazu.
update public.statistik_ereignisse set erfasst_am = timestamptz '2099-01-02 00:00+00'
 where sitzung_id = '00000000-0000-4000-8000-000000000504';
update public.statistik_ereignisse set erfasst_am = timestamptz '2099-01-31 00:00:01+00'
 where sitzung_id = '00000000-0000-4000-8000-000000000505';
-- Fenster B: alle mit derselben Zeit, die Reihenfolge entscheidet folge.
update public.statistik_ereignisse set erfasst_am = timestamptz '2099-06-15 12:00+00'
 where sitzung_id in ('00000000-0000-4000-8000-000000000506', '00000000-0000-4000-8000-000000000507');
-- Fenster C
update public.statistik_ereignisse set erfasst_am = timestamptz '2099-03-15 12:00+00'
 where sitzung_id = '00000000-0000-4000-8000-000000000508';

do $$
begin
  if (select artikel_anzahl from public.statistik_ereignisse
       where sitzung_id = '00000000-0000-4000-8000-000000000503' and typ = 'purchase') <> 2 then
    raise exception 'TEST FEHLGESCHLAGEN: Artikelanzahl der Bestellung 503 falsch.';
  end if;
  if (select wert_cent from public.statistik_ereignisse
       where sitzung_id = '00000000-0000-4000-8000-000000000502' and typ = 'add_to_cart')
     <> current_setting('test.ps')::integer then
    raise exception 'TEST FEHLGESCHLAGEN: add_to_cart 502 ohne Serverwert.';
  end if;
end $$;

-- =====================================================================
-- 6. Admin: eintragen nein, ändern nein, lesen ja, auswerten ja, löschen ja
-- =====================================================================
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000599", "role": "authenticated"}', true);

do $$
declare
  n integer;
begin
  begin
    insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad)
    values (gen_random_uuid(), '00000000-0000-4000-8000-000000000512', 1, 'page_view', '/index.html');
    raise exception 'TEST FEHLGESCHLAGEN: Admin durfte ein Ereignis eintragen.';
  exception when insufficient_privilege then
    raise notice 'OK: Admin darf nicht eintragen (%)', sqlerrm;
  end;

  begin
    update public.statistik_ereignisse set wert_cent = 0
     where sitzung_id = '00000000-0000-4000-8000-000000000510';
    raise exception 'TEST FEHLGESCHLAGEN: Admin durfte Ereignisse ändern.';
  exception when insufficient_privilege then
    raise notice 'OK: Admin darf nicht ändern';
  end;

  begin
    perform privat.statistik_aufraeumen();
    raise exception 'TEST FEHLGESCHLAGEN: Admin durfte die Löschfunktion aufrufen.';
  exception when insufficient_privilege then
    raise notice 'OK: Admin darf die Löschfunktion nicht direkt aufrufen';
  end;

  begin
    truncate public.statistik_ereignisse;
    raise exception 'TEST FEHLGESCHLAGEN: Admin durfte die Tabelle leeren.';
  exception when insufficient_privilege then
    raise notice 'OK: Admin darf die Tabelle nicht leeren (truncate)';
  end;

  select count(*) into n from public.statistik_ereignisse
   where sitzung_id in ('00000000-0000-4000-8000-000000000510', '00000000-0000-4000-8000-000000000511');
  if n <> 8 then
    raise exception 'TEST FEHLGESCHLAGEN: Admin sieht % statt 8 Testzeilen.', n;
  end if;
  raise notice 'OK: Admin darf lesen';
end $$;

-- 6.1 Kennzahlen, Fenster A (Sollwerte aus datenmodell.md)
do $$
declare
  r record;
begin
  select * into r from public.statistik_kennzahlen(timestamptz '2099-01-31 00:00+00');
  if r.zeitraum_von <> timestamptz '2099-01-02 00:00+00' or r.zeitraum_bis <> timestamptz '2099-01-31 00:00+00' then
    raise exception 'TEST FEHLGESCHLAGEN: Zeitraum falsch: % bis %', r.zeitraum_von, r.zeitraum_bis;
  end if;
  if r.sitzungen <> 3 or r.seitenaufrufe <> 3 or r.produktansichten <> 1
     or r.sitzungen_mit_warenkorb <> 2 or r.sitzungen_mit_bestellung <> 2 or r.sitzungen_mit_abbruch <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Grundzahlen falsch: %', r;
  end if;
  if r.warenkorbquote <> 66.7 or r.bestellquote <> 66.7 or r.abbruchquote <> 50.0 then
    raise exception 'TEST FEHLGESCHLAGEN: Quoten falsch: % / % / %', r.warenkorbquote, r.bestellquote, r.abbruchquote;
  end if;
  if r.demo_bestellungen <> 2
     or r.demo_umsatz_cent <> current_setting('test.w1')::bigint + current_setting('test.w2')::bigint
     or r.bestellungen_mit_abweichung <> 0 then
    raise exception 'TEST FEHLGESCHLAGEN: Bestellungen/Umsatz/Abweichung falsch: % / % / %',
      r.demo_bestellungen, r.demo_umsatz_cent, r.bestellungen_mit_abweichung;
  end if;
  raise notice 'OK: acht Kennzahlen (Fenster A, inkl. Bestellung ohne add_to_cart und Fenstergrenzen)';
end $$;

-- 6.2 Trichter, Fenster A: 3 / 2 / 2 / 1
do $$
begin
  if (select array_agg(sitzungen order by stufe) from public.statistik_trichter(timestamptz '2099-01-31 00:00+00'))
     is distinct from array[3, 2, 2, 1]::bigint[] then
    raise exception 'TEST FEHLGESCHLAGEN: Trichter Fenster A falsch.';
  end if;
  if (select array_agg(anteil_start order by stufe) from public.statistik_trichter(timestamptz '2099-01-31 00:00+00'))
     is distinct from array[100.0, 66.7, 66.7, 33.3]::numeric[] then
    raise exception 'TEST FEHLGESCHLAGEN: Trichter Anteil am Start falsch.';
  end if;
  if (select array_agg(anteil_vorstufe order by stufe) from public.statistik_trichter(timestamptz '2099-01-31 00:00+00'))
     is distinct from array[null, 66.7, 100.0, 50.0]::numeric[] then
    raise exception 'TEST FEHLGESCHLAGEN: Trichter Anteil an der Vorstufe falsch.';
  end if;
  raise notice 'OK: Trichter Fenster A 3/2/2/1';
end $$;

-- 6.3 Trichter, Fenster B: Reihenfolge nach folge, nicht nach id: 2 / 2 / 1 / 1
do $$
begin
  if (select array_agg(sitzungen order by stufe) from public.statistik_trichter(timestamptz '2099-06-30 00:00+00'))
     is distinct from array[2, 2, 1, 1]::bigint[] then
    raise exception 'TEST FEHLGESCHLAGEN: Trichter Fenster B (Reihenfolge) falsch.';
  end if;
  raise notice 'OK: Trichter beachtet die Reihenfolge (folge) der Ereignisse';
end $$;

-- 6.4 Gegenüberstellung, Fenster A
do $$
begin
  if (select array_agg(ereignistyp order by reihenfolge) from public.statistik_ereignisse_uebersicht(timestamptz '2099-01-31 00:00+00'))
     is distinct from array['page_view', 'view_item', 'add_to_cart', 'remove_from_cart', 'view_cart', 'purchase'] then
    raise exception 'TEST FEHLGESCHLAGEN: Gegenüberstellung: Typen oder Reihenfolge falsch.';
  end if;
  if (select array_agg(ereignisse order by reihenfolge) from public.statistik_ereignisse_uebersicht(timestamptz '2099-01-31 00:00+00'))
     is distinct from array[3, 1, 2, 0, 3, 2]::bigint[]
     or (select array_agg(sitzungen order by reihenfolge) from public.statistik_ereignisse_uebersicht(timestamptz '2099-01-31 00:00+00'))
     is distinct from array[3, 1, 2, 0, 3, 2]::bigint[] then
    raise exception 'TEST FEHLGESCHLAGEN: Gegenüberstellung: Anzahlen falsch.';
  end if;
  raise notice 'OK: Gegenüberstellung Fenster A';
end $$;

-- 6.5 Produktauswertung, Fenster A
do $$
begin
  if not exists (select 1 from public.statistik_produkte(timestamptz '2099-01-31 00:00+00')
                  where kennung = 'akkuschrauber-w24-compact-18v'
                    and (ansichten, sitzungen_mit_ansicht, warenkorb_zugaenge, hinzugefuegte_stueck, bestellte_stueck)
                        = (0::bigint, 0::bigint, 1::bigint, 1::bigint, 1::bigint)) then
    raise exception 'TEST FEHLGESCHLAGEN: Produktauswertung Akkuschrauber falsch.';
  end if;
  if not exists (select 1 from public.statistik_produkte(timestamptz '2099-01-31 00:00+00')
                  where kennung = 'werkzeugkoffer-w24-basic-45-teilig'
                    and (ansichten, sitzungen_mit_ansicht, warenkorb_zugaenge, hinzugefuegte_stueck, bestellte_stueck)
                        = (0::bigint, 0::bigint, 0::bigint, 0::bigint, 0::bigint)) then
    raise exception 'TEST FEHLGESCHLAGEN: Produktauswertung Werkzeugkoffer falsch.';
  end if;
  if not exists (select 1 from public.statistik_produkte(timestamptz '2099-01-31 00:00+00')
                  where kennung = 'schrauben-duebel-set-universal-w24-150-teilig'
                    and (ansichten, sitzungen_mit_ansicht, warenkorb_zugaenge, hinzugefuegte_stueck, bestellte_stueck)
                        = (1::bigint, 1::bigint, 1::bigint, 1::bigint, 2::bigint)) then
    raise exception 'TEST FEHLGESCHLAGEN: Produktauswertung Schrauben-Set falsch.';
  end if;
  if exists (select 1 from public.statistik_produkte(timestamptz '2099-01-31 00:00+00')
              where kennung not in ('akkuschrauber-w24-compact-18v', 'werkzeugkoffer-w24-basic-45-teilig',
                                    'schrauben-duebel-set-universal-w24-150-teilig')
                and ansichten + sitzungen_mit_ansicht + warenkorb_zugaenge + hinzugefuegte_stueck + bestellte_stueck > 0) then
    raise exception 'TEST FEHLGESCHLAGEN: Produktauswertung zeigt Werte für andere Produkte.';
  end if;
  if (select count(*) from public.statistik_produkte(timestamptz '2099-01-31 00:00+00'))
     <> (select count(*) from public.produkte) then
    raise exception 'TEST FEHLGESCHLAGEN: Produktauswertung listet nicht alle Produkte.';
  end if;
  raise notice 'OK: Produktauswertung Fenster A';
end $$;

-- 6.6 Betragsabweichung, Fenster C: Umsatz nur mit dem Serverwert
do $$
declare
  r record;
begin
  select * into r from public.statistik_kennzahlen(timestamptz '2099-03-31 00:00+00');
  if r.demo_bestellungen <> 1 or r.bestellungen_mit_abweichung <> 1
     or r.demo_umsatz_cent <> current_setting('test.w3')::bigint then
    raise exception 'TEST FEHLGESCHLAGEN: Betragsabweichung falsch ausgewertet: %', r;
  end if;
  -- Bestellung ohne vorheriges add_to_cart: zählt als Bestellung, nicht als Abbruch
  if r.sitzungen_mit_warenkorb <> 0 or r.abbruchquote is not null or r.bestellquote <> 100.0 then
    raise exception 'TEST FEHLGESCHLAGEN: Bestellung ohne add_to_cart falsch ausgewertet: %', r;
  end if;
  raise notice 'OK: Betragsabweichung wird gezählt, Umsatz nur mit Serverwert';
end $$;

-- 6.7 Leere Daten: keine Division durch 0
do $$
declare
  r record;
begin
  select * into r from public.statistik_kennzahlen(timestamptz '2098-06-30 00:00+00');
  if r.sitzungen <> 0 or r.seitenaufrufe <> 0 or r.produktansichten <> 0
     or r.warenkorbquote is not null or r.bestellquote is not null or r.abbruchquote is not null
     or r.demo_bestellungen <> 0 or r.demo_umsatz_cent <> 0 or r.bestellungen_mit_abweichung <> 0 then
    raise exception 'TEST FEHLGESCHLAGEN: Kennzahlen bei leeren Daten falsch: %', r;
  end if;
  if (select array_agg(sitzungen order by stufe) from public.statistik_trichter(timestamptz '2098-06-30 00:00+00'))
     is distinct from array[0, 0, 0, 0]::bigint[]
     or exists (select 1 from public.statistik_trichter(timestamptz '2098-06-30 00:00+00')
                 where anteil_start is not null or anteil_vorstufe is not null) then
    raise exception 'TEST FEHLGESCHLAGEN: Trichter bei leeren Daten falsch.';
  end if;
  if (select count(*) from public.statistik_ereignisse_uebersicht(timestamptz '2098-06-30 00:00+00')
       where ereignisse = 0 and sitzungen = 0) <> 6 then
    raise exception 'TEST FEHLGESCHLAGEN: Gegenüberstellung bei leeren Daten falsch.';
  end if;
  if exists (select 1 from public.statistik_produkte(timestamptz '2098-06-30 00:00+00')
              where ansichten + sitzungen_mit_ansicht + warenkorb_zugaenge + hinzugefuegte_stueck + bestellte_stueck <> 0) then
    raise exception 'TEST FEHLGESCHLAGEN: Produktauswertung bei leeren Daten falsch.';
  end if;
  raise notice 'OK: leere Daten ohne Fehler (Quoten NULL, Anzahlen 0)';
end $$;

-- 6.8 p_bis leer wird abgelehnt
do $$
declare
  f text;
begin
  foreach f in array array['statistik_kennzahlen', 'statistik_trichter', 'statistik_ereignisse_uebersicht', 'statistik_produkte'] loop
    begin
      execute format('select * from public.%I(null)', f);
      raise exception 'TEST FEHLGESCHLAGEN: % nimmt p_bis = NULL an.', f;
    exception when invalid_parameter_value then
      raise notice 'OK: % lehnt p_bis = NULL ab', f;
    end;
  end loop;
end $$;

-- 6.9 Admin darf löschen (gezielt eine Zeile)
do $$
declare
  n integer;
begin
  delete from public.statistik_ereignisse where ereignis_id = '00000000-0000-4000-a000-000000000510';
  get diagnostics n = row_count;
  if n <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Admin konnte nicht löschen (% Zeilen).', n;
  end if;
  raise notice 'OK: Admin darf löschen';
end $$;

reset role;

-- =====================================================================
-- 7. Mengenbremsen
-- =====================================================================

-- 7.1 Höchstens 200 Ereignisse je Sitzung
insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad)
select gen_random_uuid(), '00000000-0000-4000-8000-0000000005b0', g, 'page_view', '/index.html'
  from generate_series(1, 200) g;

-- 7.2 Höchstens 5 Demo-Bestellungen je Sitzung
insert into public.statistik_ereignisse
  (ereignis_id, sitzung_id, folge, typ, wert_angezeigt_cent, bestell_id, bestell_slugs, bestell_mengen)
select gen_random_uuid(), '00000000-0000-4000-8000-0000000005c0', g, 'purchase', 0,
       ('00000000-0000-4000-9000-0000000005c' || g)::uuid,
       array['schrauben-duebel-set-universal-w24-150-teilig'], array[1]::smallint[]
  from generate_series(1, 5) g;

set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
begin
  begin
    insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad)
    values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005b0', 201, 'page_view', '/index.html');
    raise exception 'TEST FEHLGESCHLAGEN: Ereignis 201 einer Sitzung wurde angenommen.';
  exception when raise_exception then
    if sqlerrm not like '%je Sitzung%' then raise; end if;
    raise notice 'OK: Bremse je Sitzung (%)', sqlerrm;
  end;
  begin
    insert into public.statistik_ereignisse
      (ereignis_id, sitzung_id, folge, typ, wert_angezeigt_cent, bestell_id, bestell_slugs, bestell_mengen)
    values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005c0', 6, 'purchase', 0,
            '00000000-0000-4000-9000-0000000005c6', array['schrauben-duebel-set-universal-w24-150-teilig'], array[1]::smallint[]);
    raise exception 'TEST FEHLGESCHLAGEN: Bestellung 6 einer Sitzung wurde angenommen.';
  exception when raise_exception then
    if sqlerrm not like '%Demo-Bestellungen%' then raise; end if;
    raise notice 'OK: Bremse für Demo-Bestellungen (%)', sqlerrm;
  end;
end $$;

reset role;

-- =====================================================================
-- 8. Löschfunktion: älter als 29 Tage weg, jünger bleibt, 2099 bleibt
-- =====================================================================
insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad)
values ('00000000-0000-4000-a000-0000000005d1', '00000000-0000-4000-8000-0000000005d0', 1, 'page_view', '/index.html'),
       ('00000000-0000-4000-a000-0000000005d2', '00000000-0000-4000-8000-0000000005d0', 2, 'page_view', '/index.html');
update public.statistik_ereignisse set erfasst_am = now() - interval '29 days 1 minute'
 where ereignis_id = '00000000-0000-4000-a000-0000000005d1';
update public.statistik_ereignisse set erfasst_am = now() - interval '28 days'
 where ereignis_id = '00000000-0000-4000-a000-0000000005d2';

do $$
declare
  n bigint;
begin
  n := privat.statistik_aufraeumen();
  if n < 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Löschfunktion hat nichts gelöscht.';
  end if;
  if exists (select 1 from public.statistik_ereignisse where ereignis_id = '00000000-0000-4000-a000-0000000005d1') then
    raise exception 'TEST FEHLGESCHLAGEN: Ein über 29 Tage altes Ereignis wurde nicht gelöscht.';
  end if;
  if not exists (select 1 from public.statistik_ereignisse where ereignis_id = '00000000-0000-4000-a000-0000000005d2') then
    raise exception 'TEST FEHLGESCHLAGEN: Ein 28 Tage altes Ereignis wurde gelöscht.';
  end if;
  if exists (select 1 from public.statistik_ereignisse where erfasst_am < now() - interval '29 days') then
    raise exception 'TEST FEHLGESCHLAGEN: Nach der Löschung gibt es noch Ereignisse älter als 29 Tage.';
  end if;
  if (select count(*) from public.statistik_ereignisse where erfasst_am >= timestamptz '2099-01-01 00:00+00') <> 21 then
    raise exception 'TEST FEHLGESCHLAGEN: Die Löschfunktion hat Testdaten aus 2099 verändert.';
  end if;
  raise notice 'OK: Löschfunktion (% Zeilen gelöscht, inklusive echter alter Zeilen, die das ROLLBACK zurückholt)', n;
end $$;

-- =====================================================================
-- 9. Stundenbremse: bis 1000 auffüllen, dann wird abgelehnt
--    (zuletzt, weil danach in dieser Transaktion nichts mehr eingetragen
--    werden kann)
-- =====================================================================
do $$
declare
  v_jetzt integer;
  v_fehlt integer;
begin
  select count(*) into v_jetzt from public.statistik_ereignisse
   where erfasst_am > now() - interval '1 hour' and erfasst_am <= now();
  v_fehlt := 1000 - v_jetzt;
  if v_fehlt < 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Grenze ist schon erreicht (%), Test nicht aussagekräftig.', v_jetzt;
  end if;

  -- Je Testsitzung höchstens 150 Ereignisse (unter der Sitzungsbremse).
  insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad)
  select gen_random_uuid(), ('00000000-0000-4000-8000-0000000005a' || (g / 150))::uuid,
         g % 150 + 1, 'page_view', '/index.html'
    from generate_series(0, v_fehlt - 1) g;

  if (select count(*) from public.statistik_ereignisse
       where erfasst_am > now() - interval '1 hour' and erfasst_am <= now()) <> 1000 then
    raise exception 'TEST FEHLGESCHLAGEN: Auffüllen bis 1000 hat nicht geklappt.';
  end if;
end $$;

set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
begin
  insert into public.statistik_ereignisse (ereignis_id, sitzung_id, folge, typ, seitenpfad)
  values (gen_random_uuid(), '00000000-0000-4000-8000-0000000005af', 1, 'page_view', '/index.html');
  raise exception 'TEST FEHLGESCHLAGEN: Ereignis 1001 der Stunde wurde angenommen.';
exception when raise_exception then
  if sqlerrm not like '%je Stunde%' then raise; end if;
  raise notice 'OK: Stundenbremse (%)', sqlerrm;
end $$;

reset role;

-- =====================================================================
-- Ende: Merker setzen, alles zurücknehmen, Ergebnis melden
-- =====================================================================

-- Letzter Befehl in der Transaktion: Merker setzen (Sitzungssperre).
-- Nach einem Fehler ist die Transaktion abgebrochen, dieser Befehl wird
-- dann nicht ausgeführt und der Merker fehlt.
do $$
begin
  if not pg_try_advisory_lock(24, 505) then
    raise exception 'TEST FEHLGESCHLAGEN: Merker nicht setzbar. Läuft gleichzeitig ein zweiter Testlauf?';
  end if;
end $$;

rollback;

-- Die Meldung hängt vom Merker ab, nicht davon, ob diese Zeile erreicht
-- wird. pg_advisory_unlock gibt den Merker frei und liefert true nur, wenn
-- er gesetzt war (sonst zusätzlich eine harmlose WARNING).
select case when pg_advisory_unlock(24, 505)
            then 'Alle Statistik-Tests bestanden. Alle Testdaten wurden zurückgenommen (rollback). Hinweis: Zähler für neue ids sind weitergelaufen.'
            else 'FEHLER: Die Statistik-Tests sind NICHT vollständig durchgelaufen. Bitte die Fehlermeldung weiter oben lesen. Testdaten wurden zurückgenommen.'
       end as ergebnis;
