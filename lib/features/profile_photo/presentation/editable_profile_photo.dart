import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/error/error_reporter.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/person_tile.dart';
import '../domain/photo_processor.dart';
import '../profile_photo_di.dart';
import 'photo_crop_screen.dart';

/// Asks for a picture; null when the user cancelled.
typedef PhotoPicker = Future<Uint8List?> Function(ImageSource source);

/// The platform picker shrinks very large pictures, which keeps memory use low
/// and turns formats such as HEIC into JPEG.
const double _pickedMaxSide = 2048;

final photoPickerProvider = Provider<PhotoPicker>(
  (ref) => (source) async {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: _pickedMaxSide,
      maxHeight: _pickedMaxSide,
      requestFullMetadata: false,
    );
    return file?.readAsBytes();
  },
);

enum _PhotoAction { camera, gallery, remove }

/// The user's own avatar; tapping it takes, chooses or removes the photo.
class EditableProfilePhoto extends ConsumerStatefulWidget {
  const EditableProfilePhoto({
    super.key,
    required this.initial,
    required this.color,
    this.size = 64,
  });

  final String initial;
  final Color color;
  final double size;

  @override
  ConsumerState<EditableProfilePhoto> createState() =>
      _EditableProfilePhotoState();
}

class _EditableProfilePhotoState extends ConsumerState<EditableProfilePhoto> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      unawaited(_recoverLostPhoto());
    }
  }

  /// Android may close the app while the camera is open; the picture is then
  /// waiting here.
  Future<void> _recoverLostPhoto() async {
    try {
      final lost = await ImagePicker().retrieveLostData();
      final bytes = await lost.files?.firstOrNull?.readAsBytes();
      if (bytes != null) await _run(() => _cropAndSave(bytes));
    } on Object {
      // Nothing to recover.
    }
  }

  Future<void> _choose() async {
    final hasPhoto = ref.read(myPhotoPathProvider) != null;
    final action = await showModalBottomSheet<_PhotoAction>(
      context: context,
      backgroundColor: AppColors.white,
      builder: (context) {
        Widget option(IconData icon, String label, _PhotoAction action) =>
            ListTile(
              leading: Icon(
                icon,
                color: action == _PhotoAction.remove
                    ? AppColors.red
                    : AppColors.teal,
              ),
              title: Text(label),
              onTap: () => Navigator.of(context).pop(action),
            );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              option(
                Icons.photo_camera_outlined,
                'Take a photo',
                _PhotoAction.camera,
              ),
              option(
                Icons.photo_library_outlined,
                'Choose from gallery',
                _PhotoAction.gallery,
              ),
              if (hasPhoto)
                option(
                  Icons.delete_outline_rounded,
                  'Remove photo',
                  _PhotoAction.remove,
                ),
            ],
          ),
        );
      },
    );
    if (action == null || !mounted) return;
    await _run(() async {
      if (action == _PhotoAction.remove) {
        await ref.read(profilePhotoSyncProvider)?.remove();
        _requestUpload();
        return;
      }
      final bytes = await ref.read(photoPickerProvider)(
        action == _PhotoAction.camera
            ? ImageSource.camera
            : ImageSource.gallery,
      );
      if (bytes != null) await _cropAndSave(bytes);
    });
  }

  Future<void> _cropAndSave(Uint8List bytes) async {
    final picture = await decodeImageFromList(bytes);
    final (width, height) = (picture.width, picture.height);
    picture.dispose();
    if (!mounted) return;
    final crop = await Navigator.of(context, rootNavigator: true)
        .push<PhotoCrop>(
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) =>
                PhotoCropScreen(bytes: bytes, width: width, height: height),
          ),
        );
    if (crop == null) return;
    final photo = await compute(_process, (bytes, crop));
    if (!mounted) return;
    await ref.read(profilePhotoSyncProvider)?.replace(photo);
    _requestUpload();
  }

  void _requestUpload() {
    if (!mounted) return;
    ref.read(profilePhotoSchedulerProvider)?.requestSync(immediate: true);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || !mounted) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error, stack) {
      ref
          .read(errorReporterProvider)
          .report(error, stack, context: 'change profile photo');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AppFailure
                  ? error.userMessage
                  : 'That photo could not be used. Allow access or try '
                        'another one.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = ref.watch(myPhotoPathProvider);
    final photo = path == null
        ? null
        : ref.watch(photoBytesProvider(path)).value;
    return Semantics(
      button: true,
      label: 'Change profile photo',
      child: GestureDetector(
        key: const Key('change-photo'),
        onTap: _busy ? null : _choose,
        child: Stack(
          children: [
            PersonAvatar(
              initial: widget.initial,
              color: widget.color,
              size: widget.size,
              fontSize: widget.size * 0.38,
              photo: photo,
            ),
            if (_busy)
              const Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: CircularProgressIndicator(color: AppColors.white),
                ),
              ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.border),
                ),
                child: const Icon(
                  Icons.photo_camera_rounded,
                  size: 13,
                  color: AppColors.teal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

ProcessedPhoto _process((Uint8List, PhotoCrop) input) =>
    PhotoProcessor.process(input.$1, input.$2);
