import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers.dart';
import '../../theme/app_theme.dart';

/// Acción reutilizable para onboarding y chat. Mantiene el progreso local y
/// refresca el provider al terminar, de modo que ambas pantallas reflejen el
/// mismo estado del modelo.
class ModelDownloadAction extends ConsumerStatefulWidget {
  final String title;
  final String readyLabel;

  const ModelDownloadAction({
    super.key,
    this.title = 'Download Vector model',
    this.readyLabel = 'Vector model ready',
  });

  @override
  ConsumerState<ModelDownloadAction> createState() =>
      _ModelDownloadActionState();
}

class _ModelDownloadActionState extends ConsumerState<ModelDownloadAction> {
  double? _progress;
  String? _error;

  Future<void> _download() async {
    if (_progress != null) return;
    setState(() {
      _progress = 0;
      _error = null;
    });
    try {
      await ref.read(llamaServiceProvider).ensureModelDownloaded((value) {
        if (mounted) setState(() => _progress = value);
      });
      ref.invalidate(modelReadyProvider);
      if (mounted) setState(() => _progress = null);
    } catch (_) {
      if (mounted) {
        setState(() {
          _progress = null;
          _error = 'The model could not be downloaded. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(modelReadyProvider).valueOrNull == true;
    if (ready) {
      return Row(
        children: [
          const Icon(Icons.check_circle, color: AppColors.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(widget.readyLabel)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FilledButton.icon(
          onPressed: _download,
          icon: const Icon(Icons.download_outlined),
          label: Text(_progress == null ? widget.title : 'Downloading…'),
        ),
        if (_progress != null) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(value: _progress),
          const SizedBox(height: 4),
          Text('${(_progress! * 100).round()}%'),
        ],
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Colors.redAccent)),
      ],
    );
  }
}
