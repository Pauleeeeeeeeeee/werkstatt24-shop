-- =====================================================================
-- WERKSTATT24 – Test für das CMS (Bildkatalog, Seitentexte, Entwurf,
-- Veröffentlichen, Zurückziehen)
-- Quelle: datenmodell.md, Abschnitt "CMS in Supabase (Erweiterung)".
--
-- Was macht dieses Skript?
--   Es arbeitet in EINER Transaktion und nimmt am Ende alles zurück
--   (ROLLBACK). Es prüft:
--     1. Besucher (anon) lesen Bildkatalog und Seitentexte, sehen keine
--        Entwürfe und dürfen nichts schreiben,
--     2. ein Kunde sieht keine Entwürfe und ändert nichts (auch keine
--        Seitentexte, kein Bild, kein Produkt),
--     3. ein Admin
--        - legt Produkte nur als Entwurf an,
--        - kann nur Bilder aus dem Katalog wählen,
--        - kann erst veröffentlichen, wenn Bild, „Das ist dabei“,
--          2 bis 3 × „Dafür eignet es sich“, „Gut zu wissen“ und
--          technische Daten vorhanden sind,
--        - kann einem veröffentlichten Produkt das Bild nicht wegnehmen,
--        - ändert Seitentexte nur gültig und nur den Inhalt,
--        - darf den Bildkatalog nicht ändern,
--     4. Veröffentlichen macht das Produkt für Besucher sichtbar,
--        Zurückziehen wieder unsichtbar,
--     5. Anlegen als postgres (wie seed.sql) ist nicht betroffen, und der
--        Standardwert von ist_aktiv ist false.
--
-- Ergebnis:
--   * Alles in Ordnung: Am Ende erscheint "Alle CMS-Tests bestanden".
--   * Ein Test schlägt fehl: Abbruch mit "TEST FEHLGESCHLAGEN: …".
--
-- Hinweise zum Ablauf:
--   * Voraussetzung: schema.sql, seed.sql und cms.sql wurden ausgeführt.
--   * Immer das GANZE Skript ausführen, nie nur einen markierten Teil.
--   * Am Ende steht ROLLBACK. Alle Testdaten werden zurückgenommen, auch
--     wenn ein Test fehlschlägt. Die Seitentexte und Produkte bleiben
--     unverändert.
--   * Nach einem Fehler meldet der Editor eventuell "current transaction
--     is aborted". Dann einmal nur "rollback;" ausführen.
--   * Zähler für neue ids laufen trotz ROLLBACK weiter (akzeptiert, etwa
--     5 ids in produkte, 10 in produkt_infos, 2 in produkt_daten).
--   * Fehlercodes: 42501 = keine Berechtigung (Recht oder RLS),
--     23514 = Prüfregel oder Veröffentlichungsprüfung, 23503 = Verweis
--     auf ein Bild, das es nicht gibt.
--   * Die Erfolgsmeldung hängt an einer Sitzungssperre (advisory lock
--     24/708) als Merker, wie in chat-test.sql.
--
-- Feste, erkennbare Testdaten:
--   * Testkonten 00000000-0000-4000-8000-000000000891 (Kunde),
--                00000000-0000-4000-8000-000000000899 (Admin),
--                E-Mails cms-test-…@example.com
--   * Produkte mit slug cms-test-… und Namen „CMS-Test …“
--
-- Was dieser Test NICHT prüft: echte Anfragen über die REST-Schnittstelle
-- (hier nur mit "set local role" nachgestellt), die Admin-Oberfläche und
-- die Shopseiten (folgen in den nächsten Etappen), den Security Advisor.
-- Alle Testdaten sind erfunden.
-- =====================================================================

-- Merker für die Erfolgsmeldung: Reste früherer Läufe freigeben.
do $$
begin
  while exists (select 1 from pg_locks
                 where locktype = 'advisory' and pid = pg_backend_pid()
                   and classid = 24 and objid = 708 and objsubid = 2) loop
    perform pg_advisory_unlock(24, 708);
  end loop;
end $$;

begin;

