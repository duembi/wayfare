// Faz 5, Sprint 5.5 — İçerik bazlı öneri: rota açıklamalarını embed et.
// Bkz. docs/adr/0011-icerik-onerisi-embedding-secimi.md,
// infra/supabase/migrations/0020_route_embeddings.sql.
//
// poi-ingest/ai-route-narrate'in AYNI batch/offline deseni. Girdi
// GEREKMEZ: `description is not null and embedding is null` olan HER
// rotayı işler — SADECE AI rotalarıyla SINIRLI DEĞİL (§7.6'nın "rota
// açıklamalarını embed et" tarifi kaynağa (source) bakmıyor, insan
// yazımı açıklamalar da öneri sinyaline katkı vermeli).

import { createClient } from 'jsr:@supabase/supabase-js@2';

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? '';
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
const VOYAGE_API_KEY = Deno.env.get('VOYAGE_API_KEY') ?? '';
// ADR-0011: en ucuz/yeterli kalite tier'ı — büyük bir semantik arama
// motoru değil, "benzer rotalar" önerisi için yeterli.
const VOYAGE_MODEL = Deno.env.get('VOYAGE_MODEL') ?? 'voyage-3.5-lite';

interface RouteRow {
  id: string;
  title: string;
  description: string;
}

interface EmbedResult {
  route_id: string;
  status: 'embedded' | 'skipped_no_key' | 'voyage_error' | 'update_error';
  detail?: string;
}

async function embed(texts: string[]): Promise<number[][]> {
  const response = await fetch('https://api.voyageai.com/v1/embeddings', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${VOYAGE_API_KEY}`,
    },
    body: JSON.stringify({ input: texts, model: VOYAGE_MODEL }),
  });

  if (!response.ok) {
    throw new Error(`Voyage API HTTP ${response.status}: ${await response.text()}`);
  }

  const json = await response.json();
  return (json.data as Array<{ embedding: number[] }>).map((d) => d.embedding);
}

Deno.serve(async (_req) => {
  // ai-route-narrate'in AYNI "boş/hatalı yapılandırma ana akışı
  // bloklamaz" felsefesi.
  if (!VOYAGE_API_KEY) {
    return new Response(
      JSON.stringify({ status: 'skipped', reason: 'VOYAGE_API_KEY not configured' }),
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

  // Voyage tek çağrıda birden fazla girdi kabul ediyor — tek tek istek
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
      for (const r of batch) results.push({ route_id: r.id, status: 'voyage_error', detail });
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
