---
status: "Önerildi"
date: 2026-08-28
decision-makers: Emre
consulted: —
informed: —
---

# ADR-0009: Push bildirim mimarisi — FCM HTTP v1 + Supabase Edge Function

- **Durum:** Önerildi (Emre onaylayınca "Kabul edildi" yap)
- **Tarih:** 2026-08-28
- **Kapı tipi:** Çift yönlü (istemci SDK'sı) / **Tek yönlü** (cihaz token tabanı)
- **Karar veren:** Emre

## Özet (Y-Statement)

**Faz 4 Sprint 4.5'in** (yeni takipçi + yeni yorum bildirimi) bağlamında,
**Android'de FCM'in fiilen zorunlu, iOS'ta APNs'in tek yol olması ve ~$10/ay PoC
bütçesi** ile karşı karşıyayken, **FCM HTTP v1 taşımasını + `firebase_messaging`
istemcisini + Supabase Edge Function gönderim yolunu** seçtik; **OneSignal'ı,
`push` paketini ve doğrudan APNs+FCM çift yolunu eledik**; **sıfır ek maliyet, tek
gönderim yolu ve zincire fazladan bir veri işleyen eklememek** için — **Firebase'e
bağımlılığı, +7 geçişli paketi ve iOS'un $99'luk Apple Developer üyeliğine
kilitlenmesini kabul ederek.**

## Bağlam

`01_MIMARI_VE_TEKNOLOJI.md` §Faz 4, bildirimleri tek satırlık bir madde olarak
listeliyor: "Bildirimler (FCM/APNs)". Sağlayıcı seçimi hiç yapılmadı;
`docs/02_PROJE_BASLATMA_PROMPTU.md` > Sprint 4.5 bu yüzden koda geçmeden önce
açıkça bir ADR istiyor. Bu ADR o boşluğu dolduruyor.

Kararı çevreleyen, **doğrulanmış** kısıtlar:

**1. Platform gerçeği — seçim sanıldığı kadar açık değil.**
Android'de push almak, Google Play Services'lı cihazlarda pratikte FCM'den geçmek
zorunda. Tek gerçek açık kaynak alternatif olan UnifiedPush, ayrı bir "distributor"
uygulaması ve **kalıcı bir foreground-service bildirimi** gerektiriyor; iOS desteği
hiç yok ve olması da planlanmıyor. Bu, LineageOS gibi alternatif işletim sistemleri
için makul, mağazadan indiren sıradan kullanıcı için değil. iOS'ta ise APNs dışında
bir yol zaten yok. **Yani "FCM/APNs kullanmama" diye bir seçenek yok** — seçim,
onların ÜSTÜNDE hangi katmanı kullanacağımız.

**2. Bütçe birinci sınıf bir kısıt.**
`00_YONETICI_OZETI.md`'nin bütçe tablosu PoC için **~$10/ay** diyor (kalemlerin
neredeyse tamamı $0 free-tier). Beta'da $60–80/ay. Emre bu projede daha önce
MapTiler'ı (API anahtarı), RevenueCat/iyzico/Paddle'ı (ücretli) **bilerek atladı** —
ücretli bir bağımlılık eklemek bu projenin yerleşik davranışına aykırı.

**3. iOS push bugün fiilen kapalı.**
APNs `.p8` kimlik doğrulama anahtarı **ücretli Apple Developer Program üyeliği**
gerektiriyor; ücretsiz hesap Push Notification capability'sini bile açamıyor.
`CLAUDE.md` §11'in bilinen borç listesi "release imzalama/obfuscate pipeline'ı yok"
diyor ve `project.pbxproj` `CODE_SIGN_STYLE = Automatic` ile duruyor. Yani **iOS
tarafı $99'luk bir satın almaya kilitli**, Android tarafı ise ücretsiz bir Google
hesabıyla bugün açılabilir. Bu, kararın kendisini değil ama **uygulama sırasını**
belirliyor.

