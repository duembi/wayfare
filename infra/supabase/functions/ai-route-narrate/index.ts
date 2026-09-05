// Faz 5, Sprint 5.4 — AI taslak rota anlatısı (ADR-0012'nin uyguladığı
// mimari — ADR-0010'un Anthropic kararını Gemini'ye taşıyan revizyonu).
// Bkz. docs/adr/0012-ai-rota-anlatisi-gemini-revizyon.md,
// infra/supabase/migrations/0019_route_ai_pois.sql.
//
// poi-ingest/ai-route-draft'ın AYNI batch/offline deseni — mobil uygulama
// BUNU HİÇ ÇAĞIRMAZ, geliştirici manuel `supabase functions invoke
// ai-route-narrate` ile tetikler. Girdi GEREKMEZ: `status='draft'`,
// `source='ai'`, `description is null` olan HER rotayı işler.
//
// §7.6'nın kendi sınırı (Sprint 5.3'ün de uyduğu): LLM'e SADECE metin
// yazdırılır — bu fonksiyon `routes.geom`'a HİÇ dokunmaz, sadece
// title/description günceller. ADR-0010'un uygulama kuralı 3: bu
// fonksiyon `routes.status`'u DEĞİŞTİRMEZ — moderatör onayı ayrı bir adım.

import { createClient } from 'jsr:@supabase/supabase-js@2';

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? '';
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
const GEMINI_API_KEY = Deno.env.get('GEMINI_API_KEY') ?? '';
// ADR-0012: Flash-Lite ailesi — kısa yapısal metin üretimi için Pro/Flash
// (muhakeme ağırlıklı, daha pahalı modeller) gereksiz.
const GEMINI_MODEL = Deno.env.get('GEMINI_MODEL') ?? 'gemini-flash-lite-latest';

interface DraftRoute {
  id: string;
  mode: string;
}

interface PoiStop {
  visit_order: number;
  pois: { name: string | null; category: string } | null;
}

interface NarrationResult {
  route_id: string;
  status: 'narrated' | 'skipped_no_key' | 'skipped_no_pois' | 'llm_error' | 'parse_error' | 'update_error';
  detail?: string;
}

function buildPrompt(stops: PoiStop[], mode: string): string {
  const modeLabel = mode === 'bike' ? 'bisiklet' : mode === 'scooter' ? 'scooter' : 'yürüyüş';
  const stopLines = stops
    .filter((s) => s.pois)
    .map((s, i) => `${i + 1}. ${s.pois!.name ?? '(isimsiz)'} (${s.pois!.category})`)
    .join('\n');

  return `Aşağıdaki duraklardan oluşan bir ${modeLabel} keşif rotası için SADECE
Türkçe bir başlık ve açıklama üret. Koordinat, mesafe veya yön TAHMİN ETME —
sadece duraklar hakkında, ziyaretçiyi heyecanlandıracak doğal bir anlatı yaz.

Duraklar (ziyaret sırasına göre):
${stopLines}

TAM OLARAK şu JSON formatında yanıt ver, başka HİÇBİR metin ekleme:
{"title": "<3-120 karakter arası, çekici bir başlık>", "description": "<2-4 cümlelik, duraklar arası geçişleri de anan bir açıklama>"}`;
}

async function callGemini(prompt: string): Promise<{ title: string; description: string } | null> {
  const url =
    `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent` +
    `?key=${GEMINI_API_KEY}`;

  const response = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      contents: [{ role: 'user', parts: [{ text: prompt }] }],
      generationConfig: { responseMimeType: 'application/json' },
    }),
  });

  if (!response.ok) {
    throw new Error(`Gemini API HTTP ${response.status}: ${await response.text()}`);
  }

  const json = await response.json();
  const text = json.candidates?.[0]?.content?.parts
    ?.map((part: { text?: string }) => part.text ?? '')
    .join('') ?? '';

  try {
    const parsed = JSON.parse(text) as { title: string; description: string };
    if (typeof parsed.title !== 'string' || typeof parsed.description !== 'string') return null;
    return parsed;
  } catch {
    return null;
  }
}

Deno.serve(async (_req) => {
  // ADR-0010'un (ADR-0012'nin devam ettirdiği) uygulama kuralı 4:
  // boş/hatalı bir LLM yanıtı ana akışı BLOKLAMAZ — anahtar hiç
  // ayarlanmamışsa sessizce çık, taslak `draft` + yer tutucu başlıkla
  // durmaya devam eder. `notify_push_webhook`'un Vault sırrı yoksa no-op
  // olmasıyla AYNI felsefe.
  if (!GEMINI_API_KEY) {
    return new Response(
      JSON.stringify({ status: 'skipped', reason: 'GEMINI_API_KEY not configured' }),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }

  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

  const { data: drafts, error: draftsError } = await supabase
    .from('routes')
    .select('id, mode')
    .eq('source', 'ai')
    .eq('status', 'draft')
    .is('description', null);

  if (draftsError) {
    return new Response(`routes query error: ${draftsError.message}`, { status: 500 });
  }

  const results: NarrationResult[] = [];

  for (const route of (drafts ?? []) as DraftRoute[]) {
    const { data: stops, error: stopsError } = await supabase
      .from('route_ai_pois')
      .select('visit_order, pois(name, category)')
      .eq('route_id', route.id)
      .order('visit_order');

    if (stopsError || !stops || stops.length === 0) {
      results.push({ route_id: route.id, status: 'skipped_no_pois', detail: stopsError?.message });
      continue;
    }

    let narration: { title: string; description: string } | null;
    try {
      narration = await callGemini(buildPrompt(stops as unknown as PoiStop[], route.mode));
    } catch (err) {
      results.push({
        route_id: route.id,
        status: 'llm_error',
        detail: err instanceof Error ? err.message : String(err),
      });
      continue;
    }

    if (!narration) {
      results.push({ route_id: route.id, status: 'parse_error' });
      continue;
    }

    // ADR-0010 uygulama kuralı 3: status'a HİÇ dokunulmuyor.
    const { error: updateError } = await supabase
      .from('routes')
      .update({ title: narration.title, description: narration.description })
      .eq('id', route.id);

    if (updateError) {
      results.push({ route_id: route.id, status: 'update_error', detail: updateError.message });
      continue;
    }

    results.push({ route_id: route.id, status: 'narrated' });
  }

  return new Response(JSON.stringify({ results }), {
    status: 200,
    headers: { 'Content-Type': 'application/json' },
  });
});
