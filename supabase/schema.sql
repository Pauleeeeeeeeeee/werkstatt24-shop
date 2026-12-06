-- =====================================================================
-- WERKSTATT24 – Datenbankstruktur für Supabase (PostgreSQL)
-- Quelle: datenmodell.md (Stand 06.12.2026). Fiktiver Demo-Shop.
--
-- Was macht dieses Skript?
--   1. Legt die neun Tabellen mit allen Prüf- und Löschregeln an.
--   2. Legt Hilfsfunktionen und Trigger an (Admin-Prüfung, Kundenprofil
--      bei Registrierung, Zeitstempel, Bestellnummer, Statuswechsel).
--   3. Vergibt Rechte (GRANT) gezielt und schaltet Zugriffsregeln (RLS) ein.
--
-- Mehrfach ausführbar: Es löscht keine Daten (kein DROP TABLE, TRUNCATE,
-- DELETE). Bestehende Tabellen bleiben unverändert ("if not exists").
-- Ausnahme: Die Prüfregeln für Namen werden jedes Mal neu gesetzt
-- ("drop constraint if exists" + "add constraint"). Das entfernt nur die
-- Regel, nie Daten.
-- Hinweis: ids können Lücken haben (siehe datenmodell.md).
-- Alles läuft in einer Transaktion: Scheitert ein Befehl, ändert sich nichts.
--
-- Ausführen: nur von Hand im SQL-Editor von Supabase, nach Freigabe.
-- In diese Datei gehören niemals Schlüssel, Passwörter oder
-- Verbindungs-URLs.
-- =====================================================================

begin;

-- ---------------------------------------------------------------------
-- 1. Tabellen
-- ---------------------------------------------------------------------

-- Produkte. Werden nie gelöscht, sondern mit ist_aktiv ausgeblendet.
create table if not exists public.produkte (
  id                      bigint generated always as identity primary key,
  slug                    text        not null,
  name                    text        not null,
  kurzbeschreibung        text        not null,
  beschreibung            text        not null,
  lieferumfang_anmerkung  text,
  preis_cent              integer     not null,
  lagerbestand            integer     not null default 0,
  ist_aktiv               boolean     not null default true,
  erstellt_am             timestamptz not null default now(),
  geaendert_am            timestamptz not null default now(),
  constraint produkte_slug_eindeutig      unique (slug),
  constraint produkte_name_eindeutig      unique (name),
  constraint produkte_slug_format         check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  constraint produkte_name_nicht_leer     check (btrim(name) <> ''),
  constraint produkte_kurzbeschreibung_nicht_leer check (btrim(kurzbeschreibung) <> ''),
  constraint produkte_beschreibung_nicht_leer     check (btrim(beschreibung) <> ''),
  constraint produkte_anmerkung_nicht_leer
    check (lieferumfang_anmerkung is null or btrim(lieferumfang_anmerkung) <> ''),
  constraint produkte_preis_positiv       check (preis_cent > 0),
  constraint produkte_lager_nicht_negativ check (lagerbestand >= 0)
);

-- Listenpunkte "Das ist dabei", "Dafür eignet es sich", "Gut zu wissen".
create table if not exists public.produkt_infos (
  id          bigint generated always as identity primary key,
  produkt_id  bigint   not null,
  art         text     not null,
  position    smallint not null,
  inhalt      text     not null,
  constraint produkt_infos_produkt_fk
    foreign key (produkt_id) references public.produkte (id) on delete cascade,
  constraint produkt_infos_art_gueltig       check (art in ('lieferumfang', 'einsatz', 'hinweis')),
  constraint produkt_infos_position_positiv  check (position >= 1),
  constraint produkt_infos_inhalt_nicht_leer check (btrim(inhalt) <> ''),
  constraint produkt_infos_position_eindeutig unique (produkt_id, art, position)
);

-- Tabelle "Technische Daten" der Produktseite (Erweiterung).
create table if not exists public.produkt_daten (
  id           bigint generated always as identity primary key,
  produkt_id   bigint   not null,
  position     smallint not null,
  bezeichnung  text     not null,
  wert         text     not null,
  constraint produkt_daten_produkt_fk
    foreign key (produkt_id) references public.produkte (id) on delete cascade,
  constraint produkt_daten_position_positiv     check (position >= 1),
  constraint produkt_daten_bezeichnung_nicht_leer check (btrim(bezeichnung) <> ''),
  constraint produkt_daten_wert_nicht_leer      check (btrim(wert) <> ''),
  constraint produkt_daten_position_eindeutig   unique (produkt_id, position),
  constraint produkt_daten_bezeichnung_eindeutig unique (produkt_id, bezeichnung)
);

