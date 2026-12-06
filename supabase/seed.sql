-- =====================================================================
-- WERKSTATT24 – Startdaten (Seed) für Supabase
-- Fiktiver Demo-Shop. Alle Produktdaten sind erfunden.
--
-- Inhalt: die drei bestehenden Produkte mit Beschreibung, Produktinfos
-- und technischen Daten, wörtlich aus website/produkte/ übernommen.
-- Keine Kundenkonten, keine Bestellungen.
-- Lagerbestand = Anfangsbestand VOR den fiktiven Beispielbestellungen
-- aus datenmodell.md: 25 / 40 / 100.
--
-- Mehrfach ausführbar:
--   * Ein Produkt wird nur angelegt, wenn es seinen slug noch nicht gibt
--     ("on conflict (slug) do nothing").
--   * Produktinfos und technische Daten werden nur für Produkte eingefügt,
--     die in GENAU DIESEM Lauf neu angelegt wurden.
--   => Beim zweiten Lauf passiert nichts. Spätere Änderungen (Preis,
--      Lagerbestand, gelöschte oder geänderte Infos) bleiben erhalten.
--   * Der slug ist die feste Produktkennung. Über die API kann ihn niemand
--     ändern (auch kein Admin), deshalb bleibt die Zuordnung eindeutig.
--   * Andere Konflikte werden NICHT still übergangen: Gibt es z. B. den
--     Produktnamen schon bei einem anderen slug, bricht das Skript mit
--     einer Fehlermeldung ab und fügt nichts ein.
--   * Jeder Lauf verbraucht Produkt-ids, auch wenn nichts eingefügt wird.
--     Lücken in den ids sind akzeptiert (siehe datenmodell.md).
--
-- Voraussetzung: supabase/schema.sql wurde ausgeführt.
-- =====================================================================

begin;

with neue_produkte as (
  insert into public.produkte
    (slug, name, kurzbeschreibung, beschreibung, lieferumfang_anmerkung,
     preis_cent, lagerbestand, ist_aktiv)
  values
    ('akkuschrauber-w24-compact-18v',
     'Akkuschrauber W24 Compact 18V',
     'Handlicher Akkuschrauber zum Bohren und Schrauben.',
     'Der W24 Compact 18V ist ein kompakter Akkuschrauber für alles, was zu Hause anfällt. Du bohrst Löcher und drehst Schrauben ein, ohne ein Kabel hinter dir herzuziehen. Dank der handlichen Bauform liegt er gut in der Hand.',
     null,
     7990, 25, true),

    ('werkzeugkoffer-w24-basic-45-teilig',
     'Werkzeugkoffer W24 Basic, 45-teilig',
     'Grundausstattung an Handwerkzeug im Koffer.',
     'Der W24 Basic bringt die wichtigsten Werkzeuge für Haus und Wohnung zusammen: 45 Teile, übersichtlich im Koffer. So findest du, was du brauchst, und alles hat seinen festen Platz. Er passt für den Einstieg ebenso wie als praktische Ergänzung für alle, die schon Werkzeug besitzen.',
     'Das sind Beispiele für den Inhalt der 45 Teile.',
     4990, 40, true),

    ('schrauben-duebel-set-universal-w24-150-teilig',
     'Schrauben und Dübel-Set Universal W24, 150-teilig',
     'Sortiment aus Schrauben und Dübeln für typische Befestigungen.',
     'Mit diesem Set hast du für typische Befestigungen im Haushalt die passenden Teile zur Hand. 150 Schrauben und Dübel in verschiedenen Größen liegen sortiert in einer Box, damit du nicht für jede Kleinigkeit neu einkaufen musst.',
     null,
     1490, 100, true)
  on conflict (slug) do nothing
  returning id, slug
),

