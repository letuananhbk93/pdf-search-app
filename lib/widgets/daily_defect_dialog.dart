import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/daily_defect.dart';
import '../services/api_service.dart';
import '../services/daily_defect_photos.dart';
import '../theme/app_glass_dialog.dart';
import '../theme/app_theme.dart';

/// Opens the Daily defect form. Returns true when a defect was saved.
Future<bool?> showDailyDefectDialog(BuildContext context) {
  return showGlassDialog<bool>(
    context: context,
    builder: (context) => const DailyDefectDialog(),
  );
}

class DailyDefectDialog extends StatefulWidget {
  const DailyDefectDialog({super.key});

  @override
  State<DailyDefectDialog> createState() => _DailyDefectDialogState();
}

class _DailyDefectDialogState extends State<DailyDefectDialog> {
  final _formKey = GlobalKey<FormState>();
  final _productController = TextEditingController();
  final _poController = TextEditingController();
  final _dateController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _picker = ImagePicker();

  late DateTime _date;
  String? _supplier;
  final List<Uint8List> _photos = [];
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
    _dateController.text = formatDefectDate(_date);
  }

  @override
  void dispose() {
    _productController.dispose();
    _poController.dispose();
    _dateController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) return 'Please enter $label';
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _date = picked;
      _dateController.text = formatDefectDate(picked);
    });
  }

  Future<void> _addPhotos({required bool fromCamera}) async {
    final List<XFile> picked;
    if (fromCamera) {
      final shot = await _picker.pickImage(source: ImageSource.camera);
      picked = shot == null ? [] : [shot];
    } else {
      picked = await _picker.pickMultiImage();
    }
    if (picked.isEmpty) return;
    try {
      for (final file in picked) {
        if (_photos.length >= dailyDefectMaxPhotos) break;
        _photos.add(await prepareDefectPhoto(await file.readAsBytes()));
      }
      if (!mounted) return;
      setState(() {});
    } on FormatException {
      if (!mounted) return;
      setState(() => _error = 'One of the photos could not be read.');
    }
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiService().createDailyDefect(
        fields: {
          'product_name': _productController.text.trim(),
          'po': _poController.text.trim(),
          'date': isoDefectDate(_date),
          'supplier': _supplier!,
          'description': _descriptionController.text.trim(),
        },
        photos: List<Uint8List>.of(_photos),
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      // Keep the entered data so the user can retry
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canAddPhotos = !_saving && _photos.length < dailyDefectMaxPhotos;
    return GlassDialogSurface(
      header: GlassDialogHeader(
        title: const Text('Daily defect', style: GlassDialogHeader.titleStyle),
        onClose: () => Navigator.pop(context),
      ),
      body: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _productController,
              enabled: !_saving,
              decoration: const InputDecoration(labelText: 'Product name'),
              validator: (value) => _required(value, 'product name'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _poController,
              enabled: !_saving,
              decoration: const InputDecoration(labelText: 'PO'),
              validator: (value) => _required(value, 'PO'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dateController,
              readOnly: true,
              enabled: !_saving,
              decoration: const InputDecoration(labelText: 'Date', suffixIcon: Icon(Icons.calendar_today_rounded)),
              onTap: _pickDate,
              validator: (value) => _required(value, 'date'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _supplier,
              decoration: const InputDecoration(labelText: 'Supplier'),
              items: [
                for (final name in dailyDefectSuppliers) DropdownMenuItem(value: name, child: Text(name)),
              ],
              onChanged: _saving ? null : (value) => setState(() => _supplier = value),
              validator: (value) => value == null ? 'Please choose a supplier' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionController,
              enabled: !_saving,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Defect description', alignLabelWithHint: true),
              validator: (value) => _required(value, 'defect description'),
            ),
            const SizedBox(height: 16),
            Text(
              'Defect photos (${_photos.length}/$dailyDefectMaxPhotos)',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.muted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < _photos.length; i++)
                  _PhotoTile(
                    bytes: _photos[i],
                    onRemove: _saving ? null : () => setState(() => _photos.removeAt(i)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: canAddPhotos ? () => _addPhotos(fromCamera: true) : null,
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Camera'),
                ),
                OutlinedButton.icon(
                  onPressed: canAddPhotos ? () => _addPhotos(fromCamera: false) : null,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Add photos'),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            ],
          ],
        ),
      ),
      actions: [
        GlassSecondaryButton(
          label: 'Cancel',
          onPressed: _saving ? () {} : () => Navigator.pop(context),
        ),
        GlassPrimaryButton(
          label: _saving ? 'Saving...' : 'Save',
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.bytes, required this.onRemove});

  final Uint8List bytes;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.dense),
          child: Image.memory(bytes, width: 72, height: 72, fit: BoxFit.cover),
        ),
        Positioned(
          top: -8,
          right: -8,
          child: IconButton(
            tooltip: 'Remove photo',
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(backgroundColor: AppColors.surface),
            icon: const Icon(Icons.close_rounded, size: 16, color: AppColors.ink),
            onPressed: onRemove,
          ),
        ),
      ],
    );
  }
}