-- Kundenprofil. E-Mail und Passwort verwaltet Supabase in auth.users.
create table if not exists public.kundenprofile (
  id            uuid        primary key,
  vorname       text        not null,
  nachname      text        not null,
  erstellt_am   timestamptz not null default now(),
  geaendert_am  timestamptz not null default now(),
  constraint kundenprofile_konto_fk
    foreign key (id) references auth.users (id) on delete cascade
  -- Die Prüfregeln für vorname und nachname stehen unten unter
  -- "Prüfregeln für Namen", damit sie auch in einer bestehenden Tabelle
  -- aktualisiert werden.
);

-- Admins: eigene Tabelle. Eintragen und Löschen nur im Supabase-Dashboard.
create table if not exists public.admins (
  user_id  uuid        primary key,
  seit     timestamptz not null default now(),
  constraint admins_konto_fk
    foreign key (user_id) references auth.users (id) on delete cascade
);

-- Höchstens eine gespeicherte Rechnungsadresse je Kunde.
create table if not exists public.rechnungsadressen (
  id          bigint generated always as identity primary key,
  kunde_id    uuid    not null,
  empfaenger  text    not null,
  strasse     text    not null,
  hausnummer  text    not null,
  plz         text    not null,
  ort         text    not null,
  land        char(2) not null default 'DE',
  constraint rechnungsadressen_kunde_eindeutig unique (kunde_id),
  constraint rechnungsadressen_kunde_fk
    foreign key (kunde_id) references public.kundenprofile (id) on delete cascade,
  constraint rechnungsadressen_empfaenger_nicht_leer check (btrim(empfaenger) <> ''),
  constraint rechnungsadressen_strasse_nicht_leer    check (btrim(strasse) <> ''),
  constraint rechnungsadressen_hausnummer_nicht_leer check (btrim(hausnummer) <> ''),
  constraint rechnungsadressen_plz_format            check (plz ~ '^[0-9]{5}$'),
  constraint rechnungsadressen_ort_nicht_leer        check (btrim(ort) <> ''),
  constraint rechnungsadressen_land_nur_de           check (land = 'DE')
);

-- Bestellungen. Die ids beginnen bei 1001, die Bestellnummer setzt ein Trigger.
create table if not exists public.bestellungen (
  id                   bigint generated always as identity (start with 1001) primary key,
  bestellnummer        text        not null,
  kunde_id             uuid        not null,
  status               text        not null default 'neu',
  versandkosten_cent   integer     not null,
  bestellt_am          timestamptz not null default now(),
  status_geaendert_am  timestamptz not null default now(),
  constraint bestellungen_bestellnummer_eindeutig unique (bestellnummer),
  constraint bestellungen_bestellnummer_format    check (bestellnummer ~ '^W24-[0-9]{6,}$'),
  constraint bestellungen_kunde_fk
    foreign key (kunde_id) references public.kundenprofile (id) on delete cascade,
  constraint bestellungen_status_gueltig    check (status in ('neu', 'versendet', 'storniert')),
  constraint bestellungen_versand_gueltig   check (versandkosten_cent in (0, 490))
);

-- Genau eine Lieferadresse je Bestellung.
create table if not exists public.lieferadressen (
  bestellung_id  bigint  primary key,
  empfaenger     text    not null,
  strasse        text    not null,
  hausnummer     text    not null,
  plz            text    not null,
  ort            text    not null,
  land           char(2) not null default 'DE',
  constraint lieferadressen_bestellung_fk
    foreign key (bestellung_id) references public.bestellungen (id) on delete cascade,
  constraint lieferadressen_empfaenger_nicht_leer check (btrim(empfaenger) <> ''),
  constraint lieferadressen_strasse_nicht_leer    check (btrim(strasse) <> ''),
  constraint lieferadressen_hausnummer_nicht_leer check (btrim(hausnummer) <> ''),
  constraint lieferadressen_plz_format            check (plz ~ '^[0-9]{5}$'),
  constraint lieferadressen_ort_nicht_leer        check (btrim(ort) <> ''),
  constraint lieferadressen_land_nur_de           check (land = 'DE')
);

