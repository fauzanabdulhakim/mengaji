import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/legacy.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserProfile {
  final String name;
  final String? avatarPath; // Local file path
  final String? avatarUrl; // Network URL (Google)

  const UserProfile({required this.name, this.avatarPath, this.avatarUrl});

  UserProfile copyWith({String? name, String? avatarPath, String? avatarUrl}) {
    return UserProfile(
      name: name ?? this.name,
      avatarPath: avatarPath ?? this.avatarPath,
      avatarUrl: avatarUrl ?? this.avatarUrl,
    );
  }
}

class UserProfileNotifier extends StateNotifier<UserProfile> {
  UserProfileNotifier() : super(const UserProfile(name: 'Nama Kamu Disini!')) {
    reload();
  }

  static const _prefsUserNameKey = 'settings_user_name';
  static const _prefsAvatarPathKey = 'settings_avatar_path';

  static const _prefsAvatarUrlKey = 'settings_avatar_url';
  static const _prefsAvatarBase64Key = 'settings_avatar_base64';

  Future<void> reload() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_prefsUserNameKey) ?? 'Nama Kamu Disini!';
    var avatarPath = prefs.getString(_prefsAvatarPathKey);
    final avatarUrl = prefs.getString(_prefsAvatarUrlKey);
    final avatarBase64 = prefs.getString(_prefsAvatarBase64Key);

    // Logic restore avatar dari Base64 jika file local tidak ditemukan
    // (biasanya terjadi setelah restore backup di device baru/clear data)
    if (avatarPath != null && avatarBase64 != null) {
      final file = File(avatarPath);
      if (!await file.exists()) {
        try {
          final bytes = base64Decode(avatarBase64);
          final directory = await getApplicationDocumentsDirectory();
          // Gunakan nama file asli atau 'restored_avatar.png'
          final filename = p.basename(avatarPath);
          final newFile = File(p.join(directory.path, filename));
          await newFile.writeAsBytes(bytes);

          avatarPath = newFile.path;
          // Update path baru ke prefs
          await prefs.setString(_prefsAvatarPathKey, avatarPath);
        } catch (e) {
          // Gagal restore gambar, biarkan null atau default
          avatarPath = null;
        }
      }
    }

    state = UserProfile(
      name: name,
      avatarPath: avatarPath,
      avatarUrl: avatarUrl,
    );
  }

  Future<void> updateName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsUserNameKey, name);
    state = state.copyWith(name: name);
  }

  Future<void> updateAvatarPath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsAvatarPathKey, path);

    // Simpan Base64 untuk backup
    try {
      final file = File(path);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        final base64String = base64Encode(bytes);
        await prefs.setString(_prefsAvatarBase64Key, base64String);
      }
    } catch (e) {
      // Ignore error reading file
    }

    // Saat user set foto manual, hapus URL google agar foto manual yang tampil
    await prefs.remove(_prefsAvatarUrlKey);
    state = state.copyWith(avatarPath: path, avatarUrl: null);
    // NOTE: state.copyWith setter avatarUrl: null is tricky since argument is optional.
    // Need to explicitly construct.
    state = UserProfile(name: state.name, avatarPath: path, avatarUrl: null);
  }

  Future<void> updateAvatarUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsAvatarUrlKey, url);
    state = state.copyWith(avatarUrl: url);
  }

  Future<void> updateFromGoogle(String name, String? photoUrl) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsUserNameKey, name);
    if (photoUrl != null) {
      await prefs.setString(_prefsAvatarUrlKey, photoUrl);
    }

    // Hapus foto manual dan base64 jika login Google (prioritas data Google)
    await prefs.remove(_prefsAvatarPathKey);
    await prefs.remove(_prefsAvatarBase64Key);

    state = UserProfile(name: name, avatarPath: null, avatarUrl: photoUrl);
  }

  Future<void> resetToDefault() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsUserNameKey);
    await prefs.remove(_prefsAvatarPathKey);
    await prefs.remove(_prefsAvatarUrlKey);
    await prefs.remove(_prefsAvatarBase64Key);
    state = const UserProfile(name: 'Nama Kamu Disini!');
  }
}

final userProfileProvider =
    StateNotifierProvider<UserProfileNotifier, UserProfile>((ref) {
      return UserProfileNotifier();
    });
