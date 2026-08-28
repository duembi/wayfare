#!/usr/bin/env bash
# Ç6'nın teknik borcu: "CI'da hardcoded string kontrolü" (bkz.
# docs/backlog.md > Teknik borç). O maddede değerlendirilen iki
# seçenekten 2.si (CI'da grep tabanlı kontrol) uygulandı — custom_lint
# altyapısı (1. seçenek) henüz kurulu değil.
#
# Bilinçli olarak KABA: sadece en yaygın kullanıcıya-görünür metin
# widget'larını (Text/SelectableText/Text.rich/AppBar title) hedefler,
# `lib/l10n/` üretilen dosyalarını hariç tutar, ve TAMAMI interpolasyon
# olan string'leri (ör. `Text('${count}')`, `Text("$label")`) YAKALAMAZ —
# bunlar zaten l10n'den gelen bir değeri gösteriyor olabilir, ham metin
# değil. Meşru bir istisna (ayraç/sembol gibi çeviri gerektirmeyen ham
# string, ör. `Text('•')`) satırın SONUNA eklenen
# `// wf-ignore: hardcoded-text` yorumuyla atlanabilir.
#
# Yanlış-pozitif riski hâlâ var (backlog'da belirtildiği gibi) — bu
# yüzden CI'da BAŞARISIZLIK yerine bulunanları listeleyip exit code ile
# başarısız olur; gerçek bir yanlış-pozitif çıkarsa düzeltme, string'i
# l10n'e taşımak ya da yukarıdaki ignore yorumunu eklemektir.
set -euo pipefail

cd "$(dirname "$0")/.."

target_dir="apps/mobile/lib"
pattern='\b(Text|SelectableText)\('

violations=0

while IFS= read -r -d '' file; do
  while IFS=: read -r line_no line_content; do
    [[ -z "$line_no" ]] && continue
    # İstisna yorumu satırın sonunda mı?
    if [[ "$line_content" == *"wf-ignore: hardcoded-text"* ]]; then
      continue
    fi
    # Widget'ın ilk argümanı bir string literal mi (tek/çift tırnak)?
    if [[ ! "$line_content" =~ \((\'|\") ]]; then
      continue
    fi
    # Tamamı interpolasyon mu (ör. '${x}' veya "$x")? Bu durumda ham
    # metin değil, zaten çözülmüş bir değer gösteriliyor — atla.
    if [[ "$line_content" =~ \((\'|\")\\?\$\{?[a-zA-Z_][a-zA-Z0-9_.]*\}?(\'|\")\) ]]; then
      continue
    fi
    echo "$file:$line_no: $line_content"
    violations=$((violations + 1))
  done < <(grep -nE "$pattern" "$file" || true)
done < <(find "$target_dir" -name '*.dart' -not -path '*/l10n/*' -print0)

if [[ "$violations" -gt 0 ]]; then
  echo ""
  echo "$violations olası hardcoded string bulundu (yukarıda listelendi)."
  echo "Çözüm: string'i lib/l10n/*.arb'a taşı, ya da meşru bir istisnaysa"
  echo "satırın sonuna '// wf-ignore: hardcoded-text' ekle."
  exit 1
fi

echo "Hardcoded string kontrolü: temiz."