-- Positionen. Name, Preis und MwSt. sind bewusste Kopien vom Bestellzeitpunkt.
create table if not exists public.bestellpositionen (
  bestellung_id     bigint   not null,
  produkt_id        bigint   not null,
  produktname       text     not null,
  einzelpreis_cent  integer  not null,
  mwst_prozent      smallint not null default 19,
  menge             smallint not null,
  constraint bestellpositionen_pk primary key (bestellung_id, produkt_id),
  constraint bestellpositionen_bestellung_fk
    foreign key (bestellung_id) references public.bestellungen (id) on delete cascade,
  constraint bestellpositionen_produkt_fk
    foreign key (produkt_id) references public.produkte (id) on delete restrict,
  constraint bestellpositionen_produktname_nicht_leer check (btrim(produktname) <> ''),
  constraint bestellpositionen_preis_positiv check (einzelpreis_cent > 0),
  constraint bestellpositionen_mwst_19       check (mwst_prozent = 19),
  constraint bestellpositionen_menge_1_bis_10 check (menge between 1 and 10)
);

-- Indexe für Fremdschlüssel, die nicht schon durch einen Schlüssel abgedeckt sind.
create index if not exists bestellungen_kunde_id_idx      on public.bestellungen (kunde_id);
create index if not exists bestellpositionen_produkt_id_idx on public.bestellpositionen (produkt_id);

-- Prüfregeln für Namen: nicht leer, nicht nur Leerraum (\s = Leerzeichen,
-- Tabulator, Zeilenumbruch …), höchstens 100 Zeichen.
-- Sie werden bei jedem Lauf neu gesetzt. Das löscht keine Daten. Verletzt
-- eine vorhandene Zeile die Regel, bricht das Skript ab und ändert nichts.
alter table public.kundenprofile drop constraint if exists kundenprofile_vorname_gueltig;
alter table public.kundenprofile add constraint kundenprofile_vorname_gueltig
  check (vorname !~ '^\s*$' and char_length(vorname) <= 100);
alter table public.kundenprofile drop constraint if exists kundenprofile_nachname_gueltig;
alter table public.kundenprofile add constraint kundenprofile_nachname_gueltig
  check (nachname !~ '^\s*$' and char_length(nachname) <= 100);

-- ---------------------------------------------------------------------
-- 2. Schema "privat" und Funktionen
--    "privat" ist nicht über die API erreichbar. Nur angemeldete Nutzer
--    dürfen es benutzen, und auch nur für die Admin-Prüfung.
-- ---------------------------------------------------------------------

create schema if not exists privat;
revoke all on schema privat from public, anon, authenticated;
grant usage on schema privat to authenticated;

-- Ist der angemeldete Nutzer Admin?
-- "security definer": Die Funktion läuft mit den Rechten ihres Eigentümers
-- (postgres). Für ihn gilt RLS nicht. Darum ruft die Regel auf "admins"
-- sich nicht endlos selbst auf (keine Rekursion).
-- Rechte kommen nur aus der Tabelle admins, nie aus user_metadata.
create or replace function privat.ist_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.admins a where a.user_id = (select auth.uid())
  );
$$;

-- Kundenprofil bei der Registrierung anlegen.
-- Angenommen werden nur echte Texte (keine Zahlen, Objekte oder null).
-- Leerraum am Anfang und Ende wird entfernt. Danach müssen beide Namen
-- nicht leer und höchstens 100 Zeichen lang sein.
-- Sonst entsteht das Konto ohne Profil und ohne Fehler (z. B. Admin aus dem Dashboard).
create or replace function privat.neues_kundenprofil()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_vorname  text;
  v_nachname text;
begin
  if jsonb_typeof(new.raw_user_meta_data -> 'vorname') = 'string'
     and jsonb_typeof(new.raw_user_meta_data -> 'nachname') = 'string' then
    v_vorname  := regexp_replace(new.raw_user_meta_data ->> 'vorname',  '^\s+|\s+$', '', 'g');
    v_nachname := regexp_replace(new.raw_user_meta_data ->> 'nachname', '^\s+|\s+$', '', 'g');

    if v_vorname <> '' and v_nachname <> ''
       and char_length(v_vorname) <= 100 and char_length(v_nachname) <= 100 then
      insert into public.kundenprofile (id, vorname, nachname)
      values (new.id, v_vorname, v_nachname)
      on conflict (id) do nothing;
    end if;
  end if;
  return new;
