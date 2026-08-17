/// Wayfare tasarım sistemi — token'lar, tema ve Wf* widget'ları.
///
/// Bilerek `package:flutter/material.dart`'ı re-export ETMEZ: uygulama kodu
/// her zaman bu paketin kendi tipleri üzerinden gitmeli, ki Flutter Material'i
/// çekirdekten ayırdığında (CLAUDE.md §3) migration tek noktadan yapılabilsin.
library;

export 'src/format/format.dart';
export 'src/theme/theme.dart';
export 'src/tokens/tokens.dart';
export 'src/widgets/widgets.dart';
