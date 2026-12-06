-- =====================================================================
-- WERKSTATT24 – Statistik (Webanalyse) für Supabase (PostgreSQL)
-- Quelle: datenmodell.md, Abschnitte "statistik_ereignisse" und
-- "Statistik in Supabase", sowie implementierungsplan.md (Stand 06.12.2026).
-- Fiktiver Demo-Shop. Alle Bestellungen und Umsätze sind Demo-Werte.
--
-- Was macht dieses Skript?
--   1. Legt die Tabelle public.statistik_ereignisse an (falls es sie noch
--      nicht gibt) und prüft, ob eine vorhandene Tabelle genau der
--      erwarteten Struktur entspricht. Weicht sie ab, bricht es ab.
--   2. Setzt die Prüfregeln (CHECK) und Indizes.
--   3. Legt Hilfsfunktionen im Schema "privat" an: Trigger vor jedem
--      Eintrag, Versandregel, Löschung alter Ereignisse.
--   4. Legt die vier Auswertungsfunktionen im Schema "public" an
--      (nur für Admins).
--   5. Vergibt Rechte (GRANT) gezielt und schaltet Zugriffsregeln (RLS) ein.
--   6. Prüft am Ende selbst, ob Rechte und Regeln wie erwartet sind.
--
-- Voraussetzung: schema.sql wurde ausgeführt (Tabellen produkte und
-- admins, Funktion privat.ist_admin()). schema.sql, seed.sql und die neun
-- bestehenden Tabellen werden NICHT verändert.
--
-- Mehrfach ausführbar: Es löscht keine Daten (kein DROP TABLE, TRUNCATE,
-- DELETE). Die Prüfregeln werden bei jedem Lauf neu gesetzt
-- ("drop constraint if exists" + "add constraint"). Das entfernt nur die
-- Regel, nie Daten. Verletzt eine vorhandene Zeile eine Regel, bricht das
-- Skript ab und ändert nichts.
-- Alles läuft in einer Transaktion: Scheitert ein Befehl, ändert sich nichts.
--
-- Wie weit man den Werten trauen kann (drei Stufen):
--   1. Produktpreise ermittelt der SERVER aus public.produkte (aktueller
--      Preis zum Zeitpunkt des Eintrags). Ein Preis vom Browser wird
--      überschrieben.
--   2. Beträge und Versandkosten RECHNET DER SERVER korrekt aus den
--      gemeldeten Produkten und Mengen: Wert bei add_to_cart, Bestellwert
--      inkl. Versand und Artikelanzahl bei purchase. Ebenso den Zeitpunkt.
--   3. Die Ereignisse selbst sind NICHT überprüft. Jeder mit dem
--      öffentlichen Schlüssel kann gültig aussehende, aber erfundene
--      Ereignisse senden, auch Demo-Bestellungen, die nie stattgefunden
--      haben. Eine korrekte Berechnung heißt nicht, dass das Ereignis echt
--      ist. Es gibt keine Verbindung zur Tabelle bestellungen.
--   Zusätzlich nur vom Browser und nur auf Bereiche geprüft: Artikelanzahl
--   und Wert bei view_cart, wert_angezeigt_cent (purchase, nur für den
--   Abgleich, nicht im Demo-Umsatz), folge und sitzung_id.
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
select set_config('werkstatt24.statistik_sql_ok', 'nein', false);

begin;

-- ---------------------------------------------------------------------
-- 0. Voraussetzungen prüfen
-- ---------------------------------------------------------------------
do $$
begin
  if to_regclass('public.produkte') is null or to_regclass('public.admins') is null
     or to_regprocedure('privat.ist_admin()') is null then
    raise exception 'ABBRUCH: Bitte zuerst schema.sql ausführen (produkte, admins, privat.ist_admin fehlen).';
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 1. Tabelle
--    Eine Zeile je Statistikereignis. Keine Namen, E-Mails, IP-Adressen,
--    Benutzer-IDs, Tokens oder Freitexte. Keine Verbindung zu Konten.
-- ---------------------------------------------------------------------
create table if not exists public.statistik_ereignisse (
  id                  bigint      generated always as identity primary key,
  ereignis_id         uuid        not null,
  sitzung_id          uuid        not null,
  folge               integer     not null,
  typ                 text        not null,
  erfasst_am          timestamptz not null default now(),
  seitenpfad          text,
  produkt_slug        text,
  menge               smallint,
  artikel_anzahl      smallint,
  wert_cent           integer,
  wert_angezeigt_cent integer,
  bestell_id          uuid,
  bestell_slugs       text[],
  bestell_mengen      smallint[],
  constraint statistik_ereignisse_ereignis_id_eindeutig unique (ereignis_id),
  constraint statistik_ereignisse_produkt_fk
    foreign key (produkt_slug) references public.produkte (slug)
);

-- Gab es die Tabelle schon, muss sie genau so aussehen. Sonst Abbruch,
-- damit eine abweichende Struktur nicht unbemerkt bleibt.
do $$
declare
  v_ist  text;
  v_soll text := 'id:bigint:t:a:'
              || '|ereignis_id:uuid:t::'
              || '|sitzung_id:uuid:t::'
              || '|folge:integer:t::'
              || '|typ:text:t::'
              || '|erfasst_am:timestamp with time zone:t::now()'
              || '|seitenpfad:text:f::'
              || '|produkt_slug:text:f::'
              || '|menge:smallint:f::'
              || '|artikel_anzahl:smallint:f::'
              || '|wert_cent:integer:f::'
              || '|wert_angezeigt_cent:integer:f::'
              || '|bestell_id:uuid:f::'
              || '|bestell_slugs:text[]:f::'
              || '|bestell_mengen:smallint[]:f::';
  v_tabelle oid := 'public.statistik_ereignisse'::regclass;
