---
description: RLS ve testleriyle birlikte güvenli bir DB migration üretir
argument-hint: <şema değişikliği açıklaması>
---

Şu şema değişikliğini uygula: **$ARGUMENTS**

`geo-backend` alt ajanını kullan. Üretmesi gerekenler:

1. **`supabase migration new <slug>`** ile dosya oluştur
2. **Yukarı (up) migration** — idempotent (`IF NOT EXISTS`)
3. **Aşağı (down) migration** — yorum bloğu olarak dosyanın sonunda
4. **RLS** — yeni her tabloda `ENABLE` + `FORCE` + SELECT/INSERT/UPDATE politikaları.
   `auth.uid()` her zaman `(SELECT auth.uid())` olarak sarılmış.
5. **İndeksler** — coğrafi sütunlarda GIST, dizi sütunlarında GIN, sıralama
   sütunlarında kısmi (partial) btree. Her indeks için tek satır gerekçe.
6. **Hesaplanmış sütun koruması** — istemcinin UPDATE edememesi gereken sütunlar
   varsa trigger ekle.
7. **pgTAP testleri** — en az:
   - `anon` rolü draft satırı göremiyor
   - kullanıcı başkasının satırını güncelleyemiyor
   - hesaplanmış sütun istemci UPDATE'inden etkilenmiyor
8. **Etki analizi** — mevcut veriye ne olur? Geri doldurma (backfill) gerekiyor mu?
   Tablo kilitlenir mi? Büyük tabloda `CREATE INDEX CONCURRENTLY` gerekir mi?
9. **`EXPLAIN ANALYZE`** — etkilenen sorguların planı öncesi/sonrası
