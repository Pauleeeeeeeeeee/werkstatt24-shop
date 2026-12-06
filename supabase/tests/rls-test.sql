-- =====================================================================
-- WERKSTATT24 – Test der Rechte, Zugriffsregeln (RLS) und Trigger
--
-- Was macht dieses Skript?
--   Es legt in EINER Transaktion Testkonten an: Kunde A, Kunde B, einen
--   Admin und mehrere Konten mit gültigen und ungültigen Namen. Dazu
--   kommen Adressen und je eine Testbestellung. Dann prüft es als
--   Besucher (anon), als Kunde A, als Kunde B, als Konto ohne Profil und
--   als Admin, was erlaubt ist und was nicht.
--
-- Ergebnis:
--   * Alles in Ordnung: Am Ende erscheint "Alle Tests bestanden".
--   * Ein Test schlägt fehl: Das Skript bricht mit "TEST FEHLGESCHLAGEN: …" ab.
--
-- Hinweise zum Ablauf:
--   * Voraussetzung: schema.sql und seed.sql wurden ausgeführt.
--   * Immer das GANZE Skript ausführen, nie nur einen markierten Teil.
--   * Am Ende steht ROLLBACK. Alle Testdaten werden zurückgenommen, auch
--     wenn ein Test fehlschlägt (dann wird nie "commit" erreicht).
--   * Die "OK: …"-Meldungen (NOTICE) zeigt der SQL-Editor eventuell nicht
--     an. Maßgeblich sind die Schlussmeldung oder die Fehlermeldung.
--   * Nach einem Fehler meldet der Editor eventuell "current transaction
--     is aborted". Dann einmal nur "rollback;" ausführen.
--   * Gibt es die festen Test-ids oder Test-E-Mails schon in der
--     Datenbank, bricht der Test ab. Es entsteht dabei kein Schaden.
--   * Zähler für neue ids laufen trotz ROLLBACK weiter. Dadurch entstehen
--     Lücken in ids und Bestellnummern. Das ist akzeptiert (siehe datenmodell.md).
--   * Während des Tests sind die Testprodukte kurz gesperrt. Nicht
--     ausführen, während andere die Datenbank benutzen.
--   * Annahme: Der SQL-Editor (Rolle postgres) darf in auth.users einfügen.
--     Den echten Registrierungsweg über Supabase Auth prüft dieser Test
--     NICHT (siehe "Vorgesehener Registrierungstest" in datenmodell.md).
--
-- Alle Testdaten sind erfunden (E-Mails mit example.com).
-- Bestellungen werden hier nur zu Testzwecken direkt per SQL angelegt.
-- Außerhalb dieses Tests werden Bestellungen nie direkt per SQL angelegt.
-- =====================================================================

begin;

-- =====================================================================
-- 0. Vorbereitung als postgres
-- =====================================================================

do $$
begin
  if not exists (select 1 from public.produkte where slug = 'akkuschrauber-w24-compact-18v')
     or not exists (select 1 from public.produkte where slug = 'schrauben-duebel-set-universal-w24-150-teilig') then
    raise exception 'TEST FEHLGESCHLAGEN: Bitte zuerst schema.sql und seed.sql ausführen.';
  end if;
end $$;

