-- =====================================================================
-- WERKSTATT24 – Test für Kontaktanfragen und Chat-Protokoll
-- (Tabellen, Trigger, Rechte, RLS, Auswertungsfunktionen, Mengenbremsen,
-- Löschfunktion)
-- Quelle: datenmodell.md ("kontaktanfragen", "chat_protokoll",
-- "Chat-Assistent in Supabase", Beispieldaten).
--
-- Was macht dieses Skript?
--   Es arbeitet in EINER Transaktion und nimmt am Ende alles zurück
--   (ROLLBACK). Es prüft:
--     1. anon legt eine gültige Kontaktanfrage an; Zeitpunkt, Status,
--        Leerzeichen und Kleinschreibung setzt der Server,
--     2. ungültige Kontaktanfragen und verbotene Zugriffe von anon,
--     3. anon legt gültige Protokollzeilen an; ungültige werden abgelehnt
--        (seit 14.12.2026 auch: Gesprächs-ID und Antwortzeit sind Pflicht,
--        nur UUID Version 4, Antwortzeit 0 bis 60000 ms),
--     4. ein Kunde sieht und ändert nichts und darf nichts auswerten,
--     5. ein Admin liest, ändert nur den Status (erledigt_am folgt) und
--        darf sonst nichts ändern, anlegen oder löschen,
--     6. Kennzahlen und Fehler nach Art mit den Beispieldaten aus
--        datenmodell.md (Sollwerte: 5 Anfragen, 3 ok, 2 Fehler, 40,0 %,
--        7500/360 Tokens, 0,000930 $, 2 Formulare, 1 neu, 1 erledigt,
--        2 Gespräche, Antwortzeit Mittel 2525 ms und Maximum 5000 ms),
--        Fenstergrenzen und leeres Fenster,
--     7. die Löschfunktion (älter als 30 Tage weg, jüngere bleiben),
--     8. die Mengenbremse für Kontaktanfragen (etwa 20 pro Stunde),
--     9. die Mengenbremse für das Protokoll (etwa 1000 pro Stunde).
--
-- Ergebnis:
--   * Alles in Ordnung: Am Ende erscheint "Alle Chat-Tests bestanden".
--   * Ein Test schlägt fehl: Abbruch mit "TEST FEHLGESCHLAGEN: …".
--
-- Hinweise zum Ablauf:
--   * Voraussetzung: schema.sql und chat.sql wurden ausgeführt. Der
--     Löschjob (pg_cron) wird hier NICHT gebraucht.
--   * Immer das GANZE Skript ausführen, nie nur einen markierten Teil.
--   * Am Ende steht ROLLBACK. Alle Testdaten werden zurückgenommen, auch
--     wenn ein Test fehlschlägt (dann wird nie "commit" erreicht).
--   * Die "OK: …"-Meldungen (NOTICE) zeigt der SQL-Editor eventuell nicht
--     an. Maßgeblich sind die Schlussmeldung oder die Fehlermeldung.
--   * Nach einem Fehler meldet der Editor eventuell "current transaction
--     is aborted". Dann einmal nur "rollback;" ausführen.
--   * Zähler für neue ids laufen trotz ROLLBACK weiter (akzeptiert). Ein
--     Lauf verbraucht je nach Füllstand bis zu etwa 1000 ids von
--     chat_protokoll (Test der Stundenbremse) und etwa 30 ids von
--     kontaktanfragen. Lücken in den ids sind akzeptiert.
--   * Für den Test der Löschfunktion löscht das Skript vorübergehend auch
--     echte Zeilen, die älter als 30 Tage sind. Das ROLLBACK stellt sie
--     wieder her.
--   * Für die Stundenbremsen füllt das Skript die letzte Stunde bis zur
--     Grenze auf (bis zu 20 Kontaktanfragen und bis zu etwa 1000 kleine
--     Protokollzeilen, nur in dieser Transaktion, wenige Sekunden). Andere
--     Nutzer sehen diese Zeilen nicht. Gibt es schon mehr als 10
--     Kontaktanfragen bzw. 700 Protokollzeilen in der letzten Stunde,
--     bricht der Test vorher ab. Dann später wiederholen.
--   * Erfolgsmeldung: "Alle Chat-Tests bestanden" erscheint nur, wenn der
--     letzte Test erreicht wurde. Dafür setzt das Skript ganz am Ende eine
--     Sitzungssperre (advisory lock 24/707) als Merker. Ein ROLLBACK hebt
--     sie nicht auf; die Schlussabfrage gibt sie wieder frei.
--   * Reihenfolge beim Eintragen in PostgreSQL: erst der Trigger, dann die
--     RLS-Regel (with check), dann NOT NULL, CHECK. Ein unbekanntes
--     Anliegen bzw. Ergebnis scheitert deshalb an der RLS-Regel (42501).
--
-- Feste, erkennbare Testdaten:
--   * Testkonten 00000000-0000-4000-8000-000000000791 (Kunde),
--                00000000-0000-4000-8000-000000000799 (Admin),
--                E-Mails chat-test-…@example.com
--   * Kontaktanfragen mit E-Mails chat-test-…@example.com bzw. den
--     erfundenen Beispielnamen aus datenmodell.md
--   * Gesprächs-IDs 00000000-0000-4000-8000-0000000007a1 bis …7a9
--   * Zeitpunkte der Kennzahlen-Testdaten im Jahr 2099 (echte Daten liegen
--     nie dort). Die Auswertung läuft mit p_bis im Jahr 2099.
--
-- Was dieser Test NICHT prüft (erst nach Ausführung in Supabase bzw.
-- später im Browser):
--   * echte Anfragen über die REST-Schnittstelle (PostgREST) mit
--     Publishable Key und Anmelde-Token; hier werden die Rollen nur mit
--     "set local role" und request.jwt.claims nachgestellt,
--   * die Funktion chat und das Chatfenster,
--   * den Cron-Job selbst (nur die Funktion, die er aufruft),
--   * gleichzeitige Anfragen,
--   * Meldungen des Security Advisors.
--
-- Annahme: Der SQL-Editor (Rolle postgres) darf in auth.users einfügen
-- und mit "set local role" die Rollen anon und authenticated annehmen
-- (wie in rls-test.sql und statistik-test.sql).
-- Alle Testdaten sind erfunden.
-- =====================================================================

