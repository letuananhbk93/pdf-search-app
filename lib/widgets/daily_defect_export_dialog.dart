import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../models/daily_defect.dart';
import '../services/api_service.dart';
import '../theme/app_glass_dialog.dart';
import '../theme/app_theme.dart';

/// Opens the export pop-up: choose a date range, then save the .xlsx.
Future<void> showDailyDefectExportDialog(BuildContext context) {
  return showGlassDialog<void>(
    context: context,
    builder: (context) => const DailyDefectExportDialog(),
  );
}

class DailyDefectExportDialog extends StatefulWidget {
  const DailyDefectExportDialog({super.key});

  @override
  State<DailyDefectExportDialog> createState() => _DailyDefectExportDialogState();
}

class _DailyDefectExportDialogState extends State<DailyDefectExportDialog> {
  final _fromController = TextEditingController();
  final _toController = TextEditingController();

  late DateTime _from;
  late DateTime _to;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _from = DateTime(now.year, now.month, now.day);
    _to = _from;
    _fromController.text = formatDefectDate(_from);
    _toController.text = formatDefectDate(_to);
  }

  @override
  void dispose() {
    _fromController.dispose();
    _toController.dispose();
    super.dispose();
  }

  Future<DateTime?> _pick(DateTime initial) {
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
  }

  Future<void> _pickFrom() async {
    final picked = await _pick(_from);
    if (picked == null) return;
    setState(() {
      _from = picked;
      _fromController.text = formatDefectDate(picked);
    });
  }

  Future<void> _pickTo() async {
    final picked = await _pick(_to);
    if (picked == null) return;
    setState(() {
      _to = picked;
      _toController.text = formatDefectDate(picked);
    });
  }

  Future<void> _download() async {
    if (_busy) return;
    if (_from.isAfter(_to)) {
      setState(() => _message = '"From" must be on or before "To".');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final bytes = await ApiService().exportDailyDefects(from: _from, to: _to);
      final today = isoDefectDate(DateTime.now());
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Daily defect report',
        fileName: 'Daily_Defect_$today.xlsx',
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        bytes: bytes,
      );
      if (!mounted) return;
      if (path == null) {
        // Save was cancelled, so stay on the pop-up
        setState(() => _busy = false);
        return;
      }
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Daily defect Excel downloaded'), backgroundColor: Colors.green),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassDialogSurface(
      header: GlassDialogHeader(
        title: const Text('Download Daily defect', style: GlassDialogHeader.titleStyle),
        onClose: () => Navigator.pop(context),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _fromController,
                  readOnly: true,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: 'From', suffixIcon: Icon(Icons.calendar_today_rounded)),
                  onTap: _pickFrom,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _toController,
                  readOnly: true,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: 'To', suffixIcon: Icon(Icons.calendar_today_rounded)),
                  onTap: _pickTo,
                ),
              ),
            ],
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!, style: const TextStyle(color: AppColors.error)),
          ],
        ],
      ),
      actions: [
        GlassSecondaryButton(label: 'Cancel', onPressed: () => Navigator.pop(context)),
        GlassPrimaryButton(
          label: _busy ? 'Downloading...' : 'Download',
          onPressed: _busy ? null : _download,
        ),
      ],
    );
  }
}
