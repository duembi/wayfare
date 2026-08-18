import 'dart:io';

import 'package:core/core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [ProfilePort]'un Supabase implementasyonu — `profiles` tablosuna
/// doğrudan `.from()` ile konuşur (bkz. `0002_profiles.sql`).
final class SupabaseProfileAdapter implements ProfilePort {
  /// Verilen Supabase istemcisi üzerinden çalışan bir adapter oluşturur.
  const SupabaseProfileAdapter(this._client);

  final SupabaseClient _client;

  @override
  Future<Result<Profile, ProfileFailure>> getProfile({
    required String userId,
  }) async {
    try {
      final row = await _client
          .from('profiles')
          .select('id, username, display_name, avatar_url')
          .eq('id', userId)
          .maybeSingle();

      if (row == null) return const Err(ProfileNotFound());

      return Ok(
        Profile(
          id: row['id'] as String,
          username: row['username'] as String,
          displayName: row['display_name'] as String?,
          avatarUrl: row['avatar_url'] as String?,
        ),
      );
    } on PostgrestException catch (e) {
      return Err(UnknownProfileFailure(e.message));
    } on SocketException {
      return const Err(ProfileNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownProfileFailure(e.toString()));
    }
  }

  @override
  Future<Result<void, ProfileFailure>> updateProfile({
    required String displayName,
  }) async {
    try {
      await _client
          .from('profiles')
          .update({'display_name': displayName})
          .eq('id', _client.auth.currentUser!.id);
      return const Ok(null);
    } on PostgrestException catch (e) {
      return Err(UnknownProfileFailure(e.message));
    } on SocketException {
      return const Err(ProfileNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownProfileFailure(e.toString()));
    }
  }
}