end;
$$;

-- geaendert_am bei jeder Änderung neu setzen.
create or replace function privat.setze_geaendert_am()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.geaendert_am := now();
  return new;
end;
$$;

-- Bestellnummer aus der id bilden: W24-001001.
create or replace function privat.setze_bestellnummer()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.bestellnummer := 'W24-' || lpad(new.id::text, greatest(6, length(new.id::text)), '0');
  return new;
end;
$$;

-- Statuswechsel prüfen: nur neu -> versendet oder neu -> storniert.
-- Bei Storno kommt der Lagerbestand jeder Position zurück.
create or replace function privat.pruefe_statuswechsel()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status is distinct from old.status then
    if not (old.status = 'neu' and new.status in ('versendet', 'storniert')) then
      raise exception 'Statuswechsel von "%" nach "%" ist nicht erlaubt.', old.status, new.status
        using errcode = 'check_violation';
    end if;

    new.status_geaendert_am := now();

    if new.status = 'storniert' then
      update public.produkte p
         set lagerbestand = p.lagerbestand + bp.menge
        from public.bestellpositionen bp
       where bp.bestellung_id = new.id
         and bp.produkt_id = p.id;
    end if;
  end if;
  return new;
end;
$$;

-- Ausführrechte: Funktionen darf in PostgreSQL standardmäßig jeder ausführen.
-- Deshalb erst allen entziehen, dann nur ist_admin() für authenticated freigeben.
-- Trigger brauchen kein Ausführrecht.
revoke all on function privat.ist_admin()            from public, anon, authenticated;
revoke all on function privat.neues_kundenprofil()   from public, anon, authenticated;
revoke all on function privat.setze_geaendert_am()   from public, anon, authenticated;
revoke all on function privat.setze_bestellnummer()  from public, anon, authenticated;
revoke all on function privat.pruefe_statuswechsel() from public, anon, authenticated;
grant execute on function privat.ist_admin() to authenticated;

-- ---------------------------------------------------------------------
-- 3. Trigger
-- ---------------------------------------------------------------------

create or replace trigger kundenprofil_bei_registrierung
  after insert on auth.users
  for each row execute function privat.neues_kundenprofil();

create or replace trigger produkte_geaendert_am
  before update on public.produkte
  for each row execute function privat.setze_geaendert_am();

create or replace trigger kundenprofile_geaendert_am
  before update on public.kundenprofile
  for each row execute function privat.setze_geaendert_am();

create or replace trigger bestellungen_bestellnummer
  before insert on public.bestellungen
  for each row execute function privat.setze_bestellnummer();

create or replace trigger bestellungen_statuswechsel
  before update on public.bestellungen
  for each row execute function privat.pruefe_statuswechsel();

-- ---------------------------------------------------------------------
-- 4. Rechte (GRANT)
--    Erst alles entziehen, dann gezielt vergeben, wo möglich nur für
--    einzelne Spalten. Welche Zeilen erlaubt sind, regelt danach RLS.
--    Rechte von postgres und service_role werden nicht verändert.
--    service_role erhält bewusst keine Rechte (der Secret Key wird nicht genutzt).
-- ---------------------------------------------------------------------

-- Schema public: Ohne "usage" wäre keine Tabelle erreichbar.
grant usage on schema public to anon, authenticated;

revoke all on table
  public.produkte, public.produkt_infos, public.produkt_daten,
  public.kundenprofile, public.admins, public.rechnungsadressen,
  public.bestellungen, public.lieferadressen, public.bestellpositionen
from public, anon, authenticated;

-- Produktdaten: lesen für alle (RLS: nur aktive), schreiben nur Admin (RLS).
grant select on public.produkte, public.produkt_infos, public.produkt_daten
  to anon, authenticated;

-- slug ist die feste Produktkennung: anlegen ja, ändern nein (auch nicht als Admin).
grant insert (slug, name, kurzbeschreibung, beschreibung, lieferumfang_anmerkung,
              preis_cent, lagerbestand, ist_aktiv),
      update (name, kurzbeschreibung, beschreibung, lieferumfang_anmerkung,
              preis_cent, lagerbestand, ist_aktiv)
  on public.produkte to authenticated;

