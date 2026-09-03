// Faz 5, Sprint 5.3 — TSP sıralama + Valhalla geometri + taslak rota. Bkz.
// docs/01_MIMARI_VE_TEKNOLOJI.md §7.6 madde 4-8,
// docs/02_PROJE_BASLATMA_PROMPTU.md > Bölüm 2c > Sprint 5.3,
// infra/supabase/migrations/0018_ai_route_draft.sql.
//
// Batch/offline bir araç — poi-ingest'in AYNI deseni: mobil uygulama BUNU
// HİÇ ÇAĞIRMAZ, geliştirici manuel `supabase functions invoke
// ai-route-draft --data '{...}'` ile tetikler. AYNI şekilde ayrı bir
// paylaşımlı sır GEREKTİRMEZ (Supabase'in varsayılan fonksiyon JWT
// doğrulaması yeterli).
//
// §7.6'nın kendi sınırı burada da geçerli: bu fonksiyon LLM'e HİÇ
// dokunmuyor — koordinat/geometri SADECE Valhalla'dan gelir (Sprint 5.4
// başlık/açıklama üretecek, `title` burada SADECE yer tutucu bir
// placeholder).

import { createClient } from 'jsr:@supabase/supabase-js@2';

const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? '';
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
// Docker Desktop'ın host köprüsü — Valhalla `infra/docker-compose.yml`
// AYRI bir compose stack'i (Supabase CLI'nin kendi ağının DIŞINDA), ama
// portu (8002) host'a açık, bu yüzden Kong'un `http://kong:8000` deseni
// yerine host.docker.internal kullanılıyor (canlı doğrulandı).
const VALHALLA_URL = Deno.env.get('VALHALLA_URL') ?? 'http://host.docker.internal:8002';
// 0018_ai_route_draft.sql'in oluşturduğu, girişi hiç yapılamayacak sistem
// hesabı — AI taslaklarının `routes.creator_id` (NOT NULL) karşılığı.
const AI_CREATOR_ID = '00000000-0000-0000-0000-000000000001';

interface Bbox {
  south: number;
  west: number;
  north: number;
  east: number;
}

interface RequestBody {
  bbox: Bbox;
  eps_m?: number;
  min_points?: number;
  max_per_cluster?: number;
  mode?: 'walk' | 'bike' | 'scooter';
}

interface ClusterPoiRow {
  cluster_id: number;
  poi_id: string;
  category: string;
  name: string | null;
  lat: number;
  lon: number;
}

interface ClusterResult {
  cluster_id: number;
  status: 'created' | 'rejected' | 'valhalla_error' | 'insert_error' | 'too_few_pois';
  route_id?: string;
  poi_count?: number;
  reason?: string;
  detail?: string;
}

// travel_mode ('walk'/'bike'/'scooter', 0003_routes.sql) -> Valhalla costing.
function toCosting(mode: string): string {
  if (mode === 'bike') return 'bicycle';
  if (mode === 'scooter') return 'motor_scooter';
  return 'pedestrian';
}

function haversineM(a: ClusterPoiRow, b: ClusterPoiRow): number {
  const R = 6371000;
  const toRad = (d: number) => (d * Math.PI) / 180;
  const dLat = toRad(b.lat - a.lat);
  const dLon = toRad(b.lon - a.lon);
  const h =
    Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(a.lat)) * Math.cos(toRad(b.lat)) * Math.sin(dLon / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(h));
}

// Küçük n (5-9 nokta) için nearest-neighbor + 2-opt — §7.6'nın kendi
// notu: "küçük n için basit bir nearest-neighbor + 2-opt yeterli, tam
// TSP çözücü GEREKMEZ".
export function tspOrder(pois: ClusterPoiRow[]): ClusterPoiRow[] {
  if (pois.length <= 2) return pois;

  const remaining = [...pois];
  const route: ClusterPoiRow[] = [remaining.shift()!];
  while (remaining.length > 0) {
    const last = route[route.length - 1];
    let nearestIdx = 0;
    let nearestDist = Infinity;
    for (let i = 0; i < remaining.length; i++) {
      const d = haversineM(last, remaining[i]);
      if (d < nearestDist) {
        nearestDist = d;
        nearestIdx = i;
      }
    }
    route.push(remaining.splice(nearestIdx, 1)[0]);
  }

  return twoOpt(route);
}

function routeLength(route: ClusterPoiRow[]): number {
  let total = 0;
  for (let i = 0; i < route.length - 1; i++) total += haversineM(route[i], route[i + 1]);
  return total;
}

function twoOpt(initial: ClusterPoiRow[]): ClusterPoiRow[] {
  let route = initial;
  let improved = true;
  // Küçük n zaten (5-9), bu döngü pratikte birkaç turda sabitlenir —
  // yine de sonsuz döngüye karşı bir üst sınır.
  let guard = 0;
  while (improved && guard < 50) {
    improved = false;
    guard++;
    for (let i = 1; i < route.length - 2; i++) {
      for (let j = i + 1; j < route.length - 1; j++) {
        const candidate = [
          ...route.slice(0, i),
          ...route.slice(i, j + 1).reverse(),
          ...route.slice(j + 1),
        ];
        if (routeLength(candidate) < routeLength(route)) {
          route = candidate;
          improved = true;
        }
      }
    }
  }
  return route;
}

