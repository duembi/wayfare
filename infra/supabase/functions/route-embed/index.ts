// Faz 5, Sprint 5.5 — İçerik bazlı öneri: rota açıklamalarını embed et
// (ADR-0013'ün uyguladığı mimari — ADR-0011'in Voyage kararını Gemini'ye
// taşıyan revizyonu). Bkz. docs/adr/0013-icerik-onerisi-gemini-embedding-
// revizyon.md, infra/supabase/migrations/0022_route_embeddings_gemini.sql.
//
// poi-ingest/ai-route-narrate'in AYNI batch/offline deseni. Girdi
// GEREKMEZ: `description is not null and embedding is null` olan HER
// rotayı işler — SADECE AI rotalarıyla SINIRLI DEĞİL (§7.6'nın "rota
// açıklamalarını embed et" tarifi kaynağa (source) bakmıyor, insan
// yazımı açıklamalar da öneri sinyaline katkı vermeli).

import { createClient } from 'jsr:@supabase/supabase-js@2';

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? '';
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
const GEMINI_API_KEY = Deno.env.get('GEMINI_API_KEY') ?? '';
// ADR-0013: gemini-embedding-001'in MRL desteğiyle 768 boyut talep
// ediliyor — büyük bir semantik arama motoru değil, "benzer rotalar"
// önerisi için 1536/3072 GEREKSİZ.
const GEMINI_EMBED_MODEL = Deno.env.get('GEMINI_EMBED_MODEL') ?? 'gemini-embedding-001';
const EMBED_DIMENSIONS = 768;

interface RouteRow {
  id: string;
  title: string;
  description: string;
}

interface EmbedResult {
  route_id: string;
  status: 'embedded' | 'skipped_no_key' | 'gemini_error' | 'update_error';
  detail?: string;
}

async function embed(texts: string[]): Promise<number[][]> {
  const url =
    `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_EMBED_MODEL}:batchEmbedContents` +
    `?key=${GEMINI_API_KEY}`;

  const response = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      requests: texts.map((text) => ({
        model: `models/${GEMINI_EMBED_MODEL}`,
        content: { parts: [{ text }] },
        outputDimensionality: EMBED_DIMENSIONS,
      })),
    }),
  });

  if (!response.ok) {
    throw new Error(`Gemini API HTTP ${response.status}: ${await response.text()}`);
  }

  const json = await response.json();
  return (json.embeddings as Array<{ values: number[] }>).map((e) => e.values);
}

Deno.serve(async (_req) => {
  // ai-route-narrate'in AYNI "boş/hatalı yapılandırma ana akışı
  // bloklamaz" felsefesi.
  if (!GEMINI_API_KEY) {
    return new Response(
      JSON.stringify({ status: 'skipped', reason: 'GEMINI_API_KEY not configured' }),
      { status: 200, headers: { 'Content-Type': 'application/json' } },
    );
  }

  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

  const { data: routes, error: routesError } = await supabase
    .from('routes')
    .select('id, title, description')
    .not('description', 'is', null)
    .is('embedding', null);

  if (routesError) {
    return new Response(`routes query error: ${routesError.message}`, { status: 500 });
  }

  const results: EmbedResult[] = [];
  const rows = (routes ?? []) as RouteRow[];

  // Gemini'nin batchEmbedContents'i tek çağrıda birden fazla girdi kabul ediyor — tek tek istek
  // atmak yerine toplu gönderiyoruz (poi-ingest'in tek Overpass sorgusuyla
  // toplu çekmesiyle AYNI verimlilik mantığı).
  const BATCH_SIZE = 32;
  for (let i = 0; i < rows.length; i += BATCH_SIZE) {
    const batch = rows.slice(i, i + BATCH_SIZE);
    const texts = batch.map((r) => `${r.title}\n${r.description}`);

    let vectors: number[][];
    try {
      vectors = await embed(texts);
    } catch (err) {
      const detail = err instanceof Error ? err.message : String(err);
      for (const r of batch) results.push({ route_id: r.id, status: 'gemini_error', detail });
      continue;
    }

    for (let j = 0; j < batch.length; j++) {
      const { error: updateError } = await supabase
        .from('routes')
        .update({ embedding: vectors[j] })
        .eq('id', batch[j].id);

      if (updateError) {
        results.push({ route_id: batch[j].id, status: 'update_error', detail: updateError.message });
      } else {
        results.push({ route_id: batch[j].id, status: 'embedded' });
      }
    }
  }

  return new Response(JSON.stringify({ results }), {
    status: 200,
    headers: { 'Content-Type': 'application/json' },
  });
});
