import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:side_effect_tracker/data/ai_consent_storage.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/medicine_photo.dart';
import 'package:side_effect_tracker/widgets/ai_consent.dart';

typedef PickPhoto = Future<Uint8List?> Function(ImageSource source);

/// Camera or gallery. Made smaller: the text stays readable and the upload is short.
Future<Uint8List?> pickPhotoFromDevice(ImageSource source) async {
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 85,
  );
  return file?.readAsBytes();
}

/// "Add from a photo": photo -> names read -> the user confirms -> added.
class MedicinePhotoButton extends StatefulWidget {
  const MedicinePhotoButton({
    super.key,
    required this.api,
    required this.onAdd,
    this.pickPhoto = pickPhotoFromDevice,
  });

  final ApiClient api;

  /// The medicines the user chose (with their database names).
  final ValueChanged<List<String>> onAdd;
  final PickPhoto pickPhoto;

  @override
  State<MedicinePhotoButton> createState() => _MedicinePhotoButtonState();
}

class _MedicinePhotoButtonState extends State<MedicinePhotoButton> {
  bool _reading = false;

  Future<void> _start() async {
    // A photo can only be read with AI; without permission, ask first.
    var allowed = await AiConsentStorage().isAllowed();
    if (!allowed && mounted) allowed = await askAiConsent(context);
    if (!allowed) {
      _say('Photos are read with AI. You can also type the name.');
      return;
    }
    if (!mounted) return;
    final source = await _askSource();
    if (source == null) return;

    final Uint8List? photo;
    try {
      photo = await widget.pickPhoto(source);
    } on PlatformException {
      _say('The camera or the gallery could not be opened.');
      return;
    }
    if (photo == null || !mounted) return;

    setState(() => _reading = true);
    var items = const <PhotoMedicine>[];
    String? error;
    try {
      items = await widget.api.readMedicinePhoto(photo);
    } on ApiException catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    setState(() => _reading = false);
    if (error != null) {
      _say(error);
    } else if (items.isEmpty) {
      _say('No medicine name could be read. Try a sharper photo of the front '
          'of the box.');
    } else {
      await _confirm(items);
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<ImageSource?> _askSource() => showModalBottomSheet<ImageSource>(
        context: context,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
            ],
          ),
        ),
      );

  Future<void> _confirm(List<PhotoMedicine> items) async {
    final chosen = await showDialog<List<String>>(
      context: context,
      builder: (_) => _ConfirmDialog(items: items),
    );
    if (chosen != null && chosen.isNotEmpty && mounted) widget.onAdd(chosen);
  }

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      key: const Key('medicinePhotoButton'),
      onPressed: _reading ? null : _start,
      icon: _reading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.photo_camera_outlined),
      label: Text(_reading ? 'Reading the photo...' : 'Add from a photo'),
    );
  }
}

/// Shows the names that were read. Names found in the database are ticked; similar names
/// are not, because they can be other medicines.
class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({required this.items});

  final List<PhotoMedicine> items;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  late final Set<String> _chosen = {
    for (final item in widget.items)
      if (item.drug != null) item.drug!,
  };

  Widget _choice(String name, String subtitle) => CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(name),
        subtitle: Text(subtitle),
        value: _chosen.contains(name),
        onChanged: (on) => setState(
            () => (on ?? false) ? _chosen.add(name) : _chosen.remove(name)),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Is this your medicine?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Compare it with the box. A photo can be misread.'),
            const SizedBox(height: 8),
            for (final item in widget.items) ...[
              if (item.drug != null)
                _choice(item.drug!, 'On the box: ${item.readText}')
              else ...[
                Text('${item.readText}: not found in the drug database.'),
                for (final name in item.suggestions)
                  _choice(name, 'Similar name, can be another medicine'),
              ],
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _chosen.isEmpty
              ? null
              : () => Navigator.pop(context, _chosen.toList()),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
