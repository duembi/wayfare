// Faz 4, Sprint 4.5 — Push bildirimi gönderim ucu (ADR-0009).
// Bkz. docs/adr/0009-push-bildirim-mimarisi.md, infra/supabase/migrations/0015_notifications.sql.
//
// Tetikleyici: `notifications` tablosuna INSERT olduğunda, `notify_push_webhook()`
// trigger'ı (0015_notifications.sql) `net.http_post` ile buraya YENİ SATIRIN
// KENDİSİNİ (to_jsonb(new)) POST eder — genel `supabase_functions.http_request`
// zarfı (`{record, old_record, type, table, schema}`) DEĞİL, doğrudan satır.
//
// [v1 SINIRLAMASI — bilerek, dokümante edilmiş bir kısıtlama, unutulmuş bir
// TODO değil] FCM mesajı hem `notification` (sistem tepsisi — Android/iOS bunu
// uygulama arka plandayken/kapalıyken OTOMATİK gösterir) HEM `data` (deep-link
// alanları, `FirebaseNotificationAdapter.onNotificationTapped`'in okuduğu)
// taşıyor. `notification.title/body` metni ŞU AN SABİT TÜRKÇE — alıcının
// cihaz dili sunucu tarafında bilinmiyor (`push_tokens`'a bir `locale` sütunu
// EKLEMEDİK, kapsam dışı bırakıldı). Uygulamanın kendi varsayılanı da zaten
// tr (bkz. apps/mobile/lib/main.dart `localeResolutionCallback`). Çok dilli
// push metni docs/backlog.md'ye ayrı bir madde olarak eklenmeli.
//
// [DOĞRULANMIŞ] `supabase functions serve` ile lokal Deno runtime'ında
// gerçekten çalıştırıldı: yanlış/eksik `Authorization` 401 döner; `db
// reset` sonrası Vault'a GEÇİCİ test sırları (`push_edge_function_url` =
// `http://kong:8000/functions/v1/push` — pg_net'in DB konteynerinden Kong'a
// Docker network'ü ÜZERİNDEN ulaştığı gerçek URL, `127.0.0.1` DEĞİL) yazılıp
// gerçek bir `follows` INSERT'i tetiklendi: `notifications` satırı oluştu →
// trigger → `net.http_post` → bu fonksiyon → `push_tokens` boş olduğu için
// "no devices" yolu → `notifications.sent_at` GERÇEKTEN güncellendi. Yani
// webhook ZİNCİRİNİN TAMAMI (DB tetikleyici → pg_net → Edge Function →
// geri yazma) uçtan uca kanıtlı.
//
// [DOĞRULANMAMIŞ UYARI] SADECE `getFcmAccessToken`/`sendFcmMessage` (gerçek
// Google OAuth2/FCM v1 çağrıları) test EDİLEMEDİ — bunun için gerçek bir
// Firebase projesi + servis hesabı gerekir, bu depoda henüz yok (bkz.
// ADR-0009'un "Fazlama" kararı — Android için bile bir Firebase konsolu
// projesi ve `google-services.json` gerekiyor). Kod Google'ın resmi
// server-to-server OAuth2/JWT-bearer akışına birebir uyuyor ama gerçek bir
// servis hesabına karşı DENENMEDİ — ADR-0009 "Doğrulama" madde 4'ün
// ("gerçek cihaz/emülatör") parçası olarak Firebase projesi kurulduğunda
// mutlaka doğrulanmalı.

import { createClient } from 'jsr:@supabase/supabase-js@2';

interface NotificationRow {
  id: string;
  user_id: string;
  type: 'new_follower' | 'new_comment';
  actor_id: string | null;
  route_id: string | null;
  comment_id: string | null;
}

interface ServiceAccount {
  client_email: string;
  private_key: string;
  project_id: string;
}

const PUSH_WEBHOOK_SECRET = Deno.env.get('PUSH_WEBHOOK_SECRET') ?? '';
const SUPABASE_URL = Deno.env.get('SUPABASE_URL') ?? '';
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
// `supabase secrets set FCM_SERVICE_ACCOUNT_JSON="$(cat service-account.json)"`
// — Firebase konsolundan indirilen JSON'ın TAM METNİ. Asla git'e girmez.
const FCM_SERVICE_ACCOUNT_JSON = Deno.env.get('FCM_SERVICE_ACCOUNT_JSON') ?? '';

