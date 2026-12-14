-- =====================================================================
-- WERKSTATT24 – CMS: Bildkatalog, Seitentexte, Entwurf und Veröffentlichen
-- für Supabase (PostgreSQL)
-- Quelle: datenmodell.md, Abschnitt "CMS in Supabase (Erweiterung)"
-- (freigegeben am 14.12.2026).
-- Fiktiver Demo-Shop. Nur erfundene Daten.
--
-- Was macht dieses Skript?
--   1. Legt die Tabellen public.bilder (Bildkatalog) und
--      public.seitentexte (Texte der Startseite) an und prüft, ob
--      vorhandene Tabellen genau der erwarteten Struktur entsprechen.
--   2. Ergänzt public.produkte um die Spalte bild_datei (Verweis auf
--      bilder) und setzt den Standardwert von ist_aktiv auf false: Neue
--      Produkte starten als Entwurf.
--   3. Trägt die Startwerte ein: drei Bilder, neun Seitentexte, das Bild
--      der drei vorhandenen Produkte. Vorhandene Werte werden NICHT
--      überschrieben.
--   4. Legt die Prüfung beim Veröffentlichen an (Trigger auf produkte).
--   5. Vergibt Rechte (GRANT) gezielt und schaltet Zugriffsregeln (RLS) ein.
--   6. Prüft am Ende selbst, ob alles wie erwartet ist.
--
-- Voraussetzung: schema.sql und seed.sql wurden ausgeführt (Tabellen
-- produkte, produkt_infos, produkt_daten, admins, Funktionen
-- privat.ist_admin() und privat.setze_geaendert_am()).
-- Wichtig: Wird schema.sql später noch einmal ausgeführt, entzieht es alle
-- Rechte auf produkte und vergibt sie neu, ohne bild_datei. Dann danach
-- auch dieses Skript noch einmal ausführen.
--
-- Mehrfach ausführbar: Es löscht keine Daten (kein DROP TABLE, TRUNCATE,
-- DELETE). Prüfregeln werden bei jedem Lauf neu gesetzt ("drop constraint
-- if exists" + "add constraint"). Das entfernt nur die Regel, nie Daten.
-- Verletzt eine vorhandene Zeile eine Regel, bricht das Skript ab und
-- ändert nichts. Alles läuft in einer Transaktion.
--
-- Erfolgsmeldung: Sie erscheint nur, wenn alle Prüfungen durchgelaufen
-- sind und das COMMIT geklappt hat. Sonst lautet die letzte Zeile
-- "NICHT ausgeführt".
--
-- Ausführen: nur von Hand im SQL-Editor von Supabase, nach Freigabe.
-- In diese Datei gehören niemals Schlüssel, Passwörter oder
-- Verbindungs-URLs.
-- =====================================================================

-- Merker für die Erfolgsmeldung (siehe chat.sql): erst "nein", ganz am
-- Ende der Transaktion "ja".
select set_config('werkstatt24.cms_sql_ok', 'nein', false);

begin;

-- ---------------------------------------------------------------------
-- 0. Voraussetzungen prüfen
-- ---------------------------------------------------------------------
do $$
begin
  if to_regclass('public.produkte') is null
     or to_regclass('public.produkt_infos') is null
     or to_regclass('public.produkt_daten') is null
     or to_regclass('public.admins') is null
     or to_regprocedure('privat.ist_admin()') is null
     or to_regprocedure('privat.setze_geaendert_am()') is null then
    raise exception 'ABBRUCH: Bitte zuerst schema.sql ausführen (Produkttabellen, admins oder Hilfsfunktionen fehlen).';
  end if;
  if (select count(*) from public.produkte
       where slug in ('akkuschrauber-w24-compact-18v', 'werkzeugkoffer-w24-basic-45-teilig',
                      'schrauben-duebel-set-universal-w24-150-teilig')) <> 3 then
    raise exception 'ABBRUCH: Die drei Startprodukte fehlen. Bitte zuerst seed.sql ausführen.';
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 1. Tabellen
-- ---------------------------------------------------------------------

-- Bildkatalog: nur dokumentierte Produktbilder aus website/bilder/.
-- Eine Zeile kommt erst hinzu, wenn Datei, bildliste.md, bildnachweis.html
-- und die Positivliste des Bauskripts fertig sind. Pflege nur per SQL.
create table if not exists public.bilder (
  datei          text    primary key,
  alt_text       text    not null,
  breite         integer not null,
  hoehe          integer not null,
  ki_generiert   boolean not null default false,
  nachweis_anker text    not null
);

-- Bearbeitbare Texte der Startseite. Feste Schlüssel (Prüfregel unten).
create table if not exists public.seitentexte (
  schluessel   text        primary key,
  inhalt       text        not null,
  geaendert_am timestamptz not null default now()
);

-- Produkte: Bild aus dem Katalog. Leer nur bei Entwürfen (Trigger unten).
-- "if not exists": Bei einem erneuten Lauf passiert nichts.
alter table public.produkte add column if not exists bild_datei text;

-- Neue Produkte starten als Entwurf. Ändert keine vorhandene Zeile.
-- seed.sql setzt ist_aktiv ausdrücklich und ist nicht betroffen.
alter table public.produkte alter column ist_aktiv set default false;

-- Gab es die Tabellen schon, müssen sie genau so aussehen. Sonst Abbruch.
-- Form je Spalte: name:typ:not null (t/f):identity (a oder leer):standardwert
do $$
declare
  v_tabelle text;
  v_soll    text;
  v_ist     text;
begin
  for v_tabelle, v_soll in
    select * from (values
      ('public.bilder',
       'datei:text:t::'
       || '|alt_text:text:t::'
       || '|breite:integer:t::'
       || '|hoehe:integer:t::'
       || '|ki_generiert:boolean:t::false'
       || '|nachweis_anker:text:t::'),
      ('public.seitentexte',
       'schluessel:text:t::'
       || '|inhalt:text:t::'
       || '|geaendert_am:timestamp with time zone:t::now()')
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
      raise exception 'ABBRUCH: % hat eine unerwartete Struktur. Erwartet: % – vorhanden: %', v_tabelle, v_soll, v_ist;
    end if;
  end loop;

  -- produkte.bild_datei: text, darf leer sein, ohne Standardwert.
  if not exists (select 1 from pg_attribute a
                  where a.attrelid = 'public.produkte'::regclass and a.attname = 'bild_datei'
                    and not a.attisdropped and a.atttypid = 'text'::regtype and not a.attnotnull
                    and not a.atthasdef) then
    raise exception 'ABBRUCH: produkte.bild_datei hat eine unerwartete Form.';
  end if;
  -- produkte.ist_aktiv: Standardwert jetzt false.
  if (select pg_get_expr(d.adbin, d.adrelid)
        from pg_attribute a join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
       where a.attrelid = 'public.produkte'::regclass and a.attname = 'ist_aktiv') is distinct from 'false' then
    raise exception 'ABBRUCH: Der Standardwert von produkte.ist_aktiv ist nicht false.';
  end if;
end $$;

-- ---------------------------------------------------------------------
-- 2. Prüfregeln (CHECK) und Verweise
-- ---------------------------------------------------------------------

-- Dateiname wie die Bilddateien: Kleinbuchstaben, Ziffern, Bindestriche, .webp
alter table public.bilder drop constraint if exists bilder_datei_gueltig;
alter table public.bilder add constraint bilder_datei_gueltig
  check (char_length(datei) <= 100
         and datei ~ '^[a-z0-9]+(-[a-z0-9]+)*\.webp$');

-- Alternativtext: eine Zeile, ohne Leerraum am Rand, 1 bis 200 Zeichen.
alter table public.bilder drop constraint if exists bilder_alt_text_gueltig;
alter table public.bilder add constraint bilder_alt_text_gueltig
  check (char_length(alt_text) between 1 and 200
         and alt_text = btrim(alt_text, E' \t\r\n')
         and alt_text !~ '[\r\n\t]');

-- Echte Pixelmaße, Produktbilder einheitlich 4:3 (Bilder-Regeln).
alter table public.bilder drop constraint if exists bilder_masse_gueltig;
alter table public.bilder add constraint bilder_masse_gueltig
  check (breite between 1 and 4000 and hoehe between 1 and 4000
         and breite * 3 = hoehe * 4);

-- Sprungziel in bildnachweis.html (ohne #).
alter table public.bilder drop constraint if exists bilder_nachweis_anker_gueltig;
alter table public.bilder add constraint bilder_nachweis_anker_gueltig
  check (char_length(nachweis_anker) <= 50
         and nachweis_anker ~ '^[a-z0-9]+(-[a-z0-9]+)*$');

-- Nur die neun festen Schlüssel der Startseite.
alter table public.seitentexte drop constraint if exists seitentexte_schluessel_gueltig;
alter table public.seitentexte add constraint seitentexte_schluessel_gueltig
  check (schluessel in ('start_titel', 'start_unterzeile', 'service_titel',
                        'service_1_titel', 'service_1_text',
                        'service_2_titel', 'service_2_text',
                        'service_3_titel', 'service_3_text'));

-- Inhalt: eine Zeile, ohne Leerraum am Rand, nicht leer.
-- Titel höchstens 120 Zeichen, sonstige Texte höchstens 200.
alter table public.seitentexte drop constraint if exists seitentexte_inhalt_gueltig;
alter table public.seitentexte add constraint seitentexte_inhalt_gueltig
  check (char_length(inhalt) >= 1
         and char_length(inhalt) <= case when schluessel like '%titel' then 120 else 200 end
         and inhalt = btrim(inhalt, E' \t\r\n')
         and inhalt !~ '[\r\n\t]');

-- Produkt -> Bild: nur Bilder aus dem Katalog. Ein Bild, das ein Produkt
-- nutzt, lässt sich nicht löschen oder umbenennen.
alter table public.produkte drop constraint if exists produkte_bild_datei_fkey;
alter table public.produkte add constraint produkte_bild_datei_fkey
  foreign key (bild_datei) references public.bilder (datei)
  on update restrict on delete restrict;

-- ---------------------------------------------------------------------
-- 3. Startwerte (vorhandene Werte werden nicht überschrieben)
-- ---------------------------------------------------------------------

-- Die drei Produktbilder. Alternativtexte wörtlich aus index.html,
-- Maße aus den Bilddateien, Sprungziele aus bildnachweis.html.
insert into public.bilder (datei, alt_text, breite, hoehe, ki_generiert, nachweis_anker)
values
  ('akkuschrauber-w24-compact-18v.webp',
   'Dunkelgrau-oranger Akkuschrauber mit Akku, Ladegerät und Bit-Set',
   1448, 1086, true, 'bild-akku'),
  ('werkzeugkoffer-w24-basic-45-teilig.webp',
   'Geöffneter Werkzeugkoffer mit dunkelgrau-orangen Handwerkzeugen',
   1448, 1086, true, 'bild-koffer'),
  ('schrauben-duebel-set-universal-w24-150-teilig.webp',
   'Sortierbox mit Holzschrauben sowie grauen und orangefarbenen Dübeln',
   1448, 1086, true, 'bild-set')
on conflict (datei) do nothing;

-- Die heutigen Texte der Startseite (index.html, Stand 14.12.2026).
insert into public.seitentexte (schluessel, inhalt)
values
  ('start_titel',      'Alles, was du für dein Projekt brauchst – easy erklärt, easy gemacht.'),
  ('start_unterzeile', 'Passende Werkzeuge, klare Erklärungen. Das schaffst du!'),
  ('service_titel',    'Darauf kannst du dich verlassen'),
  ('service_1_titel',  'Einfach erklärt'),
  ('service_1_text',   'Jedes Produkt kommt mit klaren Worten und Beispielen, wofür du es nutzen kannst.'),
  ('service_2_titel',  'Übersichtlich'),
  ('service_2_text',   'Wenige, passende Produkte statt endloser Auswahl.'),
  ('service_3_titel',  'Fair'),
  ('service_3_text',   'Faire Preise für kleine und große Projekte.')
on conflict (schluessel) do nothing;

-- Bild der drei Startprodukte (nur, wenn noch keins gesetzt ist).
update public.produkte p
   set bild_datei = v.datei
  from (values
    ('akkuschrauber-w24-compact-18v',                 'akkuschrauber-w24-compact-18v.webp'),
    ('werkzeugkoffer-w24-basic-45-teilig',            'werkzeugkoffer-w24-basic-45-teilig.webp'),
    ('schrauben-duebel-set-universal-w24-150-teilig', 'schrauben-duebel-set-universal-w24-150-teilig.webp')
  ) as v (slug, datei)
 where p.slug = v.slug and p.bild_datei is null;

-- ---------------------------------------------------------------------
-- 4. Funktionen und Trigger
-- ---------------------------------------------------------------------

-- Was fehlt einem Produkt zum Veröffentlichen? Gibt eine Liste in
-- verständlichen Worten zurück (leer = vollständig).
-- "security definer": zählt alle Listeneinträge, unabhängig von RLS.
-- Gibt nur Mengenangaben zurück, keine Inhalte.
create or replace function privat.produkt_fehlende_angaben(p_produkt_id bigint)
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select array_remove(array[
    case when (select count(*) from public.produkt_infos
                where produkt_id = p_produkt_id and art = 'lieferumfang') < 1
         then 'mindestens 1 Eintrag „Das ist dabei“' end,
    case when (select count(*) from public.produkt_infos
                where produkt_id = p_produkt_id and art = 'einsatz') not between 2 and 3
         then '2 bis 3 Einträge „Dafür eignet es sich“' end,
    case when (select count(*) from public.produkt_infos
                where produkt_id = p_produkt_id and art = 'hinweis') < 1
         then 'mindestens 1 Eintrag „Gut zu wissen“' end,
    case when not exists (select 1 from public.produkt_daten where produkt_id = p_produkt_id)
         then 'mindestens 1 technische Angabe' end
  ], null);
$$;

-- Trigger vor jedem Anlegen und Ändern in produkte.
--   * Anlegen über die API (anon, authenticated): nur als Entwurf.
--     Anlegen als postgres (seed.sql, Tests im SQL-Editor) ist nicht
--     betroffen.
--   * Ein veröffentlichtes Produkt braucht immer ein Bild.
--   * Beim Wechsel von Entwurf zu veröffentlicht: Listen und technische
--     Daten müssen vollständig sein (Produktschema). Name, Texte und Preis
--     prüfen die vorhandenen Regeln von schema.sql.
-- Bewusst "security invoker" (Standard): current_user ist die Rolle der
-- Anfrage (anon, authenticated oder postgres). Gezählt wird über die
-- Hilfsfunktion oben.
create or replace function privat.pruefe_veroeffentlichung()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_fehlt text[];
begin
  if tg_op = 'INSERT' then
    if new.ist_aktiv and current_user in ('anon', 'authenticated') then
      raise exception 'Neue Produkte starten als Entwurf. Bitte erst anlegen, dann veröffentlichen.'
        using errcode = 'check_violation';
    end if;
    return new;
  end if;

  if new.ist_aktiv and new.bild_datei is null then
    raise exception 'Ein veröffentlichtes Produkt braucht ein Bild aus dem Bildkatalog.'
      using errcode = 'check_violation';
  end if;

  if new.ist_aktiv and not old.ist_aktiv then
    v_fehlt := privat.produkt_fehlende_angaben(new.id);
    if cardinality(v_fehlt) > 0 then
      raise exception 'Veröffentlichen nicht möglich. Es fehlt: %.', array_to_string(v_fehlt, ', ')
        using errcode = 'check_violation';
    end if;
  end if;
  return new;
end;
$$;

create or replace trigger produkte_pruefe_veroeffentlichung
  before insert or update on public.produkte
  for each row execute function privat.pruefe_veroeffentlichung();

create or replace trigger seitentexte_geaendert_am
  before update on public.seitentexte
  for each row execute function privat.setze_geaendert_am();

-- Ausführrechte: Die Hilfsfunktion braucht nur authenticated (der Trigger
-- läuft bei Admins als authenticated). Der Trigger selbst braucht kein
-- Ausführrecht der API-Rollen.
revoke all on function privat.produkt_fehlende_angaben(bigint) from public, anon, authenticated, service_role;
grant execute on function privat.produkt_fehlende_angaben(bigint) to authenticated;
revoke all on function privat.pruefe_veroeffentlichung() from public, anon, authenticated, service_role;

-- ---------------------------------------------------------------------
-- 5. Rechte (GRANT)
--    Erst alles entziehen, dann gezielt vergeben. Welche Zeilen erlaubt
--    sind, regelt RLS.
-- ---------------------------------------------------------------------
revoke all on table public.bilder      from public, anon, authenticated, service_role;
revoke all on table public.seitentexte from public, anon, authenticated, service_role;

-- Bildkatalog: alle lesen, niemand schreibt über die API.
grant select on public.bilder to anon, authenticated;

-- Seitentexte: alle lesen, Admins ändern nur den Inhalt (RLS).
grant select on public.seitentexte to anon, authenticated;
grant update (inhalt) on public.seitentexte to authenticated;

-- Produkte: Admins dürfen das Bild beim Anlegen und Ändern setzen (RLS:
-- produkte_anlegen_admin, produkte_aendern_admin aus schema.sql).
grant insert (bild_datei), update (bild_datei) on public.produkte to authenticated;

-- ---------------------------------------------------------------------
-- 6. Row Level Security
--    Je Rolle und Aktion genau eine Regel. Die Regeln für anon rufen keine
--    Funktion auf.
-- ---------------------------------------------------------------------
alter table public.bilder      enable row level security;
alter table public.seitentexte enable row level security;

drop policy if exists bilder_lesen_besucher on public.bilder;
create policy bilder_lesen_besucher on public.bilder
  for select to anon
  using (true);

drop policy if exists bilder_lesen_angemeldet on public.bilder;
create policy bilder_lesen_angemeldet on public.bilder
  for select to authenticated
  using (true);

drop policy if exists seitentexte_lesen_besucher on public.seitentexte;
create policy seitentexte_lesen_besucher on public.seitentexte
  for select to anon
  using (true);

drop policy if exists seitentexte_lesen_angemeldet on public.seitentexte;
create policy seitentexte_lesen_angemeldet on public.seitentexte
  for select to authenticated
  using (true);

drop policy if exists seitentexte_aendern_admin on public.seitentexte;
create policy seitentexte_aendern_admin on public.seitentexte
  for update to authenticated
  using ((select privat.ist_admin()))
  with check ((select privat.ist_admin()));

-- ---------------------------------------------------------------------
-- 7. Selbstprüfung
-- ---------------------------------------------------------------------
do $$
declare
  b constant text := 'public.bilder';
  s constant text := 'public.seitentexte';
  p constant text := 'public.produkte';
  v_tabelle text;
  v_recht   text;
  v_rolle   text;
  v_spalte  text;
begin
  -- RLS eingeschaltet
  foreach v_tabelle in array array[b, s] loop
    if not (select relrowsecurity from pg_class where oid = v_tabelle::regclass) then
      raise exception 'ABBRUCH: RLS ist für % nicht eingeschaltet.', v_tabelle;
    end if;
  end loop;

  -- Genau die vorgesehenen Regeln
  if (select array_agg(policyname::text collate "C" order by policyname::text collate "C") from pg_policies
       where schemaname = 'public' and tablename = 'bilder')
     is distinct from array['bilder_lesen_angemeldet', 'bilder_lesen_besucher'] then
    raise exception 'ABBRUCH: Unerwartete RLS-Regeln auf bilder.';
  end if;
  if (select array_agg(policyname::text collate "C" order by policyname::text collate "C") from pg_policies
       where schemaname = 'public' and tablename = 'seitentexte')
     is distinct from array['seitentexte_aendern_admin', 'seitentexte_lesen_angemeldet',
                            'seitentexte_lesen_besucher'] then
    raise exception 'ABBRUCH: Unerwartete RLS-Regeln auf seitentexte.';
  end if;

  -- Genau die vorgesehenen Schlüssel und Prüfregeln
  if (select array_agg(conname::text collate "C" order by conname::text collate "C") from pg_constraint
       where conrelid = b::regclass and contype in ('p', 'u', 'f', 'c'))
     is distinct from array['bilder_alt_text_gueltig', 'bilder_datei_gueltig', 'bilder_masse_gueltig',
                            'bilder_nachweis_anker_gueltig', 'bilder_pkey'] then
    raise exception 'ABBRUCH: Unerwartete Schlüssel oder Prüfregeln auf bilder.';
  end if;
  if (select array_agg(conname::text collate "C" order by conname::text collate "C") from pg_constraint
       where conrelid = s::regclass and contype in ('p', 'u', 'f', 'c'))
     is distinct from array['seitentexte_inhalt_gueltig', 'seitentexte_pkey',
                            'seitentexte_schluessel_gueltig'] then
    raise exception 'ABBRUCH: Unerwartete Schlüssel oder Prüfregeln auf seitentexte.';
  end if;
  if not exists (select 1 from pg_constraint
                  where conrelid = p::regclass and conname = 'produkte_bild_datei_fkey' and contype = 'f'
                    and confrelid = b::regclass) then
    raise exception 'ABBRUCH: Der Verweis produkte.bild_datei -> bilder fehlt.';
  end if;

  -- Trigger: eingeschaltet, richtige Funktion. tgtype: 1 = je Zeile,
  -- 2 = vorher, 4 = INSERT, 16 = UPDATE. 23 = BEFORE INSERT OR UPDATE,
  -- 19 = BEFORE UPDATE (je Zeile).
  if not exists (select 1 from pg_trigger
                  where tgrelid = p::regclass and not tgisinternal
                    and tgname = 'produkte_pruefe_veroeffentlichung'
                    and tgfoid = 'privat.pruefe_veroeffentlichung()'::regprocedure
                    and tgenabled = 'O' and tgtype = 23) then
    raise exception 'ABBRUCH: Trigger produkte_pruefe_veroeffentlichung fehlt oder ist abgeschaltet.';
  end if;
  if (select count(*) from pg_trigger where tgrelid = s::regclass and not tgisinternal) <> 1
     or not exists (select 1 from pg_trigger
                     where tgrelid = s::regclass and not tgisinternal
                       and tgname = 'seitentexte_geaendert_am'
                       and tgfoid = 'privat.setze_geaendert_am()'::regprocedure
                       and tgenabled = 'O' and tgtype = 19) then
    raise exception 'ABBRUCH: Trigger auf seitentexte fehlt, ist abgeschaltet oder es gibt weitere.';
  end if;
  if (select count(*) from pg_trigger where tgrelid = b::regclass and not tgisinternal) <> 0 then
    raise exception 'ABBRUCH: Unerwartete Trigger auf bilder.';
  end if;

  -- Bilder und Seitentexte: anon und authenticated lesen nur.
  foreach v_tabelle in array array[b, s] loop
    foreach v_rolle in array array['anon', 'authenticated'] loop
      if not has_table_privilege(v_rolle, v_tabelle, 'SELECT') then
        raise exception 'ABBRUCH: % darf % nicht lesen.', v_rolle, v_tabelle;
      end if;
      foreach v_recht in array array['INSERT', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER'] loop
        if has_table_privilege(v_rolle, v_tabelle, v_recht) then
          raise exception 'ABBRUCH: % hat das Recht % auf %.', v_rolle, v_recht, v_tabelle;
        end if;
      end loop;
      if has_any_column_privilege(v_rolle, v_tabelle, 'INSERT, REFERENCES') then
        raise exception 'ABBRUCH: % hat Spaltenrechte zum Anlegen auf %.', v_rolle, v_tabelle;
      end if;
    end loop;
    if has_any_column_privilege('service_role', v_tabelle, 'SELECT, INSERT, UPDATE')
       or has_table_privilege('service_role', v_tabelle, 'DELETE') then
      raise exception 'ABBRUCH: service_role hat Rechte auf %.', v_tabelle;
    end if;
    if exists (select 1 from pg_publication_tables
                where schemaname = 'public' and tablename = split_part(v_tabelle, '.', 2)) then
      raise exception 'ABBRUCH: % steht in einer Publikation (z. B. Realtime).', v_tabelle;
    end if;
  end loop;
  if has_any_column_privilege('anon', b, 'UPDATE') or has_any_column_privilege('authenticated', b, 'UPDATE')
     or has_any_column_privilege('anon', s, 'UPDATE') then
    raise exception 'ABBRUCH: Unerwartete Änderungsrechte auf bilder oder seitentexte.';
  end if;
  -- authenticated ändert in seitentexte nur inhalt.
  foreach v_spalte in array array['schluessel', 'geaendert_am'] loop
    if has_column_privilege('authenticated', s, v_spalte, 'UPDATE') then
      raise exception 'ABBRUCH: authenticated darf seitentexte.% ändern.', v_spalte;
    end if;
  end loop;
  if not has_column_privilege('authenticated', s, 'inhalt', 'UPDATE') then
    raise exception 'ABBRUCH: authenticated darf seitentexte.inhalt nicht ändern.';
  end if;

  -- produkte.bild_datei: authenticated ja (RLS: nur Admins), anon nein.
  if not has_column_privilege('authenticated', p, 'bild_datei', 'INSERT')
     or not has_column_privilege('authenticated', p, 'bild_datei', 'UPDATE') then
    raise exception 'ABBRUCH: authenticated darf produkte.bild_datei nicht setzen.';
  end if;
  if has_column_privilege('anon', p, 'bild_datei', 'INSERT')
     or has_column_privilege('anon', p, 'bild_datei', 'UPDATE') then
    raise exception 'ABBRUCH: anon darf produkte.bild_datei setzen.';
  end if;

  -- Funktionen: Hilfsfunktion nur authenticated, Triggerfunktion keine API-Rolle.
  if has_function_privilege('anon', 'privat.produkt_fehlende_angaben(bigint)', 'EXECUTE')
     or has_function_privilege('service_role', 'privat.produkt_fehlende_angaben(bigint)', 'EXECUTE')
     or not has_function_privilege('authenticated', 'privat.produkt_fehlende_angaben(bigint)', 'EXECUTE') then
    raise exception 'ABBRUCH: Unerwartete Ausführrechte auf privat.produkt_fehlende_angaben.';
  end if;
  foreach v_rolle in array array['anon', 'authenticated', 'service_role'] loop
    if has_function_privilege(v_rolle, 'privat.pruefe_veroeffentlichung()', 'EXECUTE') then
      raise exception 'ABBRUCH: % darf privat.pruefe_veroeffentlichung ausführen.', v_rolle;
    end if;
  end loop;
  if has_schema_privilege('anon', 'privat', 'USAGE') then
    raise exception 'ABBRUCH: anon hat Zugriff auf das Schema privat.';
  end if;

  -- Startwerte vorhanden
  if (select count(*) from public.seitentexte) <> 9 then
    raise exception 'ABBRUCH: Es gibt nicht genau neun Seitentexte.';
  end if;
  if (select count(*) from public.bilder
       where datei in ('akkuschrauber-w24-compact-18v.webp', 'werkzeugkoffer-w24-basic-45-teilig.webp',
                       'schrauben-duebel-set-universal-w24-150-teilig.webp')) <> 3 then
    raise exception 'ABBRUCH: Die drei Produktbilder fehlen im Bildkatalog.';
  end if;
  if exists (select 1 from public.produkte where ist_aktiv and bild_datei is null) then
    raise exception 'ABBRUCH: Ein veröffentlichtes Produkt hat kein Bild.';
  end if;
  -- Alle veröffentlichten Produkte erfüllen das Produktschema.
  if exists (select 1 from public.produkte
              where ist_aktiv and cardinality(privat.produkt_fehlende_angaben(id)) > 0) then
    raise exception 'ABBRUCH: Ein veröffentlichtes Produkt erfüllt das Produktschema nicht.';
  end if;

  raise notice 'OK: Selbstprüfung von bilder, seitentexte und der Veröffentlichungsprüfung bestanden.';
end $$;

-- Letzter Befehl in der Transaktion: Merker auf "ja" (siehe chat.sql).
select set_config('werkstatt24.cms_sql_ok', 'ja', false);

commit;

select case when current_setting('werkstatt24.cms_sql_ok', true) = 'ja'
            then 'cms.sql vollständig ausgeführt und gespeichert: Bildkatalog, Seitentexte, Entwurf und Veröffentlichungsprüfung sind eingerichtet und geprüft.'
            else 'FEHLER: cms.sql wurde NICHT ausgeführt, nichts wurde gespeichert. Bitte die Fehlermeldung weiter oben lesen.'
       end as ergebnis;
