import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mengaji/core/responsive/layout_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TasbihPage extends ConsumerStatefulWidget {
  final bool isEmbedded;
  const TasbihPage({super.key, this.isEmbedded = false});

  @override
  ConsumerState<TasbihPage> createState() => _TasbihPageState();
}

class _TasbihPageState extends ConsumerState<TasbihPage>
    with SingleTickerProviderStateMixin {
  int _count = 0;
  int _target = 33;
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      lowerBound: 0.0,
      upperBound: 0.1,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (mounted) {
        setState(() {
          _count = prefs.getInt('tasbih_current_count') ?? 0;
          _target = prefs.getInt('tasbih_current_target') ?? 33;
        });
      }
    } catch (_) {}
  }

  Future<void> _savePreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('tasbih_current_count', _count);
      await prefs.setInt('tasbih_current_target', _target);
    } catch (_) {}
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _increment() {
    // Jika sudah mencapai target (dan bukan mode infinity), berikan notifikasi saja
    if (_target <= 100 && _count >= _target) {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.click);
      _animController.forward().then((_) => _animController.reverse());
      return;
    }

    setState(() {
      _count++;
    });
    _savePreferences();

    if (_target <= 100 && _count == _target) {
      HapticFeedback.heavyImpact();
      SystemSound.play(SystemSoundType.click);
    } else {
      HapticFeedback.mediumImpact();
    }

    _animController.forward().then((_) => _animController.reverse());
  }

  void _reset() {
    HapticFeedback.selectionClick();
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset Tasbih'),
        content: const Text('Apakah Anda yakin ingin mereset hitungan?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              setState(() {
                _count = 0;
              });
              _savePreferences();
              Navigator.pop(context);
            },
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }

  void _setTarget(int value) {
    setState(() {
      _target = value;
    });
    _savePreferences();
    Navigator.pop(context);
  }

  void _showManualTargetDialog() {
    final controller = TextEditingController(
      text: _target <= 100 ? '$_target' : '',
    );
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Atur Target Manual'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Jumlah Target',
            hintText: 'Masukkan angka (misal: 100)',
            border: OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final value = int.tryParse(controller.text);
              if (value != null && value > 0) {
                Navigator.pop(context); // Close dialog
                setState(() {
                  _target = value;
                });
                _savePreferences();
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _showTargetDialog() {
    showModalBottomSheet<void>(
      context: context,
      constraints: const BoxConstraints(maxWidth: 480),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Atur Target',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.circle_outlined),
                  title: const Text('33x'),
                  onTap: () => _setTarget(33),
                  selected: _target == 33,
                ),
                ListTile(
                  leading: const Icon(Icons.circle_outlined),
                  title: const Text('99x'),
                  onTap: () => _setTarget(99),
                  selected: _target == 99,
                ),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Manual'),
                  onTap: () {
                    Navigator.pop(context); // Close bottom sheet
                    _showManualTargetDialog();
                  },
                  selected: _target != 33 && _target != 99 && _target <= 100,
                ),
                ListTile(
                  leading: const Icon(Icons.all_inclusive),
                  title: const Text('Tanpa Batas (Infinity)'),
                  onTap: () => _setTarget(999999),
                  selected: _target > 100,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    Widget buildTargetChip() {
      return GestureDetector(
        onTap: _showTargetDialog,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.track_changes_outlined, size: 16, color: cs.primary),
              const SizedBox(width: 8),
              Text(
                'Target: ${_target > 100 ? '∞' : _target}',
                style: textTheme.labelLarge?.copyWith(
                  color: cs.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.arrow_drop_down, size: 18, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      );
    }

    Widget buildTasbihCircle(double diameter) {
      final ringDiameter = diameter - 20;
      final isCompactCircle = diameter < 230;
      return GestureDetector(
        onTap: _increment,
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: Container(
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cs.surfaceContainerHighest,
              boxShadow: [
                BoxShadow(
                  color: cs.primary.withValues(alpha: 0.2),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: cs.shadow.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [cs.surfaceContainerLow, cs.surfaceContainerHigh],
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Progress Indicator Ring
                SizedBox(
                  width: ringDiameter,
                  height: ringDiameter,
                  child: CircularProgressIndicator(
                    value: _target > 100
                        ? null
                        : (_count % _target == 0 && _count > 0
                              ? 1.0
                              : (_count % _target) / _target),
                    strokeWidth: isCompactCircle ? 10 : 12,
                    strokeCap: StrokeCap.round,
                    backgroundColor: cs.outlineVariant.withValues(alpha: 0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
                  ),
                ),
                // Count Text
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_target <= 100 && _count >= _target)
                      Text(
                        'Target\nTercapai',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          fontSize: isCompactCircle ? 26 : 32,
                          fontWeight: FontWeight.bold,
                          color: cs.primary,
                        ),
                      )
                    else
                      Text(
                        '$_count',
                        style: GoogleFonts.outfit(
                          fontSize: isCompactCircle ? 56 : 72,
                          fontWeight: FontWeight.bold,
                          color: cs.primary,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final content = LayoutBuilder(
      builder: (context, constraints) {
        final useSplit =
            constraints.maxWidth >= 700 &&
            (constraints.maxHeight < 760 || constraints.maxWidth >= 840);

        if (useSplit) {
          final double diameter = math
              .min(constraints.maxHeight - 56, 300.0)
              .clamp(200.0, 300.0);

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 5,
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tasbih Digital',
                              style: textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Ketuk lingkaran di samping untuk menambah hitungan dzikir.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Wrap(
                              spacing: 12,
                              runSpacing: 12,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                buildTargetChip(),
                                FilledButton.tonalIcon(
                                  onPressed: _reset,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Reset'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      flex: 5,
                      child: Center(child: buildTasbihCircle(diameter)),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final double diameter = math
            .min(constraints.maxWidth - 64, constraints.maxHeight - 210)
            .clamp(200.0, 280.0);
        final double verticalGap = constraints.maxHeight < 640 ? 20 : 40;

        return Stack(
          children: [
            Positioned.fill(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    vertical: 24,
                    horizontal: 16,
                  ),
                  physics: const BouncingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: LayoutTokens.maxFormWidth,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        buildTargetChip(),
                        SizedBox(height: verticalGap),
                        buildTasbihCircle(diameter),
                        SizedBox(height: verticalGap),
                        Text(
                          'Ketuk lingkaran untuk bertasbih',
                          style: textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (widget.isEmbedded)
              Positioned(
                top: 16,
                right: 16,
                child: FilledButton.tonal(
                  onPressed: _reset,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.refresh),
                      SizedBox(width: 8),
                      Text('Reset'),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );

    if (widget.isEmbedded) {
      return content; // Tanpa Scaffold
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasbih Digital'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _reset,
            tooltip: 'Reset',
          ),
        ],
      ),
      body: content,
    );
  }
}