begin
  select string_agg(a.attname || ':' || format_type(a.atttypid, a.atttypmod) || ':'
                    || a.attnotnull::text::char(1) || ':' || a.attidentity::text || ':'
                    || coalesce(pg_get_expr(d.adbin, d.adrelid), ''),
                    '|' order by a.attnum)
    into v_ist
    from pg_attribute a
    left join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
   where a.attrelid = v_tabelle and a.attnum > 0 and not a.attisdropped;

  if v_ist is distinct from v_soll then
    raise exception 'ABBRUCH: public.statistik_ereignisse weicht von der erwarteten Struktur ab. Ist: %', v_ist;
  end if;

  -- Primärschlüssel auf id
  if not exists (
    select 1 from pg_constraint c
     where c.conrelid = v_tabelle and c.contype = 'p'
       and c.conkey = array[(select attnum from pg_attribute where attrelid = v_tabelle and attname = 'id')]
  ) then
    raise exception 'ABBRUCH: Primärschlüssel auf statistik_ereignisse.id fehlt.';
  end if;

  -- Eindeutige ereignis_id
  if not exists (
    select 1 from pg_constraint c
     where c.conrelid = v_tabelle and c.contype = 'u'
       and c.conname = 'statistik_ereignisse_ereignis_id_eindeutig'
       and c.conkey = array[(select attnum from pg_attribute where attrelid = v_tabelle and attname = 'ereignis_id')]
  ) then
    raise exception 'ABBRUCH: Eindeutigkeit von statistik_ereignisse.ereignis_id fehlt.';
  end if;

  -- Fremdschlüssel produkt_slug -> produkte.slug
  if not exists (
    select 1 from pg_constraint c
     where c.conrelid = v_tabelle and c.contype = 'f'
       and c.conname = 'statistik_ereignisse_produkt_fk'
       and c.confrelid = 'public.produkte'::regclass
       and c.conkey  = array[(select attnum from pg_attribute where attrelid = v_tabelle and attname = 'produkt_slug')]
       and c.confkey = array[(select attnum from pg_attribute where attrelid = 'public.produkte'::regclass and attname = 'slug')]
  ) then
    raise exception 'ABBRUCH: Fremdschlüssel statistik_ereignisse.produkt_slug -> produkte.slug fehlt oder weicht ab.';
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 2. Prüfregeln (CHECK)
--    Achtung: Eine CHECK-Regel gilt in PostgreSQL als erfüllt, wenn sie
--    NULL ergibt. Deshalb prüfen die Regeln NULL ausdrücklich ("is null",
--    "is not null") oder sind mit coalesce(…, false) abgesichert.
--    Sie werden bei jedem Lauf neu gesetzt (siehe Kopf).
-- ---------------------------------------------------------------------

-- Nur die sechs vereinbarten Ereignistypen.
alter table public.statistik_ereignisse drop constraint if exists statistik_ereignisse_typ_gueltig;
alter table public.statistik_ereignisse add constraint statistik_ereignisse_typ_gueltig
  check (typ in ('page_view', 'view_item', 'add_to_cart', 'remove_from_cart', 'view_cart', 'purchase'));

-- UUIDs im Format Version 4 (wie crypto.randomUUID im Browser).
alter table public.statistik_ereignisse drop constraint if exists statistik_ereignisse_uuid_format;
alter table public.statistik_ereignisse add constraint statistik_ereignisse_uuid_format
  check (
    ereignis_id::text ~ '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
    and sitzung_id::text ~ '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'
    and (bestell_id is null
         or bestell_id::text ~ '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')
  );

alter table public.statistik_ereignisse drop constraint if exists statistik_ereignisse_folge_bereich;
alter table public.statistik_ereignisse add constraint statistik_ereignisse_folge_bereich
  check (folge between 1 and 100000);

-- Welche Felder je Ereignistyp belegt sein müssen und welche leer bleiben.
-- coalesce(…, false): Ergibt der Ausdruck NULL, gilt die Regel als verletzt.
alter table public.statistik_ereignisse drop constraint if exists statistik_ereignisse_felder_je_typ;
alter table public.statistik_ereignisse add constraint statistik_ereignisse_felder_je_typ
  check (coalesce(
    case typ
      when 'page_view' then
            seitenpfad is not null and produkt_slug is null and menge is null
        and artikel_anzahl is null and wert_cent is null and wert_angezeigt_cent is null
        and bestell_id is null and bestell_slugs is null and bestell_mengen is null
      when 'view_item' then
            seitenpfad is null and produkt_slug is not null and menge is null
        and artikel_anzahl is null and wert_cent is not null and wert_angezeigt_cent is null
        and bestell_id is null and bestell_slugs is null and bestell_mengen is null
      when 'add_to_cart' then
            seitenpfad is null and produkt_slug is not null and menge is not null
        and artikel_anzahl is null and wert_cent is not null and wert_angezeigt_cent is null
        and bestell_id is null and bestell_slugs is null and bestell_mengen is null
      when 'remove_from_cart' then
            seitenpfad is null and produkt_slug is not null and menge is not null
        and artikel_anzahl is null and wert_cent is null and wert_angezeigt_cent is null
        and bestell_id is null and bestell_slugs is null and bestell_mengen is null
      when 'view_cart' then
            seitenpfad is null and produkt_slug is null and menge is null
        and artikel_anzahl is not null and wert_cent is not null and wert_angezeigt_cent is null
        and bestell_id is null and bestell_slugs is null and bestell_mengen is null
      when 'purchase' then
            seitenpfad is null and produkt_slug is null and menge is null
        and artikel_anzahl is not null and wert_cent is not null and wert_angezeigt_cent is not null
        and bestell_id is not null and bestell_slugs is not null and bestell_mengen is not null
      else false
    end, false));

-- Nur drei Seitenarten, keine Abfrageparameter, keine Sprungmarken.
-- In regulären Ausdrücken von PostgreSQL steht $ nur für das Textende.
alter table public.statistik_ereignisse drop constraint if exists statistik_ereignisse_seitenpfad_gueltig;
alter table public.statistik_ereignisse add constraint statistik_ereignisse_seitenpfad_gueltig
  check (seitenpfad is null or (
    char_length(seitenpfad) <= 200
    and seitenpfad ~ '^/(index\.html|warenkorb\.html|produkte/[a-z0-9]+(-[a-z0-9]+)*\.html)$'
  ));

