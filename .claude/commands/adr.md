---
description: Mimari karar kaydı (ADR) yazar
argument-hint: <karar konusu>
---

Şu konu için bir ADR yaz: **$ARGUMENTS**

`docs/adr/` klasörünü tara, bir sonraki numarayı bul, `NNNN-kisa-slug.md` olarak oluştur.

Şablon:

```markdown
# ADR-NNNN: <Başlık>

- **Durum:** Önerildi | Kabul edildi | Reddedildi | Geçersiz (ADR-XXXX ile değiştirildi)
- **Tarih:** YYYY-MM-DD
- **Kapı tipi:** Tek yönlü (geri alınamaz) | Çift yönlü (geri alınabilir)

## Bağlam
Hangi problemi çözüyoruz? Hangi kısıtlar altındayız?
(Bütçe, solo geliştirici, PoC fazı, mobil-only v1 — hangileri geçerli?)

## Değerlendirilen seçenekler
| Seçenek | Artı | Eksi | Maliyet |
|---|---|---|---|

## Karar
Ne seçtik ve **neden**.

## Sonuçlar
- Olumlu:
- Olumsuz / kabul ettiğimiz borç:
- Bu kararı geri almanın maliyeti:

## Yeniden değerlendirme tetikleyicisi
Hangi koşul gerçekleşirse bu kararı tekrar tartışırız?
(Örn: "aylık aktif kullanıcı 10.000'i geçerse", "harita maliyeti $200/ay'ı aşarsa")
```

Karar **çift yönlü kapı** ise bunu belirt ve "bu ADR'ye gerek olmayabilir, hızlı karar
verip devam edebilirsin" de.