grant insert (produkt_id, art, position, inhalt),
      update (art, position, inhalt),
      delete
  on public.produkt_infos to authenticated;

grant insert (produkt_id, position, bezeichnung, wert),
      update (position, bezeichnung, wert),
      delete
  on public.produkt_daten to authenticated;

-- Kundendaten: nur für angemeldete Nutzer.
grant select,
      insert (id, vorname, nachname),
      update (vorname, nachname)
  on public.kundenprofile to authenticated;

grant select on public.admins to authenticated;

grant select,
      insert (kunde_id, empfaenger, strasse, hausnummer, plz, ort, land),
      update (empfaenger, strasse, hausnummer, plz, ort, land)
  on public.rechnungsadressen to authenticated;

-- Bestellungen: lesen; ändern nur die Spalte status (RLS: nur Admin).
-- Anlegen später nur über die Bestellfunktion.
grant select, update (status) on public.bestellungen to authenticated;
grant select on public.lieferadressen, public.bestellpositionen to authenticated;

-- ---------------------------------------------------------------------
-- 5. Row Level Security (Zugriffsregeln je Zeile)
--    Regeln sind nach Rollen getrennt. Die Regeln für anon rufen keine
--    Funktion auf. Je Rolle und Aktion gibt es genau eine Regel.
--    (select auth.uid()) statt auth.uid(): wird nur einmal je Abfrage
--    berechnet und ist darum schneller.
-- ---------------------------------------------------------------------

alter table public.produkte          enable row level security;
alter table public.produkt_infos     enable row level security;
alter table public.produkt_daten     enable row level security;
alter table public.kundenprofile     enable row level security;
alter table public.admins            enable row level security;
alter table public.rechnungsadressen enable row level security;
alter table public.bestellungen      enable row level security;
alter table public.lieferadressen    enable row level security;
alter table public.bestellpositionen enable row level security;

-- produkte ------------------------------------------------------------
drop policy if exists produkte_lesen_besucher on public.produkte;
create policy produkte_lesen_besucher on public.produkte
  for select to anon
  using (ist_aktiv);

drop policy if exists produkte_lesen_angemeldet on public.produkte;
create policy produkte_lesen_angemeldet on public.produkte
  for select to authenticated
  using (ist_aktiv or (select privat.ist_admin()));

drop policy if exists produkte_anlegen_admin on public.produkte;
create policy produkte_anlegen_admin on public.produkte
  for insert to authenticated
  with check ((select privat.ist_admin()));

drop policy if exists produkte_aendern_admin on public.produkte;
create policy produkte_aendern_admin on public.produkte
  for update to authenticated
  using ((select privat.ist_admin()))
  with check ((select privat.ist_admin()));

-- produkt_infos -------------------------------------------------------
drop policy if exists produkt_infos_lesen_besucher on public.produkt_infos;
create policy produkt_infos_lesen_besucher on public.produkt_infos
  for select to anon
  using (exists (
    select 1 from public.produkte p where p.id = produkt_id and p.ist_aktiv
  ));

drop policy if exists produkt_infos_lesen_angemeldet on public.produkt_infos;
create policy produkt_infos_lesen_angemeldet on public.produkt_infos
  for select to authenticated
  using (
    exists (select 1 from public.produkte p where p.id = produkt_id and p.ist_aktiv)
    or (select privat.ist_admin())
  );

drop policy if exists produkt_infos_anlegen_admin on public.produkt_infos;
create policy produkt_infos_anlegen_admin on public.produkt_infos
  for insert to authenticated
  with check ((select privat.ist_admin()));

drop policy if exists produkt_infos_aendern_admin on public.produkt_infos;
create policy produkt_infos_aendern_admin on public.produkt_infos
  for update to authenticated
  using ((select privat.ist_admin()))
  with check ((select privat.ist_admin()));

drop policy if exists produkt_infos_loeschen_admin on public.produkt_infos;
create policy produkt_infos_loeschen_admin on public.produkt_infos
  for delete to authenticated
  using ((select privat.ist_admin()));

-- produkt_daten -------------------------------------------------------
drop policy if exists produkt_daten_lesen_besucher on public.produkt_daten;
create policy produkt_daten_lesen_besucher on public.produkt_daten
  for select to anon
  using (exists (
    select 1 from public.produkte p where p.id = produkt_id and p.ist_aktiv
  ));