alter table public.statistik_ereignisse drop constraint if exists statistik_ereignisse_produkt_slug_format;
alter table public.statistik_ereignisse add constraint statistik_ereignisse_produkt_slug_format
  check (produkt_slug is null or (
    char_length(produkt_slug) <= 100 and produkt_slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'
  ));

alter table public.statistik_ereignisse drop constraint if exists statistik_ereignisse_menge_1_bis_10;
alter table public.statistik_ereignisse add constraint statistik_ereignisse_menge_1_bis_10
  check (menge is null or menge between 1 and 10);

-- view_cart: 0 bis 30 (vom Browser), purchase: 1 bis 30 (vom Server).
-- 30 Stück = höchstens 3 Produkte x 10 Stück (Grenze des Warenkorbs).
alter table public.statistik_ereignisse drop constraint if exists statistik_ereignisse_artikel_anzahl_bereich;
alter table public.statistik_ereignisse add constraint statistik_ereignisse_artikel_anzahl_bereich
  check (artikel_anzahl is null
         or (typ = 'view_cart' and artikel_anzahl between 0 and 30)
         or (typ = 'purchase'  and artikel_anzahl between 1 and 30));

alter table public.statistik_ereignisse drop constraint if exists statistik_ereignisse_werte_bereich;
alter table public.statistik_ereignisse add constraint statistik_ereignisse_werte_bereich
  check ((wert_cent is null or wert_cent between 0 and 1000000)
         and (wert_angezeigt_cent is null or wert_angezeigt_cent between 0 and 1000000));

-- Bestellpositionen: beide Arrays leer (NULL) oder beide gültig.
-- Gültig = eindimensional, Index ab 1, 1 bis 3 Einträge (höchstens drei
-- verschiedene Produkte), gleich lang, keine NULL-Elemente, Mengen 1 bis 10
-- (zusammen höchstens 30, siehe artikel_anzahl). Format, Eindeutigkeit und
-- Existenz der Slugs prüft zusätzlich der Trigger.
alter table public.statistik_ereignisse drop constraint if exists statistik_ereignisse_bestellung_gueltig;
alter table public.statistik_ereignisse add constraint statistik_ereignisse_bestellung_gueltig
  check (
    (bestell_slugs is null and bestell_mengen is null)
    or coalesce(
         array_ndims(bestell_slugs) = 1 and array_ndims(bestell_mengen) = 1
         and array_lower(bestell_slugs, 1) = 1 and array_lower(bestell_mengen, 1) = 1
         and cardinality(bestell_slugs) between 1 and 3
         and cardinality(bestell_mengen) = cardinality(bestell_slugs)
         and array_position(bestell_slugs, null) is null
         and array_position(bestell_mengen, null) is null
         and 1 <= all (bestell_mengen) and 10 >= all (bestell_mengen),
       false)
  );

-- ---------------------------------------------------------------------
-- 3. Indizes
--    "if not exists" überspringt einen vorhandenen Index mit gleichem
--    Namen. Deshalb prüft der Block danach die Definition.
-- ---------------------------------------------------------------------
create unique index if not exists statistik_ereignisse_bestell_id_eindeutig
  on public.statistik_ereignisse (bestell_id) where bestell_id is not null;
create index if not exists statistik_ereignisse_sitzung_folge_idx
  on public.statistik_ereignisse (sitzung_id, folge);
create index if not exists statistik_ereignisse_erfasst_am_idx
  on public.statistik_ereignisse (erfasst_am);
create index if not exists statistik_ereignisse_produkt_slug_idx
  on public.statistik_ereignisse (produkt_slug);

do $$
declare
  v_def text;
  v_index record;
begin
  for v_index in
    select * from (values
      ('statistik_ereignisse_bestell_id_eindeutig', 'CREATE UNIQUE INDEX%USING btree (bestell_id) WHERE (bestell_id IS NOT NULL)'),
      ('statistik_ereignisse_sitzung_folge_idx',    'CREATE INDEX%USING btree (sitzung_id, folge)'),
      ('statistik_ereignisse_erfasst_am_idx',       'CREATE INDEX%USING btree (erfasst_am)'),
      ('statistik_ereignisse_produkt_slug_idx',     'CREATE INDEX%USING btree (produkt_slug)')
    ) as v(name, muster)
  loop
    select pg_get_indexdef(i.indexrelid) into v_def
      from pg_index i
      join pg_class c on c.oid = i.indexrelid
     where i.indrelid = 'public.statistik_ereignisse'::regclass
       and c.relname = v_index.name;
    if v_def is null or v_def not like v_index.muster then
      raise exception 'ABBRUCH: Index % fehlt oder weicht ab: %', v_index.name, v_def;
    end if;
  end loop;
end $$;

-- ---------------------------------------------------------------------
-- 4. Hilfsfunktionen im Schema "privat"
--    "privat" ist über die API nicht erreichbar (anon hat kein "usage").
--    Keine dieser Funktionen erhält ein Ausführrecht für API-Rollen.
-- ---------------------------------------------------------------------

-- Versandregel des Shops: 490 Cent, wenn der Warenwert unter 5000 Cent
-- liegt, sonst 0. Dieselbe Regel steht in website/js/app.js.
-- Nur gemeinsam ändern (siehe CLAUDE.md).
create or replace function privat.statistik_versand_cent(p_warenwert bigint)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case when p_warenwert < 5000 then 490 else 0 end;
$$;

