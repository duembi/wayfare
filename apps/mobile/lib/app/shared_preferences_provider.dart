import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `main.dart`'ta gerçek örnekle override edilir — bkz. main().
/// Async kurulum gerektirdiği için burada bir istisna fırlatır: yanlışlıkla
/// override edilmeden kullanılırsa sessizce `null` davranmak yerine gürültülü
/// patlar.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError(
    "sharedPreferencesProvider main.dart'ta override edilmeli",
  );
});
