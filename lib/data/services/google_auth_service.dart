// Service untuk autentikasi dengan akun Google menggunakan OAuth 2.0
// Digunakan untuk fitur backup & restore ke Google Drive

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart' as gsi;
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/googleapis_auth.dart';
import 'package:logger/logger.dart';

/// Service untuk mengelola autentikasi Google Sign-In
/// Diperlukan scope Google Drive appDataFolder untuk menyimpan backup
class GoogleAuthService {
  static final GoogleAuthService _instance = GoogleAuthService._internal();
  factory GoogleAuthService() => _instance;
  GoogleAuthService._internal();

  final Logger _logger = Logger();

  // Google Sign-In instance dengan scope Google Drive appDataFolder
  // appDataFolder adalah folder khusus yang hanya bisa diakses oleh aplikasi ini
  // Catatan: Jangan mengisi serverClientId pada autentikasi client-side Android murni
  // karena requestServerAuthCode/requestIdToken akan memicu ApiException: 10 jika
  // cross-client Web OAuth tidak dikonfigurasi untuk token exchange backend.
  final gsi.GoogleSignIn _googleSignIn = gsi.GoogleSignIn(
    scopes: [
      'email',
      drive.DriveApi.driveAppdataScope, // Akses ke appDataFolder
    ],
  );

  // Menyimpan info akun yang sedang login
  gsi.GoogleSignInAccount? _currentAccount;
  AuthClient? _authClient;

  /// Mendapatkan akun Google yang sedang login
  gsi.GoogleSignInAccount? get currentAccount => _currentAccount;

  /// Mengecek apakah user sudah login
  bool get isSignedIn => _currentAccount != null;

  /// Stream untuk memantau perubahan status login
  Stream<gsi.GoogleSignInAccount?> get onCurrentUserChanged =>
      _googleSignIn.onCurrentUserChanged;