-- Trigger vor jedem Eintrag:
--   * setzt den Zeitpunkt (nur Serverzeit),
--   * prüft Produkte und Bestellpositionen (höchstens 3 Produkte,
--     je 1 bis 10 Stück, zusammen höchstens 30 Stück),
--   * ermittelt Preise aus produkte und berechnet Wert, Bestellwert inkl.
--     Versand und Artikelanzahl selbst,
--   * prüft die ungefähren Mengenbremsen.
-- Er prüft NICHT, ob ein Ereignis echt ist (siehe Kopf, Stufe 3).
--
-- Reihenfolge in PostgreSQL beim Eintragen: erst dieser Trigger, dann die
-- RLS-Regel (with check), dann NOT NULL, CHECK und Fremdschlüssel.
-- "security definer": läuft mit den Rechten des Eigentümers (postgres),
-- damit er auch inaktive Produkte und vorhandene Ereignisse zählen kann,
-- obwohl anon das nicht darf. search_path ist leer, alle Namen haben ein Schema.
--
-- Mengenbremsen (ungefähr, ohne Sperren): Gleichzeitige Anfragen sehen
-- einander nicht. Die Grenzen können deshalb um die Zahl gleichzeitiger
-- Anfragen überschritten werden. Für das Lernprojekt akzeptiert.
create or replace function privat.statistik_vor_eintrag()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  c_max_je_sitzung   constant integer := 200;
  c_max_bestellungen constant integer := 5;
  c_max_je_stunde    constant integer := 1000;
  v_anzahl   integer;
  v_preis    integer;
  v_slug     text;
  v_warenwert bigint;
  v_gesamt   bigint;
begin
  -- Zeitpunkt setzt nur der Server.
  new.erfasst_am := now();

  -- Überlange Texte sofort abweisen (vor jeder Musterprüfung).
  if char_length(new.seitenpfad) > 200 or char_length(new.produkt_slug) > 100 then
    raise exception 'Statistik: Text zu lang.' using errcode = 'check_violation';
  end if;

  -- Mengenbremsen. Gezählt wird höchstens bis zur Grenze (limit), damit
  -- die Abfrage klein bleibt.
  select count(*) into v_anzahl
    from (select 1 from public.statistik_ereignisse e
           where e.sitzung_id = new.sitzung_id
           limit c_max_je_sitzung) s;
  if v_anzahl >= c_max_je_sitzung then
    raise exception 'Statistik: Mengenbegrenzung je Sitzung erreicht.' using errcode = 'raise_exception';
  end if;

  if new.typ = 'purchase' then
    select count(*) into v_anzahl
      from (select 1 from public.statistik_ereignisse e
             where e.sitzung_id = new.sitzung_id and e.typ = 'purchase'
             limit c_max_bestellungen) s;
    if v_anzahl >= c_max_bestellungen then
      raise exception 'Statistik: Mengenbegrenzung für Demo-Bestellungen je Sitzung erreicht.' using errcode = 'raise_exception';
    end if;
  end if;

  select count(*) into v_anzahl
    from (select 1 from public.statistik_ereignisse e
           where e.erfasst_am > now() - interval '1 hour'
             and e.erfasst_am <= now()
           limit c_max_je_stunde) s;
  if v_anzahl >= c_max_je_stunde then
    raise exception 'Statistik: Mengenbegrenzung je Stunde erreicht.' using errcode = 'raise_exception';
  end if;

  -- Prüfungen und Serverwerte je Ereignistyp.
  if new.typ = 'page_view' then
    -- Bei einer Produktseite muss es ein aktives Produkt mit diesem slug geben.
    if new.seitenpfad like '/produkte/%' then
      v_slug := substring(new.seitenpfad from '^/produkte/([a-z0-9]+(?:-[a-z0-9]+)*)\.html$');
      if v_slug is null or not exists (
        select 1 from public.produkte p where p.slug = v_slug and p.ist_aktiv
      ) then
        raise exception 'Statistik: Produktseite unbekannt oder Produkt nicht aktiv.' using errcode = 'check_violation';
      end if;
    end if;

  elsif new.typ in ('view_item', 'add_to_cart') then
    -- Nur aktive Produkte. Preis und Wert setzt der Server.
    select p.preis_cent into v_preis
      from public.produkte p
     where p.slug = new.produkt_slug and p.ist_aktiv;
    if v_preis is null then
      raise exception 'Statistik: Produkt unbekannt oder nicht aktiv.' using errcode = 'check_violation';
    end if;
    if new.typ = 'view_item' then
      new.wert_cent := v_preis;
    else
      new.wert_cent := v_preis * new.menge;  -- menge NULL ergibt NULL -> Prüfregel lehnt ab
    end if;

  elsif new.typ = 'purchase' then
    -- Arrays zuerst grob prüfen, damit die Berechnung sicher ist.
    -- Die vollständige Prüfung steht zusätzlich in der CHECK-Regel.
    if new.bestell_slugs is null or new.bestell_mengen is null
       or array_ndims(new.bestell_slugs) is distinct from 1
       or array_ndims(new.bestell_mengen) is distinct from 1
       or array_lower(new.bestell_slugs, 1) is distinct from 1
       or array_lower(new.bestell_mengen, 1) is distinct from 1
       or cardinality(new.bestell_slugs) < 1
       or cardinality(new.bestell_mengen) is distinct from cardinality(new.bestell_slugs)
       or array_position(new.bestell_slugs, null) is not null
       or array_position(new.bestell_mengen, null) is not null then
      raise exception 'Statistik: Bestellpositionen ungültig.' using errcode = 'check_violation';
    end if;

    -- Grenzen des Datenmodells: höchstens 3 verschiedene Produkte,
    -- je Produkt 1 bis 10 Stück, insgesamt höchstens 30 Stück.
    if cardinality(new.bestell_slugs) > 3 then
      raise exception 'Statistik: Höchstens drei verschiedene Produkte je Bestellung.' using errcode = 'check_violation';
    end if;

    if exists (select 1 from unnest(new.bestell_mengen) m where m not between 1 and 10) then
      raise exception 'Statistik: Menge einer Bestellposition ungültig.' using errcode = 'check_violation';
    end if;

    if exists (select 1 from unnest(new.bestell_slugs) s
                where char_length(s) > 100 or s !~ '^[a-z0-9]+(-[a-z0-9]+)*$') then
      raise exception 'Statistik: Produktkennung einer Bestellposition ungültig.' using errcode = 'check_violation';
    end if;

    if (select count(distinct s) from unnest(new.bestell_slugs) s) <> cardinality(new.bestell_slugs) then
      raise exception 'Statistik: Ein Produkt kommt in der Bestellung mehrfach vor.' using errcode = 'check_violation';
    end if;

    -- Bestellt werden konnte auch ein Produkt, das inzwischen inaktiv ist.
    -- Es muss aber existieren.
    if (select count(*) from public.produkte p where p.slug = any (new.bestell_slugs))
       <> cardinality(new.bestell_slugs) then
      raise exception 'Statistik: Unbekanntes Produkt in der Bestellung.' using errcode = 'check_violation';
    end if;

    -- Bestellwert brutto inkl. Versand mit den aktuellen Preisen.
    select sum(p.preis_cent::bigint * u.m)
      into v_warenwert
      from unnest(new.bestell_slugs, new.bestell_mengen) as u(s, m)
      join public.produkte p on p.slug = u.s;
    v_gesamt := v_warenwert + privat.statistik_versand_cent(v_warenwert);
    if v_gesamt is null or v_gesamt > 1000000 then
      raise exception 'Statistik: Bestellwert außerhalb des erlaubten Bereichs.' using errcode = 'check_violation';
    end if;

    -- 3 x 10 ergibt höchstens 30. Die Prüfung sichert die Grenze trotzdem
    -- ausdrücklich ab (zusätzlich zur CHECK-Regel).
    if (select sum(m) from unnest(new.bestell_mengen) m) > 30 then
      raise exception 'Statistik: Höchstens 30 Stück je Bestellung.' using errcode = 'check_violation';
    end if;

    -- Serverwerte: korrekt berechnet aus den GEMELDETEN Positionen.
    -- Ob die Demo-Bestellung wirklich stattfand, kann der Server nicht prüfen.
    new.wert_cent := v_gesamt::integer;
    new.artikel_anzahl := (select sum(m) from unnest(new.bestell_mengen) m)::smallint;
  end if;

  -- remove_from_cart: Produkt muss existieren (Fremdschlüssel).
  -- view_cart: Werte vom Browser, nur Bereichsprüfung (nicht vertrauenswürdig).
  return new;
