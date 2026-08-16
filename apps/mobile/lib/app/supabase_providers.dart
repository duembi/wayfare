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
