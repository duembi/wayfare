---
status: "Önerildi"
date: YYYY-MM-DD
decision-makers: <isim>
consulted: <görüşüne başvurulanlar — yoksa —>
informed: <bilgilendirilenler — yoksa —>
---

# ADR-NNNN: <Başlık — çözülen problemi VE seçilen çözümü birlikte anlatsın>

- **Durum:** Önerildi | Kabul edildi | Reddedildi | Geçersiz (ADR-XXXX ile değiştirildi)
- **Tarih:** YYYY-MM-DD
- **Kapı tipi:** Tek yönlü (geri alınamaz) | Çift yönlü (geri alınabilir)
- **Karar veren:** <isim>

> **Şablon notu (yeni ADR yazarken bu bloğu sil):** Bu şablon üç dünya standardının
> sentezi — [MADR 4.0](https://adr.github.io/madr/) (ön-bilgi, karar etkenleri,
> doğrulama), [Y-Statement](https://medium.com/olzzio/y-statements-10eb07b5a177)
> (tek cümlelik özet) ve [Nygard](https://cognitect.com/blog/2011/11/15/documenting-architecture-decisions)
> (değer-yargısız bağlam, TÜM sonuçlar). "Kapı tipi" ve "Yeniden değerlendirme
> tetikleyicisi" bu projeye özgüdür. Örnek uygulama: `0009-push-bildirim-mimarisi.md`.
>
> **Zorunlu bölümler:** Özet, Bağlam, Değerlendirilen seçenekler, Karar, Sonuçlar.
> Diğerleri karar önemsizse atlanabilir — ama "Doğrulama"yı atlamadan önce iki kez düşün.

## Özet (Y-Statement)

**<hangi bağlam/özellik>** bağlamında, **<hangi kısıt/problem>** ile karşı
karşıyayken, **<seçilen>**'i seçtik, **<elenenler>**'i eledik; **<kazanılan
nitelik>** için — **<kabul edilen bedel>**'i kabul ederek.

## Bağlam

Hangi problemi çözüyoruz? Hangi kısıtlar altındayız?

Nygard'ın kuralı: **değer yargısız yaz.** Burası sadece olguları anlatır —
teknolojik, politik, sosyal, projeye özgü güçler. Karar bir sonraki bölümde.

Kısıtları **doğrulanmış** olarak yaz. Bu depoda "varsaydım" yerine "denedim ve
şu çıktı" geleneği var; bir sürüm çözümlemesi, bir grant kontrolü veya bir canlı
sorgu ile kanıtlanabilen her iddiayı kanıtla.

## Karar etkenleri

Önem sırasına göre; eleyici (k.o.) olanları işaretle.

1. **<etken>** — <neden önemli>
2. …

## Değerlendirilen seçenekler

| Seçenek | Artı | Eksi | Maliyet |
|---|---|---|---|
| A ✅ | | | |
| B | | | |

<!-- İsteğe bağlı — karar zorsa veya seçenekler yakınsa doldur. -->
### Seçeneklerin ayrıntılı artı/eksileri

#### A. <seçenek adı>

- **İyi**, çünkü …
- **Nötr**, çünkü …
- **Kötü**, çünkü …

## Karar

Ne seçtik ve neden. Hangi eleyici kriterin hangi seçeneği elediğini açıkça yaz.

Nygard'ın kuralı: **tam cümle, etken çatı.** "X kullanacağız", "X iyi olabilir" değil.

## Sonuçlar

- **Olumlu:**
- **Olumsuz / kabul edilen borç:**
- **Nötr:** <ne iyi ne kötü ama gelecekteki birinin bilmesi gereken>
- **Geri alma maliyeti:** <"Kapı tipi" burada somutlaşır — hangi parçası gerçekten
  geri alınamaz?>

## Doğrulama

Bu kararın gerçekten uygulandığı **nasıl kanıtlanacak?** Hangi test, hangi lint,
hangi gözden geçirme? (MADR bunu isteğe bağlı sayar; bu projede fiilen zorunlu —
her sprintin "gerçekten doğrulandı, varsayılmadı" disiplininin ADR karşılığı.)

## Uygulama kuralları

Kararın koda dönüşürken ihlal edilmemesi gereken somut kurallar. CLAUDE.md'deki
mutlak kurallarla çelişmemeli; çelişiyorsa önce CLAUDE.md güncellenir.

1. …

## Yeniden değerlendirme tetikleyicisi

Hangi koşul gerçekleşirse bu karar tekrar tartışılır? Somut ve gözlemlenebilir yaz
("performans kötüleşirse" değil, "p95 gecikme 400 ms'yi aşarsa").

<!-- İsteğe bağlı. -->
## Daha fazla bilgi

İlgili ADR'lar, dokümanlar, kaynak bağlantıları.