end;
$$;

-- Löschung überalterter Ereignisse (älter als 29 Tage).
-- Wird stündlich vom Cron-Job aufgerufen (statistik-loeschjob.sql).
-- Kein security definer: Der Cron-Job läuft als postgres.
create or replace function privat.statistik_aufraeumen()
returns bigint
language plpgsql
set search_path = ''
as $$
declare
  v_anzahl bigint;
begin
  delete from public.statistik_ereignisse
   where erfasst_am < now() - interval '29 days';
  get diagnostics v_anzahl = row_count;
  return v_anzahl;
end;
$$;

-- Ausführrechte: Funktionen darf in PostgreSQL standardmäßig jeder
-- ausführen, Supabase vergibt sie zusätzlich ausdrücklich. Deshalb allen
-- entziehen. Trigger brauchen kein Ausführrecht.
revoke all on function privat.statistik_versand_cent(bigint) from public, anon, authenticated, service_role;
revoke all on function privat.statistik_vor_eintrag()         from public, anon, authenticated, service_role;
revoke all on function privat.statistik_aufraeumen()          from public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------
-- 5. Trigger
-- ---------------------------------------------------------------------
create or replace trigger statistik_ereignisse_vor_eintrag
  before insert on public.statistik_ereignisse
  for each row execute function privat.statistik_vor_eintrag();

-- ---------------------------------------------------------------------
-- 6. Auswertungsfunktionen (Schema public, für das Dashboard)
--    "security invoker": Sie laufen mit den Rechten des Aufrufers. Die
--    Zeilen begrenzt deshalb weiterhin RLS (nur Admins lesen).
--    Zusätzlich prüft jede Funktion zuerst privat.ist_admin().
--    Ausführen darf nur authenticated (Kunden erhalten Fehler 42501).
--    Fenster: (p_bis - 29 Tage, p_bis]. Standard für p_bis: jetzt.
--    Quoten in Prozent mit einer Nachkommastelle, NULL bei Nenner 0.
-- ---------------------------------------------------------------------

