---
description: PR öncesi tam kalite kapısı
---

Merge öncesi tam denetim yap. Her adımın sonucunu raporla.

**1. Otomatik kontroller**
```bash
melos run format:check
melos run analyze          # 0 uyarı bekleniyor
melos run test
gitleaks detect --no-banner
```

**2. Alt ajan denetimleri**
- `security-auditor` — zorunlu. KRİTİK/YÜKSEK bulgu varsa **dur**.
- `perf-profiler` — harita, liste veya sensör kodu değiştiyse.
- `ux-reviewer` — yeni/değişmiş ekran varsa.

**3. Manuel kontrol listesi (CLAUDE.md §7 Definition of Done)**
Her maddeyi tek tek işaretle, atlama.

**4. Diff incelemesi**
`git diff main...HEAD` çıktısını oku ve şunları ara:
- Kalmış debug `print` / `log` satırı
- Yorum satırına alınmış kod
- Hardcoded string (ARB'de olmalı)
- `// TODO` (yasak)
- `!` null assertion (gerekçesiz)
- Sır sızıntısı
- `watch` eden harita widget'ı

**5. Çıktı**
- Conventional Commit mesajı
- PR başlığı + açıklaması (ne, neden, nasıl test edildi, neyi test etmedim)
- Gözden geçirenin özellikle bakması gereken 3 nokta
