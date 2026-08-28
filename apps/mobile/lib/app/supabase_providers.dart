import 'package:adapters/adapters.dart';
import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Uygulama genelinde tek bir [SupabaseClient] örneği — `main.dart`'ta
/// `Supabase.initialize()` çağrıldıktan sonra kullanılabilir olur.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

/// [AuthPort]'un somut implementasyonu. Vendor değişimi (ör. Supabase'den
/// başka bir sağlayıcıya) bu tek provider'ı değiştirmek olur.
final authPortProvider = Provider<AuthPort>((ref) {
  return SupabaseAuthAdapter(ref.watch(supabaseClientProvider));
});

/// [NotificationPort]'un somut implementasyonu (Faz 4, Sprint 4.5,
/// ADR-0009). Bilerek `autoDispose` DEĞİL: `FirebaseNotificationAdapter`'ın
/// FCM token yenileme dinleyicisi (bkz. adapter doc'u) uygulamanın ömrü
/// boyunca tek bir örnekte yaşamalı, sıfırlanıp eski dinleyiciyi
/// kaybetmemeli.
final notificationPortProvider = Provider<NotificationPort>((ref) {
  final adapter = FirebaseNotificationAdapter(
    ref.watch(supabaseClientProvider),
  );
  ref.onDispose(adapter.dispose);
  return adapter;
});
