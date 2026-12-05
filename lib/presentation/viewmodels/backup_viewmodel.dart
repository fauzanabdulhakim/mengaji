// ViewModel untuk mengelola state backup & restore
// Menghubungkan UI dengan BackupService dan GoogleAuthService

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:logger/logger.dart';
import 'package:mengaji/presentation/viewmodels/prayer_viewmodel.dart';
import 'package:mengaji/presentation/viewmodels/quran_viewmodel.dart';
import 'package:mengaji/presentation/viewmodels/settings_viewmodel.dart';
import 'package:mengaji/presentation/viewmodels/user_profile_viewmodel.dart';

import '../../data/services/backup_service.dart';
import '../../data/services/google_auth_service.dart';
import '../../data/services/google_drive_service.dart';

/// State untuk backup
enum BackupState {
  initial, // Belum ada aksi
  loading, // Sedang proses
  authenticated, // Sudah login ke Google
  notAuthenticated, // Belum login
  backupSuccess, // Backup berhasil
  backupError, // Backup gagal
  restoreSuccess, // Restore berhasil
  restoreError, // Restore gagal
}

/// ViewModel untuk fitur backup & restore
class BackupViewModel extends ChangeNotifier {
  final Ref ref;
  final Logger _logger = Logger();
  final GoogleAuthService _authService = GoogleAuthService();
  final BackupService _backupService = BackupService();

  BackupViewModel(this.ref);

  // State
  BackupState _state = BackupState.initial;
  String? _errorMessage;
  String? _successMessage;
  List<BackupMetadata> _backupList = [];
  Map<String, String?>? _userProfile;
  bool _isLoading = false;
  double _progress = 0.0;

  // Getters
  BackupState get state => _state;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;
  List<BackupMetadata> get backupList => _backupList;
  Map<String, String?>? get userProfile => _userProfile;
  bool get isLoading => _isLoading;
  double get progress => _progress;
  bool get isAuthenticated => _authService.isSignedIn;

  /// Inisialisasi - cek status login
  Future<void> initialize() async {
    _setLoading(true);

    try {
      // Coba silent sign-in
      final authenticated = await _authService.signInSilently();

      if (authenticated) {
        _state = BackupState.authenticated;
        _userProfile = await _authService.getUserProfile();
        await loadBackupList();
      } else {
        _state = BackupState.notAuthenticated;
      }
    } catch (e, stackTrace) {
      _logger.e('Error initialize', error: e, stackTrace: stackTrace);
      _state = BackupState.notAuthenticated;
    }

    _setLoading(false);
    notifyListeners();
  }

