import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:routes/features/route_editor/application/debouncer.dart';
import 'package:routes/features/route_editor/data/route_draft_database.dart';
import 'package:routes/features/route_editor/data/route_draft_repository.dart';

/// Lokal Valhalla CLI'sinin varsayılan portu (Ç4) — sır değil, `main.dart`
/// Supabase URL'i için kullandığı desenin aynısı: gerçek bir dağıtım
/// URL'i `--dart-define=VALHALLA_URL=...` ile verilir, verilmezse lokal
/// geliştirmeye düşer.
const _valhallaUrl = String.fromEnvironment(
  'VALHALLA_URL',
  defaultValue: 'http://127.0.0.1:8002',
);

/// [RoutingPort]'un somut implementasyonu. Vendor değişimi (ör.
/// Valhalla'dan GraphHopper'a) bu tek provider'ı değiştirmek olur.
final routingPortProvider = Provider<RoutingPort>((ref) {
  return ValhallaRoutingAdapter(Dio(BaseOptions(baseUrl: _valhallaUrl)));
});

/// Uygulama genelinde tek bir [RouteDraftDatabase] örneği — birden fazla
/// açmak drift'in kendi uyarısına göre yarış koşuluna yol açabilir (bkz.
/// Sprint 1.3 testlerinde gözlemlenen uyarı). Diğer provider'lar gibi
/// autoDispose değil — bağlantı bir ekrandan diğerine geçerken kapanıp
/// yeniden açılmamalı.
final routeDraftDatabaseProvider = Provider<RouteDraftDatabase>((ref) {
  final db = RouteDraftDatabase.open();
  ref.onDispose(db.close);
  return db;
});

/// [RouteDraftRepository]'nin tek örneği.
final routeDraftRepositoryProvider = Provider<RouteDraftRepository>((ref) {
  return RouteDraftRepository(ref.watch(routeDraftDatabaseProvider));
});

/// `RouteEditorController`'ın Valhalla/Drift isteklerini geciktirme süresi
/// — bir provider olarak dışa açık, testler gerçek 500ms beklemek yerine
/// bunu ms mertebesine geçersiz kılabilir.
final routeEditorDebounceDelayProvider = Provider<Duration>((ref) {
  return const Duration(milliseconds: 500);
});

/// [Debouncer]'ın kullandığı [Timer] üretim yolu — bir provider olarak dışa
/// açık, testler debounce'un GERÇEK saat dilimine hiç bağımlı kalmadan
/// senkron/deterministik biçimde tetiklenmesini sağlayan sahte bir fabrikayla
/// geçersiz kılabilsin diye (bkz. [TimerFactory] doc'u).
final routeEditorTimerFactoryProvider = Provider<TimerFactory>((ref) {
  return Timer.new;
});