-- Merker für die Erfolgsmeldung: Reste früherer Läufe in derselben
-- Sitzung freigeben (Sitzungssperre 24/707, siehe Kopf).
do $$
begin
  while exists (select 1 from pg_locks
                 where locktype = 'advisory' and pid = pg_backend_pid()
                   and classid = 24 and objid = 707 and objsubid = 2) loop
    perform pg_advisory_unlock(24, 707);
  end loop;
end $$;

begin;

-- =====================================================================
-- 0. Vorbereitung als postgres
-- =====================================================================
do $$
declare
  v_anzahl integer;
begin
  if to_regclass('public.kontaktanfragen') is null
     or to_regclass('public.chat_protokoll') is null
     or to_regprocedure('public.chat_kennzahlen(timestamptz)') is null
     or to_regprocedure('public.chat_fehler(timestamptz)') is null
     or to_regprocedure('privat.chat_aufraeumen()') is null then
    raise exception 'TEST FEHLGESCHLAGEN: Bitte zuerst chat.sql ausführen.';
  end if;

  -- Keine Reste früherer Testläufe und keine Daten in den Testzeiträumen.
  if exists (select 1 from public.kontaktanfragen
              where email like 'chat-test-%@example.com'
                 or erstellt_am >= timestamptz '2098-01-01 00:00+00')
     or exists (select 1 from public.chat_protokoll
                 where erfasst_am >= timestamptz '2098-01-01 00:00+00') then
    raise exception 'TEST FEHLGESCHLAGEN: Es gibt schon Testdaten oder Zeilen in den Jahren 2098/2099.';
  end if;
  if exists (select 1 from auth.users
              where id in ('00000000-0000-4000-8000-000000000791', '00000000-0000-4000-8000-000000000799')
                 or email like 'chat-test-%@example.com') then
    raise exception 'TEST FEHLGESCHLAGEN: Die Testkonten gibt es schon.';
  end if;

  select count(*) into v_anzahl from public.kontaktanfragen
   where erstellt_am > now() - interval '1 hour' and erstellt_am <= now();
  if v_anzahl > 10 then
    raise exception 'TEST FEHLGESCHLAGEN: Schon % Kontaktanfragen in der letzten Stunde. Bitte später wiederholen.', v_anzahl;
  end if;
  select count(*) into v_anzahl from public.chat_protokoll
   where erfasst_am > now() - interval '1 hour' and erfasst_am <= now();
  if v_anzahl > 700 then
    raise exception 'TEST FEHLGESCHLAGEN: Schon % Protokollzeilen in der letzten Stunde. Bitte später wiederholen.', v_anzahl;
  end if;
end $$;

