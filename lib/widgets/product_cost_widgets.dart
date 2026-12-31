import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/product_data_provider.dart';
import '../services/product_cost_lock.dart';
import '../theme/app_glass_dialog.dart';
import '../theme/app_theme.dart';

/// A COST value. Locked: a lock icon and dots. Tapping it opens the password dialog.
/// Unlocked: the value. An empty value shows "-" in both states, because there is nothing to hide.
class CostValue extends ConsumerWidget {
  const CostValue({super.key, required this.value, this.style});

  /// Formatted value, or null when the file has no value.
  final String? value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = isCostUnlockedNow(ref.watch(costUnlockProvider));
    if (unlocked || value == null) {
      return Text(value ?? '-', style: style);
    }
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.dense),
      onTap: () => showCostPasswordDialog(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline_rounded, size: 16, color: AppColors.muted),
            const SizedBox(width: 6),
            Text('••••', style: style ?? const TextStyle(letterSpacing: 2, color: AppColors.muted)),
          ],
        ),
      ),
    );
  }
}

/// Opens the COST password dialog. Returns true when COST was unlocked.
Future<bool> showCostPasswordDialog(BuildContext context) async {
  final unlocked = await showGlassDialog<bool>(
    context: context,
    builder: (_) => const CostPasswordDialog(),
  );
  return unlocked == true;
}

class CostPasswordDialog extends ConsumerStatefulWidget {
  const CostPasswordDialog({super.key});

  @override
  ConsumerState<CostPasswordDialog> createState() => _CostPasswordDialogState();
}

class _CostPasswordDialogState extends ConsumerState<CostPasswordDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final attempts = ref.read(costAttemptProvider.notifier);
    switch (attempts.submit(_controller.text)) {
      case CostCheck.unlocked:
        ref.read(costUnlockProvider.notifier).unlock();
        Navigator.of(context).pop(true);
      case CostCheck.wrong:
        _controller.clear();
        setState(() => _error = 'Incorrect password. COST stays locked.');
      case CostCheck.blocked:
        final seconds = (attempts.lockoutRemaining()?.inSeconds ?? 0) + 1;
        _controller.clear();
        setState(() => _error = 'Too many wrong attempts. Try again in $seconds seconds.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.dense),
      borderSide: const BorderSide(color: AppColors.outline),
    );
    return GlassDialogSurface(
      header: GlassDialogHeader(
        title: const Text('Unlock COST', style: GlassDialogHeader.titleStyle),
        caption: 'Enter the password to show COST values',
        onClose: () => Navigator.of(context).pop(false),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            obscureText: _obscure,
            enableSuggestions: false,
            autocorrect: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Password',
              enabledBorder: border,
              focusedBorder: border.copyWith(borderSide: const BorderSide(color: AppColors.brand)),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                icon: Icon(
                  _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: 20,
                  color: AppColors.muted,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: AppColors.error, fontSize: 13)),
          ],
        ],
      ),
      actions: [
        GlassSecondaryButton(label: 'Cancel', onPressed: () => Navigator.of(context).pop(false)),
        GlassPrimaryButton(label: 'Unlock', onPressed: _submit),
      ],
    );
  }
}
