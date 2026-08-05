---
description: Yeni bir özelliği uçtan uca, faz kurallarına uygun şekilde uygular
argument-hint: <özellik adı ve kısa açıklama>
---

Şu özelliği uygula: **$ARGUMENTS**

Bu sırayı **atlamadan** izle:

1. **Faz kontrolü** — CLAUDE.md §11'deki mevcut fazı oku. Bu özellik o faza ait mi?
   Değilse dur, uyar, `docs/backlog.md`'ye eklemeyi öner.

2. **Keşif** — İlgili mevcut kodu ve `docs/adr/` klasörünü oku. Varsayma.

3. **Plan** — `flutter-architect` alt ajanını çağır. Ondan:
   - Dosya listesi
   - State şeması (sealed hiyerarşi)
   - Provider grafiği
   - Trade-off notu
   Planı bana sun ve **onay bekle**.

4. **Backend (gerekiyorsa)** — `geo-backend` alt ajanını çağır: migration + RLS + pgTAP.

5. **Uygulama** — Küçük adımlar. Her adımda `melos run analyze`.

6. **Test** — `test-engineer` alt ajanını çağır. Domain mantığı testsiz merge edilmez.

7. **Denetim** — `security-auditor` ve (ekran varsa) `ux-reviewer` alt ajanlarını çağır.

8. **Kapanış** — Definition of Done listesini (CLAUDE.md §7) tek tek işaretle.
   Conventional Commit mesajı öner. PR açıklaması taslağı yaz.