-- Testkonten: ein Kunde und ein Admin (erfundene Daten).
insert into auth.users (instance_id, id, aud, role, email,
                        raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
select '00000000-0000-0000-0000-000000000000'::uuid, v.id::uuid,
       'authenticated', 'authenticated', v.email, '{}'::jsonb, v.meta, now(), now()
  from (values
    ('00000000-0000-4000-8000-000000000791', 'chat-test-kunde@example.com',
       jsonb_build_object('vorname', 'Test', 'nachname', 'Kundin')),
    ('00000000-0000-4000-8000-000000000799', 'chat-test-admin@example.com',
       '{}'::jsonb)
  ) as v (id, email, meta);

insert into public.admins (user_id) values ('00000000-0000-4000-8000-000000000799');

-- =====================================================================
-- 1. anon: gültige Kontaktanfrage, Serverwerte
-- =====================================================================
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

-- Leerzeichen am Rand und Großbuchstaben in der E-Mail: der Server säubert.
insert into public.kontaktanfragen (name, email, anliegen, nachricht)
values ('  Chat Test Kundin  ', '  Chat-Test-Kundin@Example.com ', 'reklamation',
        '  Mein Akkuschrauber startet nicht mehr.  ');

reset role;

do $$
declare
  v_id bigint;
begin
  select id into v_id from public.kontaktanfragen
   where email = 'chat-test-kundin@example.com'
     and name = 'Chat Test Kundin'
     and nachricht = 'Mein Akkuschrauber startet nicht mehr.'
     and anliegen = 'reklamation'
     and status = 'neu'
     and erstellt_am = now()
     and erledigt_am is null;
  if v_id is null then
    raise exception 'TEST FEHLGESCHLAGEN: Kontaktanfrage fehlt oder Serverwerte (Zeit, Status, Säuberung) stimmen nicht.';
  end if;
  perform set_config('test.k1', v_id::text, true);
  raise notice 'OK: anon legt eine Kontaktanfrage an; Zeit, Status, Leerzeichen und Kleinschreibung setzt der Server.';
end $$;

-- =====================================================================
-- 2. anon: ungültige Kontaktanfragen und verbotene Zugriffe
--    23514 = Prüfregel bzw. Trigger, 23502 = Pflichtfeld fehlt,
--    42501 = fehlendes Recht oder RLS-Regel
-- =====================================================================
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
declare
  f record;
begin
  for f in
    select * from (values
      ('fremde E-Mail-Domain',      $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values ('Chat Test', 'chat-test@beispiel.invalid', 'konto', 'Ich komme nicht in mein Konto.')$q$, '23514'),
      ('E-Mail ohne @',             $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values ('Chat Test', 'chat-test.example.com', 'konto', 'Ich komme nicht in mein Konto.')$q$, '23514'),
      ('E-Mail mit Subdomain',      $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values ('Chat Test', 'chat-test@mail.example.com', 'konto', 'Ich komme nicht in mein Konto.')$q$, '23514'),
      ('Name zu kurz',              $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values ('A', 'chat-test@example.com', 'konto', 'Ich komme nicht in mein Konto.')$q$, '23514'),
      ('Name mit Zeilenumbruch',    $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values ('Chat' || chr(10) || 'Test', 'chat-test@example.com', 'konto', 'Ich komme nicht in mein Konto.')$q$, '23514'),
      ('Name über 100 Zeichen',     $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values (repeat('x', 101), 'chat-test@example.com', 'konto', 'Ich komme nicht in mein Konto.')$q$, '23514'),
      ('Name über 200 (Trigger)',   $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values (repeat('x', 201), 'chat-test@example.com', 'konto', 'Ich komme nicht in mein Konto.')$q$, '23514'),
      ('Nachricht zu kurz',         $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values ('Chat Test', 'chat-test@example.com', 'konto', 'kurz')$q$, '23514'),
      ('Nachricht über 1000',       $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values ('Chat Test', 'chat-test@example.com', 'konto', repeat('x', 1001))$q$, '23514'),
      ('Name fehlt',                $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values (null, 'chat-test@example.com', 'konto', 'Ich komme nicht in mein Konto.')$q$, '23502'),
      ('unbekanntes Anliegen (RLS)', $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values ('Chat Test', 'chat-test@example.com', 'werbung', 'Ich komme nicht in mein Konto.')$q$, '42501'),
      ('Status setzen',             $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht, status) values ('Chat Test', 'chat-test@example.com', 'konto', 'Ich komme nicht in mein Konto.', 'erledigt')$q$, '42501'),
      ('erstellt_am setzen',        $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht, erstellt_am) values ('Chat Test', 'chat-test@example.com', 'konto', 'Ich komme nicht in mein Konto.', now())$q$, '42501'),
      ('Anlegen mit returning',     $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values ('Chat Test', 'chat-test@example.com', 'konto', 'Ich komme nicht in mein Konto.') returning id$q$, '42501'),
      ('Lesen',                     $q$select count(*) from public.kontaktanfragen$q$, '42501'),
      ('Ändern',                    $q$update public.kontaktanfragen set status = 'erledigt'$q$, '42501'),
      ('Löschen',                   $q$delete from public.kontaktanfragen$q$, '42501'),
      ('Leeren (truncate)',         $q$truncate public.kontaktanfragen$q$, '42501'),
      ('chat_kennzahlen',           $q$select * from public.chat_kennzahlen()$q$, '42501'),
      ('chat_fehler',               $q$select * from public.chat_fehler()$q$, '42501'),
      ('privat.chat_aufraeumen',    $q$select * from privat.chat_aufraeumen()$q$, '42501')
    ) as v (name, befehl, erwartet)
  loop
    begin
      execute f.befehl;
      raise exception 'TEST FEHLGESCHLAGEN: anon: "%" war erlaubt.', f.name;
    exception when others then
      if sqlerrm like 'TEST FEHLGESCHLAGEN%' then raise; end if;
      if sqlstate <> f.erwartet then
        raise exception 'TEST FEHLGESCHLAGEN: anon: "%" – erwartet %, erhalten % (%).', f.name, f.erwartet, sqlstate, sqlerrm;
      end if;
      raise notice 'OK: anon: % abgelehnt (%)', f.name, sqlstate;
    end;
  end loop;
end $$;

reset role;

do $$
begin
  if (select count(*) from public.kontaktanfragen where erstellt_am = now()) <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Eine ungültige Kontaktanfrage wurde gespeichert.';
  end if;
end $$;

-- =====================================================================
-- 3. anon: Chat-Protokoll gültig und ungültig
-- =====================================================================
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

insert into public.chat_protokoll (ergebnis, fehlerart, eingabe_tokens, ausgabe_tokens, formular_angeboten,
                                   gespraech_id, antwortzeit_ms)
values ('ok', null, 4321, 123, true, '00000000-0000-4000-8000-0000000007a1', 1234),
       ('fehler', 'zeitlimit', 0, 0, false, '00000000-0000-4000-8000-0000000007a1', 15000);

do $$
declare
  f record;
