# ADR-0003: Riverpod 3 (BLoC yerine)

- **Durum:** Kabul edildi
- **Tarih:** 2026-07-30
- **Kapı tipi:** Çift yönlü (geri alınabilir, ama pahalı — bkz. Sonuçlar)
- **Karar veren:** Emre

## Bağlam

Offline-first mobil UX gerekiyor: turist yurtdışında, roaming kapalı, uygulamayı
açtığında son gördüğü rotalar anında gelmeli, ağ dönünce tazelenmeli. Mobil ağ titrek
— otomatik retry gerekiyor. Solo geliştirici için test edilebilirlik ve düşük
boilerplate önemli.

## Değerlendirilen seçenekler

| Seçenek | Artı | Eksi | Maliyet |
|---|---|---|---|
| BLoC | Derleme zamanı güvenlik, BuildContext'siz test edilebilir, güçlü/kurumsal ekosistem, karmaşık durum makineleri için mükemmel | Yüksek boilerplate; offline/cache/retry elle yazılır — haftalar sürer | Orta-yüksek geliştirme maliyeti |
| GetX | Çok düşük boilerplate | Derleme zamanı güvenliği yok; anti-pattern teşvik eder (CLAUDE.md'nin kendi yasaklı bağımlılık listesinde); ekosistem 2026'da azalıyor | Düşük başlangıç, yüksek gizli teknik borç |
| Riverpod 3.x | Derleme zamanı güvenlik + BuildContext'siz test + dahili offline persistence (stale-while-revalidate) + otomatik retry (exponential backoff) + Mutations API; 2026'da de facto standart | Karmaşık durum makineleri (ör. navigasyon) için "orta" — exhaustive garanti istiyorsan elle sealed FSM yazman gerekiyor | Düşük — offline/retry'ı haftalarca elle yazmak yerine dahili özellik olarak alıyoruz |

## Karar

**Riverpod 3.x global state için, navigasyon için elle yazılmış sealed durum
makinesi (`NavState`).** Riverpod navigasyonu doğru modellemiyor — o gerçek bir sonlu
durum makinesi, bu yüzden onu açıkça, derleyicinin exhaustive `switch` garantisiyle
yazıyoruz; Riverpod'a zorlamıyoruz.

## Sonuçlar

- **Olumlu:** Offline-first UX "bedava" gelir (turist senaryosu), otomatik retry, az
  boilerplate (codegen), BuildContext'siz test edilebilir.
- **Olumsuz / kabul edilen borç:** Navigasyon durum makinesi Riverpod'un dışında,
  ayrıca bakımı gereken bir katman.
- **Geri alma maliyeti:** Yüksek ama sonsuz değil — provider'lar feature-first
  mimaride her feature'ın kendi `application/` katmanında izole; tam bir rewrite
  değil, ama her feature'a tek tek dokunmak gerekir.

## Yeniden değerlendirme tetikleyicisi

Riverpod'un offline/retry özellikleri gerçek kullanımda beklenen faydayı sağlamazsa
(ör. stale-while-revalidate turist senaryosunda gözle görülür bug'lara yol açarsa),
**veya** bakım sinyali (commit sıklığı, issue oranı) CLAUDE.md §3'ün kendi sağlık
kontrolü eşiklerinin altına düşerse.
