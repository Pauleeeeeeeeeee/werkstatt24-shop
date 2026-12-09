// WERKSTATT24 – Supabase Edge Function "chat"
// Nimmt eine Kundenfrage samt kurzem Verlauf an und lässt Claude Haiku 5.5 antworten.
//
// Regeln (siehe CLAUDE.md, "KI-Chat-Assistent"):
// - Nur Anfragen von der eigenen Website (Origin) mit einem Publishable Key des Projekts (apikey).
// - Höchstens 500 Zeichen pro Kundenfrage, ausgewertet werden die letzten 10 Nachrichten.
// - Der API-Schlüssel kommt nur aus dem Supabase-Secret ANTHROPIC_API_KEY, nie aus einer Datei.
// - Nichts wird gespeichert. Fragen und Antworten werden nicht protokolliert.
// - "Verify JWT" ist für diese Funktion ausgeschaltet, die Prüfung übernimmt der Code unten.

import Anthropic from "npm:@anthropic-ai/sdk@1.18.0";
import { SYSTEMANWEISUNG } from "./systemanweisung.ts";

const MODELL = "claude-haiku-5-5";
const ERLAUBTE_URSPRUENGE = new Set([
  "http://127.0.0.1:8765", // lokale Lernversion
  "https://pauleeeeeeeeeee.github.io", // GitHub Pages
]);
const MAX_NACHRICHTEN = 10;
const MAX_ZEICHEN_FRAGE = 500;
const MAX_ZEICHEN_ANTWORT = 1000;
const MAX_BYTES_ANFRAGE = 16_000;

type Nachricht = { role: "user" | "assistant"; content: string };

// Alle Publishable Keys des Projekts (stellt Supabase als Umgebungsvariablen bereit).
function publishableKeys(): Set<string> {
  const keys = new Set<string>();
  const json = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
  if (json) {
    try {
      const werte = Object.values(JSON.parse(json) as Record<string, unknown>);
      for (const w of werte) if (typeof w === "string" && w) keys.add(w);
    } catch {
      // ungültiges JSON: kein Schlüssel gilt
    }
  }
  const einzeln = Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
  if (einzeln) keys.add(einzeln);
  return keys;
}

function corsKoepfe(ursprung: string): Record<string, string> {
  return {
    "Access-Control-Allow-Origin": ursprung,
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Access-Control-Allow-Headers": "apikey, content-type",
    "Access-Control-Max-Age": "600",
    "Vary": "Origin",
  };
}

function antwort(status: number, inhalt: Record<string, string>, ursprung?: string): Response {
  const koepfe: Record<string, string> = {
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-store",
    "Vary": "Origin",
  };
  if (ursprung) Object.assign(koepfe, corsKoepfe(ursprung));
  return new Response(JSON.stringify(inhalt), { status, headers: koepfe });
}

// Prüft den Verlauf aus dem Browser und gibt ihn im Format der Claude API zurück.
// Bei einem Fehler kommt ein Text für die Fehlermeldung zurück.
function pruefeNachrichten(roh: unknown): Nachricht[] | string {
  if (typeof roh !== "object" || roh === null) return "Die Anfrage ist ungültig.";
  const liste = (roh as { nachrichten?: unknown }).nachrichten;
  if (!Array.isArray(liste) || liste.length === 0) return "Es wurde keine Frage gesendet.";

  const letzte = liste.slice(-MAX_NACHRICHTEN);
  const ergebnis: Nachricht[] = [];
  for (const n of letzte) {
    if (typeof n !== "object" || n === null) return "Die Anfrage ist ungültig.";
    const { rolle, text } = n as { rolle?: unknown; text?: unknown };
    if ((rolle !== "user" && rolle !== "assistant") || typeof text !== "string") {
      return "Die Anfrage ist ungültig.";
    }
    const sauber = text.trim();
    if (sauber === "") return "Bitte schreib eine Frage.";
    const grenze = rolle === "user" ? MAX_ZEICHEN_FRAGE : MAX_ZEICHEN_ANTWORT;
    if (sauber.length > grenze) {
      return rolle === "user"
        ? `Deine Frage ist zu lang. Erlaubt sind höchstens ${MAX_ZEICHEN_FRAGE} Zeichen.`
        : "Der Verlauf ist ungültig.";
    }
    ergebnis.push({ role: rolle, content: sauber });
  }

  // Der Verlauf muss mit einer Kundenfrage beginnen (die letzten 10 können mitten im Gespräch anfangen).
  while (ergebnis.length > 0 && ergebnis[0].role === "assistant") ergebnis.shift();
  if (ergebnis.length === 0) return "Es wurde keine Frage gesendet.";
  for (let i = 1; i < ergebnis.length; i++) {
    if (ergebnis[i].role === ergebnis[i - 1].role) return "Der Verlauf ist ungültig.";
  }
  if (ergebnis[ergebnis.length - 1].role !== "user") return "Es wurde keine Frage gesendet.";
  return ergebnis;
}