begin
  for f in
    select * from (values
      ('ok mit Fehlerart',           $q$insert into public.chat_protokoll (ergebnis, fehlerart, gespraech_id, antwortzeit_ms) values ('ok', 'api', '00000000-0000-4000-8000-0000000007a1', 100)$q$, '23514'),
      ('fehler ohne Fehlerart',      $q$insert into public.chat_protokoll (ergebnis, fehlerart, gespraech_id, antwortzeit_ms) values ('fehler', null, '00000000-0000-4000-8000-0000000007a1', 100)$q$, '23514'),
      ('unbekannte Fehlerart',       $q$insert into public.chat_protokoll (ergebnis, fehlerart, gespraech_id, antwortzeit_ms) values ('fehler', 'hacker', '00000000-0000-4000-8000-0000000007a1', 100)$q$, '23514'),
      ('Eingabe negativ',            $q$insert into public.chat_protokoll (ergebnis, eingabe_tokens, gespraech_id, antwortzeit_ms) values ('ok', -1, '00000000-0000-4000-8000-0000000007a1', 100)$q$, '23514'),
      ('Eingabe über 100000',        $q$insert into public.chat_protokoll (ergebnis, eingabe_tokens, gespraech_id, antwortzeit_ms) values ('ok', 100001, '00000000-0000-4000-8000-0000000007a1', 100)$q$, '23514'),
      ('Ausgabe über 4096',          $q$insert into public.chat_protokoll (ergebnis, ausgabe_tokens, gespraech_id, antwortzeit_ms) values ('ok', 4097, '00000000-0000-4000-8000-0000000007a1', 100)$q$, '23514'),
      ('Gesprächs-ID nicht V4',      $q$insert into public.chat_protokoll (ergebnis, gespraech_id, antwortzeit_ms) values ('ok', '00000000-0000-1000-8000-0000000007a1', 100)$q$, '23514'),
      ('Antwortzeit negativ',        $q$insert into public.chat_protokoll (ergebnis, gespraech_id, antwortzeit_ms) values ('ok', '00000000-0000-4000-8000-0000000007a1', -1)$q$, '23514'),
      ('Antwortzeit über 60000',     $q$insert into public.chat_protokoll (ergebnis, gespraech_id, antwortzeit_ms) values ('ok', '00000000-0000-4000-8000-0000000007a1', 60001)$q$, '23514'),
      ('Gesprächs-ID fehlt (RLS)',   $q$insert into public.chat_protokoll (ergebnis, antwortzeit_ms) values ('ok', 100)$q$, '42501'),
      ('Antwortzeit fehlt (RLS)',    $q$insert into public.chat_protokoll (ergebnis, gespraech_id) values ('ok', '00000000-0000-4000-8000-0000000007a1')$q$, '42501'),
      ('unbekanntes Ergebnis (RLS)', $q$insert into public.chat_protokoll (ergebnis) values ('super')$q$, '42501'),
      ('Ergebnis leer (RLS)',        $q$insert into public.chat_protokoll (ergebnis) values (null)$q$, '42501'),
      ('erfasst_am setzen',          $q$insert into public.chat_protokoll (ergebnis, erfasst_am) values ('ok', now())$q$, '42501'),
      -- id: Je nach PostgreSQL-Version greift zuerst das fehlende Recht (42501)
      -- oder die Identity-Spalte "generated always" (428C9). Beides heißt:
      -- abgelehnt. Dass anon kein Recht auf id hat, prüft chat.sql selbst.
      ('id setzen',                  $q$insert into public.chat_protokoll (id, ergebnis) values (1, 'ok')$q$, '42501|428C9'),
      ('Anlegen mit returning',      $q$insert into public.chat_protokoll (ergebnis) values ('ok') returning id$q$, '42501'),
      ('Lesen',                      $q$select count(*) from public.chat_protokoll$q$, '42501'),
      ('Ändern',                     $q$update public.chat_protokoll set eingabe_tokens = 0$q$, '42501'),
      ('Löschen',                    $q$delete from public.chat_protokoll$q$, '42501'),
      ('Leeren (truncate)',          $q$truncate public.chat_protokoll$q$, '42501')
    ) as v (name, befehl, erwartet)
  loop
    begin
      execute f.befehl;
      raise exception 'TEST FEHLGESCHLAGEN: anon: "%" war erlaubt.', f.name;
    exception when others then
      if sqlerrm like 'TEST FEHLGESCHLAGEN%' then raise; end if;
      if sqlstate <> all (string_to_array(f.erwartet, '|')) then
        raise exception 'TEST FEHLGESCHLAGEN: anon: "%" – erwartet %, erhalten % (%).', f.name, f.erwartet, sqlstate, sqlerrm;
      end if;
      raise notice 'OK: anon: % abgelehnt (%)', f.name, sqlstate;
    end;
  end loop;
end $$;

reset role;

do $$
begin
  if (select count(*) from public.chat_protokoll where erfasst_am = now()) <> 2
     or not exists (select 1 from public.chat_protokoll
                     where erfasst_am = now() and ergebnis = 'ok' and fehlerart is null
                       and eingabe_tokens = 4321 and ausgabe_tokens = 123 and formular_angeboten
                       and gespraech_id = '00000000-0000-4000-8000-0000000007a1' and antwortzeit_ms = 1234)
     or not exists (select 1 from public.chat_protokoll
                     where erfasst_am = now() and ergebnis = 'fehler' and fehlerart = 'zeitlimit'
                       and eingabe_tokens = 0 and ausgabe_tokens = 0 and not formular_angeboten
                       and gespraech_id = '00000000-0000-4000-8000-0000000007a1' and antwortzeit_ms = 15000) then
    raise exception 'TEST FEHLGESCHLAGEN: Protokollzeilen fehlen, eine ungültige wurde gespeichert oder erfasst_am stammt nicht vom Server.';
  end if;
  raise notice 'OK: anon legt gültige Protokollzeilen an; ungültige werden abgelehnt.';
end $$;