Deno.serve(async (req) => {
  // notify_push_webhook() `Authorization: Bearer <push_edge_function_secret>`
  // gönderiyor (Vault'tan okunan, migration'a gömülü OLMAYAN sır) — burada
  // AYNI sırrın kopyası `PUSH_WEBHOOK_SECRET` env değişkeniyle karşılaştırılır.
  // İkisi FARKLI mekanizma (Vault vs. Edge Function secrets) ama AYNI değeri
  // taşımalı — ortam kurulumunda ikisi de elle senkron ayarlanır.
  const authHeader = req.headers.get('Authorization') ?? '';
  if (!PUSH_WEBHOOK_SECRET || authHeader !== `Bearer ${PUSH_WEBHOOK_SECRET}`) {
    return new Response('Unauthorized', { status: 401 });
  }

  const row = (await req.json()) as NotificationRow;

  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

  const [{ data: tokens }, { data: actorProfile }] = await Promise.all([
    supabase.from('push_tokens').select('token').eq('user_id', row.user_id),
    row.actor_id
      ? supabase.from('profiles').select('username').eq('id', row.actor_id).single()
      : Promise.resolve({ data: null }),
  ]);

  // Best-effort: hiç token'ı yoksa (bildirim kutusu yine de dolu, sadece
  // push gidecek cihaz yok) ana akışı bloklamadan sessizce çık — bu,
  // 0015_notifications.sql'deki `notify_push_webhook()`'un Vault sırrı
  // yoksa no-op olması ile AYNI "arka plan yan etkisi asla ana yolu
  // kesmez" felsefesi.
  if (!tokens || tokens.length === 0) {
    await markSent(supabase, row.id);
    return new Response('no devices', { status: 200 });
  }

  if (!FCM_SERVICE_ACCOUNT_JSON) {
    // Ortam henüz kurulmamış (ör. taze local dev) — sessizce çık.
    await markSent(supabase, row.id);
    return new Response('FCM not configured', { status: 200 });
  }

  const serviceAccount = JSON.parse(FCM_SERVICE_ACCOUNT_JSON) as ServiceAccount;
  const accessToken = await getFcmAccessToken(serviceAccount);

  const actorUsername = (actorProfile as { username?: string } | null)?.username;
  const { title, body } = buildNotificationText(row.type, actorUsername);

  const staleTokens: string[] = [];
  await Promise.all(
    tokens.map(async ({ token }: { token: string }) => {
      const isStale = await sendFcmMessage({
        serviceAccount,
        accessToken,
        token,
        title,
        body,
        data: {
          notification_id: row.id,
          type: row.type,
          ...(row.actor_id ? { actor_id: row.actor_id } : {}),
          ...(row.route_id ? { route_id: row.route_id } : {}),
          ...(row.comment_id ? { comment_id: row.comment_id } : {}),
        },
      });
      if (isStale) staleTokens.push(token);
    }),
  );

  // Kendi kendini temizleme: FCM'in "bu token artık geçersiz" dediği
  // kayıtları sil — kullanıcı uygulamayı kaldırdıysa/token rotate olduysa
  // `push_tokens` sonsuza kadar ölü satır biriktirmesin.
  if (staleTokens.length > 0) {
    await supabase.from('push_tokens').delete().in('token', staleTokens);
  }

  await markSent(supabase, row.id);
  return new Response('ok', { status: 200 });
});

async function markSent(
  supabase: ReturnType<typeof createClient>,
  notificationId: string,
) {
  await supabase
    .from('notifications')
    .update({ sent_at: new Date().toISOString() })
    .eq('id', notificationId);
}

function buildNotificationText(
  type: NotificationRow['type'],
  actorUsername: string | undefined,
): { title: string; body: string } {
  const who = actorUsername ?? 'Biri';
  if (type === 'new_follower') {
    return { title: 'Yeni takipçi', body: `${who} seni takip etmeye başladı` };
  }
  return { title: 'Yeni yorum', body: `${who} rotana yorum yaptı` };
}

/// FCM HTTP v1'e tek bir cihaza mesaj gönderir. Token artık geçersizse
/// (`UNREGISTERED`/`NOT_FOUND`) `true` döner (çağıran taraf `push_tokens`'tan
/// siler) — Google'ın resmi hata kodu sözleşmesi.
async function sendFcmMessage(args: {
  serviceAccount: ServiceAccount;
  accessToken: string;
  token: string;
  title: string;
  body: string;
  data: Record<string, string>;
}): Promise<boolean> {
  const { serviceAccount, accessToken, token, title, body, data } = args;
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${serviceAccount.project_id}/messages:send`,
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        message: { token, notification: { title, body }, data },
      }),
    },
  );

  if (response.ok) return false;

  const errorBody = await response.text();
  console.error(`FCM gönderim hatası (token=${token}): ${errorBody}`);
  return errorBody.includes('UNREGISTERED') || errorBody.includes('NOT_FOUND');
}

// ============================================================
// OAuth2: servis hesabı JWT'sinden FCM erişim tokenı.
// Google'ın "Server-to-server OAuth2" akışının Web Crypto ile elle
// implementasyonu — Deno Edge Runtime'da ekstra bir OAuth kütüphanesi
// gerektirmemek için (Supabase Edge Functions'ın npm: desteğine bağımlı
// kalmadan, sadece platform-native Web Crypto API).
// ============================================================

async function getFcmAccessToken(serviceAccount: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = { alg: 'RS256', typ: 'JWT' };
  const claims = {
    iss: serviceAccount.client_email,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token',
    // Kısa ömürlü — ADR-0009'un "legacy'nin süresiz sunucu anahtarından
    // daha uygun" gerekçesinin AYNISI, uçtan uca burada da geçerli.
    exp: now + 3600,
    iat: now,
  };

  const unsigned = `${base64url(JSON.stringify(header))}.${base64url(JSON.stringify(claims))}`;
  const signature = await signRs256(unsigned, serviceAccount.private_key);
  const jwt = `${unsigned}.${signature}`;

  const response = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion: jwt,
    }),
  });

  if (!response.ok) {
    throw new Error(`OAuth2 token alınamadı: ${await response.text()}`);
  }

  const { access_token: accessToken } = (await response.json()) as {
    access_token: string;
  };
  return accessToken;
}

async function signRs256(input: string, pemPrivateKey: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToDer(pemPrivateKey),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(input),
  );
  return base64url(signature);
}

function pemToDer(pem: string): ArrayBuffer {
  const base64 = pem
    .replace(/-----BEGIN PRIVATE KEY-----/, '')
    .replace(/-----END PRIVATE KEY-----/, '')
    .replace(/\s+/g, '');
  const binary = atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes.buffer;
}

function base64url(input: string | ArrayBuffer): string {
  const bytes =
    typeof input === 'string' ? new TextEncoder().encode(input) : new Uint8Array(input);
  let binary = '';
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}
