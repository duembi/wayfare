// Faz 5, Sprint 5.1 — Overpass POI çıkarma hattı (docs/01_MIMARI_VE_TEKNOLOJI.md
// §7.6 madde 1). Bkz. infra/supabase/migrations/0016_poi_ingest.sql,
// docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2c > Sprint 5.1.
//
// Batch/offline bir araç — mobil uygulama BUNU HİÇ ÇAĞIRMAZ, geliştirici
// manuel `supabase functions invoke poi-ingest --data '{...}'` ile
// tetikler (pg_cron'a bağlamak bu sprintin kapsamı DIŞINDA, pilot tek
// seferlik bir doldurma). Auth, push fonksiyonundaki gibi ayrı bir paylaşımlı
// sır GEREKTİRMEZ — burada DB'den gelen bir webhook YOK, sadece
// Supabase'in varsayılan fonksiyon JWT doğrulaması (`verify_jwt`, proje
// anon/service anahtarı) yeterli, tıpkı diğer korunmasız Edge Function
// çağrılarında olduğu gibi.
//
// Pilot bbox (Ankara / Çankaya — Bahçelievler, Beşevler, Emek, bkz. yukarıdaki
// doc notu): south=39.905 west=32.805 north=39.940 east=32.840. Bilerek
// KOD İÇİNE GÖMÜLMEDİ — gelecekteki pilot bölgeler için `bbox` request
// body'sinde geçilir, varsayılan YOK (eksikse 400 döner).

import { createClient } from 'jsr:@supabase/supabase-js@2';

interface Bbox {
  south: number;
  west: number;
  north: number;
  east: number;
}

interface RequestBody {
  bbox: Bbox;
}

type Category = 'museum' | 'historic' | 'cafe' | 'natural';

interface OverpassElement {
  type: 'node' | 'way' | 'relation';
  id: number;
  lat?: number;
  lon?: number;
  center?: { lat: number; lon: number };
  tags?: Record<string, string>;
}

interface OverpassResponse {
  elements: OverpassElement[];
}

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? '';
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
const OVERPASS_URL = Deno.env.get('OVERPASS_URL') ?? 'https://overpass-api.de/api/interpreter';

// §7.6'nın kendi kategori listesi. `historic`/`natural` OSM'de KEY olarak
// var olmaları yeterli (değeri serbest — ör. historic=monument,
// natural=peak) — `tourism`/`amenity` ise TEK bir değere (museum/cafe)
// sabitlendi, dokümanın kendi seçimi.
function buildOverpassQuery(bbox: Bbox): string {
  const b = `${bbox.south},${bbox.west},${bbox.north},${bbox.east}`;
  return `
    [out:json][timeout:60];
    (
      node["tourism"="museum"](${b});
      way["tourism"="museum"](${b});
      relation["tourism"="museum"](${b});
      node["historic"](${b});
      way["historic"](${b});
      relation["historic"](${b});
      node["amenity"="cafe"](${b});
      way["amenity"="cafe"](${b});
      node["natural"](${b});
      way["natural"](${b});
    );
    out center tags;
  `;
}

// Bir eleman birden fazla filtreye uyabilir (ör. hem tourism=museum HEM
// historic=yes) — §7.6'nın sıralamasını (museum > historic > cafe >
// natural) SABİT bir öncelik olarak kullanıyoruz, çakışma nadir ve
// keyfi bir seçim gerektiriyor zaten.
export function categoryOf(tags: Record<string, string> | undefined): Category | null {
  if (!tags) return null;
  if (tags.tourism === 'museum') return 'museum';
  if (tags.historic !== undefined) return 'historic';
  if (tags.amenity === 'cafe') return 'cafe';
  if (tags.natural !== undefined) return 'natural';
  return null;
}

// `way`/`relation` elemanları `center`, `node` doğrudan `lat`/`lon` taşır
// (Overpass'ın `out center` seçeneği — bkz. buildOverpassQuery).
export function locationOf(element: OverpassElement): { lat: number; lon: number } | null {
  if (element.lat !== undefined && element.lon !== undefined) {
    return { lat: element.lat, lon: element.lon };
  }
  if (element.center) return element.center;
  return null;
}

export function toRow(element: OverpassElement): Record<string, unknown> | null {
  const category = categoryOf(element.tags);
  const location = locationOf(element);
  if (!category || !location) return null;

  return {
    source: 'osm',
    osm_type: element.type,
    osm_id: element.id,
    category,
    name: element.tags?.name ?? null,
    location: `SRID=4326;POINT(${location.lon} ${location.lat})`,
    tags: element.tags ?? {},
  };
}

Deno.serve(async (req) => {
  let body: RequestBody;
  try {
    body = (await req.json()) as RequestBody;
  } catch {
    return new Response('Invalid JSON body', { status: 400 });
  }

  const { bbox } = body;
  if (
    !bbox ||
    typeof bbox.south !== 'number' ||
    typeof bbox.west !== 'number' ||
    typeof bbox.north !== 'number' ||
    typeof bbox.east !== 'number'
  ) {
    return new Response('Missing/invalid bbox {south,west,north,east}', { status: 400 });
  }

  const overpassResponse = await fetch(OVERPASS_URL, {
    method: 'POST',
    // Overpass'ın kendi kullanım kuralları tanımlayıcı bir User-Agent
    // istiyor (bkz. https://wiki.openstreetmap.org/wiki/Overpass_API) —
    // eksik/jenerik bir UA bazı önyüzlerinde 406 ile reddedilebiliyor
    // (canlı test edilirken gözlemlendi: aynı sorgu curl'ün varsayılan
    // UA'sıyla 200 dönüyordu, Deno'nun varsayılan `fetch` UA'sıyla 406).
    headers: {
      'Content-Type': 'text/plain',
      'User-Agent': 'wayfare-poi-ingest/0.1 (+https://github.com/duembi/wayfare)',
    },
    body: buildOverpassQuery(bbox),
  });

  if (!overpassResponse.ok) {
    return new Response(`Overpass error: ${overpassResponse.status}`, { status: 502 });
  }

  const { elements } = (await overpassResponse.json()) as OverpassResponse;
  const rows = elements.map(toRow).filter((row): row is Record<string, unknown> => row !== null);

  if (rows.length === 0) {
    return new Response(JSON.stringify({ fetched: elements.length, upserted: 0 }), {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
  const { error } = await supabase.from('pois').upsert(rows, {
    onConflict: 'source,osm_type,osm_id',
  });

  if (error) {
    return new Response(`Upsert error: ${error.message}`, { status: 500 });
  }

  return new Response(
    JSON.stringify({ fetched: elements.length, upserted: rows.length }),
    { status: 200, headers: { 'Content-Type': 'application/json' } },
  );
});