Deno.serve(async (req: Request): Promise<Response> => {
  // 1. Nur Anfragen von der eigenen Website
  const ursprung = req.headers.get("Origin") ?? "";
  if (!ERLAUBTE_URSPRUENGE.has(ursprung)) {
    return antwort(403, { fehler: "Diese Anfrage ist nicht erlaubt." });
  }
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsKoepfe(ursprung) });
  }
  if (req.method !== "POST") {
    return antwort(405, { fehler: "Diese Anfrage ist nicht erlaubt." }, ursprung);
  }

  // 2. Publishable Key des Projekts im Header apikey
  const apikey = req.headers.get("apikey") ?? "";
  if (!apikey || !publishableKeys().has(apikey)) {
    return antwort(401, { fehler: "Diese Anfrage ist nicht erlaubt." }, ursprung);
  }

  // 3. Anfrage lesen und prüfen
  if (!(req.headers.get("Content-Type") ?? "").startsWith("application/json")) {
    return antwort(415, { fehler: "Die Anfrage ist ungültig." }, ursprung);
  }
  const laenge = Number(req.headers.get("Content-Length") ?? "0");
  if (laenge > MAX_BYTES_ANFRAGE) {
    return antwort(413, { fehler: "Die Anfrage ist zu groß." }, ursprung);
  }
  let roh: unknown;
  try {
    const text = await req.text();
    if (new TextEncoder().encode(text).length > MAX_BYTES_ANFRAGE) {
      return antwort(413, { fehler: "Die Anfrage ist zu groß." }, ursprung);
    }
    roh = JSON.parse(text);
  } catch {
    return antwort(400, { fehler: "Die Anfrage ist ungültig." }, ursprung);
  }
  const nachrichten = pruefeNachrichten(roh);
  if (typeof nachrichten === "string") {
    return antwort(400, { fehler: nachrichten }, ursprung);
  }

  // 4. Claude fragen
  const apiSchluessel = Deno.env.get("ANTHROPIC_API_KEY");
  if (!apiSchluessel) {
    console.error("chat: Secret ANTHROPIC_API_KEY fehlt");
    return antwort(503, { fehler: "Der Chat ist zurzeit nicht verfügbar." }, ursprung);
  }
  const client = new Anthropic({ apiKey: apiSchluessel, timeout: 15_000, maxRetries: 1 });

  try {
    const ergebnis = await client.messages.create({
      model: MODELL,
      max_tokens: 1024,
      output_config: { effort: "low" },
      system: SYSTEMANWEISUNG,
      messages: nachrichten,
    });

    if (ergebnis.stop_reason === "refusal") {
      return antwort(200, {
        antwort: "Dazu kann ich leider nichts sagen. Frag mich gern etwas zu unseren Produkten, zum Versand oder zur Rückgabe.",
      }, ursprung);
    }
    const text = ergebnis.content
      .filter((b): b is Anthropic.TextBlock => b.type === "text")
      .map((b) => b.text)
      .join("")
      .trim();
    if (!text) {
      return antwort(502, { fehler: "Es kam keine Antwort. Bitte versuch es noch einmal." }, ursprung);
    }
    return antwort(200, { antwort: text }, ursprung);
  } catch (fehler) {
    // Nur Fehlerart und Status protokollieren, nie Inhalte
    if (fehler instanceof Anthropic.RateLimitError) {
      console.error("chat: RateLimitError", fehler.status);
      return antwort(429, { fehler: "Gerade gibt es viele Anfragen. Bitte versuch es gleich noch einmal." }, ursprung);
    }
    if (fehler instanceof Anthropic.AuthenticationError) {
      console.error("chat: AuthenticationError", fehler.status);
      return antwort(503, { fehler: "Der Chat ist zurzeit nicht verfügbar." }, ursprung);
    }
    if (fehler instanceof Anthropic.APIConnectionError) {
      console.error("chat: APIConnectionError");
      return antwort(504, { fehler: "Die Antwort hat zu lange gedauert. Bitte versuch es noch einmal." }, ursprung);
    }
    if (fehler instanceof Anthropic.APIError) {
      console.error("chat: APIError", fehler.status);
      return antwort(502, { fehler: "Der Chat ist zurzeit nicht verfügbar." }, ursprung);
    }
    console.error("chat: unbekannter Fehler");
    return antwort(500, { fehler: "Der Chat ist zurzeit nicht verfügbar." }, ursprung);
  }
});