neue_infos as (
  insert into public.produkt_infos (produkt_id, art, position, inhalt)
  select np.id, v.art, v.position, v.inhalt
    from neue_produkte np
    join (values
      -- Akkuschrauber W24 Compact 18V
      ('akkuschrauber-w24-compact-18v', 'lieferumfang', 1, 'Akkuschrauber W24 Compact 18V'),
      ('akkuschrauber-w24-compact-18v', 'lieferumfang', 2, '1 Akku (18 V)'),
      ('akkuschrauber-w24-compact-18v', 'lieferumfang', 3, 'Ladegerät'),
      ('akkuschrauber-w24-compact-18v', 'lieferumfang', 4, 'Kleines Bit-Set'),
      ('akkuschrauber-w24-compact-18v', 'einsatz',      1, 'Ein Regal an der Wand montieren'),
      ('akkuschrauber-w24-compact-18v', 'einsatz',      2, 'Ein Möbelstück nach Anleitung aufbauen'),
      ('akkuschrauber-w24-compact-18v', 'einsatz',      3, 'Kleine Reparaturen im Haushalt erledigen'),
      ('akkuschrauber-w24-compact-18v', 'hinweis',      1, 'Lade den Akku vor dem ersten Einsatz auf.'),
      ('akkuschrauber-w24-compact-18v', 'hinweis',      2, 'Trage beim Bohren eine Schutzbrille.'),
      ('akkuschrauber-w24-compact-18v', 'hinweis',      3, 'Spanne den Bit fest ein, bevor du loslegst.'),
      -- Werkzeugkoffer W24 Basic, 45-teilig
      ('werkzeugkoffer-w24-basic-45-teilig', 'lieferumfang', 1, 'Werkzeugkoffer mit Verschluss'),
      ('werkzeugkoffer-w24-basic-45-teilig', 'lieferumfang', 2, 'Hammer'),
      ('werkzeugkoffer-w24-basic-45-teilig', 'lieferumfang', 3, 'Schraubendreher in mehreren Größen'),
      ('werkzeugkoffer-w24-basic-45-teilig', 'lieferumfang', 4, 'Zange'),
      ('werkzeugkoffer-w24-basic-45-teilig', 'lieferumfang', 5, 'Maßband'),
      ('werkzeugkoffer-w24-basic-45-teilig', 'lieferumfang', 6, 'Bit-Set'),
      ('werkzeugkoffer-w24-basic-45-teilig', 'einsatz',      1, 'Alltägliche Reparaturen in der Wohnung'),
      ('werkzeugkoffer-w24-basic-45-teilig', 'einsatz',      2, 'Möbel nach Anleitung aufbauen'),
      ('werkzeugkoffer-w24-basic-45-teilig', 'einsatz',      3, 'Bilder und Regale aufhängen'),
      ('werkzeugkoffer-w24-basic-45-teilig', 'hinweis',      1, 'Sortiere die Werkzeuge nach dem Gebrauch wieder ein, dann findest du sie beim nächsten Mal schnell.'),
      ('werkzeugkoffer-w24-basic-45-teilig', 'hinweis',      2, 'Miss zuerst mit dem Maßband, bevor du bohrst oder schraubst.'),
      -- Schrauben und Dübel-Set Universal W24, 150-teilig
      ('schrauben-duebel-set-universal-w24-150-teilig', 'lieferumfang', 1, 'Holzschrauben in mehreren Größen'),
      ('schrauben-duebel-set-universal-w24-150-teilig', 'lieferumfang', 2, 'Universaldübel in mehreren Größen'),
      ('schrauben-duebel-set-universal-w24-150-teilig', 'lieferumfang', 3, 'Sortierbox'),
      ('schrauben-duebel-set-universal-w24-150-teilig', 'einsatz',      1, 'Bilder aufhängen'),
      ('schrauben-duebel-set-universal-w24-150-teilig', 'einsatz',      2, 'Ein Regal befestigen'),
      ('schrauben-duebel-set-universal-w24-150-teilig', 'einsatz',      3, 'Leisten anbringen'),
      ('schrauben-duebel-set-universal-w24-150-teilig', 'hinweis',      1, 'Prüfe vor dem Bohren, aus welchem Material deine Wand besteht, zum Beispiel Vollwand oder Hohlwand.'),
      ('schrauben-duebel-set-universal-w24-150-teilig', 'hinweis',      2, 'Wähle Dübel und Bohrer passend zur Wand. Wenn du unsicher bist, frag lieber vorher nach.'),
      ('schrauben-duebel-set-universal-w24-150-teilig', 'hinweis',      3, 'Welche Wandarten genau passen, legen wir später fest. Bis dahin machen wir dazu keine Angabe.')
    ) as v (slug, art, position, inhalt)
      on v.slug = np.slug
  returning id
)

insert into public.produkt_daten (produkt_id, position, bezeichnung, wert)
select np.id, v.position, v.bezeichnung, v.wert
  from neue_produkte np
  join (values
    -- Akkuschrauber W24 Compact 18V
    ('akkuschrauber-w24-compact-18v', 1, 'Marke',        'W24'),
    ('akkuschrauber-w24-compact-18v', 2, 'Bauart',       'Akkuschrauber'),
    ('akkuschrauber-w24-compact-18v', 3, 'Spannung',     '18 V'),
    ('akkuschrauber-w24-compact-18v', 4, 'Drehrichtung', 'Rechts- und Linkslauf'),
    ('akkuschrauber-w24-compact-18v', 5, 'Lieferumfang', 'Akku, Ladegerät, Bit-Set'),
    -- Werkzeugkoffer W24 Basic, 45-teilig
    ('werkzeugkoffer-w24-basic-45-teilig', 1, 'Marke',              'W24'),
    ('werkzeugkoffer-w24-basic-45-teilig', 2, 'Anzahl Teile',       '45'),
    ('werkzeugkoffer-w24-basic-45-teilig', 3, 'Aufbewahrung',       'Koffer mit Verschluss'),
    ('werkzeugkoffer-w24-basic-45-teilig', 4, 'Inhalt (Beispiele)', 'Hammer, Schraubendreher, Zange, Maßband, Bit-Set'),
    -- Schrauben und Dübel-Set Universal W24, 150-teilig
    ('schrauben-duebel-set-universal-w24-150-teilig', 1, 'Marke',        'W24'),
    ('schrauben-duebel-set-universal-w24-150-teilig', 2, 'Anzahl Teile', '150'),
    ('schrauben-duebel-set-universal-w24-150-teilig', 3, 'Inhalt',       'Holzschrauben, Universaldübel'),
    ('schrauben-duebel-set-universal-w24-150-teilig', 4, 'Aufbewahrung', 'Sortierbox')
  ) as v (slug, position, bezeichnung, wert)
    on v.slug = np.slug;

commit;

-- Kontrolle (optional, nach dem Ausführen):
-- select count(*) from public.produkte;       -- erwartet: 3
-- select count(*) from public.produkt_infos;  -- erwartet: 30
-- select count(*) from public.produkt_daten;  -- erwartet: 13