-- =====================================================================
-- 4. Kunde: sieht nichts, ändert nichts, wertet nichts aus
-- =====================================================================
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000791", "role": "authenticated"}', true);

do $$
declare
  n integer;
  f record;
begin
  select count(*) into n from public.kontaktanfragen;
  if n <> 0 then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde sieht % Kontaktanfragen.', n;
  end if;
  select count(*) into n from public.chat_protokoll;
  if n <> 0 then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde sieht % Protokollzeilen.', n;
  end if;
  raise notice 'OK: Kunde sieht keine Kontaktanfragen und kein Protokoll';

  update public.kontaktanfragen set status = 'erledigt';
  get diagnostics n = row_count;
  if n <> 0 then
    raise exception 'TEST FEHLGESCHLAGEN: Kunde konnte % Kontaktanfragen ändern.', n;
  end if;
  raise notice 'OK: Kunde kann den Status nicht ändern (RLS, 0 Zeilen)';

  for f in
    select * from (values
      ('Kontaktanfrage anlegen',  $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values ('Chat Test', 'chat-test@example.com', 'konto', 'Ich komme nicht in mein Konto.')$q$),
      ('Protokoll anlegen',       $q$insert into public.chat_protokoll (ergebnis) values ('ok')$q$),
      ('Name ändern',             $q$update public.kontaktanfragen set name = 'Andere Person'$q$),
      ('Protokoll ändern',        $q$update public.chat_protokoll set eingabe_tokens = 0$q$),
      ('Kontaktanfragen löschen', $q$delete from public.kontaktanfragen$q$),
      ('Protokoll löschen',       $q$delete from public.chat_protokoll$q$),
      ('Leeren (truncate)',       $q$truncate public.kontaktanfragen$q$),
      ('chat_kennzahlen',         $q$select * from public.chat_kennzahlen()$q$),
      ('chat_fehler',             $q$select * from public.chat_fehler()$q$),
      ('privat.chat_aufraeumen',  $q$select * from privat.chat_aufraeumen()$q$)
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
  if (select status from public.kontaktanfragen where id = current_setting('test.k1')::bigint) <> 'neu' then
    raise exception 'TEST FEHLGESCHLAGEN: Die Kontaktanfrage wurde durch den Kunden verändert.';
  end if;
end $$;

-- =====================================================================
-- 5. Admin: lesen, nur Status ändern, sonst nichts
-- =====================================================================
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000799", "role": "authenticated"}', true);

do $$
declare
  k1 constant bigint := current_setting('test.k1')::bigint;
  n integer;
  v_erledigt timestamptz;
  f record;
begin
  if not exists (select 1 from public.kontaktanfragen where id = k1) then
    raise exception 'TEST FEHLGESCHLAGEN: Admin sieht die Kontaktanfrage nicht.';
  end if;
  if (select count(*) from public.chat_protokoll where erfasst_am = now()) <> 2 then
    raise exception 'TEST FEHLGESCHLAGEN: Admin sieht die Protokollzeilen nicht.';
  end if;
  raise notice 'OK: Admin liest Kontaktanfragen und Protokoll';

  -- Auf erledigt: erledigt_am setzt der Server.
  update public.kontaktanfragen set status = 'erledigt' where id = k1;
  get diagnostics n = row_count;
  select erledigt_am into v_erledigt from public.kontaktanfragen where id = k1;
  if n <> 1 or v_erledigt is distinct from now() then
    raise exception 'TEST FEHLGESCHLAGEN: Admin: Wechsel auf erledigt fehlgeschlagen oder erledigt_am nicht gesetzt.';
  end if;
  raise notice 'OK: Admin markiert als erledigt, erledigt_am vom Server';

  -- Zurück auf neu: erledigt_am wird geleert.
  update public.kontaktanfragen set status = 'neu' where id = k1;
  select erledigt_am into v_erledigt from public.kontaktanfragen where id = k1;
  if v_erledigt is not null then
    raise exception 'TEST FEHLGESCHLAGEN: Admin: erledigt_am wurde beim Wechsel auf neu nicht geleert.';
  end if;
  raise notice 'OK: Admin setzt zurück auf neu, erledigt_am leer';

  for f in
    select * from (values
      ('ungültiger Status',          $q$update public.kontaktanfragen set status = 'unsinn' where id = current_setting('test.k1')::bigint$q$, '23514'),
      ('Name ändern',                $q$update public.kontaktanfragen set name = 'Andere Person'$q$, '42501'),
      ('erstellt_am ändern',         $q$update public.kontaktanfragen set erstellt_am = now()$q$, '42501'),
      ('erledigt_am selbst setzen',  $q$update public.kontaktanfragen set erledigt_am = now()$q$, '42501'),
      ('Kontaktanfrage anlegen',     $q$insert into public.kontaktanfragen (name, email, anliegen, nachricht) values ('Chat Test', 'chat-test@example.com', 'konto', 'Ich komme nicht in mein Konto.')$q$, '42501'),
      ('Kontaktanfragen löschen',    $q$delete from public.kontaktanfragen$q$, '42501'),
      ('Protokoll anlegen',          $q$insert into public.chat_protokoll (ergebnis) values ('ok')$q$, '42501'),
      ('Protokoll ändern',           $q$update public.chat_protokoll set eingabe_tokens = 0$q$, '42501'),
      ('Protokoll löschen',          $q$delete from public.chat_protokoll$q$, '42501'),
      ('Leeren Kontaktanfragen',     $q$truncate public.kontaktanfragen$q$, '42501'),
      ('Leeren Protokoll',           $q$truncate public.chat_protokoll$q$, '42501'),
      ('privat.chat_aufraeumen',     $q$select * from privat.chat_aufraeumen()$q$, '42501'),
      ('chat_kennzahlen ohne p_bis', $q$select * from public.chat_kennzahlen(null)$q$, '22023')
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

  -- Auswertung ist erlaubt.
  if (select count(*) from public.chat_kennzahlen()) <> 1 or (select count(*) from public.chat_fehler()) <> 8 then
    raise exception 'TEST FEHLGESCHLAGEN: Admin: Auswertungsfunktionen liefern nicht 1 bzw. 8 Zeilen.';
  end if;
  raise notice 'OK: Admin darf auswerten';
end $$;

reset role;

-- =====================================================================
-- 6. Kennzahlen mit den Beispieldaten aus datenmodell.md (Jahr 2099)
--    p_bis = 2099-12-10 10:30 UTC, Fenster (2099-11-10 10:30, 2099-12-10 10:30].
--    Zeile 5 liegt genau auf p_bis (gehört dazu). Zwei Grenzzeilen liegen
--    genau auf dem Fensterbeginn bzw. kurz nach p_bis (gehören nicht dazu).
-- =====================================================================
do $$
declare
  r    record;
  v_id bigint;
begin
  for r in
    select * from (values
      -- Gespräch …7a2: zwei Fragen; Zeile 3 ist eine alte Zeile ohne Gesprächs-ID
      -- und Antwortzeit (vor der Erweiterung), sie zählt dort nicht mit;
      -- Gespräch …7a3: zwei Anfragen. Sollwerte: 2 Gespräche,
      -- Antwortzeit Mittel (1200 + 1800 + 2100 + 5000) / 4 = 2525 ms, Maximum 5000 ms.
      (timestamptz '2099-12-10 10:00+00', 'ok',     null::text,     2400, 120,  false, '00000000-0000-4000-8000-0000000007a2'::uuid, 1200),
      (timestamptz '2099-12-10 10:04+00', 'ok',     null,           2500, 150,  true,  '00000000-0000-4000-8000-0000000007a2', 1800),
      (timestamptz '2099-12-10 10:10+00', 'fehler', 'anfragelimit', 0,    0,    false, null, null),
      (timestamptz '2099-12-10 10:18+00', 'ok',     null,           2600, 90,   true,  '00000000-0000-4000-8000-0000000007a3', 2100),
      (timestamptz '2099-12-10 10:30+00', 'fehler', 'sortiment',    0,    0,    false, '00000000-0000-4000-8000-0000000007a3', 5000),
      -- Grenzzeilen, nicht im Fenster (eigene Gespräche, Antwortzeit 60000):
      (timestamptz '2099-11-10 10:30+00', 'ok',     null,           9000, 1000, true,  '00000000-0000-4000-8000-0000000007a8', 60000),
      (timestamptz '2099-12-10 10:30:00.000001+00', 'fehler', 'api', 9000, 1000, true, '00000000-0000-4000-8000-0000000007a9', 60000)
    ) as v (zeit, ergebnis, fehlerart, ein, aus, formular, gespraech, zeit_ms)
  loop
    insert into public.chat_protokoll (ergebnis, fehlerart, eingabe_tokens, ausgabe_tokens, formular_angeboten,
                                       gespraech_id, antwortzeit_ms)
    values (r.ergebnis, r.fehlerart, r.ein, r.aus, r.formular, r.gespraech, r.zeit_ms)
    returning id into v_id;
    update public.chat_protokoll set erfasst_am = r.zeit where id = v_id;
  end loop;

  for r in
    select * from (values
      (timestamptz '2099-12-10 10:05+00', 'Erika Beispiel', 'erika.beispiel@example.com', 'reklamation', 'Mein Akkuschrauber startet nicht mehr.', 'erledigt'),
      (timestamptz '2099-12-10 10:20+00', 'Tom Test',       'tom.test@example.com',       'konto',       'Ich komme nicht in mein Kundenkonto.',    'neu'),
      -- Grenzzeile, nicht im Fenster:
      (timestamptz '2099-11-10 10:30+00', 'Grenz Fall',     'chat-test-grenze@example.com', 'sonstiges', 'Diese Anfrage liegt am Fensterbeginn.',  'neu')
    ) as v (zeit, name, email, anliegen, nachricht, status)
  loop
    insert into public.kontaktanfragen (name, email, anliegen, nachricht)
    values (r.name, r.email, r.anliegen, r.nachricht)
    returning id into v_id;
    update public.kontaktanfragen set erstellt_am = r.zeit, status = r.status where id = v_id;
  end loop;
end $$;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "00000000-0000-4000-8000-000000000799", "role": "authenticated"}', true);

do $$
declare
  p_bis constant timestamptz := '2099-12-10 10:30+00';
  k record;
  v_arten  text[];
  v_anzahl bigint[];
begin
  select * into k from public.chat_kennzahlen(p_bis);
  if k.zeitraum_von <> p_bis - interval '30 days' or k.zeitraum_bis <> p_bis then
    raise exception 'TEST FEHLGESCHLAGEN: Kennzahlen: Zeitraum falsch (% bis %).', k.zeitraum_von, k.zeitraum_bis;
  end if;
  if k.anfragen <> 5 or k.erfolgreich <> 3 or k.fehler <> 2 then
    raise exception 'TEST FEHLGESCHLAGEN: Kennzahlen: Anfragen/erfolgreich/Fehler = %/%/%, erwartet 5/3/2.', k.anfragen, k.erfolgreich, k.fehler;
  end if;
  if k.fehlerquote <> 40.0 then
    raise exception 'TEST FEHLGESCHLAGEN: Kennzahlen: Fehlerquote %, erwartet 40.0.', k.fehlerquote;
  end if;
  if k.eingabe_tokens <> 7500 or k.ausgabe_tokens <> 360 then
    raise exception 'TEST FEHLGESCHLAGEN: Kennzahlen: Tokens %/%, erwartet 7500/360.', k.eingabe_tokens, k.ausgabe_tokens;
  end if;
  -- Handrechnung: 7500 x 0,10 / 1.000.000 + 360 x 0,50 / 1.000.000 = 0,000930
  if k.kosten_usd <> 0.000930 then
    raise exception 'TEST FEHLGESCHLAGEN: Kennzahlen: Kosten %, erwartet 0.000930.', k.kosten_usd;
  end if;
  if k.formular_angeboten <> 2 or k.kontakt_neu <> 1 or k.kontakt_erledigt <> 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Kennzahlen: Formulare/neu/erledigt = %/%/%, erwartet 2/1/1.', k.formular_angeboten, k.kontakt_neu, k.kontakt_erledigt;
  end if;
  if k.gespraeche <> 2 or k.antwortzeit_mittel_ms <> 2525 or k.antwortzeit_max_ms <> 5000 then
    raise exception 'TEST FEHLGESCHLAGEN: Kennzahlen: Gespräche/Mittel/Maximum = %/%/%, erwartet 2/2525/5000.', k.gespraeche, k.antwortzeit_mittel_ms, k.antwortzeit_max_ms;
  end if;
  raise notice 'OK: Kennzahlen stimmen mit der Handrechnung aus datenmodell.md überein (inkl. Fenstergrenzen, Gespräche und Antwortzeit)';

  select array_agg(f.fehlerart order by f.nr), array_agg(f.anzahl order by f.nr)
    into v_arten, v_anzahl
    from public.chat_fehler(p_bis) with ordinality as f (fehlerart, anzahl, nr);
  if v_arten is distinct from array['sortiment', 'zeitlimit', 'anfragelimit', 'schluessel', 'api', 'abgelehnt', 'leer', 'unbekannt']
     or v_anzahl is distinct from array[1, 0, 1, 0, 0, 0, 0, 0]::bigint[] then
    raise exception 'TEST FEHLGESCHLAGEN: Fehler nach Art: % / %.', v_arten, v_anzahl;
  end if;
  raise notice 'OK: Fehler nach Art (sortiment 1, anfragelimit 1, sonst 0; Grenzzeile api nicht gezählt)';

  -- Leeres Fenster: Nullen, Quote leer (keine Division durch 0).
  select * into k from public.chat_kennzahlen('2098-06-01 00:00+00');
  if k.anfragen <> 0 or k.erfolgreich <> 0 or k.fehler <> 0 or k.fehlerquote is not null
     or k.eingabe_tokens <> 0 or k.ausgabe_tokens <> 0 or k.kosten_usd <> 0
     or k.formular_angeboten <> 0 or k.kontakt_neu <> 0 or k.kontakt_erledigt <> 0
     or k.gespraeche <> 0 or k.antwortzeit_mittel_ms is not null or k.antwortzeit_max_ms is not null then
    raise exception 'TEST FEHLGESCHLAGEN: Leeres Fenster liefert keine Nullen bzw. keine leeren Werte.';
  end if;
  raise notice 'OK: leeres Fenster (Nullen, Fehlerquote leer)';
end $$;

reset role;

-- =====================================================================
-- 7. Löschfunktion: älter als 30 Tage weg, jüngere bleiben
--    Löscht vorübergehend auch echte alte Zeilen (ROLLBACK stellt sie her).
-- =====================================================================
do $$
declare
  v_k_alt bigint; v_k_jung bigint;
  v_p_alt bigint; v_p_jung bigint;
  r record;
begin
  insert into public.kontaktanfragen (name, email, anliegen, nachricht)
  values ('Chat Test Alt', 'chat-test-alt@example.com', 'sonstiges', 'Diese Anfrage ist alt.')
  returning id into v_k_alt;
  update public.kontaktanfragen set erstellt_am = now() - interval '31 days' where id = v_k_alt;

  insert into public.kontaktanfragen (name, email, anliegen, nachricht)
  values ('Chat Test Jung', 'chat-test-jung@example.com', 'sonstiges', 'Diese Anfrage ist jung.')
  returning id into v_k_jung;
  update public.kontaktanfragen set erstellt_am = now() - interval '29 days' where id = v_k_jung;

  insert into public.chat_protokoll (ergebnis) values ('ok') returning id into v_p_alt;
  update public.chat_protokoll set erfasst_am = now() - interval '31 days' where id = v_p_alt;
  insert into public.chat_protokoll (ergebnis) values ('ok') returning id into v_p_jung;
  update public.chat_protokoll set erfasst_am = now() - interval '29 days' where id = v_p_jung;

  select * into r from privat.chat_aufraeumen();
  if r.geloescht_kontakt < 1 or r.geloescht_protokoll < 1 then
    raise exception 'TEST FEHLGESCHLAGEN: Löschfunktion meldet %/% gelöschte Zeilen.', r.geloescht_kontakt, r.geloescht_protokoll;
  end if;
  if exists (select 1 from public.kontaktanfragen where id = v_k_alt)
     or exists (select 1 from public.chat_protokoll where id = v_p_alt) then
    raise exception 'TEST FEHLGESCHLAGEN: Alte Zeilen wurden nicht gelöscht.';
  end if;
  if not exists (select 1 from public.kontaktanfragen where id = v_k_jung)
     or not exists (select 1 from public.chat_protokoll where id = v_p_jung) then
    raise exception 'TEST FEHLGESCHLAGEN: Jüngere Zeilen wurden gelöscht.';
  end if;
  if exists (select 1 from public.kontaktanfragen where erstellt_am < now() - interval '30 days')
     or exists (select 1 from public.chat_protokoll where erfasst_am < now() - interval '30 days') then
    raise exception 'TEST FEHLGESCHLAGEN: Nach dem Aufräumen gibt es noch Zeilen älter als 30 Tage.';
  end if;
  -- Die Testdaten im Jahr 2099 liegen in der Zukunft und bleiben.
  if (select count(*) from public.chat_protokoll where erfasst_am >= timestamptz '2099-01-01 00:00+00') <> 7 then
    raise exception 'TEST FEHLGESCHLAGEN: Löschfunktion hat Zeilen aus 2099 entfernt.';
  end if;
  raise notice 'OK: Löschfunktion (alt gelöscht: Kontakt %, Protokoll %; jüngere bleiben)', r.geloescht_kontakt, r.geloescht_protokoll;
end $$;

-- =====================================================================
-- 8. Mengenbremse Kontaktanfragen (etwa 20 pro Stunde)
--    Als postgres bis zur Grenze auffüllen, dann als anon die nächste.
-- =====================================================================
do $$
declare
  v_jetzt integer;
  i integer;
begin
  select count(*) into v_jetzt from public.kontaktanfragen
   where erstellt_am > now() - interval '1 hour' and erstellt_am <= now();
  if v_jetzt >= 20 then
    raise exception 'TEST FEHLGESCHLAGEN: Grenze ist schon erreicht (%), Test nicht aussagekräftig.', v_jetzt;
  end if;
  for i in 1 .. 20 - v_jetzt loop
    insert into public.kontaktanfragen (name, email, anliegen, nachricht)
    values ('Chat Test Bremse', 'chat-test-bremse-' || i || '@example.com', 'sonstiges', 'Test der Mengenbremse.');
  end loop;
  if (select count(*) from public.kontaktanfragen
       where erstellt_am > now() - interval '1 hour' and erstellt_am <= now()) <> 20 then
    raise exception 'TEST FEHLGESCHLAGEN: Auffüllen bis 20 hat nicht geklappt.';
  end if;
end $$;

set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
begin
  insert into public.kontaktanfragen (name, email, anliegen, nachricht)
  values ('Chat Test Bremse', 'chat-test-bremse-21@example.com', 'sonstiges', 'Test der Mengenbremse.');
  raise exception 'TEST FEHLGESCHLAGEN: Kontaktanfrage 21 der Stunde wurde angenommen.';
exception when raise_exception then
  if sqlerrm not like '%je Stunde%' then raise; end if;
  raise notice 'OK: Stundenbremse Kontaktanfragen (%)', sqlerrm;
end $$;

reset role;

-- =====================================================================
-- 9. Mengenbremse Chat-Protokoll (etwa 1000 pro Stunde)
-- =====================================================================
do $$
declare
  v_jetzt integer;
begin
  select count(*) into v_jetzt from public.chat_protokoll
   where erfasst_am > now() - interval '1 hour' and erfasst_am <= now();
  if v_jetzt >= 1000 then
    raise exception 'TEST FEHLGESCHLAGEN: Grenze ist schon erreicht (%), Test nicht aussagekräftig.', v_jetzt;
  end if;
  insert into public.chat_protokoll (ergebnis)
  select 'ok' from generate_series(1, 1000 - v_jetzt);
  if (select count(*) from public.chat_protokoll
       where erfasst_am > now() - interval '1 hour' and erfasst_am <= now()) <> 1000 then
    raise exception 'TEST FEHLGESCHLAGEN: Auffüllen bis 1000 hat nicht geklappt.';
  end if;
end $$;

set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

do $$
begin
  insert into public.chat_protokoll (ergebnis, gespraech_id, antwortzeit_ms) values ('ok', '00000000-0000-4000-8000-0000000007a1', 100);
  raise exception 'TEST FEHLGESCHLAGEN: Protokollzeile 1001 der Stunde wurde angenommen.';
exception when raise_exception then
  if sqlerrm not like '%je Stunde%' then raise; end if;
  raise notice 'OK: Stundenbremse Chat-Protokoll (%)', sqlerrm;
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
  if not pg_try_advisory_lock(24, 707) then
    raise exception 'TEST FEHLGESCHLAGEN: Merker nicht setzbar. Läuft gleichzeitig ein zweiter Testlauf?';
  end if;
end $$;

rollback;

-- Die Meldung hängt vom Merker ab, nicht davon, ob diese Zeile erreicht
-- wird. pg_advisory_unlock gibt den Merker frei und liefert true nur, wenn
-- er gesetzt war (sonst zusätzlich eine harmlose WARNING).
select case when pg_advisory_unlock(24, 707)
            then 'Alle Chat-Tests bestanden. Alle Testdaten wurden zurückgenommen (rollback). Hinweis: Zähler für neue ids sind weitergelaufen.'
            else 'FEHLER: Die Chat-Tests sind NICHT vollständig durchgelaufen. Bitte die Fehlermeldung weiter oben lesen. Testdaten wurden zurückgenommen.'
       end as ergebnis;