**4. Projede Firebase'in hiçbir izi yok.**
`apps/mobile/android/app/` altında `google-services.json` yok, `pubspec.yaml`'da
hiçbir `firebase_*` paketi yok. Firebase eklemek **yeni bir ekosistem** açmak demek,
mevcut bir bağımlılığı genişletmek değil. Bu bilinçli tartılmalı.

**5. Sunucu tarafı gönderim yolu için iki aday zaten mevcut.**
`services/api` (FastAPI, Docker) şu an sadece `/health` sunuyor ve hiçbir yere
deploy edilmiş değil — canlıya almak Fly.io'da ~$15/ay demek (beta bütçesinde var,
PoC bütçesinde yok). Supabase Edge Functions ise `config.toml`'da **zaten etkin**
(`[edge_runtime] enabled = true`), Free tier'a dahil, ve `pg_net 0.20.4` yerel
Postgres'te **mevcut** (kurulu değil ama kurulabilir) — yani Database Webhook →
Edge Function zinciri bu projede fiilen çalışabilir durumda.

**6. Projenin kendi kuralları gönderimi sunucuya zorluyor.**
`CLAUDE.md` kural 6 (`service_role` anahtarı istemcide **asla**, sır koda girmez) ve
kural 7 (istemciden gelen hesaplanmış değere güvenme) birleşince: bildirim
**içeriği de gönderim kararı da sunucuda** üretilmek zorunda. İstemciden push
tetiklemek mimari olarak zaten yasak.

## Karar etkenleri

Önem sırasına göre — ilk üçü eleyici (k.o.) kriter:

1. **Ek aylık maliyet $0 olmalı** (PoC bütçesi ~$10/ay ve dolu).
2. **Bakım sağlığı** — `ADR-0005`'in kendi kriteri: *"6 ay commit yok"* = eleme.
   Bu proje Hive ve Isar'ı tam olarak bu sebeple yasakladı; aynı ölçüt burada da
   uygulanmak zorunda, yoksa ADR-0005 anlamsızlaşır.
3. **Zincire fazladan veri işleyen eklememek.** Bu proje gizliliği mimariye
   gömdü: yayınlanan rota geometrisinin ilk/son 150 m'si buduluyor (kural 8),
   yerel DB SQLCipher ile şifreli, iz noktaları 30 gün sonra siliniyor (KVKK).
   Google/Apple zaten kaçınılmaz; **üçüncü bir işleyen** eklemek bu duruşla çelişir.
4. **Tek gönderim yolu** — iki ayrı sunucu-tarafı protokolü (APNs JWT + FCM v1)
   iki ayrı hata yüzeyi, iki ayrı sır, iki ayrı test demek. Solo geliştirici için
   gerçek bir maliyet.
5. **Mevcut yığınla uyum** — Supabase'in kendi resmi tarifi varsa onu izlemek,
   yeni bir işletim yüzeyi (Fly.io, ayrı servis) açmaktan iyidir.
6. **Ports & Adapters'a sığması** — sağlayıcı `packages/adapters` arkasında
   izole edilebilmeli (CLAUDE.md §5).

## Değerlendirilen seçenekler