-- 6.1 Die acht Kennzahlen mit Grundzahlen.
create or replace function public.statistik_kennzahlen(p_bis timestamptz default now())
returns table (
  zeitraum_von                timestamptz,
  zeitraum_bis                timestamptz,
  sitzungen                   bigint,
  seitenaufrufe               bigint,
  produktansichten            bigint,
  sitzungen_mit_warenkorb     bigint,
  sitzungen_mit_bestellung    bigint,
  sitzungen_mit_abbruch       bigint,
  warenkorbquote              numeric,
  bestellquote                numeric,
  abbruchquote                numeric,
  demo_bestellungen           bigint,
  demo_umsatz_cent            bigint,
  bestellungen_mit_abweichung bigint
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
begin
  if not coalesce((select privat.ist_admin()), false) then
    raise exception 'Keine Berechtigung: nur für Admins.' using errcode = 'insufficient_privilege';
  end if;
  if p_bis is null then
    raise exception 'p_bis darf nicht leer sein.' using errcode = 'invalid_parameter_value';
  end if;

  return query
  with e as (
    select * from public.statistik_ereignisse
     where erfasst_am > p_bis - interval '29 days' and erfasst_am <= p_bis
  ),
  s as (
    select sitzung_id,
           bool_or(typ = 'add_to_cart') as mit_warenkorb,
           bool_or(typ = 'purchase')    as mit_bestellung
      from e group by sitzung_id
  ),
  z as (
    select count(*)                                              as n_sitzungen,
           count(*) filter (where mit_warenkorb)                 as n_warenkorb,
           count(*) filter (where mit_bestellung)                as n_bestellung,
           count(*) filter (where mit_warenkorb and not mit_bestellung) as n_abbruch
      from s
  )
  select p_bis - interval '29 days',
         p_bis,
         z.n_sitzungen,
         (select count(*) from e where typ = 'page_view'),
         (select count(*) from e where typ = 'view_item'),
         z.n_warenkorb,
         z.n_bestellung,
         z.n_abbruch,
         round(100.0 * z.n_warenkorb  / nullif(z.n_sitzungen, 0), 1),
         round(100.0 * z.n_bestellung / nullif(z.n_sitzungen, 0), 1),
         round(100.0 * z.n_abbruch    / nullif(z.n_warenkorb, 0), 1),
         (select count(distinct bestell_id) from e where typ = 'purchase'),
         (select coalesce(sum(wert_cent), 0)::bigint from e where typ = 'purchase'),
         (select count(*) from e where typ = 'purchase' and wert_angezeigt_cent is distinct from wert_cent)
    from z;
end;
$$;

-- 6.2 Sequenzieller Trichter, je Sitzung sortiert nach (folge, id).
create or replace function public.statistik_trichter(p_bis timestamptz default now())
returns table (
  stufe           integer,
  bezeichnung     text,
  sitzungen       bigint,
  anteil_start    numeric,
  anteil_vorstufe numeric
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
begin
  if not coalesce((select privat.ist_admin()), false) then
    raise exception 'Keine Berechtigung: nur für Admins.' using errcode = 'insufficient_privilege';
  end if;
  if p_bis is null then
    raise exception 'p_bis darf nicht leer sein.' using errcode = 'invalid_parameter_value';
  end if;

  return query
  with e as (
    select sitzung_id, typ,
           row_number() over (partition by sitzung_id order by folge, id) as pos
      from public.statistik_ereignisse
     where erfasst_am > p_bis - interval '29 days' and erfasst_am <= p_bis
  ),
  w as (   -- erstes add_to_cart je Sitzung
    select sitzung_id, min(pos) as pos from e where typ = 'add_to_cart' group by sitzung_id
  ),
  k as (   -- erstes view_cart nach dem ersten add_to_cart
    select e.sitzung_id, min(e.pos) as pos
      from e join w on w.sitzung_id = e.sitzung_id
     where e.typ = 'view_cart' and e.pos > w.pos
     group by e.sitzung_id
  ),
  b as (   -- purchase nach diesem view_cart
    select distinct e.sitzung_id
      from e join k on k.sitzung_id = e.sitzung_id
     where e.typ = 'purchase' and e.pos > k.pos
  ),
  n as (
    select (select count(distinct sitzung_id) from e) as n1,
           (select count(*) from w) as n2,
           (select count(*) from k) as n3,
           (select count(*) from b) as n4
  )
  select v.stufe, v.bezeichnung, v.anzahl,
         round(100.0 * v.anzahl / nullif(n.n1, 0), 1),
         case when v.vorher is null then null
              else round(100.0 * v.anzahl / nullif(v.vorher, 0), 1) end
    from n
   cross join lateral (values
     (1, 'Besuch',                n.n1, null::bigint),
     (2, 'In den Warenkorb',      n.n2, n.n1),
     (3, 'Warenkorb angesehen',   n.n3, n.n2),
     (4, 'Demo-Bestellung',       n.n4, n.n3)
   ) as v(stufe, bezeichnung, anzahl, vorher)
   order by v.stufe;
end;
$$;

-- 6.3 Gegenüberstellung: je Ereignistyp Ereignisse und Sitzungen,
--     ohne Reihenfolge. Ausdrücklich kein Trichter.
create or replace function public.statistik_ereignisse_uebersicht(p_bis timestamptz default now())
returns table (
  reihenfolge integer,
  ereignistyp text,
  ereignisse  bigint,
  sitzungen   bigint
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
begin
  if not coalesce((select privat.ist_admin()), false) then
    raise exception 'Keine Berechtigung: nur für Admins.' using errcode = 'insufficient_privilege';
  end if;
  if p_bis is null then
    raise exception 'p_bis darf nicht leer sein.' using errcode = 'invalid_parameter_value';
  end if;

  return query
  select t.nr, t.typ,
         count(e.id),
         count(distinct e.sitzung_id)
    from (values (1, 'page_view'), (2, 'view_item'), (3, 'add_to_cart'),
                 (4, 'remove_from_cart'), (5, 'view_cart'), (6, 'purchase')) as t(nr, typ)
    left join public.statistik_ereignisse e
      on e.typ = t.typ
     and e.erfasst_am > p_bis - interval '29 days' and e.erfasst_am <= p_bis
   group by t.nr, t.typ
   order by t.nr;
end;
$$;

-- 6.4 Auswertung je Produkt (alle Produkte, fehlende Werte als 0).
create or replace function public.statistik_produkte(p_bis timestamptz default now())
returns table (
  kennung               text,
  produktname           text,
  aktiv                 boolean,
  ansichten             bigint,
  sitzungen_mit_ansicht bigint,
  warenkorb_zugaenge    bigint,
  hinzugefuegte_stueck  bigint,
  bestellte_stueck      bigint
)
language plpgsql
stable
security invoker
set search_path = ''
as $$
#variable_conflict use_column
begin
  if not coalesce((select privat.ist_admin()), false) then
    raise exception 'Keine Berechtigung: nur für Admins.' using errcode = 'insufficient_privilege';
  end if;
  if p_bis is null then
    raise exception 'p_bis darf nicht leer sein.' using errcode = 'invalid_parameter_value';
  end if;

  return query
  with e as (
    select * from public.statistik_ereignisse
     where erfasst_am > p_bis - interval '29 days' and erfasst_am <= p_bis
  ),
  einzeln as (
    select produkt_slug as slug,
           count(*) filter (where typ = 'view_item')                    as ansichten,
           count(distinct sitzung_id) filter (where typ = 'view_item')  as sitzungen_mit_ansicht,
           count(*) filter (where typ = 'add_to_cart')                  as zugaenge,
           coalesce(sum(menge) filter (where typ = 'add_to_cart'), 0)   as stueck
      from e
     where produkt_slug is not null
     group by produkt_slug
  ),
  bestellt as (
    select u.s as slug, sum(u.m) as stueck
      from e cross join lateral unnest(e.bestell_slugs, e.bestell_mengen) as u(s, m)
     where e.typ = 'purchase'
     group by u.s
  )
  select p.slug, p.name, p.ist_aktiv,
         coalesce(x.ansichten, 0)::bigint,
         coalesce(x.sitzungen_mit_ansicht, 0)::bigint,
         coalesce(x.zugaenge, 0)::bigint,
         coalesce(x.stueck, 0)::bigint,
         coalesce(b.stueck, 0)::bigint
    from public.produkte p
    left join einzeln  x on x.slug = p.slug
    left join bestellt b on b.slug = p.slug
   order by p.id;
end;
$$;

revoke all on function public.statistik_kennzahlen(timestamptz)            from public, anon, authenticated, service_role;
revoke all on function public.statistik_trichter(timestamptz)              from public, anon, authenticated, service_role;
revoke all on function public.statistik_ereignisse_uebersicht(timestamptz) from public, anon, authenticated, service_role;
revoke all on function public.statistik_produkte(timestamptz)              from public, anon, authenticated, service_role;
grant execute on function public.statistik_kennzahlen(timestamptz)            to authenticated;
grant execute on function public.statistik_trichter(timestamptz)              to authenticated;
grant execute on function public.statistik_ereignisse_uebersicht(timestamptz) to authenticated;
grant execute on function public.statistik_produkte(timestamptz)              to authenticated;

-- ---------------------------------------------------------------------
-- 7. Rechte (GRANT)
--    Erst alles entziehen (auch service_role und die Spaltenrechte),
--    dann gezielt vergeben. Welche Zeilen erlaubt sind, regelt RLS.
--    id und erfasst_am kann niemand über die API setzen. Kein UPDATE.
--    Rechte der neun bestehenden Tabellen werden nicht verändert.
-- ---------------------------------------------------------------------
revoke all on table public.statistik_ereignisse from public, anon, authenticated, service_role;

grant insert (ereignis_id, sitzung_id, folge, typ, seitenpfad, produkt_slug, menge,
              artikel_anzahl, wert_cent, wert_angezeigt_cent,
              bestell_id, bestell_slugs, bestell_mengen)
  on public.statistik_ereignisse to anon, authenticated;

-- Lesen und Löschen nur für angemeldete Nutzer, RLS: nur Admins.
grant select, delete on public.statistik_ereignisse to authenticated;

-- Zähler der id: Für eine Identity-Spalte braucht niemand Rechte darauf.
-- Supabase vergibt sie sonst automatisch (z. B. setval mit UPDATE).
do $$
begin
  execute format('revoke all on sequence %s from public, anon, authenticated, service_role',
                 pg_get_serial_sequence('public.statistik_ereignisse', 'id'));
end $$;

-- ---------------------------------------------------------------------
-- 8. Row Level Security
--    Je Rolle und Aktion genau eine Regel. Die Regel für anon ruft keine
--    Funktion auf. Admins dürfen lesen und löschen, aber nicht eintragen.
--    Für UPDATE gibt es weder Recht noch Regel.
-- ---------------------------------------------------------------------
alter table public.statistik_ereignisse enable row level security;

-- Die Typprüfung in den Regeln wiederholt die CHECK-Regel bewusst. Sie
-- vermeidet eine Regel "with check (true)", vor der der Security Advisor
-- warnen kann. Die eigentliche Prüfung machen CHECK-Regeln und Trigger.
drop policy if exists statistik_ereignisse_anlegen_besucher on public.statistik_ereignisse;
create policy statistik_ereignisse_anlegen_besucher on public.statistik_ereignisse
  for insert to anon
  with check (typ in ('page_view', 'view_item', 'add_to_cart', 'remove_from_cart', 'view_cart', 'purchase'));

drop policy if exists statistik_ereignisse_anlegen_angemeldet on public.statistik_ereignisse;
create policy statistik_ereignisse_anlegen_angemeldet on public.statistik_ereignisse
  for insert to authenticated
  with check (
    typ in ('page_view', 'view_item', 'add_to_cart', 'remove_from_cart', 'view_cart', 'purchase')
    and not (select privat.ist_admin())  -- Kunden ja, Admins nein
  );

drop policy if exists statistik_ereignisse_lesen_admin on public.statistik_ereignisse;
create policy statistik_ereignisse_lesen_admin on public.statistik_ereignisse
  for select to authenticated
  using ((select privat.ist_admin()));

drop policy if exists statistik_ereignisse_loeschen_admin on public.statistik_ereignisse;
create policy statistik_ereignisse_loeschen_admin on public.statistik_ereignisse
  for delete to authenticated
  using ((select privat.ist_admin()));

-- ---------------------------------------------------------------------
-- 9. Selbstprüfung: Rechte, Regeln und Nebenwege wie erwartet?
--    Bricht ab, wenn z. B. Standardrechte von PostgreSQL oder Supabase
--    mehr erlauben als vorgesehen.
-- ---------------------------------------------------------------------
do $$
declare
  t constant text := 'public.statistik_ereignisse';
  v_recht text;
  v_rolle text;
  v_funktion text;
begin
  -- RLS eingeschaltet
  if not (select relrowsecurity from pg_class where oid = t::regclass) then
    raise exception 'ABBRUCH: RLS ist für statistik_ereignisse nicht eingeschaltet.';
  end if;

  -- Genau die vier vorgesehenen Regeln, keine weiteren (auch keine alten).
  if (select array_agg(policyname::text order by policyname) from pg_policies
       where schemaname = 'public' and tablename = 'statistik_ereignisse')
     is distinct from array['statistik_ereignisse_anlegen_angemeldet', 'statistik_ereignisse_anlegen_besucher',
                            'statistik_ereignisse_lesen_admin', 'statistik_ereignisse_loeschen_admin'] then
    raise exception 'ABBRUCH: Unerwartete RLS-Regeln auf statistik_ereignisse.';
  end if;

  -- Genau ein eigener Trigger (interne Trigger des Fremdschlüssels zählen
  -- nicht): der richtige, eingeschaltet, BEFORE INSERT FOR EACH ROW (tgtype 7).
  -- Ohne ihn würden Beträge und Zeitpunkte nicht mehr vom Server gesetzt.
  if (select count(*) from pg_trigger where tgrelid = t::regclass and not tgisinternal) <> 1
     or not exists (select 1 from pg_trigger
                     where tgrelid = t::regclass and not tgisinternal
                       and tgname = 'statistik_ereignisse_vor_eintrag'
                       and tgfoid = 'privat.statistik_vor_eintrag()'::regprocedure
                       and tgenabled = 'O' and tgtype = 7) then
    raise exception 'ABBRUCH: Trigger auf statistik_ereignisse fehlt, ist abgeschaltet oder es gibt weitere.';
  end if;

  -- Genau die vorgesehenen Schlüssel und Prüfregeln, keine zusätzlichen.
  if (select array_agg(conname::text order by conname) from pg_constraint
       where conrelid = t::regclass and contype in ('p', 'u', 'f', 'c'))
     is distinct from array[
       'statistik_ereignisse_artikel_anzahl_bereich', 'statistik_ereignisse_bestellung_gueltig',
       'statistik_ereignisse_ereignis_id_eindeutig', 'statistik_ereignisse_felder_je_typ',
       'statistik_ereignisse_folge_bereich', 'statistik_ereignisse_menge_1_bis_10',
       'statistik_ereignisse_pkey', 'statistik_ereignisse_produkt_fk',
       'statistik_ereignisse_produkt_slug_format', 'statistik_ereignisse_seitenpfad_gueltig',
       'statistik_ereignisse_typ_gueltig', 'statistik_ereignisse_uuid_format',
       'statistik_ereignisse_werte_bereich'] then
    raise exception 'ABBRUCH: Unerwartete Schlüssel oder Prüfregeln auf statistik_ereignisse.';
  end if;

  -- Genau sechs Indizes: Primärschlüssel, ereignis_id und die vier eigenen.
  if (select count(*) from pg_index where indrelid = t::regclass) <> 6 then
    raise exception 'ABBRUCH: Unerwartete Indizes auf statistik_ereignisse.';
  end if;

  -- anon: nur INSERT, kein Lesen, Ändern, Löschen usw.
  foreach v_recht in array array['SELECT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER'] loop
    if has_table_privilege('anon', t, v_recht) then
      raise exception 'ABBRUCH: anon hat das Recht % auf statistik_ereignisse.', v_recht;
    end if;
  end loop;
  -- authenticated: kein UPDATE, TRUNCATE usw.
  foreach v_recht in array array['UPDATE', 'TRUNCATE', 'REFERENCES', 'TRIGGER'] loop
    if has_table_privilege('authenticated', t, v_recht) then
      raise exception 'ABBRUCH: authenticated hat das Recht % auf statistik_ereignisse.', v_recht;
    end if;
  end loop;
  -- Auch keine Rechte auf einzelne Spalten (has_table_privilege prüft
  -- nur Rechte auf die ganze Tabelle).
  if has_any_column_privilege('anon', t, 'SELECT, UPDATE, REFERENCES') then
    raise exception 'ABBRUCH: anon hat Spaltenrechte zum Lesen oder Ändern auf statistik_ereignisse.';
  end if;
  -- Niemand setzt id oder erfasst_am, niemand ändert Spalten.
  foreach v_rolle in array array['anon', 'authenticated'] loop
    if has_column_privilege(v_rolle, t, 'id', 'INSERT')
       or has_column_privilege(v_rolle, t, 'erfasst_am', 'INSERT')
       or has_any_column_privilege(v_rolle, t, 'UPDATE, REFERENCES') then
      raise exception 'ABBRUCH: % darf id, erfasst_am oder Spalten ändern.', v_rolle;
    end if;
  end loop;
  -- service_role: keine Rechte (der Secret Key wird nicht genutzt).
  if has_any_column_privilege('service_role', t, 'SELECT, INSERT, UPDATE')
     or has_table_privilege('service_role', t, 'DELETE') then
    raise exception 'ABBRUCH: service_role hat Rechte auf statistik_ereignisse.';
  end if;

  -- Zähler (Sequenz) ohne Rechte für API-Rollen.
  foreach v_rolle in array array['anon', 'authenticated', 'service_role'] loop
    if has_sequence_privilege(v_rolle, pg_get_serial_sequence(t, 'id'), 'USAGE, SELECT, UPDATE') then
      raise exception 'ABBRUCH: % hat Rechte auf den Zähler von statistik_ereignisse.', v_rolle;
    end if;
  end loop;

  -- Auswertungsfunktionen: anon nein, authenticated ja (Prüfung innen).
  foreach v_funktion in array array[
      'public.statistik_kennzahlen(timestamptz)', 'public.statistik_trichter(timestamptz)',
      'public.statistik_ereignisse_uebersicht(timestamptz)', 'public.statistik_produkte(timestamptz)'] loop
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
      'privat.statistik_versand_cent(bigint)', 'privat.statistik_vor_eintrag()', 'privat.statistik_aufraeumen()'] loop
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

  -- Kein Nebenweg über Realtime: Die Tabelle steht in keiner Publikation.
  if exists (select 1 from pg_publication_tables
              where schemaname = 'public' and tablename = 'statistik_ereignisse') then
    raise exception 'ABBRUCH: statistik_ereignisse steht in einer Publikation (z. B. Realtime).';
  end if;

  raise notice 'OK: Selbstprüfung von statistik_ereignisse bestanden.';
end $$;

-- Letzter Befehl in der Transaktion: Merker auf "ja". Hat vorher ein
-- Befehl einen Fehler ausgelöst, ist die Transaktion abgebrochen und
-- dieser Befehl wird nicht ausgeführt. Das folgende COMMIT nimmt dann
-- alles zurück, auch den Merker.
select set_config('werkstatt24.statistik_sql_ok', 'ja', false);

commit;

-- Die Meldung hängt vom Merker ab, nicht davon, ob diese Zeile erreicht wird.
select case when current_setting('werkstatt24.statistik_sql_ok', true) = 'ja'
            then 'statistik.sql vollständig ausgeführt und gespeichert: Tabelle, Regeln, Funktionen, Rechte und RLS sind eingerichtet und geprüft.'
            else 'FEHLER: statistik.sql wurde NICHT ausgeführt, nichts wurde gespeichert. Bitte die Fehlermeldung weiter oben lesen.'
       end as ergebnis;
