import 'dart:io';
import 'dart:typed_data';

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
          .select(
            'id, username, display_name, avatar_url, follower_count, '
            'following_count, role',
          )
          .eq('id', userId)
          .maybeSingle();

      if (row == null) return const Err(ProfileNotFound());

      return Ok(
        Profile(
          id: row['id'] as String,
          username: row['username'] as String,
          displayName: row['display_name'] as String?,
          avatarUrl: row['avatar_url'] as String?,
          followerCount: row['follower_count'] as int,
          followingCount: row['following_count'] as int,
          isModerator: row['role'] == 'moderator',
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

  @override
  Future<Result<String, ProfileFailure>> uploadAvatar({
    required List<int> bytes,
    required String fileExtension,
  }) async {
    try {
      final userId = _client.auth.currentUser!.id;
      // Sabit dosya adı (`avatar.{ext}`, kimlik/rastgele isim DEĞİL) —
      // bkz. `0009_avatar_storage.sql`'in dosya başı doc'u: bir sonraki
      // yükleme `upsert: true` ile ÜZERİNE yazsın diye, storage'da eski
      // dosyalar birikmesin.
      final path = '$userId/avatar.$fileExtension';
      await _client.storage
          .from('avatars')
          .uploadBinary(
            path,
            Uint8List.fromList(bytes),
            fileOptions: FileOptions(
              upsert: true,
              contentType: _contentTypeFor(fileExtension),
            ),
          );

      // `getPublicUrl` sabit bir URL döner (dosya adı DEĞİŞMEDİ, sadece
      // içeriği) — CDN/tarayıcı önbelleği eskiyi göstermeye devam
      // edebilir, bu yüzden bir cache-buster query param eklenir (görünen
      // URL'i, dolayısıyla `NetworkImage`'ın önbellek anahtarını
      // değiştirir).
      final publicUrl = _client.storage.from('avatars').getPublicUrl(path);
      final cacheBustedUrl =
          '$publicUrl?v=${DateTime.now().millisecondsSinceEpoch}';

      await _client
          .from('profiles')
          .update({'avatar_url': cacheBustedUrl})
          .eq('id', userId);

      return Ok(cacheBustedUrl);
    } on StorageException catch (e) {
      return Err(UnknownProfileFailure(e.message));
    } on PostgrestException catch (e) {
      return Err(UnknownProfileFailure(e.message));
    } on SocketException {
      return const Err(ProfileNetworkUnavailable());
    } on Object catch (e) {
      return Err(UnknownProfileFailure(e.toString()));
    }
  }

  String _contentTypeFor(String fileExtension) => switch (fileExtension) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => 'image/jpeg',
  };

  @override
  Future<Result<void, ProfileFailure>> setModerator({
    required String userId,
    required bool isModerator,
  }) async {
    try {
      // `profiles_update_role_moderator`'ın `with check`'i çağıranın
      // GERÇEKTEN moderatör olduğunu VE hedefin kendisi OLMADIĞINI
      // sunucu tarafında zaten doğruluyor — koşullardan biri
      // sağlanmazsa RLS bu UPDATE'i sessizce SIFIR satır etkiler (hata
      // FIRLATMAZ), bu yüzden etkilenen satır sayısını KONTROL ediyoruz
      // (`SupabaseRoutesAdapter.moderateAiDraft`'ın AYNI deseni).
      final updated = await _client
          .from('profiles')
          .update({'role': isModerator ? 'moderator' : 'user'})
          .eq('id', userId)
          .select('id');

      if (updated.isEmpty) {
        return const Err(ProfileNotFound());
      }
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