drop policy if exists produkt_daten_lesen_angemeldet on public.produkt_daten;
create policy produkt_daten_lesen_angemeldet on public.produkt_daten
  for select to authenticated
  using (
    exists (select 1 from public.produkte p where p.id = produkt_id and p.ist_aktiv)
    or (select privat.ist_admin())
  );

drop policy if exists produkt_daten_anlegen_admin on public.produkt_daten;
create policy produkt_daten_anlegen_admin on public.produkt_daten
  for insert to authenticated
  with check ((select privat.ist_admin()));

drop policy if exists produkt_daten_aendern_admin on public.produkt_daten;
create policy produkt_daten_aendern_admin on public.produkt_daten
  for update to authenticated
  using ((select privat.ist_admin()))
  with check ((select privat.ist_admin()));

drop policy if exists produkt_daten_loeschen_admin on public.produkt_daten;
create policy produkt_daten_loeschen_admin on public.produkt_daten
  for delete to authenticated
  using ((select privat.ist_admin()));

-- kundenprofile -------------------------------------------------------
drop policy if exists kundenprofile_lesen on public.kundenprofile;
create policy kundenprofile_lesen on public.kundenprofile
  for select to authenticated
  using (id = (select auth.uid()) or (select privat.ist_admin()));

-- Anlegen nur für das eigene Konto (z. B. Profil vervollständigen).
drop policy if exists kundenprofile_anlegen_eigenes on public.kundenprofile;
create policy kundenprofile_anlegen_eigenes on public.kundenprofile
  for insert to authenticated
  with check (id = (select auth.uid()));

drop policy if exists kundenprofile_aendern on public.kundenprofile;
create policy kundenprofile_aendern on public.kundenprofile
  for update to authenticated
  using (id = (select auth.uid()) or (select privat.ist_admin()))
  with check (id = (select auth.uid()) or (select privat.ist_admin()));

-- admins --------------------------------------------------------------
-- Nur lesen, nur für Admins. Kein Anlegen/Löschen über die API.
drop policy if exists admins_lesen_admin on public.admins;
create policy admins_lesen_admin on public.admins
  for select to authenticated
  using ((select privat.ist_admin()));

-- rechnungsadressen ---------------------------------------------------
drop policy if exists rechnungsadressen_lesen on public.rechnungsadressen;
create policy rechnungsadressen_lesen on public.rechnungsadressen
  for select to authenticated
  using (kunde_id = (select auth.uid()) or (select privat.ist_admin()));

drop policy if exists rechnungsadressen_anlegen on public.rechnungsadressen;
create policy rechnungsadressen_anlegen on public.rechnungsadressen
  for insert to authenticated
  with check (kunde_id = (select auth.uid()) or (select privat.ist_admin()));

drop policy if exists rechnungsadressen_aendern on public.rechnungsadressen;
create policy rechnungsadressen_aendern on public.rechnungsadressen
  for update to authenticated
  using (kunde_id = (select auth.uid()) or (select privat.ist_admin()))
  with check (kunde_id = (select auth.uid()) or (select privat.ist_admin()));

-- bestellungen --------------------------------------------------------
drop policy if exists bestellungen_lesen on public.bestellungen;
create policy bestellungen_lesen on public.bestellungen
  for select to authenticated
  using (kunde_id = (select auth.uid()) or (select privat.ist_admin()));

drop policy if exists bestellungen_status_aendern_admin on public.bestellungen;
create policy bestellungen_status_aendern_admin on public.bestellungen
  for update to authenticated
  using ((select privat.ist_admin()))
  with check ((select privat.ist_admin()));

-- lieferadressen ------------------------------------------------------
drop policy if exists lieferadressen_lesen on public.lieferadressen;
create policy lieferadressen_lesen on public.lieferadressen
  for select to authenticated
  using (
    exists (select 1 from public.bestellungen b
             where b.id = bestellung_id and b.kunde_id = (select auth.uid()))
    or (select privat.ist_admin())
  );

-- bestellpositionen ---------------------------------------------------
drop policy if exists bestellpositionen_lesen on public.bestellpositionen;
create policy bestellpositionen_lesen on public.bestellpositionen
  for select to authenticated
  using (
    exists (select 1 from public.bestellungen b
             where b.id = bestellung_id and b.kunde_id = (select auth.uid()))
    or (select privat.ist_admin())
  );

commit;