-- =====================================================================
-- 0. Vorbereitung als postgres
-- =====================================================================
do $$
begin
  if to_regclass('public.bilder') is null
     or to_regclass('public.seitentexte') is null
     or to_regprocedure('privat.pruefe_veroeffentlichung()') is null
     or to_regprocedure('privat.produkt_fehlende_angaben(bigint)') is null then
    raise exception 'TEST FEHLGESCHLAGEN: Bitte zuerst cms.sql ausführen.';
  end if;
  if exists (select 1 from public.produkte where slug like 'cms-test-%' or name like 'CMS-Test%') then
    raise exception 'TEST FEHLGESCHLAGEN: Es gibt schon Produkte mit cms-test im slug oder Namen.';
  end if;
  if exists (select 1 from auth.users
              where id in ('00000000-0000-4000-8000-000000000891', '00000000-0000-4000-8000-000000000899')
                 or email like 'cms-test-%@example.com') then
    raise exception 'TEST FEHLGESCHLAGEN: Die Testkonten gibt es schon.';
  end if;
end $$;

-- Testkonten: ein Kunde und ein Admin (erfundene Daten).
insert into auth.users (instance_id, id, aud, role, email,
                        raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000'::uuid, v.id::uuid,
       'authenticated', 'authenticated', v.email, '{}'::jsonb, v.meta, now(), now()
  from (values
    ('00000000-0000-4000-8000-000000000891', 'cms-test-kunde@example.com',
       jsonb_build_object('vorname', 'Test', 'nachname', 'Kundin')),
    ('00000000-0000-4000-8000-000000000899', 'cms-test-admin@example.com',
       '{}'::jsonb)
  ) as v (id, email, meta);
insert into public.admins (user_id) values ('00000000-0000-4000-8000-000000000899');

-- Ein Entwurf, angelegt wie im SQL-Editor (ohne ist_aktiv: Standardwert).
do $$
declare
  v_id bigint;
begin
  insert into public.produkte (slug, name, kurzbeschreibung, beschreibung, preis_cent, lagerbestand)
  values ('cms-test-entwurf', 'CMS-Test Entwurf', 'Nur für den Test.', 'Nur für den Test.', 990, 5)
  returning id into v_id;
  if (select ist_aktiv from public.produkte where id = v_id) then
    raise exception 'TEST FEHLGESCHLAGEN: Ein neues Produkt ist ohne Angabe sofort veröffentlicht (Standardwert nicht false).';
  end if;
  perform set_config('test.entwurf', v_id::text, true);
  raise notice 'OK: Standardwert von ist_aktiv ist false (Entwurf)';
end $$;

-- =====================================================================
-- 1. Besucher (anon)
-- =====================================================================
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
declare
  f record;
begin
  if (select count(*) from public.bilder) < 3 or (select count(*) from public.seitentexte) <> 9 then
    raise exception 'TEST FEHLGESCHLAGEN: anon liest Bildkatalog oder Seitentexte nicht vollständig.';
  end if;
  if exists (select 1 from public.produkte where slug = 'cms-test-entwurf') then
    raise exception 'TEST FEHLGESCHLAGEN: anon sieht einen Entwurf.';
  end if;
  raise notice 'OK: anon liest Bilder und Seitentexte, sieht keinen Entwurf';

  for f in
    select * from (values
      ('Bild anlegen',          $q$insert into public.bilder (datei, alt_text, breite, hoehe, nachweis_anker) values ('cms-test.webp', 'Test', 400, 300, 'bild-test')$q$),
      ('Bild ändern',           $q$update public.bilder set alt_text = 'Geändert'$q$),
      ('Bild löschen',          $q$delete from public.bilder$q$),
      ('Seitentext anlegen',    $q$insert into public.seitentexte (schluessel, inhalt) values ('start_titel', 'Gehackt')$q$),
      ('Seitentext ändern',     $q$update public.seitentexte set inhalt = 'Gehackt'$q$),
      ('Seitentext löschen',    $q$delete from public.seitentexte$q$),
      ('Produktbild ändern',    $q$update public.produkte set bild_datei = null$q$),
      ('Produkt anlegen',       $q$insert into public.produkte (slug, name, kurzbeschreibung, beschreibung, preis_cent) values ('cms-test-anon', 'CMS-Test Anon', 'Test.', 'Test.', 100)$q$)
    ) as v (name, befehl)
  loop
    begin
      execute f.befehl;
      raise exception 'TEST FEHLGESCHLAGEN: anon: "%" war erlaubt.', f.name;
    exception when others then
      if sqlerrm like 'TEST FEHLGESCHLAGEN%' then raise; end if;
      if sqlstate <> '42501' then
        raise exception 'TEST FEHLGESCHLAGEN: anon: "%" – erwartet 42501, erhalten % (%).', f.name, sqlstate, sqlerrm;
      end if;
      raise notice 'OK: anon: % abgelehnt (%)', f.name, sqlstate;
    end;
  end loop;
end $$;

reset role;

-- =====================================================================
-- 2. Kunde (angemeldet, kein Admin)
-- =====================================================================
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000891", "role": "authenticated"}', true);

do $$
declare
  n integer;
  f record;
begin
  if (select count(*) from public.seitentexte) <> 9 then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde liest die Seitentexte nicht.';
  end if;
  if exists (select 1 from public.produkte where slug = 'cms-test-entwurf') then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde sieht einen Entwurf.';
  end if;

  -- Ändern ohne Admin-Recht: RLS lässt keine Zeile zu (0 Zeilen, kein Fehler).
  update public.seitentexte set inhalt = 'Vom Kunden geändert' where schluessel = 'start_titel';
  get diagnostics n = row_count;
  if n <> 0 then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde konnte einen Seitentext ändern.';
  end if;
  update public.produkte set bild_datei = null;
  get diagnostics n = row_count;
  if n <> 0 then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde konnte ein Produktbild ändern.';
  end if;
  raise notice 'OK: Kunde sieht keinen Entwurf und ändert weder Seitentexte noch Produktbilder (RLS, 0 Zeilen)';

  for f in
    select * from (values
      ('Bild anlegen',          $q$insert into public.bilder (datei, alt_text, breite, hoehe, nachweis_anker) values ('cms-test.webp', 'Test', 400, 300, 'bild-test')$q$),
      ('Bild ändern',           $q$update public.bilder set alt_text = 'Geändert'$q$),
      ('Seitentext anlegen',    $q$insert into public.seitentexte (schluessel, inhalt) values ('start_titel', 'Gehackt')$q$),
      ('Schlüssel ändern',      $q$update public.seitentexte set schluessel = 'service_titel'$q$),
      ('Seitentext löschen',    $q$delete from public.seitentexte$q$),
      ('Produkt anlegen (RLS)', $q$insert into public.produkte (slug, name, kurzbeschreibung, beschreibung, preis_cent) values ('cms-test-kunde', 'CMS-Test Kunde', 'Test.', 'Test.', 100)$q$)
    ) as v (name, befehl)
  loop
    begin
      execute f.befehl;
      raise exception 'TEST FEHLGESCHLAGEN: Kunde: "%" war erlaubt.', f.name;
    exception when others then
      if sqlerrm like 'TEST FEHLGESCHLAGEN%' then raise; end if;
      if sqlstate <> '42501' then
        raise exception 'TEST FEHLGESCHLAGEN: Kunde: "%" – erwartet 42501, erhalten % (%).', f.name, sqlstate, sqlerrm;
      end if;
      raise notice 'OK: Kunde: % abgelehnt (%)', f.name, sqlstate;
    end;
  end loop;
end $$;

reset role;

-- =====================================================================
-- 3. Admin: anlegen, Bild wählen, veröffentlichen, Seitentexte
-- =====================================================================
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000899", "role": "authenticated"}', true);

do $$
declare
  v_id bigint;
  v_einsatz4 bigint;
  n integer;
  f record;
begin
  if not exists (select 1 from public.produkte where slug = 'cms-test-entwurf') then
    raise exception 'TEST FEHLGESCHLAGEN: Admin sieht den Entwurf nicht.';
  end if;
  raise notice 'OK: Admin sieht Entwürfe';

  -- 3.1 Sofort veröffentlicht anlegen: abgelehnt.
  begin
    insert into public.produkte (slug, name, kurzbeschreibung, beschreibung, preis_cent, ist_aktiv)
    values ('cms-test-sofort', 'CMS-Test Sofort', 'Test.', 'Test.', 100, true);
    raise exception 'TEST FEHLGESCHLAGEN: Admin konnte ein Produkt sofort veröffentlicht anlegen.';
  exception when check_violation then
    if sqlerrm not like '%Entwurf%' then raise; end if;
    raise notice 'OK: Anlegen nur als Entwurf (%)', sqlerrm;
  end;

  -- 3.2 Entwurf anlegen (ohne Bild).
  insert into public.produkte (slug, name, kurzbeschreibung, beschreibung, preis_cent, lagerbestand)
  values ('cms-test-neu', 'CMS-Test Neu', 'Ein Testprodukt.', 'Nur für den Test.', 1990, 7)
  returning id into v_id;
  perform set_config('test.neu', v_id::text, true);
  if (select ist_aktiv from public.produkte where id = v_id) then
    raise exception 'TEST FEHLGESCHLAGEN: Der neue Entwurf ist veröffentlicht.';
  end if;
  raise notice 'OK: Admin legt einen Entwurf an';

  -- 3.3 Veröffentlichen ohne Bild: abgelehnt.
  begin
    update public.produkte set ist_aktiv = true where id = v_id;
    raise exception 'TEST FEHLGESCHLAGEN: Veröffentlichen ohne Bild war möglich.';
  exception when check_violation then
    if sqlerrm not like '%Bild%' then raise; end if;
    raise notice 'OK: ohne Bild nicht veröffentlicht (%)', sqlerrm;
  end;

  -- 3.4 Bild, das es im Katalog nicht gibt: abgelehnt.
  begin
    update public.produkte set bild_datei = 'gibt-es-nicht.webp' where id = v_id;
    raise exception 'TEST FEHLGESCHLAGEN: Ein Bild außerhalb des Katalogs wurde angenommen.';
  exception when foreign_key_violation then
    raise notice 'OK: nur Bilder aus dem Katalog (%)', sqlstate;
  end;

  -- 3.5 Bild aus dem Katalog: erlaubt.
  update public.produkte set bild_datei = 'werkzeugkoffer-w24-basic-45-teilig.webp' where id = v_id;
  get diagnostics n = row_count;
  if n <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Admin kann kein Bild wählen.';
  end if;

  -- 3.6 Veröffentlichen ohne Listen und technische Daten: abgelehnt,
  --     die Meldung nennt alle vier fehlenden Angaben.
  begin
    update public.produkte set ist_aktiv = true where id = v_id;
    raise exception 'TEST FEHLGESCHLAGEN: Veröffentlichen ohne Listen war möglich.';
  exception when check_violation then
    if sqlerrm not like '%Das ist dabei%' or sqlerrm not like '%Dafür eignet es sich%'
       or sqlerrm not like '%Gut zu wissen%' or sqlerrm not like '%technische Angabe%' then
      raise exception 'TEST FEHLGESCHLAGEN: Unvollständige Fehlermeldung: %', sqlerrm;
    end if;
    raise notice 'OK: ohne Listen nicht veröffentlicht (%)', sqlerrm;
  end;

  -- 3.7 Listen anlegen, aber 4 × „Dafür eignet es sich“: abgelehnt.
  insert into public.produkt_infos (produkt_id, art, position, inhalt) values
    (v_id, 'lieferumfang', 1, 'Testteil'),
    (v_id, 'einsatz', 1, 'Testeinsatz 1'),
    (v_id, 'einsatz', 2, 'Testeinsatz 2'),
    (v_id, 'einsatz', 3, 'Testeinsatz 3'),
    (v_id, 'hinweis', 1, 'Testhinweis');
  insert into public.produkt_infos (produkt_id, art, position, inhalt)
  values (v_id, 'einsatz', 4, 'Testeinsatz 4') returning id into v_einsatz4;
  insert into public.produkt_daten (produkt_id, position, bezeichnung, wert)
  values (v_id, 1, 'Marke', 'W24');
  begin
    update public.produkte set ist_aktiv = true where id = v_id;
    raise exception 'TEST FEHLGESCHLAGEN: Veröffentlichen mit 4 Einsatzbeispielen war möglich.';
  exception when check_violation then
    if sqlerrm not like '%2 bis 3%' or sqlerrm like '%Das ist dabei%' then
      raise exception 'TEST FEHLGESCHLAGEN: Unerwartete Fehlermeldung: %', sqlerrm;
    end if;
    raise notice 'OK: mehr als 3 Einsatzbeispiele abgelehnt (%)', sqlerrm;
  end;

  -- 3.8 Vollständig: veröffentlichen klappt.
  delete from public.produkt_infos where id = v_einsatz4;
  update public.produkte set ist_aktiv = true where id = v_id;
  get diagnostics n = row_count;
  if n <> 1 or not (select ist_aktiv from public.produkte where id = v_id) then
    raise exception 'TEST FEHLGESCHLAGEN: Ein vollständiges Produkt ließ sich nicht veröffentlichen.';
  end if;
  raise notice 'OK: vollständiges Produkt veröffentlicht';

  -- 3.9 Veröffentlichtes Produkt ohne Bild: abgelehnt.
  begin
    update public.produkte set bild_datei = null where id = v_id;
    raise exception 'TEST FEHLGESCHLAGEN: Einem veröffentlichten Produkt ließ sich das Bild wegnehmen.';
  exception when check_violation then
    raise notice 'OK: veröffentlichtes Produkt behält sein Bild (%)', sqlerrm;
  end;

  -- 3.10 Preisänderung an einem veröffentlichten Produkt: erlaubt.
  update public.produkte set preis_cent = 2490 where id = v_id;
  get diagnostics n = row_count;
  if n <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Preisänderung an einem veröffentlichten Produkt nicht möglich.';
  end if;
  raise notice 'OK: Änderung an veröffentlichtem Produkt möglich';

  -- 3.11 Seitentext ändern: erlaubt, geaendert_am setzt der Server.
  update public.seitentexte set inhalt = 'CMS-Test: neue Unterzeile.' where schluessel = 'start_unterzeile';
  get diagnostics n = row_count;
  if n <> 1 or (select geaendert_am from public.seitentexte where schluessel = 'start_unterzeile') <> now() then
    raise exception 'TEST FEHLGESCHLAGEN: Admin kann einen Seitentext nicht ändern oder geaendert_am fehlt.';
  end if;
  raise notice 'OK: Admin ändert einen Seitentext, geaendert_am vom Server';

  -- 3.12 Ungültige Seitentexte und verbotene Zugriffe.
  for f in
    select * from (values
      ('leerer Text',            $q$update public.seitentexte set inhalt = '' where schluessel = 'service_1_text'$q$, '23514'),
      ('Zeilenumbruch',          $q$update public.seitentexte set inhalt = 'Zeile 1' || chr(10) || 'Zeile 2' where schluessel = 'service_1_text'$q$, '23514'),
      ('Leerzeichen am Rand',    $q$update public.seitentexte set inhalt = ' Text' where schluessel = 'service_1_text'$q$, '23514'),
      ('Titel über 120 Zeichen', $q$update public.seitentexte set inhalt = repeat('x', 121) where schluessel = 'service_1_titel'$q$, '23514'),
      ('Text über 200 Zeichen',  $q$update public.seitentexte set inhalt = repeat('x', 201) where schluessel = 'service_1_text'$q$, '23514'),
      ('Schlüssel ändern',       $q$update public.seitentexte set schluessel = 'service_titel' where schluessel = 'start_titel'$q$, '42501'),
      ('geaendert_am setzen',    $q$update public.seitentexte set geaendert_am = now()$q$, '42501'),
      ('Seitentext anlegen',     $q$insert into public.seitentexte (schluessel, inhalt) values ('neuer_text', 'Test')$q$, '42501'),
      ('Seitentext löschen',     $q$delete from public.seitentexte$q$, '42501'),
      ('Bild anlegen',           $q$insert into public.bilder (datei, alt_text, breite, hoehe, nachweis_anker) values ('cms-test.webp', 'Test', 400, 300, 'bild-test')$q$, '42501'),
      ('Bild ändern',            $q$update public.bilder set alt_text = 'Geändert'$q$, '42501'),
      ('Bild löschen',           $q$delete from public.bilder$q$, '42501'),
      ('Produkt löschen',        $q$delete from public.produkte where slug = 'cms-test-neu'$q$, '42501')
    ) as v (name, befehl, erwartet)
  loop
    begin
      execute f.befehl;
      raise exception 'TEST FEHLGESCHLAGEN: Admin: "%" war erlaubt.', f.name;
    exception when others then
      if sqlerrm like 'TEST FEHLGESCHLAGEN%' then raise; end if;
      if sqlstate <> f.erwartet then
        raise exception 'TEST FEHLGESCHLAGEN: Admin: "%" – erwartet %, erhalten % (%).', f.name, f.erwartet, sqlstate, sqlerrm;
      end if;
      raise notice 'OK: Admin: % abgelehnt (%)', f.name, sqlstate;
    end;
  end loop;
end $$;

reset role;

-- =====================================================================
-- 4. Sichtbarkeit: veröffentlicht -> Besucher sieht es; zurückgezogen -> nicht
-- =====================================================================
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
begin
  if not exists (select 1 from public.produkte p
                   join public.bilder b on b.datei = p.bild_datei
                  where p.slug = 'cms-test-neu')
     or (select count(*) from public.produkt_infos
          where produkt_id = current_setting('test.neu')::bigint) <> 5 then
    raise exception 'TEST FEHLGESCHLAGEN: anon sieht das veröffentlichte Produkt, sein Bild oder seine Listen nicht.';
  end if;
  raise notice 'OK: anon sieht das veröffentlichte Produkt mit Bild und Listen';
end $$;

reset role;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000899", "role": "authenticated"}', true);

do $$
declare
  n integer;
begin
  update public.produkte set ist_aktiv = false where id = current_setting('test.neu')::bigint;
  get diagnostics n = row_count;
  if n <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Admin kann ein Produkt nicht zurückziehen.';
  end if;
  raise notice 'OK: Admin zieht ein Produkt zurück';
end $$;

reset role;
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
begin
  if exists (select 1 from public.produkte where slug = 'cms-test-neu')
     or exists (select 1 from public.produkt_infos where produkt_id = current_setting('test.neu')::bigint) then
    raise exception 'TEST FEHLGESCHLAGEN: anon sieht ein zurückgezogenes Produkt oder seine Listen.';
  end if;
  raise notice 'OK: zurückgezogenes Produkt ist für anon unsichtbar';
end $$;

reset role;

-- =====================================================================
-- 5. postgres (wie seed.sql): Anlegen als veröffentlicht ist nicht
--    betroffen; die Startprodukte erfüllen das Produktschema.
-- =====================================================================
do $$
begin
  insert into public.produkte (slug, name, kurzbeschreibung, beschreibung, preis_cent, ist_aktiv)
  values ('cms-test-seed', 'CMS-Test Seed', 'Test.', 'Test.', 100, true);
  raise notice 'OK: Anlegen als postgres mit ist_aktiv = true (Weg von seed.sql) bleibt möglich';

  if exists (select 1 from public.produkte
              where slug in ('akkuschrauber-w24-compact-18v', 'werkzeugkoffer-w24-basic-45-teilig',
                             'schrauben-duebel-set-universal-w24-150-teilig')
                and (bild_datei is null or cardinality(privat.produkt_fehlende_angaben(id)) > 0)) then
    raise exception 'TEST FEHLGESCHLAGEN: Ein Startprodukt hat kein Bild oder erfüllt das Produktschema nicht.';
  end if;
  raise notice 'OK: Startprodukte haben Bild und vollständige Angaben';
end $$;

-- =====================================================================
-- Ende: Merker setzen, alles zurücknehmen, Ergebnis melden
-- =====================================================================
do $$
begin
  if not pg_try_advisory_lock(24, 708) then
    raise exception 'TEST FEHLGESCHLAGEN: Merker nicht setzbar. Läuft gleichzeitig ein zweiter Testlauf?';
  end if;
end $$;

rollback;

select case when pg_advisory_unlock(24, 708)
            then 'Alle CMS-Tests bestanden. Alle Testdaten wurden zurückgenommen (rollback). Hinweis: Zähler für neue ids sind weitergelaufen.'
            else 'FEHLER: Die CMS-Tests sind NICHT vollständig durchgelaufen. Bitte die Fehlermeldung weiter oben lesen. Testdaten wurden zurückgenommen.'
       end as ergebnis;
