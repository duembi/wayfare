import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

const _draftIdPrefsKey = 'wayfare_current_draft_id';

/// v1'de tek aktif taslak var — çoklu taslak ekranı henüz kapsam dışı (bkz.
/// route_editor_controller.dart doc'u). Bu kimlik SharedPreferences'ta
/// kalıcı: ilk çalıştırmada üretilir, sonra hep aynı kalır.
///
/// GERÇEK BİR UUID olması ŞART — Sprint 1.3'te bu sabit `'current'` metin
/// değeriydi (yalnızca yerel Drift'in `text()` sütununda sorun değildi).
/// Sprint 1.4'te taslak sunucudaki `routes.id uuid` sütununa senkronize
/// edilmeye başlayınca `'current'` geçersiz bir uuid olarak reddedilirdi —
/// bu yüzden burada gerçek bir uuid üretilip kalıcı olarak saklanıyor,
/// hem yerel Drift hem sunucu tarafında AYNI kimlik kullanılabiliyor.
Future<String> readOrCreateDraftId(SharedPreferences prefs) async {
  final existing = prefs.getString(_draftIdPrefsKey);
  if (existing != null) return existing;

  final id = const Uuid().v4();
  await prefs.setString(_draftIdPrefsKey, id);
  return id;
}
