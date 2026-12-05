// Bottom Sheet untuk fitur Backup & Restore menggunakan Google Drive
// Tampilan premium dengan animasi dan visual yang menarik

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:mengaji/presentation/viewmodels/settings_viewmodel.dart';

import '../../../data/services/google_drive_service.dart';
import '../../viewmodels/backup_viewmodel.dart';
import '../../viewmodels/user_profile_viewmodel.dart';

/// Menampilkan bottom sheet Backup & Restore
Future<void> showBackupBottomSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(
      maxWidth: LayoutTokens.maxBottomSheetWidth,
    ),
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _BackupBottomSheetContent(),
  );
}

class _BackupBottomSheetContent extends ConsumerStatefulWidget {
  const _BackupBottomSheetContent();

  @override
  ConsumerState<_BackupBottomSheetContent> createState() =>
      _BackupBottomSheetContentState();
}

class _BackupBottomSheetContentState
    extends ConsumerState<_BackupBottomSheetContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    // Initialize handled by SettingsPage or auto-init?
    // Best to ensure it checks status when opened.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(backupViewModelProvider).initialize();
    });

    _animController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutBack,
    );
    _animController.forward();
  }

  // _onViewModelChange removed, logic moved to build listener

  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError
            ? Theme.of(context).colorScheme.error
            : Theme.of(context).colorScheme.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  void dispose() {
    // _viewModel.removeListener(_onViewModelChange); removed
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    final bottomPadding = MediaQuery.paddingOf(context).bottom;

    ref.listen<BackupViewModel>(backupViewModelProvider, (previous, next) {
      if (next.successMessage != null &&
          next.successMessage != previous?.successMessage) {
        if (next.state == BackupState.restoreSuccess) {
          ref.read(appSettingsProvider.notifier).reload();
          ref.read(userProfileProvider.notifier).reload();
        }
        _showSnackBar(next.successMessage!, isError: false);
        ref.read(backupViewModelProvider).clearMessages();
      } else if (next.errorMessage != null &&
          next.errorMessage != previous?.errorMessage) {
        _showSnackBar(next.errorMessage!, isError: true);
        ref.read(backupViewModelProvider).clearMessages();
      }
    });

    final viewModel = ref.watch(backupViewModelProvider);
    final isAuthenticated = viewModel.isAuthenticated;

    return ScaleTransition(
      scale: _scaleAnimation,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: maxHeight,
          maxWidth: LayoutTokens.maxBottomSheetWidth,
        ),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Handle bar
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                // Header
                _buildHeader(cs, textTheme),
                // Content
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      bottomPadding + 20,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Jika belum login, tampilkan tombol login
                        if (!isAuthenticated)
                          _buildGoogleLoginButton(cs, viewModel),

                        // Jika sudah login, tampilkan aksi
                        if (isAuthenticated) ...[
                          _buildActionButtons(cs, textTheme, viewModel),
                          const SizedBox(height: 16),
                          _buildBackupHistory(cs, textTheme, viewModel),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (viewModel.isLoading)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: cs.surface.withValues(alpha: 0.9),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        color: cs.primary,
                        strokeCap: StrokeCap.round,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Memproses...',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: cs.primary,
                        ),
                      ),
                      if (viewModel.progress > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          '${(viewModel.progress * 100).toInt()}%',
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: cs.onSurface,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ColorScheme cs, TextTheme textTheme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 0, 12, 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.3)),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [cs.primary, cs.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.cloud_sync, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Backup & Restore',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Simpan data ke Google Drive',
                  style: textTheme.bodySmall?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.close, color: cs.onSurface.withValues(alpha: 0.6)),
          ),
        ],
      ),
    );
  }

  // _buildStatusCard removed

  Widget _buildGoogleLoginButton(ColorScheme cs, BackupViewModel viewModel) {
    return Material(
      borderRadius: BorderRadius.circular(12),
      color: cs.primary,
      child: InkWell(
        onTap: () async {
          await viewModel.signIn();
          // Sync profile logic
          if (viewModel.isAuthenticated && viewModel.userProfile != null) {
            final profile = viewModel.userProfile!;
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

            if (mounted) {
              ref
                  .read(userProfileProvider.notifier)
                  .updateFromGoogle(name, photoUrl);
            }
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 24,
                height: 24,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: SvgPicture.string(_googleLogoSvg, fit: BoxFit.contain),
              ),
              const SizedBox(width: 12),
              Text(
                'Login dengan Google',
                style: TextStyle(
                  color: cs.onPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons(
    ColorScheme cs,
    TextTheme textTheme,
    BackupViewModel viewModel,
  ) {
    return Row(
      children: [
        // Tombol Backup
        Expanded(
          child: _ActionButton(
            icon: Icons.cloud_upload_outlined,
            label: 'Backup',
            color: cs.primary,
            isLoading: viewModel.isLoading && viewModel.progress > 0,
            progress: viewModel.progress,
            onTap: () => _showBackupConfirmation(),
          ),
        ),
        const SizedBox(width: 12),
        // Tombol Refresh
        Expanded(
          child: _ActionButton(
            icon: Icons.refresh,
            label: 'Refresh',
            color: cs.secondary,
            onTap: () => viewModel.loadBackupList(),
          ),
        ),
      ],
    );
  }

  Widget _buildBackupHistory(
    ColorScheme cs,
    TextTheme textTheme,
    BackupViewModel viewModel,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Riwayat Backup',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${viewModel.backupList.length}',
                style: textTheme.labelSmall?.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (viewModel.backupList.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              children: [
                Icon(Icons.cloud_queue, size: 40, color: cs.outline),
                const SizedBox(height: 8),
                Text(
                  'Belum ada backup',
                  style: textTheme.bodyMedium?.copyWith(
                    color: cs.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          )
        else
          ...List.generate(viewModel.backupList.length, (index) {
            final backup = viewModel.backupList[index];
            return Padding(
              padding: EdgeInsets.only(top: index > 0 ? 8 : 0),
              child: _BackupHistoryItem(
                backup: backup,
                cs: cs,
                textTheme: textTheme,
                onRestore: () => _showRestoreConfirmation(backup),
                onDelete: () => _showDeleteConfirmation(backup),
              ),
            );
          }),
      ],
    );
  }

  void _showBackupConfirmation() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Buat Backup'),
        content: const Text(
          'Data bookmarks, progress bacaan, dan pengaturan akan disimpan ke Google Drive.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(backupViewModelProvider).createBackup();
            },
            child: const Text('Backup'),
          ),
        ],
      ),
    );
  }

  void _showRestoreConfirmation(BackupMetadata backup) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Restore Backup'),
        content: Text(
          'Data saat ini akan diganti dengan backup tanggal ${DateFormat('dd MMM yyyy, HH:mm').format(backup.createdAt)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(backupViewModelProvider).restoreBackup(backup.id);
            },
            child: const Text('Restore'),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmation(BackupMetadata backup) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Hapus Backup'),
        content: Text(
          'Backup tanggal ${DateFormat('dd MMM yyyy, HH:mm').format(backup.createdAt)} akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(backupViewModelProvider).deleteBackup(backup.id);
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  // Logout confirmation removed
}

/// Tombol aksi dengan animasi
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool isLoading;
  final double progress;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.isLoading = false,
    this.progress = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(12),
      color: color.withValues(alpha: 0.1),
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: isLoading
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        value: progress > 0 ? progress : null,
                        strokeWidth: 2.5,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${(progress * 100).toInt()}%',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: color, size: 24),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Item riwayat backup
class _BackupHistoryItem extends StatelessWidget {
  final BackupMetadata backup;
  final ColorScheme cs;
  final TextTheme textTheme;
  final VoidCallback onRestore;
  final VoidCallback onDelete;

  const _BackupHistoryItem({
    required this.backup,
    required this.cs,
    required this.textTheme,
    required this.onRestore,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: cs.surfaceContainerHighest.withValues(alpha: 0.3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.3)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: cs.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(Icons.backup, color: cs.primary, size: 20),
        ),
        title: Text(
          DateFormat('dd MMM yyyy').format(backup.createdAt),
          style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${DateFormat('HH:mm').format(backup.createdAt)} • ${_formatSize(backup.sizeBytes)}',
          style: textTheme.bodySmall?.copyWith(
            color: cs.onSurface.withValues(alpha: 0.6),
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(
                Icons.cloud_download_outlined,
                color: cs.primary,
                size: 22,
              ),
              tooltip: 'Restore',
              onPressed: onRestore,
            ),
            IconButton(
              icon: Icon(Icons.delete_outline, color: cs.error, size: 22),
              tooltip: 'Hapus',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

const _googleLogoSvg =
    '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48"><path fill="#FFC107" d="M43.611,20.083H42V20H24v8h11.303c-1.649,4.657-6.08,8-11.303,8c-6.627,0-12-5.373-12-12c0-6.627,5.373-12,12-12c3.059,0,5.842,1.154,7.961,3.039l5.657-5.657C34.046,6.053,29.268,4,24,4C12.955,4,4,12.955,4,24c0,11.045,8.955,20,20,20c11.045,0,20-8.955,20-20C44,22.659,43.862,21.35,43.611,20.083z"/><path fill="#FF3D00" d="M6.306,14.691l6.571,4.819C14.655,15.108,18.961,12,24,12c3.059,0,5.842,1.154,7.961,3.039l5.657-5.657C34.046,6.053,29.268,4,24,4C16.318,4,9.656,8.337,6.306,14.691z"/><path fill="#4CAF50" d="M24,44c5.166,0,9.86-1.977,13.409-5.192l-6.19-5.238C29.211,35.091,26.715,36,24,36c-5.202,0-9.619-3.317-11.283-7.946l-6.522,5.025C9.505,39.556,16.227,44,24,44z"/><path fill="#1976D2" d="M43.611,20.083H42V20H24v8h11.303c-0.792,2.237-2.231,4.166-4.087,5.571c0.001-0.001,0.002-0.001,0.003-0.002l6.19,5.238C36.971,39.205,44,34,44,24C44,22.659,43.862,21.35,43.611,20.083z"/></svg>''';
