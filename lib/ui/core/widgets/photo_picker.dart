import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Row of picked photos with an "Add photo" button. Photos are resized on
/// the phone (max 1600px, JPEG 80%) so uploads stay small.
class PhotoPicker extends StatelessWidget {
  const PhotoPicker({super.key, required this.photos, required this.onChanged, this.max = 5, this.picker});

  final List<String> photos;
  final ValueChanged<List<String>> onChanged;
  final int max;

  /// Injectable for tests.
  final ImagePicker? picker;

  Future<void> _add(BuildContext context) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Take a photo'), onTap: () => Navigator.pop(sheet, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose from gallery'), onTap: () => Navigator.pop(sheet, ImageSource.gallery)),
        ]),
      ),
    );
    if (source == null) return;
    final p = picker ?? ImagePicker();
    final left = max - photos.length;
    final picked = source == ImageSource.gallery && left > 1
        ? await p.pickMultiImage(maxWidth: 1600, imageQuality: 80, limit: left)
        : [?await p.pickImage(source: source, maxWidth: 1600, imageQuality: 80)];
    if (picked.isEmpty) return;
    onChanged([...photos, ...picked.map((x) => x.path)].take(max).toList());
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (i, path) in photos.indexed)
          Stack(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.file(File(path), width: 64, height: 64, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.square(dimension: 64, child: Icon(Icons.image))),
            ),
            Positioned(
              top: -6,
              right: -6,
              child: IconButton(
                tooltip: 'Remove photo',
                visualDensity: VisualDensity.compact,
                icon: CircleAvatar(radius: 10, backgroundColor: scheme.inverseSurface, child: Icon(Icons.close, size: 12, color: scheme.onInverseSurface)),
                onPressed: () => onChanged([...photos]..removeAt(i)),
              ),
            ),
          ]),
        if (photos.length < max)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => _add(context),
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(border: Border.all(color: scheme.outline), borderRadius: BorderRadius.circular(8)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.add_a_photo_outlined, size: 20),
                Text('${photos.length}/$max', style: Theme.of(context).textTheme.labelSmall),
              ]),
            ),
          ),
      ],
    );
  }
}
