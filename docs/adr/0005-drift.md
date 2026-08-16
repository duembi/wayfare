# ADR-0005: Drift (Isar/Hive yerine — bakım gerekçesi)

- **Durum:** Kabul edildi
- **Tarih:** 2026-07-30
- **Kapı tipi:** Tek yönlü (geri alınamaz — kullanıcı verisi biriktikten sonra)
- **Karar veren:** Emre

## Bağlam

Offline-first mimari gerektiriyor (rota taslakları, cache, senkronizasyon outbox'ı).
Yerel veritabanı seçimi, kullanıcı verisiyle birlikte fiilen kilitlenen bir karar —
CLAUDE.md §3'ün sağlık kontrolü (son commit <6 ay, yıldız/kurumsal destek, açık/kapalı
issue oranı <0.3, lisans, bağımlılık ağacı, platform desteği) burada özellikle kritik.

**Gerçek örnek (uyarı olarak alındı):** Flutter topluluğu iki kez "en hızlı" yerel
veritabanına yatırım yaptı (Hive, sonra Isar) ve iki kez de orijinal geliştirici
projeyi terk etti. Bugün ikisi de bakımsız; 2024'te Isar seçen ekipler 2026'da
özellik değil migration kodu yazıyor.

## Değerlendirilen seçenekler

| Seçenek | Artı | Eksi | Maliyet |
|---|---|---|---|
| Hive | Basit API, hızlı | Orijinal geliştirici tarafından terk edildi, bakımsız | Yasaklı (CLAUDE.md §3) — teknik borç bombası |
| Isar | Hive'dan daha hızlı, NoSQL-tarzı sorgular | Orijinal geliştirici tarafından terk edildi — Hive'dan sonra **ikinci kez** aynı hikaye | Yasaklı (CLAUDE.md §3) — aynı risk, ikinci kez tekrarlanmış |
| SQLite (ham, `sqflite`) | Kanıtlanmış, olgun, terk edilme riski düşük | Tip güvenliği yok, sorgu builder yok, migration'lar elle SQL string'i | Orta — güvenlik/ergonomi elle inşa edilmeli |
| Drift | SQLite üzerine tip-güvenli Dart sorgu builder'ı + reaktif stream'ler + kod üretimli migration'lar; aktif bakım, büyük topluluk; `sqlcipher_flutter_libs` ile şifreleme entegrasyonu var | Isar'a göre biraz daha fazla boilerplate/codegen adımı; ham performans belki biraz daha düşük (ölçülmedi) | Düşük — en hızlısı değil ama "bakılan" |

## Karar

**Drift.** En hızlı seçenek değil, ama sağlık kontrolünün hepsinden geçen tek
seçenek — CLAUDE.md §3'ün kendi kriterlerinin doğrudan uygulanması. Bakım bir
özelliktir, hem de en önemlisi.

## Sonuçlar

- **Olumlu:** Migration'lar kod üretimli ve tip güvenli, terk edilme riski düşük,
  SQLCipher ile şifreleme entegrasyonu hazır.
- **Olumsuz / kabul edilen borç:** Isar'a göre ham performans biraz daha düşük
  olabilir — henüz ölçülmedi, Faz 1'de gerçek veriyle benchmark edilecek.
- **Geri alma maliyeti:** Şu an (Faz 0, kullanıcı verisi yok) düşük. Gerçek
  kullanıcılar yerel veri biriktirdikten sonra yüksek — `LocalStoragePort` arkasında
  sarmalansa bile veri formatı migrasyonu gerekir.

## Yeniden değerlendirme tetikleyicisi

Drift'in kendisi terk edilirse (aynı sağlık kontrolü kriterleri: 6 ay commit yok,
issue oranı bozulursa), **veya** Faz 1'de gerçek kullanım verisiyle yapılan performans
ölçümü ciddi bir darboğaz gösterirse.