// Valhalla'nın encoded polyline'ı (precision 6) — standart Google
// polyline algoritmasının 1e-6 hassasiyetli varyantı.
export function decodePolyline(encoded: string): Array<[number, number]> {
  const coordinates: Array<[number, number]> = [];
  let index = 0;
  let lat = 0;
  let lon = 0;

  while (index < encoded.length) {
    let shift = 0;
    let result = 0;
    let byte: number;
    do {
      byte = encoded.charCodeAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    lat += result & 1 ? ~(result >> 1) : result >> 1;

    shift = 0;
    result = 0;
    do {
      byte = encoded.charCodeAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    lon += result & 1 ? ~(result >> 1) : result >> 1;

    coordinates.push([lat / 1e6, lon / 1e6]);
  }

  return coordinates;
}

export function toLineStringZWkt(shape: Array<[number, number]>): string {
  const points = shape.map(([lat, lon]) => `${lon} ${lat} 0`).join(', ');
  return `SRID=4326;LINESTRING Z(${points})`;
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

  const mode = body.mode ?? 'walk';
  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

  const { data: rows, error: clusterError } = await supabase.rpc('select_poi_clusters', {
    p_south: bbox.south,
    p_west: bbox.west,
    p_north: bbox.north,
    p_east: bbox.east,
    p_eps_m: body.eps_m ?? 300,
    p_min_points: body.min_points ?? 3,
    p_max_per_cluster: body.max_per_cluster ?? 9,
  });

  if (clusterError) {
    return new Response(`select_poi_clusters error: ${clusterError.message}`, { status: 500 });
  }

  const clusters = new Map<number, ClusterPoiRow[]>();
  for (const row of (rows ?? []) as ClusterPoiRow[]) {
    const list = clusters.get(row.cluster_id) ?? [];
    list.push(row);
    clusters.set(row.cluster_id, list);
  }

  const results: ClusterResult[] = [];

  for (const [clusterId, clusterPois] of clusters) {
    // route_editor_controller'ın AYNI kuralı (bkz. apps/mobile/lib/features/
    // route_editor/application/route_editor_controller.dart): 2'den az
    // waypoint bir rota OLAMAZ.
    if (clusterPois.length < 2) {
      results.push({ cluster_id: clusterId, status: 'too_few_pois', poi_count: clusterPois.length });
      continue;
    }

    const ordered = tspOrder(clusterPois);

    let valhallaResponse: Response;
    try {
      valhallaResponse = await fetch(`${VALHALLA_URL}/route`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          locations: ordered.map((p) => ({ lat: p.lat, lon: p.lon })),
          costing: toCosting(mode),
        }),
      });
    } catch (err) {
      results.push({
        cluster_id: clusterId,
        status: 'valhalla_error',
        detail: err instanceof Error ? err.message : String(err),
      });
      continue;
    }

    if (!valhallaResponse.ok) {
      results.push({
        cluster_id: clusterId,
        status: 'valhalla_error',
        detail: `HTTP ${valhallaResponse.status}`,
      });
      continue;
    }

    const valhallaJson = await valhallaResponse.json();
    const shape = (valhallaJson.trip.legs as Array<{ shape: string }>).flatMap((leg) =>
      decodePolyline(leg.shape),
    );
    const wkt = toLineStringZWkt(shape);

    const { data: validation, error: validationError } = await supabase
      .rpc('validate_ai_route_geom', { p_wkt: wkt })
      .single();

    if (validationError) {
      results.push({ cluster_id: clusterId, status: 'valhalla_error', detail: validationError.message });
      continue;
    }

    const v = validation as {
      is_valid: boolean;
      reason: string | null;
      retrace_ratio: number | null;
      max_overlap_ratio: number | null;
    };
    if (!v.is_valid) {
      results.push({ cluster_id: clusterId, status: 'rejected', reason: v.reason ?? 'unknown' });
      continue;
    }

    // Sprint 5.4 (LLM anlatı) BURAYA gerçek bir başlık/açıklama yazacak —
    // §7.6'nın "LLM'in işi SADECE metin" sınırı gereği o iş AYRI bir
    // sprint/fonksiyon, burada SADECE `routes.title`'ın NOT NULL + 3-120
    // karakter kısıtını karşılayan bir yer tutucu var.
    const title = `AI taslağı — küme #${clusterId} (${ordered.length} durak)`;

    const { data: inserted, error: insertError } = await supabase
      .from('routes')
      .insert({
        creator_id: AI_CREATOR_ID,
        title,
        mode,
        geom: wkt,
        source: 'ai',
        status: 'draft',
      })
      .select('id')
      .single();

    if (insertError) {
      results.push({ cluster_id: clusterId, status: 'insert_error', detail: insertError.message });
      continue;
    }

    // Sprint 5.4'ün (ai-route-narrate) "hangi POI'lerden, hangi sırayla"
    // sorusuna cevap verebilmesi için — bkz. 0019_route_ai_pois.sql'in
    // doc'u ("Sprint 5.3'te atlanmış bir bağımlılık"). Best-effort: bu
    // ikincil kayıt başarısız olsa bile rotanın kendisi (asıl iş) zaten
    // oluşmuş durumda, geri alınmaz — sadece loglanır.
    const { error: poiLinkError } = await supabase.from('route_ai_pois').insert(
      ordered.map((p, idx) => ({ route_id: inserted.id, poi_id: p.poi_id, visit_order: idx })),
    );
    if (poiLinkError) {
      console.error(`route_ai_pois insert failed for route ${inserted.id}: ${poiLinkError.message}`);
    }

    results.push({
      cluster_id: clusterId,
      status: 'created',
      route_id: inserted.id as string,
      poi_count: ordered.length,
    });
  }

  return new Response(JSON.stringify({ clusters: results }), {
    status: 200,
    headers: { 'Content-Type': 'application/json' },
  });
});