| Seçenek | Artı | Eksi | Maliyet |
|---|---|---|---|
| **A. `firebase_messaging` + Supabase Edge Function → FCM HTTP v1** ✅ | Sınırsız ücretsiz; tek gönderim yolu (iOS dahil); aktif bakım (16.6.0, **4 gün önce**, 2.93M indirme); Supabase'in **kendi resmi tarifi**; ek veri işleyen yok | +7 geçişli paket; Firebase projesi + `google-services.json`; iOS'ta Firebase, Apple ile aramıza **köprü** olarak giriyor | **$0/ay** |
| B. `push` paketi (iOS'ta doğrudan APNs, Android'de FCM) | iOS'ta Firebase SDK'sı yok, Apple'a doğrudan gider; daha küçük istemci ayak izi | **19 aydır yayın yok** → ADR-0005'in "6 ay" sağlık kriterini ihlal; Android'de zaten FCM + `google-services.json` gerekiyor (Google bağımlılığı KALKMIYOR); sunucuda **iki ayrı protokol** (APNs JWT + FCM v1); 24.8k indirme | $0/ay + yüksek bakım riski |
| C. OneSignal (`onesignal_flutter`) | Mobil push ücretsiz ve sınırsız; segment/zamanlama/analitik hazır; tek SDK | Zincire **üçüncü bir veri işleyen** ekliyor (KVKK yurt dışı aktarım + fazladan profil verisi) — etken 3 ile doğrudan çelişki; altta zaten FCM/APNs kullanıyor, yani Google/Apple bağımlılığı KALKMIYOR, sadece üstüne biniyor; 2 tetikleyici için pazarlama-otomasyonu yüzeyi fazlalık; satıcı kilidi (kullanıcı profilleri OneSignal'da) | $0/ay (ücretsiz katman) |
| D. Doğrudan APNs + FCM v1 (istemcide SDK yok, elle) | Maksimum kontrol, minimum bağımlılık | Android'de push **almak** için FCM istemci SDK'sı zaten şart — "SDK'sız" seçenek fiilen yok; sadece sunucu tarafını ikiye böler | $0/ay + en yüksek iş yükü |
| E. UnifiedPush / kendi kendine barındırma | Google'a hiç bağımlı değil | iOS desteği **yok** (planlanmıyor); Android'de ayrı distributor uygulaması + **kalıcı bildirim** gerektiriyor; sıradan kullanıcı için uygun değil | Fizibilite dışı |
| F. Push'u tamamen ertele, sadece uygulama-içi bildirim kutusu | Sıfır bağımlılık, sıfır maliyet, bugün yapılabilir | Sprint 4.5'in kabul kriteri açıkça **gerçek bir push** istiyor; sosyal döngünün geri dönüş (retention) ayağı eksik kalır | $0 |

### Seçeneklerin ayrıntılı artı/eksileri

#### A. `firebase_messaging` + Supabase Edge Function (seçilen)

- **İyi**, çünkü FCM 2026'da hâlâ mesaj başına ücretsiz ve sayı sınırsız — bütçe
  etkisi tam olarak sıfır.
- **İyi**, çünkü `dart pub add --dry-run firebase_messaging` bu depoda **gerçekten
  çalıştırıldı** ve temiz çözümlendi: `firebase_core 4.14.0`, `firebase_messaging
  16.6.0` + 5 platform/web arayüz paketi. `riverpod_generator` ve `drift_dev`'i
  öldüren **analyzer <13.0.0 tavanına ÇARPMIYOR** (Firebase codegen istemiyor).
  Bu, bu projede daha önce beş kez sürüm çözümlemesini patlatmış olan tek riskti;
  varsayılmadı, denendi.
- **İyi**, çünkü Supabase'in kendi dokümantasyonu tam olarak bu zinciri tarif
  ediyor (DB webhook → Edge Function → FCM v1, servis hesabı JWT'siyle, sırlar
  `supabase secrets set` ile) — desteklenen yoldan sapmıyoruz.
- **Nötr**, çünkü iOS'ta Firebase, APNs'e bir köprü olarak girer: `.p8` anahtarını
  Firebase konsoluna yüklersin, Firebase Apple'a iletir. Fazladan bir atlama ama
  Google zaten Android tarafında zincirde.
- **Kötü**, çünkü 7 geçişli paket ve yeni bir Firebase projesi/konsolu geliyor;
  `google-services.json` depoya girecek (gizli değil, herkese açık istemci
  yapılandırması — ama servis hesabı JSON'ı **asla**).

#### B. `push` paketi

- **İyi**, çünkü iOS'u Firebase'den tamamen kurtarır.
- **Kötü**, çünkü 3.3.3 sürümü **19 ay** önce yayınlandı. `ADR-0005` bu projede
  Hive ve Isar'ı "orijinal geliştirici terk etti" gerekçesiyle **yasakladı** ve
  yeniden değerlendirme ölçütünü "6 ay commit yok" olarak yazdı. Bu paketi seçmek,
  kendi yazdığımız kuralı ilk fırsatta çiğnemek olurdu.
- **Kötü**, çünkü Android'de yine `google-services.json` + FCM istiyor — vaat
  ettiği "Firebase'siz" fayda sadece iOS'ta geçerli, Google bağımlılığı duruyor.
- **Kötü**, çünkü sunucuda APNs JWT (ES256, `.p8`) **ve** FCM v1 OAuth2 akışını
  ayrı ayrı yazmak gerekir — solo geliştirici için iki katı hata yüzeyi.

#### C. OneSignal

- **İyi**, çünkü mobil push'u ücretsiz ve sınırsız; aktif bakımlı (5.6.8, 7 gün
  önce); segmentleme/zamanlama hazır gelir.
- **Kötü**, çünkü zincire üçüncü bir veri işleyen sokar. Bu ürün, kullanıcının
  **nerede yürüdüğünü** bilen bir uygulama; `01_MIMARI_VE_TEKNOLOJI.md` konum
  verisinin "GDPR'da özel nitelikli veri" sınıfına girebileceğini açıkça yazıyor
  ve proje bu yüzden geometri buduyor. Bir pazarlama platformuna kullanıcı
  profili + cihaz tokenı + etkileşim verisi aktarmak bu duruşla tutarsız.
- **Kötü**, çünkü altta yine FCM/APNs var — Google/Apple bağımlılığını kaldırmıyor,
  üstüne bir katman daha koyuyor.
- **Nötr**, çünkü sağladığı zengin özelliklerin (yolculuk/journey, A/B, segment)
  hiçbirine Sprint 4.5'in **iki tetikleyicisi** için ihtiyaç yok. İhtiyaç doğarsa
  yeniden değerlendirilebilir (bkz. tetikleyiciler).

#### F. Push'u erteleyip sadece uygulama-içi bildirim kutusu

- **İyi**, çünkü `notifications` tablosu + tetikleyiciler zaten bu ADR'ın
  gerektirdiği işin yarısı; push olmadan da tek başına değerli.
- **Kötü**, çünkü Sprint 4.5'in kabul kriteri "gerçek bir cihaza gerçek bir push
  gelir, mock değil" diyor — bu projenin her sprintte uyguladığı "gerçekten
  doğrula" disiplininin bildirimlerdeki karşılığı.
- **Not:** Bu seçenek tamamen elenmedi — **A'nın içine gömüldü**. Aşağıdaki
  mimaride `notifications` tablosu zaten kalıcı bir kayıt; push sadece onun
  üzerine binen bir taşıma katmanı. iOS'un $99'a kilitli olduğu dönemde
  uygulama-içi kutu tek başına çalışır.

## Karar

**Seçenek A.** Gerekçe: etken 1 (maliyet), 2 (bakım) ve 3 (fazladan veri işleyen
yok) eleyici kriterlerinin **üçünü birden** karşılayan tek seçenek. B bakım
kriterinde, C veri-işleyen kriterinde, E fizibilitede eleniyor.

### Mimari

```
follows / route_comments INSERT
        │  (Postgres trigger — mevcut bump_follow_counts deseninin aynısı)
        ▼
  notifications tablosu  ── RLS: kullanıcı SADECE kendi bildirimini görür
        │  (INSERT → Database Webhook, pg_net)
        ▼
  Supabase Edge Function (Deno)
        │  servis hesabı JWT → OAuth2 erişim tokenı
        ▼
     FCM HTTP v1  ──►  Android cihaz
                  └─►  APNs  ──►  iOS cihaz
```

**Bileşen kararları:**

1. **Taşıma:** FCM HTTP v1 — tek desteklenen yol. (Eski `legacy` HTTP/XMPP API'si
   20 Haziran 2023'te kullanımdan kaldırıldı, kapatma 22 Temmuz 2024'te başladı.)
   v1 ayrıca OAuth2 kısa ömürlü erişim tokenı kullanıyor: sızan bir token en fazla
   ~1 saat geçerli. Bu, `CLAUDE.md` kural 6'nın (sır yönetimi) ruhuna legacy'nin
   süresiz sunucu anahtarından çok daha uygun.
2. **İstemci:** `firebase_messaging` + zorunlu `firebase_core`. Firebase'in
   **başka hiçbir ürünü** (Analytics, Crashlytics, Remote Config) eklenmez —
   hata izleme zaten Sentry'de (Ç7), ikinci bir telemetri yığını istemiyoruz.
3. **Gönderim yolu:** Supabase Edge Function. **FastAPI (`services/api`) DEĞİL** —
   o servis şu an sadece healthcheck ve hiçbir yere deploy edilmedi; canlıya almak
   Fly.io'da ~$15/ay demek, PoC bütçesinde yok. Edge Functions Supabase Free'ye
   dahil ve `config.toml`'da zaten etkin. AI hattı (Faz 5) FastAPI'yi gerçekten
   ayağa kaldırdığında bu yeniden değerlendirilebilir.
4. **Token deposu:** yeni `push_tokens` tablosu — `(user_id, token, platform,
   updated_at)`, `unique(token)`. **`profiles`'a sütun EKLENMEZ**: bir kullanıcının
   birden fazla cihazı olur ve `profiles` satırı zaten `role` sütunuyla birlikte
   yetki yüzeyi taşıyor (bkz. ADR-0009 sonrası `0014_moderation.sql`'in grant
   daraltması).
5. **Soyutlama:** `NotificationPort` (`packages/core/lib/ports/`) +
   `FirebaseNotificationAdapter` (`packages/adapters/lib/src/`). İstemci tarafında
   `firebase_messaging` import'u **sadece** bu adapter'da bulunur.
6. **Fazlama:** **Android önce** (ücretsiz Google hesabı yeterli), **iOS Apple
   Developer Program alındığında**. Sprint 4.5'in kabul kriteri Android emülatör/
   cihazında karşılanır; iOS için ayrı bir alt iş açılır.

## Sonuçlar

- **Olumlu:** Aylık ek maliyet $0. Tek gönderim protokolü (FCM v1) iki platformu
  da kapsıyor. İstemci paketi aktif bakımlı (4 gün önce yayınlandı). Supabase'in
  desteklenen tarifini izliyoruz. Zincire Google/Apple dışında yeni bir veri
  işleyen girmiyor. `notifications` tablosu push'tan bağımsız olarak
  uygulama-içi bildirim kutusuna da hizmet eder.
- **Olumsuz / kabul edilen borç:**
  - +7 geçişli paket ve yeni bir Firebase konsolu/projesi.
  - iOS'ta Firebase, Apple ile aramıza köprü olarak giriyor (doğrudan APNs değil).
  - **KVKK:** cihaz tokenı + bildirim içeriği yurt dışına (Google/Apple) aktarılır.
    Aydınlatma metni ve açık rıza akışı **gerekli** — bu ADR'ın kapsamı dışında,
    ama beta öncesi bloklayıcı. `docs/backlog.md`'ye eklenir.
  - Uygulama **ön plandayken** FCM bildirimi otomatik göstermez; görsel bildirim
    için ek bir paket (`flutter_local_notifications`) gerekebilir. Bu sprintte
    zorunlu değil — ön planda uygulama-içi bir şerit/rozet de yeterli.
  - Bildirim tercihleri (kullanıcı "yeni yorum bildirimi istemiyorum" diyebilmeli)
    bu sprintin kapsamında değil; OS seviyesindeki aç/kapa yeterli sayılıyor,
    uygulama-içi ayar backlog'a gider.
- **Nötr:** Firebase'e girmek, ileride Crashlytics/Remote Config gibi ürünleri
  "bedava" erişilebilir kılar — bu bir fayda **değil**, bir cazibe. Sentry zaten
  var; ikinci telemetri yığını eklemek ayrı bir ADR gerektirir.
- **Geri alma maliyeti:**
  - **İstemci SDK'sı → çift yönlü.** `NotificationPort` arkasında; OneSignal'a
    geçmek tek adapter dosyası + pubspec değişimi.
  - **Cihaz token tabanı → TEK YÖNLÜ.** Sağlayıcı değişirse mevcut tüm tokenlar
    geçersizleşir; her kullanıcı uygulamayı bir kez açıp yeni token kaydedene
    kadar bildirim alamaz. Bu, kararın gerçekten geri alınamaz olan parçası —
    "çift yönlü kapı" rahatlığına kapılma.

## Doğrulama

Bu kararın **gerçekten** uygulandığı şunlarla kanıtlanır (projenin mevcut test
disiplinine bağlanmış — bkz. her sprintin "gerçekten doğrulandı, varsayılmadı"
notu):

1. **pgTAP** — `push_tokens` RLS'i: kullanıcı kendi tokenını ekler/siler,
   başkasınınkini **göremez**; `notifications` RLS'i: kullanıcı sadece kendi
   bildirimini okur.
2. **pgTAP** — `follows` ve `route_comments` INSERT'i gerçekten bir
   `notifications` satırı üretiyor; **kendi kendini** bildirmiyor (A, A'nın
   rotasına yorum yaparsa bildirim YOK).
3. **Dart adapter testi** — gerçek yerel Supabase'e karşı token kaydı/silme
   döngüsü (mevcut `supabase_social_adapter_test.dart` deseninin aynısı).
4. **Gerçek cihaz/emülatör** — Sprint 4.5'in kabul kriteri: B, A'yı takip edince
   A'nın Android cihazına **gerçek bir push** düşer ve bildirime dokunmak doğru
   ekranı açar. Mock ile geçilemez.
5. **CI/gözden geçirme** — `packages/core` içinde `firebase_*` import'u YOK
   (analyzer zaten `flutter` import'unu engelliyor); `firebase_messaging` import'u
   **sadece** `FirebaseNotificationAdapter`'da; servis hesabı JSON'ı repoda yok
   (`gitleaks` + gözden geçirme).

## Uygulama kuralları

1. **Servis hesabı JSON'ı asla repoya girmez** — `supabase secrets set` ile Edge
   Function ortamına. `google-services.json` (istemci yapılandırması) commit
   edilebilir; **ikisini karıştırma**, biri herkese açık yapılandırma, diğeri sır.
   (CLAUDE.md kural 6.)
2. **Bildirim içeriği ve gönderim kararı SUNUCUDA üretilir.** İstemci "şuna push
   at" diyemez — böyle bir uç nokta açılmaz. (CLAUDE.md kural 7.)
3. **`push_tokens` ve `notifications` RLS'li** — `ENABLE` + `FORCE` + en az bir
   SELECT ve bir INSERT politikası. (CLAUDE.md kural 5.)
4. **Tetikleyiciler başlangıçta yalnızca ikidir:** yeni takipçi, yeni yorum.
   Yıldızlama gibi yüksek frekanslı olaylar spam riski taşır; gerçek bir talep
   olmadan eklenmez, backlog'a not düşülür.
5. **`firebase_messaging` import'u sadece `FirebaseNotificationAdapter`'da.**
   Presentation veya application katmanında Firebase tipi görünmez.
6. **Firebase'in başka hiçbir ürünü eklenmez.** Analytics/Crashlytics/Remote
   Config istenirse ayrı bir ADR gerekir (Sentry ile çakışır).
7. **Engelleme bildirime de yansır:** engellenen kullanıcı, engelleyene bildirim
   ürettirememeli — `is_blocked_by()` kontrolü (bkz. `0006_block_enforcement.sql`)
   bildirim tetikleyicisinde de uygulanır.

## Yeniden değerlendirme tetikleyicisi

- **Apple Developer Program alındığında** → iOS fazı açılır (`.p8` anahtarı
  üretilip Firebase'e yüklenir). Bu, kararın *uygulanmasını* tetikler, kendisini
  değil.
- **Edge Function çağrı hacmi Supabase Free sınırını zorlarsa** → gönderimi
  toplu/kuyruklu hale getir veya FastAPI'ye taşı (o zamana kadar Faz 5 için zaten
  deploy edilmiş olabilir).
- **Google, FCM HTTP v1'i deprecate ederse** — emsal var: `legacy` HTTP/XMPP API'si
  20 Haziran 2023'te kullanımdan kaldırıldı, 22 Temmuz 2024'te kapatılmaya başlandı.
  Google bu API'yi bir kez emekliye ayırdı; tekrar edebilir. İzlenmeli.
- **`firebase_messaging` 6 ay commit almazsa** → ADR-0005'in sağlık kriteri burada
  da geçerli; B ve C yeniden değerlendirilir.
- **Bildirim ihtiyacı pazarlama-otomasyonu seviyesine çıkarsa** (segmentleme,
  yolculuk/journey, A/B testi) → OneSignal (Seçenek C) yeniden tartılır; o noktada
  fazladan veri işleyenin bedeli, kazanılan özelliklere karşı yeniden ölçülür.
- **GMS'siz bir dağıtım kanalı gündeme gelirse** (Huawei AppGallery vb.) → FCM
  o cihazlarda çalışmaz; ayrı bir taşıma kararı gerekir.

## Daha fazla bilgi

- `docs/02_PROJE_BASLATMA_PROMPTU.md` > Bölüm 2b > Sprint 4.5 — bu ADR'ı isteyen
  sprint tanımı ve kabul kriteri.
- `docs/adr/0005-drift.md` — "6 ay commit yok = eleme" bakım sağlığı ölçütünün
  kaynağı; Seçenek B bu ölçütle elendi.
- `docs/adr/0002-supabase-postgis.md` — Supabase'in yönetilen yüzeyine yaslanma
  gerekçesi; Edge Function seçimi bunun devamı.
- `CLAUDE.md` §2 kural 5/6/7 — RLS, sır yönetimi ve sunucu-otoritesi kuralları;
  yukarıdaki uygulama kurallarının hepsi bunların türevi.
- [Supabase — Sending Push Notifications](https://supabase.com/docs/guides/functions/examples/push-notifications)
  (DB webhook → Edge Function → FCM v1 resmi tarifi)
- [pub.dev — firebase_messaging](https://pub.dev/packages/firebase_messaging) ·
  [pub.dev — push](https://pub.dev/packages/push) ·
  [pub.dev — onesignal_flutter](https://pub.dev/packages/onesignal_flutter)
  (sürüm/bakım verileri buradan, 2026-08-28 itibarıyla)

### Bu ADR'ın biçimi hakkında

Bu kayıt, projenin mevcut ADR şablonunu (ADR-0001…0008 ile tutarlılık) koruyup
üç dünya standardından üç ekleme yapıyor:

- **[MADR 4.0](https://adr.github.io/madr/)** → YAML ön-bilgi (makine okunur
  `status`/`date`/`decision-makers`), **"Karar etkenleri"** (Decision Drivers) ve
  **"Doğrulama"** (Confirmation) bölümleri. Doğrulama bölümü bu proje için
  özellikle değerli: her kararın nasıl test edileceğini yazmak zaten buranın
  kültürü.
- **[Y-Statement](https://medium.com/olzzio/y-statements-10eb07b5a177)**
  (Zimmermann, SATURN 2012) → en üstteki tek cümlelik özet. Bu projenin ADR'ları
  uzun; bir slaytlık özet taramayı kolaylaştırıyor.
- **[Nygard (2011)](https://cognitect.com/blog/2011/11/15/documenting-architecture-decisions)**
  → değer-yargısız bağlam anlatımı ve **tüm** sonuçların (olumlu/olumsuz/nötr)
  listelenmesi; "gelecekteki bir geliştiriciyle sohbet eder gibi yaz" ilkesi.

Projeye özgü iki bölüm (**"Kapı tipi"** — tek/çift yönlü kapı ve **"Yeniden
değerlendirme tetikleyicisi"**) hiçbir standartta yok ama bu depoda kanıtlanmış
değerde; korundu. Şablonun kendisi `0000-sablon.md`'de güncellendi.