  /// Helper method untuk mendapatkan authenticated client dengan retry
  /// Mengatasi masalah NEED_REMOTE_CONSENT dan deadlock pada main thread
  Future<AuthClient?> _getAuthenticatedClient({int maxRetries = 3}) async {
    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      try {
        _logger.i(
          'Mencoba mendapatkan authenticated client (percobaan $attempt/$maxRetries)...',
        );

        // Berikan delay sebelum memanggil authenticatedClient
        // untuk menghindari race condition dengan consent yang belum selesai
        if (attempt > 1) {
          await Future<void>.delayed(Duration(seconds: attempt));
        }

        final client = await _googleSignIn.authenticatedClient();
        if (client != null) {
          _logger.i('Berhasil mendapatkan authenticated client');
          return client;
        }
      } on PlatformException catch (e) {
        _logger.w(
          'PlatformException saat mendapatkan auth client (percobaan $attempt): '
          '${e.code} - ${e.message}',
        );

        // Jika error NEED_REMOTE_CONSENT atau deadlock, coba request scope lagi
        if (e.message != null &&
            (e.message!.contains('NEED_REMOTE_CONSENT') ||
                e.message!.contains('deadlock') ||
                e.message!.contains('main thread'))) {
          if (attempt < maxRetries) {
            _logger.i('Mencoba request scope ulang...');
            try {
              // Request scope ulang agar consent dialog muncul
              final granted = await _googleSignIn.requestScopes([
                drive.DriveApi.driveAppdataScope,
              ]);
              if (granted) {
                _logger.i('Scope berhasil di-grant, mencoba lagi...');
                continue;
              }
            } catch (scopeError) {
              _logger.w('Gagal request scope: $scopeError');
            }
          }
        }

        // Jika sudah percobaan terakhir, return null
        if (attempt == maxRetries) return null;
      } catch (e) {
        _logger.w(
          'Error saat mendapatkan auth client (percobaan $attempt): $e',
        );
        if (attempt == maxRetries) return null;
      }
    }
    return null;
  }

  /// Melakukan sign in dengan akun Google
  /// Mengembalikan true jika berhasil, false jika gagal atau dibatalkan
  Future<bool> signIn() async {
    try {
      _logger.i('Memulai proses Google Sign-In...');

      // Memastikan user bisa memilih akun (force account selection)
      // Ini penting jika sebelumnya ada sesi yang nyangkut atau token invalid
      try {
        await _googleSignIn.signOut();
      } catch (_) {}

      // Coba sign in
      _currentAccount = await _googleSignIn.signIn();

      if (_currentAccount == null) {
        _logger.w('User membatalkan proses sign-in');
        return false;
      }

      _logger.i('Berhasil login sebagai: ${_currentAccount!.email}');

      // Minta consent untuk scope Google Drive jika belum di-grant
      // Ini mengatasi error NEED_REMOTE_CONSENT
      try {
        final bool scopeGranted = await _googleSignIn.requestScopes([
          drive.DriveApi.driveAppdataScope,
        ]);
        if (!scopeGranted) {
          _logger.w('User menolak akses Google Drive');
          // Tetap lanjut, tapi auth client mungkin null
        } else {
          _logger.i('Scope Google Drive berhasil di-grant');
        }
      } catch (e) {
        _logger.w('Error saat request scope: $e');
        // Lanjut saja, mungkin scope sudah di-grant sebelumnya
      }

      // Berikan sedikit delay agar consent selesai diproses Google
      await Future<void>.delayed(const Duration(milliseconds: 500));

      // Mendapatkan auth client dengan retry mechanism
      _authClient = await _getAuthenticatedClient();

      if (_authClient == null) {
        _logger.e(
          'Gagal mendapatkan authenticated client setelah beberapa percobaan.',
        );
        // Jangan sign out, biarkan user tetap login tapi tanpa Drive access
        // User bisa coba lagi nanti
        throw Exception(
          'Gagal mendapatkan akses Google Drive. Coba login ulang.',
        );
      }

      return true;
    } on PlatformException catch (e) {
      _logger.e(
        'PlatformException saat google sign-in: ${e.code} - ${e.message}',
      );
      if (e.code == 'network_error') {
        throw Exception(
          'Gagal terhubung ke Google. Periksa koneksi internet Anda.',
        );
      } else if (e.code == 'sign_in_failed') {
        _logger.e(
          'KEMUNGKINAN PENYEBAB: SHA-1 Fingerprint belum ditambahkan di Firebase Console.',
        );
      }
      return false;
    } catch (e, stackTrace) {
      _logger.e('Error saat sign-in: $e', error: e, stackTrace: stackTrace);
      if (e.toString().contains('Gagal mendapatkan akses')) {
        rethrow;
      }
      return false;
    }
  }

  /// Sign in secara silent (tanpa menampilkan dialog)
  /// Digunakan untuk auto-login saat aplikasi dibuka
  Future<bool> signInSilently() async {
    try {
      _logger.i('Mencoba silent sign-in...');

      _currentAccount = await _googleSignIn.signInSilently();

      if (_currentAccount == null) {
        _logger.i('Tidak ada sesi sebelumnya, perlu sign-in manual');
        return false;
      }

      _logger.i('Silent sign-in berhasil: ${_currentAccount!.email}');

      // Mendapatkan auth client dengan retry mechanism
      // Silent sign-in juga bisa terkena NEED_REMOTE_CONSENT
      _authClient = await _getAuthenticatedClient(maxRetries: 2);

      if (_authClient == null) {
        _logger.w(
          'Silent sign-in berhasil tapi gagal mendapatkan auth client. '
          'User perlu sign-in manual untuk grant scope.',
        );
        return false;
      }

      return true;
    } catch (e, stackTrace) {
      _logger.e('Error saat silent sign-in', error: e, stackTrace: stackTrace);
      return false;
    }
  }

  /// Melakukan sign out
  Future<void> signOut() async {
    try {
      _logger.i('Melakukan sign out...');
      await _googleSignIn.signOut();
      _currentAccount = null;
      _authClient = null;
      _logger.i('Sign out berhasil');
    } catch (e, stackTrace) {
      _logger.e('Error saat sign out', error: e, stackTrace: stackTrace);
    }
  }

  /// Memutuskan koneksi akun (menghapus semua data dan permission)
  /// Digunakan jika user ingin menghapus akses aplikasi sepenuhnya
  Future<void> disconnect() async {
    try {
      _logger.i('Memutuskan koneksi akun...');
      await _googleSignIn.disconnect();
      _currentAccount = null;
      _authClient = null;
      _logger.i('Koneksi berhasil diputus');
    } catch (e, stackTrace) {
      _logger.e('Error saat disconnect', error: e, stackTrace: stackTrace);
    }
  }

  /// Mendapatkan authenticated client untuk API calls
  /// Mengembalikan null jika user belum login
  AuthClient? get authClient => _authClient;

  /// Mendapatkan Drive API instance
  /// Mengembalikan null jika user belum login
  drive.DriveApi? get driveApi {
    if (_authClient == null) return null;
    return drive.DriveApi(_authClient!);
  }

  /// Mendapatkan informasi profil user
  Future<Map<String, String?>> getUserProfile() async {
    if (_currentAccount == null) {
      return {};
    }

    return {
      'email': _currentAccount!.email,
      'displayName': _currentAccount!.displayName,
      'photoUrl': _currentAccount!.photoUrl,
      'id': _currentAccount!.id,
    };
  }

  /// Memvalidasi dan memperbarui token jika diperlukan
  Future<bool> validateAuth() async {
    try {
      if (_currentAccount == null) {
        return false;
      }

      // Coba mendapatkan auth header untuk memvalidasi token
      final auth = await _currentAccount!.authentication;
      // Periksa accessToken, jika null coba cek idToken sebagai fallback
      return auth.accessToken != null || auth.idToken != null;
    } catch (e, stackTrace) {
      _logger.e('Error validasi auth', error: e, stackTrace: stackTrace);
      return false;
    }
  }
}
