-- =====================================================================
-- WERKSTATT24 – KI-Chat-Assistent: Kontaktanfragen und Chat-Protokoll
-- für Supabase (PostgreSQL)
-- Quelle: datenmodell.md, Abschnitte "kontaktanfragen", "chat_protokoll"
-- und "Chat-Assistent in Supabase" (Stand 10.12.2026).
-- Fiktiver Demo-Shop. Nur erfundene Testdaten (E-Mails mit @example.com).
--
-- Was macht dieses Skript?
--   1. Legt die Tabellen public.kontaktanfragen und public.chat_protokoll
--      an (falls es sie noch nicht gibt) und prüft, ob vorhandene Tabellen
--      genau der erwarteten Struktur entsprechen. Sonst bricht es ab.
--   2. Setzt die Prüfregeln (CHECK) und Indizes.
--   3. Legt Trigger-Funktionen und die Löschfunktion im Schema "privat" an.
--   4. Legt die zwei Auswertungsfunktionen im Schema "public" an
--      (nur für Admins): chat_kennzahlen und chat_fehler.
--   5. Vergibt Rechte (GRANT) gezielt und schaltet Zugriffsregeln (RLS) ein.
--   6. Prüft am Ende selbst, ob Rechte und Regeln wie erwartet sind.
--
-- Voraussetzung: schema.sql wurde ausgeführt (Tabelle admins, Funktion
-- privat.ist_admin()). Bestehende Tabellen, Rechte und Regeln werden NICHT
-- verändert.
--
-- Mehrfach ausführbar: Es löscht keine Daten (kein DROP TABLE, TRUNCATE).
-- Ein DELETE steht nur in der Löschfunktion privat.chat_aufraeumen(), die
-- später der Cron-Job aufruft (chat-loeschjob.sql). Dieses Skript ruft sie
-- nicht auf. Die Prüfregeln werden bei jedem Lauf neu gesetzt ("drop
-- constraint if exists" + "add constraint"). Das entfernt nur die Regel,
-- nie Daten. Verletzt eine vorhandene Zeile eine Regel, bricht das Skript
-- ab und ändert nichts.
-- Alles läuft in einer Transaktion: Scheitert ein Befehl, ändert sich nichts.
--
-- Was in den Tabellen steht:
--   * kontaktanfragen: Name, E-Mail (nur @example.com), Anliegen,
--     Nachricht und Status aus dem Kontaktformular im Chat.
--   * chat_protokoll: je Anfrage an Claude eine Zeile mit Ergebnis,
--     Fehlerart, Tokens, zufälliger Gesprächs-ID und Antwortzeit.
--     KEINE Inhalte: keine Fragen, keine Antworten, keine IP-Adresse,
--     keine Benutzerkennung.
--
-- Erweiterung 14.12.2026 (datenmodell.md, "chat_protokoll"): Spalten
--   gespraech_id und antwortzeit_ms. Vorhandene Zeilen bleiben unverändert
--   (die neuen Felder sind dort leer). Neue Zeilen von anon brauchen beide
--   Werte (RLS). chat_kennzahlen wird dafür einmal entfernt und neu
--   angelegt, weil sich ihre Rückgabe ändert. Daten gehen dabei nicht
--   verloren.
--
-- Wie weit man den Daten trauen kann:
--   Beide Tabellen nehmen neue Zeilen vom öffentlichen Schlüssel (anon)
--   an. Jeder mit diesem Schlüssel kann also gültig aussehende, aber
--   erfundene Anfragen oder Protokollzeilen anlegen. Prüfregeln und
--   Mengenbremsen begrenzen das. Die geschätzten Kosten sind keine
--   Abrechnung, maßgeblich ist die Anthropic Console.
--
-- Erfolgsmeldung: Sie erscheint nur, wenn alle Prüfungen durchgelaufen
-- sind und das COMMIT geklappt hat. Sonst lautet die letzte Zeile
-- "NICHT ausgeführt".
--
-- Ausführen: nur von Hand im SQL-Editor von Supabase, nach Freigabe.
-- In diese Datei gehören niemals Schlüssel, Passwörter oder
-- Verbindungs-URLs.
-- =====================================================================

-- Merker für die Erfolgsmeldung: erst "nein". Er wird erst ganz am Ende
-- der Transaktion auf "ja" gesetzt. Scheitert die Transaktion, nimmt
-- PostgreSQL auch diese Änderung zurück, der Merker bleibt "nein".
select set_config('werkstatt24.chat_sql_ok', 'nein', false);

begin;

-- ---------------------------------------------------------------------
-- 0. Voraussetzungen prüfen
-- ---------------------------------------------------------------------
do $$
begin
  if to_regclass('public.admins') is null or to_regprocedure('privat.ist_admin()') is null then
    raise exception 'ABBRUCH: Bitte zuerst schema.sql ausführen (admins, privat.ist_admin fehlen).';
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 1. Tabellen
--    Beide stehen für sich: keine Fremdschlüssel zu Konten, Bestellungen
--    oder Produkten.
-- ---------------------------------------------------------------------
create table if not exists public.kontaktanfragen (
  id          bigint      generated always as identity primary key,
  name        text        not null,
  email       text        not null,
  anliegen    text        not null,
  nachricht   text        not null,
  status      text        not null default 'neu',
  erstellt_am timestamptz not null default now(),
  erledigt_am timestamptz
);

create table if not exists public.chat_protokoll (
  id                 bigint      generated always as identity primary key,
  erfasst_am         timestamptz not null default now(),
  ergebnis           text        not null,
  fehlerart          text,
  eingabe_tokens     integer     not null default 0,
  ausgabe_tokens     integer     not null default 0,
  formular_angeboten boolean     not null default false
);

-- Erweiterung 14.12.2026: Gesprächs-ID und Antwortzeit. "if not exists":
-- Bei einem erneuten Lauf passiert nichts. Ohne Standardwert, damit die
-- vorhandenen Zeilen nicht verändert werden (sie bleiben leer).
alter table public.chat_protokoll add column if not exists gespraech_id   uuid;
alter table public.chat_protokoll add column if not exists antwortzeit_ms integer;

-- Gab es die Tabellen schon, müssen sie genau so aussehen. Sonst Abbruch,
-- damit eine abweichende Struktur nicht unbemerkt bleibt.
-- Form je Spalte: name:typ:not null (t/f):identity (a oder leer):standardwert
do $$
declare
  v_tabelle text;
  v_soll    text;
  v_ist     text;
begin
  for v_tabelle, v_soll in
    select * from (values
      ('public.kontaktanfragen',
       'id:bigint:t:a:'
       || '|name:text:t::'
       || '|email:text:t::'
       || '|anliegen:text:t::'
       || '|nachricht:text:t::'
       || '|status:text:t::''neu''::text'
       || '|erstellt_am:timestamp with time zone:t::now()'
       || '|erledigt_am:timestamp with time zone:f::'),
      ('public.chat_protokoll',
       'id:bigint:t:a:'
       || '|erfasst_am:timestamp with time zone:t::now()'
       || '|ergebnis:text:t::'
       || '|fehlerart:text:f::'
       || '|eingabe_tokens:integer:t::0'
       || '|ausgabe_tokens:integer:t::0'
       || '|formular_angeboten:boolean:t::false'
       || '|gespraech_id:uuid:f::'
       || '|antwortzeit_ms:integer:f::')
    ) as v (t, s)
  loop
    select string_agg(a.attname || ':' || format_type(a.atttypid, a.atttypmod) || ':'
                      || a.attnotnull::text::char(1) || ':' || a.attidentity::text || ':'
                      || coalesce(pg_get_expr(d.adbin, d.adrelid), ''),
                      '|' order by a.attnum)
      into v_ist
      from pg_attribute a
      left join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
     where a.attrelid = v_tabelle::regclass and a.attnum > 0 and not a.attisdropped;

    if v_ist is distinct from v_soll then
      raise exception 'ABBRUCH: % weicht von der erwarteten Struktur ab. Ist: %', v_tabelle, v_ist;
    end if;
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- 2. Prüfregeln (CHECK) und Indizes
--    Leerzeichen am Rand entfernt der Trigger vor der Prüfung.
--    Die Regeln stellen sicher, dass auch Einträge am Trigger vorbei
--    (z. B. als postgres im SQL-Editor) gültig bleiben.
-- ---------------------------------------------------------------------
alter table public.kontaktanfragen drop constraint if exists kontaktanfragen_name_gueltig;
alter table public.kontaktanfragen add constraint kontaktanfragen_name_gueltig
  check (char_length(name) between 2 and 100
         and name = btrim(name, E' \t\r\n')
         and name !~ '[\r\n\t]');

-- Nur erfundene Testadressen: <name>@example.com, klein geschrieben.
alter table public.kontaktanfragen drop constraint if exists kontaktanfragen_email_gueltig;
alter table public.kontaktanfragen add constraint kontaktanfragen_email_gueltig
  check (char_length(email) <= 254
         and email ~ '^[a-z0-9._%+-]+@example\.com$');

alter table public.kontaktanfragen drop constraint if exists kontaktanfragen_anliegen_gueltig;
alter table public.kontaktanfragen add constraint kontaktanfragen_anliegen_gueltig
  check (anliegen in ('bestellung', 'reklamation', 'konto', 'sonstiges'));

alter table public.kontaktanfragen drop constraint if exists kontaktanfragen_nachricht_gueltig;
alter table public.kontaktanfragen add constraint kontaktanfragen_nachricht_gueltig
  check (char_length(nachricht) between 10 and 1000
         and nachricht = btrim(nachricht, E' \t\r\n'));

alter table public.kontaktanfragen drop constraint if exists kontaktanfragen_status_gueltig;
alter table public.kontaktanfragen add constraint kontaktanfragen_status_gueltig
  check (status in ('neu', 'erledigt'));

-- erledigt_am ist genau dann gefüllt, wenn die Anfrage erledigt ist.
alter table public.kontaktanfragen drop constraint if exists kontaktanfragen_erledigt_passend;
alter table public.kontaktanfragen add constraint kontaktanfragen_erledigt_passend
  check ((status = 'erledigt') = (erledigt_am is not null));

alter table public.chat_protokoll drop constraint if exists chat_protokoll_ergebnis_gueltig;
alter table public.chat_protokoll add constraint chat_protokoll_ergebnis_gueltig
  check (ergebnis in ('ok', 'fehler'));

-- Bei "ok" keine Fehlerart, bei "fehler" genau eine der festen Fehlerarten.
-- Wichtig: "fehlerart is not null" muss ausdrücklich dastehen. Sonst ergibt
-- "null in (...)" den Wert "unbekannt" (null), und eine CHECK-Regel mit
-- dem Ergebnis null gilt in PostgreSQL als erfüllt.
alter table public.chat_protokoll drop constraint if exists chat_protokoll_fehlerart_passend;
alter table public.chat_protokoll add constraint chat_protokoll_fehlerart_passend
  check ((ergebnis = 'ok' and fehlerart is null)
         or (ergebnis = 'fehler'
             and fehlerart is not null
             and fehlerart in ('sortiment', 'zeitlimit', 'anfragelimit', 'schluessel',
                               'api', 'abgelehnt', 'leer', 'unbekannt')));

-- Obergrenzen: Eingabe 100000 (bis dahin gilt der Preis in chat_kennzahlen),
-- Ausgabe 4096 (die Funktion chat begrenzt heute auf 1024).
alter table public.chat_protokoll drop constraint if exists chat_protokoll_tokens_bereich;
alter table public.chat_protokoll add constraint chat_protokoll_tokens_bereich
  check (eingabe_tokens between 0 and 100000 and ausgabe_tokens between 0 and 4096);

-- Gesprächs-ID: nur zufällige UUID Version 4 (wie crypto.randomUUID()).
-- Leer nur bei Zeilen vor der Erweiterung (neue Zeilen erzwingt RLS).
alter table public.chat_protokoll drop constraint if exists chat_protokoll_gespraech_id_v4;
alter table public.chat_protokoll add constraint chat_protokoll_gespraech_id_v4
  check (gespraech_id is null
         or gespraech_id::text ~ '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

-- Antwortzeit in ganzen Millisekunden, 0 bis 60 Sekunden.
alter table public.chat_protokoll drop constraint if exists chat_protokoll_antwortzeit_bereich;
alter table public.chat_protokoll add constraint chat_protokoll_antwortzeit_bereich
  check (antwortzeit_ms is null or antwortzeit_ms between 0 and 60000);

create index if not exists kontaktanfragen_erstellt_am_idx on public.kontaktanfragen (erstellt_am);
create index if not exists chat_protokoll_erfasst_am_idx  on public.chat_protokoll (erfasst_am);

-- ---------------------------------------------------------------------
-- 3. Funktionen im Schema privat (über die API nicht erreichbar)
-- ---------------------------------------------------------------------

-- Trigger vor jedem Eintrag in kontaktanfragen:
--   * setzt Zeitpunkt und Status (nur der Server),
--   * entfernt Leerzeichen am Rand, schreibt die E-Mail klein,
--   * prüft die ungefähre Mengenbremse (etwa 20 Anfragen pro Stunde).
-- "security definer": läuft mit den Rechten des Eigentümers (postgres),
-- damit er vorhandene Anfragen zählen kann, obwohl anon nichts lesen darf.
-- search_path ist leer, alle Namen haben ein Schema.
-- Mengenbremse ohne Sperren: Gleichzeitige Anfragen sehen einander nicht,
-- die Grenze kann deshalb leicht überschritten werden (akzeptiert).
create or replace function privat.kontakt_vor_eintrag()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  c_max_je_stunde constant integer := 20;
  v_anzahl integer;
begin
  new.erstellt_am := now();
  new.status := 'neu';
  new.erledigt_am := null;

  -- Überlange Texte sofort abweisen (vor jeder weiteren Verarbeitung).
  if char_length(new.name) > 200 or char_length(new.email) > 300 or char_length(new.nachricht) > 2000 then
    raise exception 'Kontakt: Text zu lang.' using errcode = 'check_violation';
  end if;

  new.name      := btrim(new.name, E' \t\r\n');
  new.email     := lower(btrim(new.email, E' \t\r\n'));
  new.nachricht := btrim(new.nachricht, E' \t\r\n');

  select count(*) into v_anzahl
    from (select 1 from public.kontaktanfragen k
           where k.erstellt_am > now() - interval '1 hour'
             and k.erstellt_am <= now()
           limit c_max_je_stunde) s;
  if v_anzahl >= c_max_je_stunde then
    raise exception 'Kontakt: Mengenbegrenzung je Stunde erreicht.' using errcode = 'raise_exception';
  end if;

  return new;
end;
$$;

-- Trigger vor jeder Änderung an kontaktanfragen:
-- setzt erledigt_am passend zum Status. Ändern darf über die API nur ein
-- Admin und nur die Spalte status (Spaltenrecht und RLS).
create or replace function privat.kontakt_vor_aenderung()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.status = 'erledigt' and old.status is distinct from 'erledigt' then
    new.erledigt_am := now();
  elsif new.status = 'erledigt' then
    new.erledigt_am := old.erledigt_am;  -- bleibt erledigt: Zeitpunkt unverändert
  else
    new.erledigt_am := null;
  end if;
  return new;
end;
$$;

-- Trigger vor jedem Eintrag in chat_protokoll:
--   * setzt den Zeitpunkt (nur der Server),
--   * prüft die ungefähre Mengenbremse (etwa 1000 Zeilen pro Stunde).
create or replace function privat.chat_protokoll_vor_eintrag()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  c_max_je_stunde constant integer := 1000;
  v_anzahl integer;
begin
  new.erfasst_am := now();

  select count(*) into v_anzahl
    from (select 1 from public.chat_protokoll c
           where c.erfasst_am > now() - interval '1 hour'
             and c.erfasst_am <= now()
           limit c_max_je_stunde) s;
  if v_anzahl >= c_max_je_stunde then
    raise exception 'Chat-Protokoll: Mengenbegrenzung je Stunde erreicht.' using errcode = 'raise_exception';
  end if;

  return new;
end;
$$;

-- Löschung alter Zeilen (älter als 30 Tage) in beiden Tabellen.
-- Wird stündlich vom Cron-Job aufgerufen (chat-loeschjob.sql).
-- Kein security definer: Der Cron-Job läuft als postgres.
create or replace function privat.chat_aufraeumen()
returns table (geloescht_kontakt bigint, geloescht_protokoll bigint)
language plpgsql
set search_path = ''
as $$
declare
  v_kontakt   bigint;
  v_protokoll bigint;
begin
  delete from public.kontaktanfragen
   where erstellt_am < now() - interval '30 days';
  get diagnostics v_kontakt = row_count;

  delete from public.chat_protokoll
   where erfasst_am < now() - interval '30 days';
  get diagnostics v_protokoll = row_count;

  return query select v_kontakt, v_protokoll;
end;
$$;

-- Ausführrechte: Funktionen darf in PostgreSQL standardmäßig jeder
-- ausführen, Supabase vergibt sie zusätzlich ausdrücklich. Deshalb allen
-- entziehen. Trigger brauchen kein Ausführrecht.
revoke all on function privat.kontakt_vor_eintrag()        from public, anon, authenticated, service_role;
revoke all on function privat.kontakt_vor_aenderung()      from public, anon, authenticated, service_role;
revoke all on function privat.chat_protokoll_vor_eintrag() from public, anon, authenticated, service_role;
revoke all on function privat.chat_aufraeumen()            from public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------
-- 4. Trigger
-- ---------------------------------------------------------------------
create or replace trigger kontaktanfragen_vor_eintrag
  before insert on public.kontaktanfragen
  for each row execute function privat.kontakt_vor_eintrag();

create or replace trigger kontaktanfragen_vor_aenderung
  before update on public.kontaktanfragen
  for each row execute function privat.kontakt_vor_aenderung();

create or replace trigger chat_protokoll_vor_eintrag
  before insert on public.chat_protokoll
  for each row execute function privat.chat_protokoll_vor_eintrag();

-- ---------------------------------------------------------------------
-- 5. Auswertungsfunktionen (Schema public, für admin-chat.html)
--    "security invoker": Sie laufen mit den Rechten des Aufrufers. Die
--    Zeilen begrenzt deshalb weiterhin RLS (nur Admins lesen).
--    Zusätzlich prüft jede Funktion zuerst privat.ist_admin().
--    Ausführen darf nur authenticated (Kunden erhalten Fehler 42501).
--    Fenster: (p_bis - 30 Tage, p_bis]. Standard für p_bis: jetzt.
-- ---------------------------------------------------------------------

-- 5.1 Kennzahlen. Einzige Stelle mit den Preisen (siehe datenmodell.md).
-- Seit der Erweiterung vom 14.12.2026 mit drei weiteren Spalten. Eine
-- geänderte Rückgabe erlaubt "create or replace" nicht, deshalb wird die
-- Funktion vorher entfernt. Die Ausführrechte vergibt Abschnitt 5 unten neu.
drop function if exists public.chat_kennzahlen(timestamptz);
create or replace function public.chat_kennzahlen(p_bis timestamptz default now())
returns table (
  zeitraum_von       timestamptz,
  zeitraum_bis       timestamptz,
  anfragen           bigint,
  erfolgreich        bigint,
  fehler             bigint,
  fehlerquote        numeric,
  eingabe_tokens     bigint,
  ausgabe_tokens     bigint,
  kosten_usd         numeric,
  formular_angeboten bigint,
  kontakt_neu        bigint,
  kontakt_erledigt   bigint,
  gespraeche            bigint,
  antwortzeit_mittel_ms integer,
  antwortzeit_max_ms    integer
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
declare
  -- Claude Haiku 5.5, US-Dollar je 1 Million Tokens (laut Anthropic,
  -- Stand 03.11.2026, gilt für Anfragen bis 100.000 Tokens).
  -- Ändert sich Modell oder Preis, nur hier anpassen.
  c_preis_eingabe constant numeric := 0.10;
  c_preis_ausgabe constant numeric := 0.50;
begin
  if not coalesce((select privat.ist_admin()), false) then
    raise exception 'Keine Berechtigung: nur für Admins.' using errcode = 'insufficient_privilege';
  end if;
  if p_bis is null then
    raise exception 'p_bis darf nicht leer sein.' using errcode = 'invalid_parameter_value';
  end if;

  return query
  with p as (
    select * from public.chat_protokoll
     where erfasst_am > p_bis - interval '30 days' and erfasst_am <= p_bis
  ),
  k as (
    select * from public.kontaktanfragen
     where erstellt_am > p_bis - interval '30 days' and erstellt_am <= p_bis
  ),
  z as (
    select count(*)                                   as n,
           count(*) filter (where ergebnis = 'ok')     as n_ok,
           count(*) filter (where ergebnis = 'fehler') as n_fehler,
           coalesce(sum(eingabe_tokens), 0)::bigint    as s_eingabe,
           coalesce(sum(ausgabe_tokens), 0)::bigint    as s_ausgabe,
           count(*) filter (where formular_angeboten)  as n_formular,
           count(distinct gespraech_id)                as n_gespraeche,
           round(avg(antwortzeit_ms))::integer         as zeit_mittel,
           max(antwortzeit_ms)                         as zeit_max
      from p
  )
  select p_bis - interval '30 days',
         p_bis,
         z.n,
         z.n_ok,
         z.n_fehler,
         round(100.0 * z.n_fehler / nullif(z.n, 0), 1),
         z.s_eingabe,
         z.s_ausgabe,
         round((z.s_eingabe * c_preis_eingabe + z.s_ausgabe * c_preis_ausgabe) / 1000000.0, 6),
         z.n_formular,
         (select count(*) from k where status = 'neu'),
         (select count(*) from k where status = 'erledigt'),
         z.n_gespraeche,
         z.zeit_mittel,
         z.zeit_max
    from z;
end;
$$;

-- 5.2 Fehler nach Art: immer alle acht Fehlerarten, fehlende mit 0.
create or replace function public.chat_fehler(p_bis timestamptz default now())
returns table (fehlerart text, anzahl bigint)
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if not coalesce((select privat.ist_admin()), false) then
    raise exception 'Keine Berechtigung: nur für Admins.' using errcode = 'insufficient_privilege';
  end if;
  if p_bis is null then
    raise exception 'p_bis darf nicht leer sein.' using errcode = 'invalid_parameter_value';
  end if;

  return query
  select a.art, count(c.id)
    from unnest(array['sortiment', 'zeitlimit', 'anfragelimit', 'schluessel',
                      'api', 'abgelehnt', 'leer', 'unbekannt']) with ordinality as a (art, nr)
    left join public.chat_protokoll c
      on c.fehlerart = a.art
     and c.erfasst_am > p_bis - interval '30 days'
     and c.erfasst_am <= p_bis
   group by a.art, a.nr
   order by a.nr;
end;
$$;

revoke all on function public.chat_kennzahlen(timestamptz) from public, anon, authenticated, service_role;
revoke all on function public.chat_fehler(timestamptz)     from public, anon, authenticated, service_role;
grant execute on function public.chat_kennzahlen(timestamptz) to authenticated;
grant execute on function public.chat_fehler(timestamptz)     to authenticated;

-- ---------------------------------------------------------------------
-- 6. Rechte (GRANT)
--    Erst alles entziehen (auch service_role und Spaltenrechte), dann
--    gezielt vergeben. Welche Zeilen erlaubt sind, regelt RLS.
--    Niemand setzt über die API id, status (beim Anlegen), erstellt_am,
--    erledigt_am oder erfasst_am. Kein Löschrecht für API-Rollen.
-- ---------------------------------------------------------------------
revoke all on table public.kontaktanfragen from public, anon, authenticated, service_role;
revoke all on table public.chat_protokoll  from public, anon, authenticated, service_role;

-- Kontaktformular im Chat (sendet immer als anon): nur anlegen.
grant insert (name, email, anliegen, nachricht) on public.kontaktanfragen to anon;
-- Admin-Seite: lesen und nur den Status ändern (RLS: nur Admins).
grant select, update (status) on public.kontaktanfragen to authenticated;

-- Funktion chat (schreibt als anon): nur anlegen.
grant insert (ergebnis, fehlerart, eingabe_tokens, ausgabe_tokens, formular_angeboten,
              gespraech_id, antwortzeit_ms)
  on public.chat_protokoll to anon;
-- Auswertung (RLS: nur Admins).
grant select on public.chat_protokoll to authenticated;

-- Zähler der id: Für eine Identity-Spalte braucht niemand Rechte darauf.
do $$
begin
  execute format('revoke all on sequence %s from public, anon, authenticated, service_role',
                 pg_get_serial_sequence('public.kontaktanfragen', 'id'));
  execute format('revoke all on sequence %s from public, anon, authenticated, service_role',
                 pg_get_serial_sequence('public.chat_protokoll', 'id'));
end $$;

-- ---------------------------------------------------------------------
-- 7. Row Level Security
--    Je Rolle und Aktion genau eine Regel. Die Regeln für anon rufen keine
--    Funktion auf. Die Bedingung der anon-Regeln wiederholt bewusst eine
--    CHECK-Regel, damit es keine Regel "with check (true)" gibt (vor der
--    der Security Advisor warnen kann).
-- ---------------------------------------------------------------------
alter table public.kontaktanfragen enable row level security;
alter table public.chat_protokoll  enable row level security;

drop policy if exists kontaktanfragen_anlegen_besucher on public.kontaktanfragen;
create policy kontaktanfragen_anlegen_besucher on public.kontaktanfragen
  for insert to anon
  with check (anliegen in ('bestellung', 'reklamation', 'konto', 'sonstiges'));

drop policy if exists kontaktanfragen_lesen_admin on public.kontaktanfragen;
create policy kontaktanfragen_lesen_admin on public.kontaktanfragen
  for select to authenticated
  using ((select privat.ist_admin()));

drop policy if exists kontaktanfragen_aendern_admin on public.kontaktanfragen;
create policy kontaktanfragen_aendern_admin on public.kontaktanfragen
  for update to authenticated
  using ((select privat.ist_admin()))
  with check ((select privat.ist_admin()));

drop policy if exists chat_protokoll_anlegen_besucher on public.chat_protokoll;
create policy chat_protokoll_anlegen_besucher on public.chat_protokoll
  for insert to anon
  with check (ergebnis in ('ok', 'fehler')
              and gespraech_id is not null
              and antwortzeit_ms is not null);

drop policy if exists chat_protokoll_lesen_admin on public.chat_protokoll;
create policy chat_protokoll_lesen_admin on public.chat_protokoll
  for select to authenticated
  using ((select privat.ist_admin()));

-- ---------------------------------------------------------------------
-- 8. Selbstprüfung: Rechte, Regeln und Nebenwege wie erwartet?
--    Bricht ab, wenn z. B. Standardrechte von PostgreSQL oder Supabase
--    mehr erlauben als vorgesehen.
-- ---------------------------------------------------------------------
do $$
declare
  k constant text := 'public.kontaktanfragen';
  c constant text := 'public.chat_protokoll';
  v_tabelle  text;
  v_recht    text;
  v_rolle    text;
  v_spalte   text;
  v_funktion text;
begin
  -- RLS eingeschaltet
  foreach v_tabelle in array array[k, c] loop
    if not (select relrowsecurity from pg_class where oid = v_tabelle::regclass) then
      raise exception 'ABBRUCH: RLS ist für % nicht eingeschaltet.', v_tabelle;
    end if;
  end loop;

  -- Genau die vorgesehenen Regeln, keine weiteren (auch keine alten).
  if (select array_agg(policyname::text collate "C" order by policyname::text collate "C") from pg_policies
       where schemaname = 'public' and tablename = 'kontaktanfragen')
     is distinct from array['kontaktanfragen_aendern_admin', 'kontaktanfragen_anlegen_besucher',
                            'kontaktanfragen_lesen_admin'] then
    raise exception 'ABBRUCH: Unerwartete RLS-Regeln auf kontaktanfragen.';
  end if;
  if (select array_agg(policyname::text collate "C" order by policyname::text collate "C") from pg_policies
       where schemaname = 'public' and tablename = 'chat_protokoll')
     is distinct from array['chat_protokoll_anlegen_besucher', 'chat_protokoll_lesen_admin'] then
    raise exception 'ABBRUCH: Unerwartete RLS-Regeln auf chat_protokoll.';
  end if;

  -- Genau die eigenen Trigger, eingeschaltet. tgtype: 1 = je Zeile,
  -- 2 = vorher, 4 = INSERT, 16 = UPDATE. Also 7 = BEFORE INSERT FOR EACH ROW,
  -- 19 = BEFORE UPDATE FOR EACH ROW.
  if (select count(*) from pg_trigger where tgrelid = k::regclass and not tgisinternal) <> 2
     or not exists (select 1 from pg_trigger
                     where tgrelid = k::regclass and not tgisinternal
                       and tgname = 'kontaktanfragen_vor_eintrag'
                       and tgfoid = 'privat.kontakt_vor_eintrag()'::regprocedure
                       and tgenabled = 'O' and tgtype = 7)
     or not exists (select 1 from pg_trigger
                     where tgrelid = k::regclass and not tgisinternal
                       and tgname = 'kontaktanfragen_vor_aenderung'
                       and tgfoid = 'privat.kontakt_vor_aenderung()'::regprocedure
                       and tgenabled = 'O' and tgtype = 19) then
    raise exception 'ABBRUCH: Trigger auf kontaktanfragen fehlen, sind abgeschaltet oder es gibt weitere.';
  end if;
  if (select count(*) from pg_trigger where tgrelid = c::regclass and not tgisinternal) <> 1
     or not exists (select 1 from pg_trigger
                     where tgrelid = c::regclass and not tgisinternal
                       and tgname = 'chat_protokoll_vor_eintrag'
                       and tgfoid = 'privat.chat_protokoll_vor_eintrag()'::regprocedure
                       and tgenabled = 'O' and tgtype = 7) then
    raise exception 'ABBRUCH: Trigger auf chat_protokoll fehlt, ist abgeschaltet oder es gibt weitere.';
  end if;

  -- Genau die vorgesehenen Schlüssel und Prüfregeln, keine zusätzlichen.
  if (select array_agg(conname::text collate "C" order by conname::text collate "C") from pg_constraint
       where conrelid = k::regclass and contype in ('p', 'u', 'f', 'c'))
     is distinct from array[
       'kontaktanfragen_anliegen_gueltig', 'kontaktanfragen_email_gueltig',
       'kontaktanfragen_erledigt_passend', 'kontaktanfragen_nachricht_gueltig',
       'kontaktanfragen_name_gueltig', 'kontaktanfragen_pkey',
       'kontaktanfragen_status_gueltig'] then
    raise exception 'ABBRUCH: Unerwartete Schlüssel oder Prüfregeln auf kontaktanfragen.';
  end if;
  if (select array_agg(conname::text collate "C" order by conname::text collate "C") from pg_constraint
       where conrelid = c::regclass and contype in ('p', 'u', 'f', 'c'))
     is distinct from array[
       'chat_protokoll_antwortzeit_bereich', 'chat_protokoll_ergebnis_gueltig',
       'chat_protokoll_fehlerart_passend', 'chat_protokoll_gespraech_id_v4',
       'chat_protokoll_pkey', 'chat_protokoll_tokens_bereich'] then
    raise exception 'ABBRUCH: Unerwartete Schlüssel oder Prüfregeln auf chat_protokoll.';
  end if;

  -- Genau zwei Indizes je Tabelle: Primärschlüssel und Zeitpunkt.
  foreach v_tabelle in array array[k, c] loop
    if (select count(*) from pg_index where indrelid = v_tabelle::regclass) <> 2 then
      raise exception 'ABBRUCH: Unerwartete Indizes auf %.', v_tabelle;
    end if;
  end loop;

  -- anon: nur INSERT, kein Lesen, Ändern, Löschen usw.
  foreach v_tabelle in array array[k, c] loop
    foreach v_recht in array array['SELECT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER'] loop
      if has_table_privilege('anon', v_tabelle, v_recht) then
        raise exception 'ABBRUCH: anon hat das Recht % auf %.', v_recht, v_tabelle;
      end if;
    end loop;
    if has_any_column_privilege('anon', v_tabelle, 'SELECT, UPDATE, REFERENCES') then
      raise exception 'ABBRUCH: anon hat Spaltenrechte zum Lesen oder Ändern auf %.', v_tabelle;
    end if;
    -- authenticated: kein Anlegen, Löschen, Leeren usw.
    foreach v_recht in array array['INSERT', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER'] loop
      if has_table_privilege('authenticated', v_tabelle, v_recht) then
        raise exception 'ABBRUCH: authenticated hat das Recht % auf %.', v_recht, v_tabelle;
      end if;
    end loop;
    if has_any_column_privilege('authenticated', v_tabelle, 'INSERT, REFERENCES') then
      raise exception 'ABBRUCH: authenticated hat Spaltenrechte zum Anlegen auf %.', v_tabelle;
    end if;
    -- service_role: keine Rechte (der Secret Key wird nicht genutzt).
    if has_any_column_privilege('service_role', v_tabelle, 'SELECT, INSERT, UPDATE')
       or has_table_privilege('service_role', v_tabelle, 'DELETE') then
      raise exception 'ABBRUCH: service_role hat Rechte auf %.', v_tabelle;
    end if;
    -- Zähler (Sequenz) ohne Rechte für API-Rollen.
    foreach v_rolle in array array['anon', 'authenticated', 'service_role'] loop
      if has_sequence_privilege(v_rolle, pg_get_serial_sequence(v_tabelle, 'id'), 'USAGE, SELECT, UPDATE') then
        raise exception 'ABBRUCH: % hat Rechte auf den Zähler von %.', v_rolle, v_tabelle;
      end if;
    end loop;
    -- Kein Nebenweg über Realtime: Die Tabelle steht in keiner Publikation.
    if exists (select 1 from pg_publication_tables
                where schemaname = 'public' and tablename = split_part(v_tabelle, '.', 2)) then
      raise exception 'ABBRUCH: % steht in einer Publikation (z. B. Realtime).', v_tabelle;
    end if;
  end loop;

  -- anon darf in kontaktanfragen genau vier Spalten anlegen, sonst keine.
  foreach v_spalte in array array['id', 'status', 'erstellt_am', 'erledigt_am'] loop
    if has_column_privilege('anon', k, v_spalte, 'INSERT') then
      raise exception 'ABBRUCH: anon darf kontaktanfragen.% setzen.', v_spalte;
    end if;
  end loop;
  foreach v_spalte in array array['name', 'email', 'anliegen', 'nachricht'] loop
    if not has_column_privilege('anon', k, v_spalte, 'INSERT') then
      raise exception 'ABBRUCH: anon darf kontaktanfragen.% nicht anlegen.', v_spalte;
    end if;
  end loop;
  -- authenticated darf in kontaktanfragen nur status ändern.
  foreach v_spalte in array array['id', 'name', 'email', 'anliegen', 'nachricht', 'erstellt_am', 'erledigt_am'] loop
    if has_column_privilege('authenticated', k, v_spalte, 'UPDATE') then
      raise exception 'ABBRUCH: authenticated darf kontaktanfragen.% ändern.', v_spalte;
    end if;
  end loop;
  if not has_column_privilege('authenticated', k, 'status', 'UPDATE') then
    raise exception 'ABBRUCH: authenticated darf kontaktanfragen.status nicht ändern.';
  end if;

  -- chat_protokoll: anon setzt weder id noch erfasst_am, niemand ändert.
  foreach v_spalte in array array['id', 'erfasst_am'] loop
    if has_column_privilege('anon', c, v_spalte, 'INSERT') then
      raise exception 'ABBRUCH: anon darf chat_protokoll.% setzen.', v_spalte;
    end if;
  end loop;
  if has_any_column_privilege('authenticated', c, 'UPDATE') then
    raise exception 'ABBRUCH: authenticated darf chat_protokoll ändern.';
  end if;
  -- anon darf genau die sieben vorgesehenen Spalten anlegen (seit 14.12.2026).
  foreach v_spalte in array array['ergebnis', 'fehlerart', 'eingabe_tokens', 'ausgabe_tokens',
                                  'formular_angeboten', 'gespraech_id', 'antwortzeit_ms'] loop
    if not has_column_privilege('anon', c, v_spalte, 'INSERT') then
      raise exception 'ABBRUCH: anon darf chat_protokoll.% nicht anlegen.', v_spalte;
    end if;
  end loop;
  -- Die anon-Regel verlangt Gesprächs-ID und Antwortzeit.
  if not exists (select 1 from pg_policies
                  where schemaname = 'public' and tablename = 'chat_protokoll'
                    and policyname = 'chat_protokoll_anlegen_besucher'
                    and with_check like '%gespraech_id IS NOT NULL%'
                    and with_check like '%antwortzeit_ms IS NOT NULL%') then
    raise exception 'ABBRUCH: Die anon-Regel auf chat_protokoll verlangt keine Gesprächs-ID oder Antwortzeit.';
  end if;

  -- Auswertungsfunktionen: anon nein, authenticated ja (Prüfung innen).
  foreach v_funktion in array array['public.chat_kennzahlen(timestamptz)', 'public.chat_fehler(timestamptz)'] loop
    if has_function_privilege('anon', v_funktion, 'EXECUTE')
       or has_function_privilege('service_role', v_funktion, 'EXECUTE') then
      raise exception 'ABBRUCH: anon oder service_role darf % ausführen.', v_funktion;
    end if;
    if not has_function_privilege('authenticated', v_funktion, 'EXECUTE') then
      raise exception 'ABBRUCH: authenticated darf % nicht ausführen.', v_funktion;
    end if;
  end loop;

  -- Hilfsfunktionen: keine API-Rolle.
  foreach v_funktion in array array[
      'privat.kontakt_vor_eintrag()', 'privat.kontakt_vor_aenderung()',
      'privat.chat_protokoll_vor_eintrag()', 'privat.chat_aufraeumen()'] loop
    foreach v_rolle in array array['anon', 'authenticated', 'service_role'] loop
      if has_function_privilege(v_rolle, v_funktion, 'EXECUTE') then
        raise exception 'ABBRUCH: % darf % ausführen.', v_rolle, v_funktion;
      end if;
    end loop;
  end loop;

  -- Schema privat für anon gesperrt (unverändert aus schema.sql).
  if has_schema_privilege('anon', 'privat', 'USAGE') then
    raise exception 'ABBRUCH: anon hat Zugriff auf das Schema privat.';
  end if;

  raise notice 'OK: Selbstprüfung von kontaktanfragen und chat_protokoll bestanden.';
end $$;

-- Letzter Befehl in der Transaktion: Merker auf "ja". Hat vorher ein
-- Befehl einen Fehler ausgelöst, ist die Transaktion abgebrochen und
-- dieser Befehl wird nicht ausgeführt. Das folgende COMMIT nimmt dann
-- alles zurück, auch den Merker.
select set_config('werkstatt24.chat_sql_ok', 'ja', false);

commit;

-- Die Meldung hängt vom Merker ab, nicht davon, ob diese Zeile erreicht wird.
select case when current_setting('werkstatt24.chat_sql_ok', true) = 'ja'
            then 'chat.sql vollständig ausgeführt und gespeichert: Tabellen, Regeln, Funktionen, Rechte und RLS sind eingerichtet und geprüft.'
            else 'FEHLER: chat.sql wurde NICHT ausgeführt, nichts wurde gespeichert. Bitte die Fehlermeldung weiter oben lesen.'
       end as ergebnis;