-- Testkonten. Die Namen kommen wie bei einer Registrierung in raw_user_meta_data.
insert into auth.users (instance_id, id, aud, role, email,
                        raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000'::uuid, v.id::uuid,
       'authenticated', 'authenticated', v.email, '{}'::jsonb, v.meta, now(), now()
  from (values
    -- gültig: Profil erwartet
    ('00000000-0000-4000-8000-000000000001', 'rls-test-kunde-a@example.com',
       jsonb_build_object('vorname', '  Mara ', 'nachname', 'Muster')),
    ('00000000-0000-4000-8000-000000000002', 'rls-test-kunde-b@example.com',
       jsonb_build_object('vorname', 'Jonas', 'nachname', 'Beispiel')),
    ('00000000-0000-4000-8000-000000000111', 'rls-test-name-100@example.com',
       jsonb_build_object('vorname', repeat('a', 100), 'nachname', 'Test')),
    ('00000000-0000-4000-8000-000000000112', 'rls-test-name-leerraum@example.com',
       jsonb_build_object('vorname', E'\t Erika\n', 'nachname', E' Test\t')),
    -- ungültig oder fehlend: kein Profil, kein Fehler erwartet
    ('00000000-0000-4000-8000-000000000099', 'rls-test-admin@example.com',
       '{}'::jsonb),
    ('00000000-0000-4000-8000-000000000101', 'rls-test-name-fehlt@example.com',
       '{}'::jsonb),
    ('00000000-0000-4000-8000-000000000102', 'rls-test-nur-vorname@example.com',
       jsonb_build_object('vorname', 'Erika')),
    ('00000000-0000-4000-8000-000000000103', 'rls-test-name-leer@example.com',
       jsonb_build_object('vorname', '', 'nachname', 'Test')),
    ('00000000-0000-4000-8000-000000000104', 'rls-test-name-leerzeichen@example.com',
       jsonb_build_object('vorname', '   ', 'nachname', 'Test')),
    ('00000000-0000-4000-8000-000000000105', 'rls-test-name-tab@example.com',
       jsonb_build_object('vorname', E'\t\n \r', 'nachname', 'Test')),
    ('00000000-0000-4000-8000-000000000106', 'rls-test-name-101@example.com',
       jsonb_build_object('vorname', repeat('a', 101), 'nachname', 'Test')),
    ('00000000-0000-4000-8000-000000000107', 'rls-test-name-zahl@example.com',
       '{"vorname": 123, "nachname": "Test"}'::jsonb),
    ('00000000-0000-4000-8000-000000000108', 'rls-test-name-null@example.com',
       '{"vorname": null, "nachname": "Test"}'::jsonb),
    ('00000000-0000-4000-8000-000000000109', 'rls-test-name-objekt@example.com',
       '{"vorname": {"text": "Erika"}, "nachname": "Test"}'::jsonb),
    ('00000000-0000-4000-8000-000000000110', 'rls-test-nachname-101@example.com',
       jsonb_build_object('vorname', 'Erika', 'nachname', repeat('b', 101)))
  ) as v (id, email, meta);

-- Test: Profil-Trigger
do $$
begin
  if not exists (select 1 from public.kundenprofile
                  where id = '00000000-0000-4000-8000-000000000001'
                    and vorname = 'Mara' and nachname = 'Muster') then
    raise exception 'TEST FEHLGESCHLAGEN: Für Kunde A wurde kein (bereinigtes) Profil angelegt.';
  end if;
  if not exists (select 1 from public.kundenprofile where id = '00000000-0000-4000-8000-000000000002') then
    raise exception 'TEST FEHLGESCHLAGEN: Für Kunde B wurde kein Profil angelegt.';
  end if;
  if not exists (select 1 from public.kundenprofile
                  where id = '00000000-0000-4000-8000-000000000111' and char_length(vorname) = 100) then
    raise exception 'TEST FEHLGESCHLAGEN: Ein Name mit genau 100 Zeichen wurde nicht angenommen.';
  end if;
  if not exists (select 1 from public.kundenprofile
                  where id = '00000000-0000-4000-8000-000000000112'
                    and vorname = 'Erika' and nachname = 'Test') then
    raise exception 'TEST FEHLGESCHLAGEN: Tabulator und Zeilenumbruch am Rand wurden nicht entfernt.';
  end if;
  if exists (select 1 from public.kundenprofile
              where id in ('00000000-0000-4000-8000-000000000099',
                           '00000000-0000-4000-8000-000000000101',
                           '00000000-0000-4000-8000-000000000102',
                           '00000000-0000-4000-8000-000000000103',
                           '00000000-0000-4000-8000-000000000104',
                           '00000000-0000-4000-8000-000000000105',
                           '00000000-0000-4000-8000-000000000106',
                           '00000000-0000-4000-8000-000000000107',
                           '00000000-0000-4000-8000-000000000108',
                           '00000000-0000-4000-8000-000000000109',
                           '00000000-0000-4000-8000-000000000110')) then
    raise exception 'TEST FEHLGESCHLAGEN: Für ein Konto mit fehlenden oder ungültigen Namen wurde ein Profil angelegt.';
  end if;
  if (select count(*) from auth.users where email like 'rls-test-%@example.com') <> 15 then
    raise exception 'TEST FEHLGESCHLAGEN: Nicht alle 15 Testkonten wurden angelegt.';
  end if;
  raise notice 'OK: Profil-Trigger (gültige, fehlende und ungültige Namen)';

  -- Prüfregel der Tabelle: auch direkt eingefügte Namen aus Leerraum werden abgelehnt.
  begin
    insert into public.kundenprofile (id, vorname, nachname)
    values ('00000000-0000-4000-8000-000000000101', E'\t\n', 'Test');
    raise exception 'TEST FEHLGESCHLAGEN: Prüfregel lässt einen Vornamen aus Leerraum zu.';
  exception when check_violation then
    raise notice 'OK: Prüfregel Leerraum: %', sqlerrm;
  end;
  begin
    insert into public.kundenprofile (id, vorname, nachname)
    values ('00000000-0000-4000-8000-000000000101', 'Erika', repeat('b', 101));
    raise exception 'TEST FEHLGESCHLAGEN: Prüfregel lässt einen Nachnamen mit 101 Zeichen zu.';
  exception when check_violation then
    raise notice 'OK: Prüfregel 101 Zeichen: %', sqlerrm;
  end;
end $$;

insert into public.admins (user_id) values ('00000000-0000-4000-8000-000000000099');

insert into public.rechnungsadressen (kunde_id, empfaenger, strasse, hausnummer, plz, ort)
values
  ('00000000-0000-4000-8000-000000000001', 'Mara Muster',    'Beispielweg', '12a', '00000', 'Testhausen'),
  ('00000000-0000-4000-8000-000000000002', 'Jonas Beispiel', 'Probeallee',  '7',   '00001', 'Musterstadt');

-- Testbestellungen. Weil es die Bestellfunktion noch nicht gibt, legt
-- der Test sie direkt an und bucht den Bestand selbst ab, wie es die
-- spätere Bestellfunktion tun wird.
do $$
declare
  v_schrauben bigint := (select id from public.produkte where slug = 'schrauben-duebel-set-universal-w24-150-teilig');
  v_akku      bigint := (select id from public.produkte where slug = 'akkuschrauber-w24-compact-18v');
  v_best_a    bigint;
  v_best_b    bigint;
begin
  -- Fester Startbestand nur für diesen Test (wird zurückgenommen).
  update public.produkte set lagerbestand = 50 where id in (v_schrauben, v_akku);

  -- Bestellung A: 2 × Schrauben und Dübel-Set
  insert into public.bestellungen (kunde_id, versandkosten_cent)
  values ('00000000-0000-4000-8000-000000000001', 490) returning id into v_best_a;
  insert into public.lieferadressen (bestellung_id, empfaenger, strasse, hausnummer, plz, ort)
  values (v_best_a, 'Mara Muster', 'Beispielweg', '12a', '00000', 'Testhausen');
  insert into public.bestellpositionen (bestellung_id, produkt_id, produktname, einzelpreis_cent, menge)
  values (v_best_a, v_schrauben, 'Schrauben und Dübel-Set Universal W24, 150-teilig', 1490, 2);
  update public.produkte set lagerbestand = lagerbestand - 2 where id = v_schrauben;

  -- Bestellung B: 3 × Akkuschrauber
  insert into public.bestellungen (kunde_id, versandkosten_cent)
  values ('00000000-0000-4000-8000-000000000002', 0) returning id into v_best_b;
  insert into public.lieferadressen (bestellung_id, empfaenger, strasse, hausnummer, plz, ort)
  values (v_best_b, 'Jonas Beispiel', 'Probeallee', '7', '00001', 'Musterstadt');
  insert into public.bestellpositionen (bestellung_id, produkt_id, produktname, einzelpreis_cent, menge)
  values (v_best_b, v_akku, 'Akkuschrauber W24 Compact 18V', 7990, 3);
  update public.produkte set lagerbestand = lagerbestand - 3 where id = v_akku;

  if (select lagerbestand from public.produkte where id = v_schrauben) <> 48
     or (select lagerbestand from public.produkte where id = v_akku) <> 47 then
    raise exception 'TEST FEHLGESCHLAGEN: Bestand wurde für die Testbestellungen nicht richtig abgebucht.';
  end if;

  if (select bestellnummer from public.bestellungen where id = v_best_a)
     <> 'W24-' || lpad(v_best_a::text, greatest(6, length(v_best_a::text)), '0') then
    raise exception 'TEST FEHLGESCHLAGEN: Bestellnummer wurde nicht richtig gesetzt.';
  end if;

  -- Ids für die folgenden Tests merken (gilt nur in dieser Transaktion).
  perform set_config('test.schrauben', v_schrauben::text, true);
  perform set_config('test.akku',      v_akku::text, true);
  perform set_config('test.best_a',    v_best_a::text, true);
  perform set_config('test.best_b',    v_best_b::text, true);
  perform set_config('test.preis_schrauben',
                     (select preis_cent from public.produkte where id = v_schrauben)::text, true);
  perform set_config('test.aktive_produkte',
                     (select count(*) from public.produkte where ist_aktiv)::text, true);
  raise notice 'OK: Testbestellungen, Abbuchung und Bestellnummer (%)',
    (select bestellnummer from public.bestellungen where id = v_best_a);
end $$;

-- =====================================================================
-- 1. Besucher (anon)
-- =====================================================================

set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
declare n bigint;
begin
  -- Aktive Produkte und ihre Infos/Daten sind sichtbar.
  select count(*) into n from public.produkte;
  if n <> current_setting('test.aktive_produkte')::bigint then
    raise exception 'TEST FEHLGESCHLAGEN: anon sieht % Produkte, erwartet %.', n, current_setting('test.aktive_produkte');
  end if;
  select count(*) into n from public.produkt_infos where produkt_id = current_setting('test.akku')::bigint;
  if n = 0 then raise exception 'TEST FEHLGESCHLAGEN: anon sieht keine Produktinfos.'; end if;
  select count(*) into n from public.produkt_daten where produkt_id = current_setting('test.akku')::bigint;
  if n = 0 then raise exception 'TEST FEHLGESCHLAGEN: anon sieht keine technischen Daten.'; end if;
  raise notice 'OK: anon liest aktive Produkte, Infos und technische Daten';

  -- Kein Zugriff auf Kundendaten und Bestellungen: permission denied erwartet.
  begin
    perform 1 from public.kundenprofile;
    raise exception 'TEST FEHLGESCHLAGEN: anon darf kundenprofile lesen.';
  exception when insufficient_privilege then
    raise notice 'OK: anon -> kundenprofile: %', sqlerrm;
  end;
  begin
    perform 1 from public.rechnungsadressen;
    raise exception 'TEST FEHLGESCHLAGEN: anon darf rechnungsadressen lesen.';
  exception when insufficient_privilege then
    raise notice 'OK: anon -> rechnungsadressen: %', sqlerrm;
  end;
  begin
    perform 1 from public.bestellungen;
    raise exception 'TEST FEHLGESCHLAGEN: anon darf bestellungen lesen.';
  exception when insufficient_privilege then
    raise notice 'OK: anon -> bestellungen: %', sqlerrm;
  end;
  begin
    perform 1 from public.lieferadressen;
    raise exception 'TEST FEHLGESCHLAGEN: anon darf lieferadressen lesen.';
  exception when insufficient_privilege then
    raise notice 'OK: anon -> lieferadressen: %', sqlerrm;
  end;
  begin
    perform 1 from public.bestellpositionen;
    raise exception 'TEST FEHLGESCHLAGEN: anon darf bestellpositionen lesen.';
  exception when insufficient_privilege then
    raise notice 'OK: anon -> bestellpositionen: %', sqlerrm;
  end;
  begin
    perform 1 from public.admins;
    raise exception 'TEST FEHLGESCHLAGEN: anon darf admins lesen.';
  exception when insufficient_privilege then
    raise notice 'OK: anon -> admins: %', sqlerrm;
  end;
  begin
    perform privat.ist_admin();
    raise exception 'TEST FEHLGESCHLAGEN: anon darf privat.ist_admin() ausführen.';
  exception when insufficient_privilege then
    raise notice 'OK: anon -> privat.ist_admin(): %', sqlerrm;
  end;

  -- Keine Schreibrechte
  begin
    update public.produkte set preis_cent = 1 where id = current_setting('test.schrauben')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: anon darf Preise ändern.';
  exception when insufficient_privilege then
    raise notice 'OK: anon -> Preis ändern: %', sqlerrm;
  end;
  begin
    insert into public.produkt_infos (produkt_id, art, position, inhalt)
    values (current_setting('test.schrauben')::bigint, 'hinweis', 99, 'Test');
    raise exception 'TEST FEHLGESCHLAGEN: anon darf Produktinfos anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: anon -> Produktinfo anlegen: %', sqlerrm;
  end;
  begin
    insert into public.kundenprofile (id, vorname, nachname)
    values ('00000000-0000-4000-8000-000000000101', 'Erika', 'Test');
    raise exception 'TEST FEHLGESCHLAGEN: anon darf Profile anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: anon -> Profil anlegen: %', sqlerrm;
  end;
end $$;

reset role;

-- Inaktive Produkte: Produkt als postgres ausblenden, dann als anon prüfen.
update public.produkte set ist_aktiv = false where id = current_setting('test.akku')::bigint;

set local role anon;
do $$
begin
  if exists (select 1 from public.produkte where id = current_setting('test.akku')::bigint)
     or exists (select 1 from public.produkt_infos where produkt_id = current_setting('test.akku')::bigint)
     or exists (select 1 from public.produkt_daten where produkt_id = current_setting('test.akku')::bigint) then
    raise exception 'TEST FEHLGESCHLAGEN: anon sieht ein inaktives Produkt oder dessen Infos.';
  end if;
  raise notice 'OK: anon sieht keine inaktiven Produkte';
end $$;
reset role;

-- =====================================================================
-- 2. Kunde A (authenticated)
-- =====================================================================

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000001", "role": "authenticated"}', true);

do $$
declare n bigint;
begin
  -- Eigene Daten lesen
  if (select count(*) from public.kundenprofile) <> 1
     or not exists (select 1 from public.kundenprofile where id = '00000000-0000-4000-8000-000000000001') then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A sieht nicht genau sein eigenes Profil.';
  end if;
  if (select count(*) from public.rechnungsadressen) <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A sieht nicht genau seine eigene Adresse.';
  end if;
  if (select count(*) from public.bestellungen) <> 1
     or not exists (select 1 from public.bestellungen where id = current_setting('test.best_a')::bigint) then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A sieht nicht genau seine eigene Bestellung.';
  end if;
  if (select count(*) from public.lieferadressen) <> 1
     or (select count(*) from public.bestellpositionen) <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A sieht nicht genau seine eigene Lieferadresse und Position.';
  end if;
  raise notice 'OK: Kunde A liest nur eigene Daten';

  -- Fremde Daten (Kunde B) sind unsichtbar
  if exists (select 1 from public.kundenprofile where id = '00000000-0000-4000-8000-000000000002')
     or exists (select 1 from public.rechnungsadressen where kunde_id = '00000000-0000-4000-8000-000000000002')
     or exists (select 1 from public.bestellungen where id = current_setting('test.best_b')::bigint)
     or exists (select 1 from public.lieferadressen where bestellung_id = current_setting('test.best_b')::bigint)
     or exists (select 1 from public.bestellpositionen where bestellung_id = current_setting('test.best_b')::bigint) then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A sieht Daten von Kunde B.';
  end if;
  raise notice 'OK: Kunde A sieht keine Daten von Kunde B';

  -- Inaktives Produkt bleibt für Kunden unsichtbar
  if exists (select 1 from public.produkte where id = current_setting('test.akku')::bigint) then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A sieht ein inaktives Produkt.';
  end if;

  -- Eigenes Profil und eigene Adresse ändern: erlaubt
  update public.kundenprofile set vorname = 'Mara-Test' where id = '00000000-0000-4000-8000-000000000001';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann sein Profil nicht ändern.'; end if;
  update public.rechnungsadressen set ort = 'Testdorf' where kunde_id = '00000000-0000-4000-8000-000000000001';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann seine Adresse nicht ändern.'; end if;

  -- Fremdes Profil und fremde Adresse ändern: 0 Zeilen
  update public.kundenprofile set vorname = 'Gehackt' where id = '00000000-0000-4000-8000-000000000002';
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann das Profil von B ändern.'; end if;
  update public.rechnungsadressen set ort = 'Gehackt' where kunde_id = '00000000-0000-4000-8000-000000000002';
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann die Adresse von B ändern.'; end if;
  raise notice 'OK: Kunde A ändert nur eigene Daten';

  -- Profil oder Adresse für ein fremdes Konto anlegen: RLS-Fehler
  begin
    insert into public.kundenprofile (id, vorname, nachname)
    values ('00000000-0000-4000-8000-000000000101', 'Falsch', 'Profil');
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann ein fremdes Profil anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: fremdes Profil anlegen: %', sqlerrm;
  end;
  begin
    insert into public.rechnungsadressen (kunde_id, empfaenger, strasse, hausnummer, plz, ort)
    values ('00000000-0000-4000-8000-000000000112', 'Falsch', 'Falschweg', '1', '00000', 'Testhausen');
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann eine Adresse für ein fremdes Konto anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: fremde Adresse anlegen: %', sqlerrm;
  end;

  -- Geschützte Spalten ändern: permission denied
  begin
    update public.kundenprofile set erstellt_am = now() where id = '00000000-0000-4000-8000-000000000001';
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann erstellt_am ändern.';
  exception when insufficient_privilege then
    raise notice 'OK: erstellt_am ändern: %', sqlerrm;
  end;
  begin
    update public.kundenprofile set id = '00000000-0000-4000-8000-000000000101'
     where id = '00000000-0000-4000-8000-000000000001';
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann die id seines Profils ändern.';
  exception when insufficient_privilege then
    raise notice 'OK: Profil-id ändern: %', sqlerrm;
  end;
  begin
    update public.rechnungsadressen set kunde_id = '00000000-0000-4000-8000-000000000002'
     where kunde_id = '00000000-0000-4000-8000-000000000001';
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann kunde_id der Adresse ändern.';
  exception when insufficient_privilege then
    raise notice 'OK: kunde_id ändern: %', sqlerrm;
  end;

  -- Preise und Lager manipulieren: 0 Zeilen bzw. Fehler
  update public.produkte set preis_cent = 1 where id = current_setting('test.schrauben')::bigint;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Preise ändern.'; end if;
  update public.produkte set lagerbestand = 9999 where id = current_setting('test.schrauben')::bigint;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann den Lagerbestand ändern.'; end if;
  begin
    update public.produkte set slug = 'gehackt' where id = current_setting('test.schrauben')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann den slug ändern.';
  exception when insufficient_privilege then
    raise notice 'OK: slug ändern (Kunde): %', sqlerrm;
  end;
  begin
    insert into public.produkte (slug, name, kurzbeschreibung, beschreibung, preis_cent)
    values ('test-produkt', 'Testprodukt', 'Test.', 'Test.', 1);
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Produkte anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: Produkt anlegen: %', sqlerrm;
  end;
  begin
    delete from public.produkte where id = current_setting('test.schrauben')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Produkte löschen.';
  exception when insufficient_privilege then
    raise notice 'OK: Produkt löschen: %', sqlerrm;
  end;
  if (select preis_cent from public.produkte where id = current_setting('test.schrauben')::bigint)
       <> current_setting('test.preis_schrauben')::integer
     or (select lagerbestand from public.produkte where id = current_setting('test.schrauben')::bigint) <> 48 then
    raise exception 'TEST FEHLGESCHLAGEN: Preis oder Lagerbestand wurden durch Kunde A verändert.';
  end if;
  raise notice 'OK: Kunde A kann Preise und Lager nicht manipulieren';

  -- Produktinfos und technische Daten: kein Schreiben
  begin
    insert into public.produkt_infos (produkt_id, art, position, inhalt)
    values (current_setting('test.schrauben')::bigint, 'hinweis', 99, 'Gehackt');
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Produktinfos anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: Produktinfo anlegen: %', sqlerrm;
  end;
  update public.produkt_infos set inhalt = 'Gehackt' where produkt_id = current_setting('test.schrauben')::bigint;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Produktinfos ändern.'; end if;
  delete from public.produkt_infos where produkt_id = current_setting('test.schrauben')::bigint;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Produktinfos löschen.'; end if;
  begin
    insert into public.produkt_daten (produkt_id, position, bezeichnung, wert)
    values (current_setting('test.schrauben')::bigint, 99, 'Gehackt', 'Gehackt');
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann technische Daten anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: technische Daten anlegen: %', sqlerrm;
  end;
  update public.produkt_daten set wert = 'Gehackt' where produkt_id = current_setting('test.schrauben')::bigint;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann technische Daten ändern.'; end if;
  delete from public.produkt_daten where produkt_id = current_setting('test.schrauben')::bigint;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann technische Daten löschen.'; end if;
  raise notice 'OK: Kunde A kann Produktinfos und technische Daten nicht verändern';

  -- Sich selbst zum Admin machen: permission denied
  begin
    insert into public.admins (user_id) values ('00000000-0000-4000-8000-000000000001');
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann sich zum Admin machen.';
  exception when insufficient_privilege then
    raise notice 'OK: sich selbst zum Admin machen: %', sqlerrm;
  end;
  if (select privat.ist_admin()) then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A gilt als Admin.';
  end if;
  if exists (select 1 from public.admins) then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A sieht die Admin-Liste.';
  end if;

  -- Bestellungen, Lieferadressen, Positionen: nicht direkt anlegen, ändern oder löschen
  begin
    insert into public.bestellungen (kunde_id, versandkosten_cent)
    values ('00000000-0000-4000-8000-000000000001', 0);
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Bestellungen direkt anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: Bestellung anlegen: %', sqlerrm;
  end;
  begin
    delete from public.bestellungen where id = current_setting('test.best_a')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Bestellungen löschen.';
  exception when insufficient_privilege then
    raise notice 'OK: Bestellung löschen: %', sqlerrm;
  end;
  begin
    update public.bestellungen set versandkosten_cent = 0 where id = current_setting('test.best_a')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Versandkosten ändern.';
  exception when insufficient_privilege then
    raise notice 'OK: Versandkosten ändern: %', sqlerrm;
  end;
  update public.bestellungen set status = 'storniert' where id = current_setting('test.best_a')::bigint;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann den Status ändern.'; end if;

  begin
    insert into public.lieferadressen (bestellung_id, empfaenger, strasse, hausnummer, plz, ort)
    values (current_setting('test.best_a')::bigint, 'Falsch', 'Falschweg', '1', '00000', 'Testhausen');
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Lieferadressen anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: Lieferadresse anlegen: %', sqlerrm;
  end;
  begin
    update public.lieferadressen set ort = 'Gehackt' where bestellung_id = current_setting('test.best_a')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Lieferadressen ändern.';
  exception when insufficient_privilege then
    raise notice 'OK: Lieferadresse ändern: %', sqlerrm;
  end;
  begin
    delete from public.lieferadressen where bestellung_id = current_setting('test.best_a')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Lieferadressen löschen.';
  exception when insufficient_privilege then
    raise notice 'OK: Lieferadresse löschen: %', sqlerrm;
  end;

  begin
    insert into public.bestellpositionen (bestellung_id, produkt_id, produktname, einzelpreis_cent, menge)
    values (current_setting('test.best_a')::bigint, current_setting('test.akku')::bigint, 'Billig', 1, 1);
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Positionen anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: Position anlegen: %', sqlerrm;
  end;
  begin
    update public.bestellpositionen set einzelpreis_cent = 1 where bestellung_id = current_setting('test.best_a')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Positionen ändern.';
  exception when insufficient_privilege then
    raise notice 'OK: Position ändern: %', sqlerrm;
  end;
  begin
    delete from public.bestellpositionen where bestellung_id = current_setting('test.best_a')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: Kunde A kann Positionen löschen.';
  exception when insufficient_privilege then
    raise notice 'OK: Position löschen: %', sqlerrm;
  end;
  raise notice 'OK: Kunde A kann Bestellungen nur lesen';
end $$;

reset role;

-- =====================================================================
-- 3. Kunde B (Gegenprobe: lesen und schreiben)
-- =====================================================================

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000002", "role": "authenticated"}', true);

do $$
declare n bigint;
begin
  if exists (select 1 from public.kundenprofile where id = '00000000-0000-4000-8000-000000000001')
     or exists (select 1 from public.rechnungsadressen where kunde_id = '00000000-0000-4000-8000-000000000001')
     or exists (select 1 from public.bestellungen where id = current_setting('test.best_a')::bigint)
     or exists (select 1 from public.lieferadressen where bestellung_id = current_setting('test.best_a')::bigint)
     or exists (select 1 from public.bestellpositionen where bestellung_id = current_setting('test.best_a')::bigint) then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde B sieht Daten von Kunde A.';
  end if;
  if (select count(*) from public.bestellungen) <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde B sieht nicht genau seine eigene Bestellung.';
  end if;

  update public.kundenprofile set nachname = 'Gehackt' where id = '00000000-0000-4000-8000-000000000001';
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde B kann das Profil von A ändern.'; end if;
  update public.rechnungsadressen set ort = 'Gehackt' where kunde_id = '00000000-0000-4000-8000-000000000001';
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde B kann die Adresse von A ändern.'; end if;
  update public.bestellungen set status = 'storniert' where id = current_setting('test.best_a')::bigint;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'TEST FEHLGESCHLAGEN: Kunde B kann die Bestellung von A ändern.'; end if;
  begin
    insert into public.kundenprofile (id, vorname, nachname)
    values ('00000000-0000-4000-8000-000000000099', 'Falsch', 'Profil');
    raise exception 'TEST FEHLGESCHLAGEN: Kunde B kann ein fremdes Profil anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: Kunde B -> fremdes Profil anlegen: %', sqlerrm;
  end;
  begin
    insert into public.admins (user_id) values ('00000000-0000-4000-8000-000000000002');
    raise exception 'TEST FEHLGESCHLAGEN: Kunde B kann sich zum Admin machen.';
  exception when insufficient_privilege then
    raise notice 'OK: Kunde B -> Admin werden: %', sqlerrm;
  end;
  begin
    delete from public.bestellungen where id = current_setting('test.best_a')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: Kunde B kann Bestellungen löschen.';
  exception when insufficient_privilege then
    raise notice 'OK: Kunde B -> Bestellung löschen: %', sqlerrm;
  end;
  raise notice 'OK: Kunde B sieht und ändert nur eigene Daten';
end $$;

reset role;

-- =====================================================================
-- 4. Konto ohne Profil: Profil vervollständigen
--    (Konto ...0101 wurde ohne Namen angelegt.)
-- =====================================================================

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000101", "role": "authenticated"}', true);

do $$
declare n bigint;
begin
  if exists (select 1 from public.kundenprofile) then
    raise exception 'TEST FEHLGESCHLAGEN: Das Konto ohne Profil sieht ein Profil.';
  end if;

  -- Ungültiger Name: Prüfregel greift
  begin
    insert into public.kundenprofile (id, vorname, nachname)
    values ('00000000-0000-4000-8000-000000000101', '   ', 'Test');
    raise exception 'TEST FEHLGESCHLAGEN: Profil mit leerem Vornamen wurde angenommen.';
  exception when check_violation then
    raise notice 'OK: Profil mit leerem Namen abgelehnt: %', sqlerrm;
  end;

  -- Gültiges eigenes Profil: erlaubt
  insert into public.kundenprofile (id, vorname, nachname)
  values ('00000000-0000-4000-8000-000000000101', 'Erika', 'Test');
  get diagnostics n = row_count;
  if n <> 1 or (select count(*) from public.kundenprofile) <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Das eigene Profil kann nicht vervollständigt werden.';
  end if;

  -- Zweites Profil: nicht möglich
  begin
    insert into public.kundenprofile (id, vorname, nachname)
    values ('00000000-0000-4000-8000-000000000101', 'Erika', 'Doppelt');
    raise exception 'TEST FEHLGESCHLAGEN: Ein zweites Profil wurde angenommen.';
  exception when unique_violation then
    raise notice 'OK: zweites Profil abgelehnt: %', sqlerrm;
  end;

  -- Danach eigene Rechnungsadresse anlegen: erlaubt
  insert into public.rechnungsadressen (kunde_id, empfaenger, strasse, hausnummer, plz, ort)
  values ('00000000-0000-4000-8000-000000000101', 'Erika Test', 'Werkstattgasse', '3', '00000', 'Testhausen');
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Eigene Adresse kann nicht angelegt werden.'; end if;
  raise notice 'OK: Profil vervollständigen und eigene Adresse anlegen';
end $$;

reset role;

-- =====================================================================
-- 5. Admin
-- =====================================================================

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000099", "role": "authenticated"}', true);

do $$
declare
  n bigint;
  v_produkt bigint;
  v_info bigint;
begin
  if not (select privat.ist_admin()) then
    raise exception 'TEST FEHLGESCHLAGEN: Der Admin wird nicht als Admin erkannt.';
  end if;

  -- Lesen: inaktive Produkte, alle Profile, Adressen, Bestellungen
  if not exists (select 1 from public.produkte where id = current_setting('test.akku')::bigint)
     or not exists (select 1 from public.produkt_infos where produkt_id = current_setting('test.akku')::bigint)
     or not exists (select 1 from public.produkt_daten where produkt_id = current_setting('test.akku')::bigint) then
    raise exception 'TEST FEHLGESCHLAGEN: Der Admin sieht das inaktive Produkt oder seine Infos nicht.';
  end if;
  if (select count(*) from public.kundenprofile
       where id in ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000002')) <> 2
     or (select count(*) from public.rechnungsadressen
          where kunde_id in ('00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000002')) <> 2
     or (select count(*) from public.bestellungen
          where id in (current_setting('test.best_a')::bigint, current_setting('test.best_b')::bigint)) <> 2
     or (select count(*) from public.lieferadressen
          where bestellung_id in (current_setting('test.best_a')::bigint, current_setting('test.best_b')::bigint)) <> 2
     or (select count(*) from public.bestellpositionen
          where bestellung_id in (current_setting('test.best_a')::bigint, current_setting('test.best_b')::bigint)) <> 2
     or not exists (select 1 from public.admins) then
    raise exception 'TEST FEHLGESCHLAGEN: Der Admin sieht nicht alle Profile, Adressen, Bestellungen oder Admins.';
  end if;
  raise notice 'OK: Admin liest alles';

  -- Produkte: anlegen, ändern, wieder aktivieren; slug nicht änderbar
  insert into public.produkte (slug, name, kurzbeschreibung, beschreibung, preis_cent, lagerbestand)
  values ('rls-test-produkt', 'RLS-Testprodukt', 'Nur für den Test.', 'Nur für den Test.', 100, 5)
  returning id into v_produkt;
  update public.produkte set preis_cent = preis_cent + 100 where id = current_setting('test.schrauben')::bigint;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann keine Preise ändern.'; end if;
  begin
    update public.produkte set slug = 'neuer-slug' where id = current_setting('test.schrauben')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann den slug ändern.';
  exception when insufficient_privilege then
    raise notice 'OK: slug ändern (Admin): %', sqlerrm;
  end;
  begin
    delete from public.produkte where id = v_produkt;
    raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann Produkte löschen.';
  exception when insufficient_privilege then
    raise notice 'OK: Produkt löschen (Admin): %', sqlerrm;
  end;

  -- Produktinfos und technische Daten: anlegen, ändern, löschen
  insert into public.produkt_infos (produkt_id, art, position, inhalt)
  values (v_produkt, 'hinweis', 1, 'Testhinweis') returning id into v_info;
  update public.produkt_infos set inhalt = 'Geänderter Testhinweis' where id = v_info;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann Produktinfos nicht ändern.'; end if;
  delete from public.produkt_infos where id = v_info;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann Produktinfos nicht löschen.'; end if;
  insert into public.produkt_daten (produkt_id, position, bezeichnung, wert)
  values (v_produkt, 1, 'Marke', 'W24');
  update public.produkt_daten set wert = 'W24 Test' where produkt_id = v_produkt;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann technische Daten nicht ändern.'; end if;
  delete from public.produkt_daten where produkt_id = v_produkt;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann technische Daten nicht löschen.'; end if;
  raise notice 'OK: Admin pflegt Produkte, Infos und technische Daten';

  -- Profile und Adressen anderer Kunden: ändern und anlegen
  update public.kundenprofile set nachname = 'Muster-Admin' where id = '00000000-0000-4000-8000-000000000001';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann Profile nicht ändern.'; end if;
  update public.rechnungsadressen set ort = 'Adminstadt' where kunde_id = '00000000-0000-4000-8000-000000000001';
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann Adressen nicht ändern.'; end if;
  insert into public.rechnungsadressen (kunde_id, empfaenger, strasse, hausnummer, plz, ort)
  values ('00000000-0000-4000-8000-000000000112', 'Erika Test', 'Werkstattgasse', '3', '00000', 'Testhausen');
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann keine Adresse anlegen.'; end if;
  raise notice 'OK: Admin ändert Profile und Adressen';

  -- Statuswechsel und Rückbuchung: genau einmal
  -- Startbestand 50, Abbuchung: Schrauben -2 (= 48), Akkuschrauber -3 (= 47)
  update public.bestellungen set status = 'versendet' where id = current_setting('test.best_a')::bigint;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann den Status nicht ändern.'; end if;
  begin
    update public.bestellungen set status = 'storniert' where id = current_setting('test.best_a')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: versendet -> storniert wurde erlaubt.';
  exception when check_violation then
    raise notice 'OK: versendet -> storniert abgelehnt: %', sqlerrm;
  end;
  if (select lagerbestand from public.produkte where id = current_setting('test.schrauben')::bigint) <> 48 then
    raise exception 'TEST FEHLGESCHLAGEN: Versand oder abgelehntes Storno hat den Bestand verändert.';
  end if;

  if (select lagerbestand from public.produkte where id = current_setting('test.akku')::bigint) <> 47 then
    raise exception 'TEST FEHLGESCHLAGEN: Bestand vor dem Storno ist nicht 47.';
  end if;
  update public.bestellungen set status = 'storniert' where id = current_setting('test.best_b')::bigint;
  if (select lagerbestand from public.produkte where id = current_setting('test.akku')::bigint) <> 50 then
    raise exception 'TEST FEHLGESCHLAGEN: Storno hat den Bestand nicht genau einmal zurückgebucht (erwartet 50).';
  end if;

  -- Erneut stornieren: keine zweite Rückbuchung
  update public.bestellungen set status = 'storniert' where id = current_setting('test.best_b')::bigint;
  if (select lagerbestand from public.produkte where id = current_setting('test.akku')::bigint) <> 50 then
    raise exception 'TEST FEHLGESCHLAGEN: Erneutes Storno hat den Bestand ein zweites Mal zurückgebucht.';
  end if;

  -- Weg von storniert: abgelehnt, Bestand unverändert
  begin
    update public.bestellungen set status = 'neu' where id = current_setting('test.best_b')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: storniert -> neu wurde erlaubt.';
  exception when check_violation then
    raise notice 'OK: storniert -> neu abgelehnt: %', sqlerrm;
  end;
  begin
    update public.bestellungen set status = 'versendet' where id = current_setting('test.best_b')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: storniert -> versendet wurde erlaubt.';
  exception when check_violation then
    raise notice 'OK: storniert -> versendet abgelehnt: %', sqlerrm;
  end;
  if (select lagerbestand from public.produkte where id = current_setting('test.akku')::bigint) <> 50 then
    raise exception 'TEST FEHLGESCHLAGEN: Abgelehnte Statuswechsel haben den Bestand verändert.';
  end if;
  raise notice 'OK: Statuswechsel und Rückbuchung genau einmal (47 -> 50)';

  -- Inaktives Produkt wieder aktivieren: erlaubt
  update public.produkte set ist_aktiv = true where id = current_setting('test.akku')::bigint;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann ein Produkt nicht aktivieren.'; end if;

  -- Andere Spalten der Bestellung ändern: permission denied
  begin
    update public.bestellungen set versandkosten_cent = 0 where id = current_setting('test.best_a')::bigint;
    raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann Versandkosten ändern.';
  exception when insufficient_privilege then
    raise notice 'OK: Versandkosten ändern (Admin): %', sqlerrm;
  end;

  -- Admins anlegen oder löschen über die API: permission denied
  begin
    insert into public.admins (user_id) values ('00000000-0000-4000-8000-000000000001');
    raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann über die API Admins anlegen.';
  exception when insufficient_privilege then
    raise notice 'OK: Admin anlegen über API: %', sqlerrm;
  end;
  begin
    delete from public.admins where user_id = '00000000-0000-4000-8000-000000000099';
    raise exception 'TEST FEHLGESCHLAGEN: Der Admin kann über die API Admins löschen.';
  exception when insufficient_privilege then
    raise notice 'OK: Admin löschen über API: %', sqlerrm;
  end;
end $$;

reset role;

-- =====================================================================
-- Alles zurücknehmen. Danach stehen keine Testdaten mehr in der
-- Datenbank. Nur die Zähler für neue ids sind weitergelaufen (Lücken).
-- =====================================================================
rollback;

select 'Alle Tests bestanden. Alle Testdaten wurden zurückgenommen (rollback). Hinweis: Zähler für neue ids sind weitergelaufen.' as ergebnis;