  /// Login dengan akun Google
  /// [autoRestore] - jika true, otomatis restore backup terbaru setelah login.
  /// Default false agar user bisa memilih sendiri apakah ingin restore atau tidak.
  Future<bool> signIn({bool autoRestore = false}) async {
    _setLoading(true);
    _clearMessages();

    try {
      final success = await _authService.signIn();

      if (success) {
        _state = BackupState.authenticated;
        _userProfile = await _authService.getUserProfile();
        await loadBackupList();

        // Setup profile dari Google
        _updateProfileFromGoogle();

        // Auto Restore hanya jika diminta secara eksplisit oleh pemanggil
        if (autoRestore && _backupList.isNotEmpty) {
          _logger.i(
            'Auto-restore triggered. Found ${_backupList.length} backups.',
          );
          final latestBackupId = _backupList.first.id;
          await restoreBackup(latestBackupId);
        } else {
          _successMessage = 'Berhasil login sebagai ${_userProfile?['email']}';
        }

        notifyListeners();
        return true;
      } else {
        _state = BackupState.notAuthenticated;
        _errorMessage = 'Login dibatalkan';
        notifyListeners();
        return false;
      }
    } catch (e, stackTrace) {
      _logger.e('Error sign in', error: e, stackTrace: stackTrace);
      _state = BackupState.notAuthenticated;
      _errorMessage = 'Gagal login: ${e.toString()}';
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  void _updateProfileFromGoogle() {
    if (_userProfile != null) {
      final profile = _userProfile!;
      final photoUrl =
          profile['photoUrl'] ??
          profile['photo_url'] ??
          profile['picture'] ??
          profile['avatar_url'];
      final name =
          profile['name'] ??
          profile['displayName'] ??
          profile['email']?.split('@')[0] ??
          'Pengguna';

      ref.read(userProfileProvider.notifier).updateFromGoogle(name, photoUrl);
    }
  }

  /// Logout dari akun Google
  Future<void> signOut() async {
    _setLoading(true);
    _clearMessages();

    try {
      await _authService.signOut();
      _state = BackupState.notAuthenticated;
      _userProfile = null;
      _backupList = [];
      _successMessage = 'Berhasil logout';
    } catch (e, stackTrace) {
      _logger.e('Error sign out', error: e, stackTrace: stackTrace);
      _errorMessage = 'Gagal logout: ${e.toString()}';
    }

    _setLoading(false);
    notifyListeners();
  }

  /// Memuat daftar backup dari Google Drive
  Future<void> loadBackupList() async {
    if (!isAuthenticated) return;

    try {
      _backupList = await _backupService.getBackupList();
      notifyListeners();
    } catch (e, stackTrace) {
      _logger.e('Error load backup list', error: e, stackTrace: stackTrace);
    }
  }

  /// Membuat backup baru
  Future<bool> createBackup({String? description}) async {
    if (!isAuthenticated) {
      _errorMessage = 'Silakan login terlebih dahulu';
      notifyListeners();
      return false;
    }

    _setLoading(true);
    _clearMessages();
    _progress = 0.0;
    notifyListeners();

    try {
      // Simulasi progress
      _progress = 0.2;
      notifyListeners();

      final result = await _backupService.createAndUploadBackup(
        description: description,
      );

      _progress = 0.8;
      notifyListeners();

      if (result.success) {
        _state = BackupState.backupSuccess;
        _successMessage = result.message;
        await loadBackupList();
        _progress = 1.0;
        notifyListeners();
        return true;
      } else {
        _state = BackupState.backupError;
        _errorMessage = result.message;
        notifyListeners();
        return false;
      }
    } catch (e, stackTrace) {
      _logger.e('Error create backup', error: e, stackTrace: stackTrace);
      _state = BackupState.backupError;
      _errorMessage = 'Gagal membuat backup: ${e.toString()}';
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
      _progress = 0.0;
    }
  }

  /// Melakukan restore dari backup
  Future<bool> restoreBackup(String backupId) async {
    if (!isAuthenticated) {
      _errorMessage = 'Silakan login terlebih dahulu';
      notifyListeners();
      return false;
    }

    _setLoading(true);
    _clearMessages();
    _progress = 0.0;
    notifyListeners();

    try {
      _progress = 0.3;
      notifyListeners();

      final result = await _backupService.restoreFromBackup(backupId);

      _progress = 0.9;
      notifyListeners();

      if (result.success) {
        _state = BackupState.restoreSuccess;
        _successMessage = result.message;
        _progress = 1.0;

        // Refresh app state agar data baru muncul
        _refreshAppState();

        notifyListeners();
        return true;
      } else {
        _state = BackupState.restoreError;
        _errorMessage = result.message;
        notifyListeners();
        return false;
      }
    } catch (e, stackTrace) {
      _logger.e('Error restore backup', error: e, stackTrace: stackTrace);
      _state = BackupState.restoreError;
      _errorMessage = 'Gagal restore: ${e.toString()}';
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
      _progress = 0.0;
    }
  }

  /// Menghapus backup
  Future<bool> deleteBackup(String backupId) async {
    if (!isAuthenticated) {
      _errorMessage = 'Silakan login terlebih dahulu';
      notifyListeners();
      return false;
    }

    _setLoading(true);
    _clearMessages();

    try {
      final success = await _backupService.deleteBackup(backupId);

      if (success) {
        _successMessage = 'Backup berhasil dihapus';
        await loadBackupList();
        notifyListeners();
        return true;
      } else {
        _errorMessage = 'Gagal menghapus backup';
        notifyListeners();
        return false;
      }
    } catch (e, stackTrace) {
      _logger.e('Error delete backup', error: e, stackTrace: stackTrace);
      _errorMessage = 'Gagal menghapus: ${e.toString()}';
      notifyListeners();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// Mendapatkan estimasi ukuran backup
  Future<String> getBackupSizeEstimate() async {
    try {
      final bytes = await _backupService.getEstimatedBackupSize();
      return _formatBytes(bytes);
    } catch (e) {
      return 'Unknown';
    }
  }

  /// Format bytes ke string yang mudah dibaca
  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// Format tanggal untuk tampilan
  String formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _clearMessages() {
    _errorMessage = null;
    _successMessage = null;
  }

  /// Membersihkan pesan error/success
  void clearMessages() {
    _clearMessages();
    notifyListeners();
  }

  /// Refresh state aplikasi setelah restore
  void _refreshAppState() {
    try {
      _logger.i('Refreshing app state after restore...');

      // 1. Reload settings (tema, tajweed, dll)
      ref.read(appSettingsProvider.notifier).reload();

      // 2. Invalidate Quran providers agar mengambil data baru dari DB
      // Provider yang cache data bookmark & stats
      ref.invalidate(bookmarkedSurahNumbersProvider);
      ref.invalidate(bookmarkedSurahsProvider);
      ref.invalidate(bookmarkedAyahsBySurahProvider);
      ref.invalidate(lastAyahBookmarksProvider);
      ref.invalidate(readingProgressStatsProvider);
      ref.invalidate(
        surahListProvider,
      ); // Jika ada update meta data surah (jarang, tapi aman)

      // 3. Invalidate provider lain (Jadwal Sholat & Pengaturan Notifikasi & User Profile)
      ref.invalidate(prayerLocationInitializerProvider);
      ref.invalidate(adzanNotificationSettingsProvider);
      // Reload user profile agar mengambil data yang baru di-restore (misal foto custom)
      ref.read(userProfileProvider.notifier).reload();

      _logger.i('App state refreshed successfully');
    } catch (e, stackTrace) {
      _logger.e('Error refreshing app state', error: e, stackTrace: stackTrace);
    }
  }
}

final backupViewModelProvider = ChangeNotifierProvider<BackupViewModel>((ref) {
  return BackupViewModel(ref);
});
