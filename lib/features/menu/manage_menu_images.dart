import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/images/food_image_source.dart';
import '../../core/images/image_upload_validation.dart';
import '../../core/logging/app_diagnostics.dart';
import '../../core/network/foodsetu_endpoint.dart';
import '../../core/session/connectivity_state.dart';
import '../../core/session/network_link_provider.dart';
import '../../core/session/session_controller.dart';
import '../../design/food_image.dart';
import '../../design/kitchenflow_pulse.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';
import 'menu_image_widgets.dart';
import 'menu_images.dart';

class ManageMenuImages extends ConsumerStatefulWidget {
  const ManageMenuImages({super.key, required this.menuId, required this.name});

  final int menuId;
  final String name;

  @override
  ConsumerState<ManageMenuImages> createState() => _ManageMenuImagesState();
}

class _ManageMenuImagesState extends ConsumerState<ManageMenuImages> {
  static const _picker = MethodChannel('kitchenflow/menu_photos');
  CancelToken? _pending;
  bool _picking = false;
  bool _uploading = false;
  bool _refreshing = false;
  double? _progress;
  String? _message;
  late final int _generation = ref.read(productionSessionProvider).generation;

  bool get _current {
    if (!mounted) return false;
    final session = ref.read(productionSessionProvider);
    return session.isVerified && session.generation == _generation;
  }

  @override
  void dispose() {
    _pending?.cancel();
    super.dispose();
  }

  void _refresh() => ref.invalidate(menuGalleryProvider(widget.menuId));

  Future<void> _change(
    Future<List<MenuImage>> Function(CancelToken) request, {
    bool uploading = false,
  }) async {
    if (!_current || _pending != null) return;
    final token = CancelToken();
    setState(() {
      _pending = token;
      _uploading = uploading;
      _message = null;
    });
    try {
      await request(token);
      if (_current) setState(() => _message = 'Gallery updated.');
    } on AppFailure catch (failure) {
      if (_current) {
        setState(
          () => _message = switch (failure.kind) {
            FailureKind.conflict || FailureKind.staleRevision => 'The gallery changed. Check the latest photos before trying again.',
            FailureKind.transport ||
            FailureKind.receiveTimeout ||
            FailureKind.sendTimeout ||
            FailureKind.connectionTimeout ||
            FailureKind.server ||
            FailureKind.invalidResponse ||
            FailureKind.unexpected =>
              '${failure.userMessage} Check the latest photos before trying again.',
            FailureKind.payloadTooLarge when uploading =>
              'The server rejected the photo upload because it was too large.',
            FailureKind.validation when uploading => 'The server rejected the selected photos. Check the file type and size.',
            _ => failure.userMessage ?? 'The image operation was interrupted.',
          },
        );
      }
    } catch (_) {
      if (_current) {
        setState(
          () => _message = 'The gallery update could not be confirmed. Check the latest photos before trying again.',
        );
      }
    } finally {
      if (_current) {
        setState(() => _refreshing = true);
        try {
          final galleryRefresh = ref.refresh(
            menuGalleryProvider(widget.menuId).future,
          );
          await galleryRefresh;
        } catch (_) {
          if (_current) {
            setState(() {
              _message =
                  '${_message ?? 'The gallery could not be refreshed.'} Use Try again to reload the gallery.';
            });
          }
        }
      }
      if (mounted) {
        setState(() {
          _pending = null;
          _progress = null;
          _uploading = false;
          _refreshing = false;
        });
      }
    }
  }

  void _uploadProgress(CancelToken token, int sent, int total) {
    if (_current &&
        identical(_pending, token) &&
        !token.isCancelled &&
        !_refreshing &&
        total > 0) {
      setState(() => _progress = (sent / total).clamp(0.0, 1.0));
    }
  }

  Future<void> _pick(int slots, [MenuImage? replacement]) async {
    if (_picking || _pending != null || slots < 1) return;
    setState(() {
      _picking = true;
      _message = null;
    });
    try {
      reportPhotoSelection('picker_opened');
      final selected = await _picker
          .invokeListMethod<Object?>('pick', replacement == null)
          .timeout(
            const Duration(minutes: 3),
            onTimeout: () {
              unawaited(_cancelPicker());
              throw TimeoutException('The photo picker did not finish');
            },
          );
      reportPhotoSelection('picker_returned', count: selected?.length ?? 0);
      if (!_current || selected == null || selected.isEmpty) return;
      if (selected.length > slots ||
          (replacement != null && selected.length != 1)) {
        setState(() => _message = 'Available photo slots: $slots.');
        return;
      }
      final files = <MenuPhoto>[];
      for (final entry in selected) {
        if (entry case {
          'name': final String name,
          'mime': final String mime,
          'bytes': final Uint8List bytes,
        }) {
          final issue = await validateMenuImage(
            filename: name,
            mimeType: mime,
            bytes: bytes,
            maxDecodedPixels: 12000000,
          ).timeout(const Duration(seconds: 15));
          if (!_current) return;
          if (issue != null) {
            setState(
              () => _message = switch (issue) {
                ImageUploadIssue.decodeBudgetExceeded =>
                  'Choose a photo with no more than 12 megapixels.',
                ImageUploadIssue.fileTooLarge =>
                  'Choose photos up to 5 MB each.',
                ImageUploadIssue.emptyFile || ImageUploadIssue.corruptImage =>
                  'A selected photo could not be opened. Choose another photo.',
                _ => 'Choose a valid JPEG or PNG photo.',
              },
            );
            return;
          }
          files.add((name: name, mimeType: mime, bytes: bytes));
        } else {
          setState(() => _message = 'The selected photo could not be read.');
          return;
        }
      }
      if (!mounted) return;
      reportPhotoSelection('preview_opened', count: files.length);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) =>
            _PhotoPreview(photos: files, replacing: replacement != null),
      );
      if (confirmed != true || !_current) return;
      reportPhotoSelection('preview_confirmed', count: files.length);
      final repository = ref.read(menuImagesRepositoryProvider);
      await _change(
        (cancel) => replacement == null
            ? repository.upload(
                widget.menuId,
                files,
                (sent, total) => _uploadProgress(cancel, sent, total),
                cancel: cancel,
              )
            : repository.replace(
                replacement,
                files.single,
                (sent, total) => _uploadProgress(cancel, sent, total),
                cancel: cancel,
              ),
        uploading: true,
      );
    } on TimeoutException {
      if (_current) {
        setState(
          () => _message =
              'Opening the photos took too long. Try choosing them again.',
        );
      }
    } on MissingPluginException {
      if (_current) {
        setState(() => _message = 'Photo selection is available on Android.');
      }
    } on PlatformException catch (failure) {
      if (_current) {
        setState(
          () => _message = switch (failure.code) {
            'photo_too_large' => 'Choose photos up to 5 MB each.',
            'too_many_photos' => 'Choose up to 10 photos.',
            'unsupported_photo' => 'Choose JPEG or PNG photos.',
            'picker_busy' =>
              'Finish or cancel the current photo selection first.',
            _ => 'Could not open the selected photos.',
          },
        );
      }
    } catch (_) {
      if (_current) {
        setState(() => _message = 'The selected photos could not be prepared.');
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _cancelPicker() async {
    try {
      await _picker.invokeMethod<void>('cancelPick');
    } on PlatformException {
      // The timed-out picker result will be ignored.
    } on MissingPluginException {
      // Photo selection is only available on Android.
    }
  }

  Future<void> _editAlt(MenuImage image) async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _AltTextDialog(image.altText),
    );
    if (value == null || !_current) return;
    await _change(
      (cancel) => ref
          .read(menuImagesRepositoryProvider)
          .editAlt(image, value, cancel: cancel),
    );
  }

  Future<void> _delete(MenuImage image) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this image?'),
        content: Text(
          image.isCover
              ? 'The next image becomes the cover if another image remains.'
              : 'This photo will be removed from the gallery.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true || !_current) return;
    await _change(
      (cancel) =>
          ref.read(menuImagesRepositoryProvider).delete(image, cancel: cancel),
    );
  }

  Future<void> _reorder(List<MenuImage> images) async {
    final order = [...images];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Reorder images'),
          content: SizedBox(
            width: 420,
            height: 280,
            child: ReorderableListView(
              onReorderItem: (from, to) => update(() {
                final image = order.removeAt(from);
                order.insert(to, image);
              }),
              children: [
                for (final image in order)
                  ListTile(
                    key: ValueKey(image.id),
                    leading: MenuPhotoView(image, width: 48, height: 40),
                    title: Text(
                      image.altText.isEmpty
                          ? 'Image ${image.position}'
                          : image.altText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save order'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !_current) return;
    await _change(
      (cancel) => ref
          .read(menuImagesRepositoryProvider)
          .reorder(widget.menuId, order, cancel: cancel),
    );
  }

  void _view(MenuImage image) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Menu image')),
          body: SafeArea(
            child: Center(
              child: InteractiveViewer(
                child: MenuPhotoView(
                  image,
                  variant: MenuImageVariant.full,
                  fit: BoxFit.contain,
                  showRetry: true,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(productionSessionProvider);
    final offline =
        ref.watch(networkLinkProvider).asData?.value == NetworkLink.unavailable;
    final enabled =
        session.isVerified && session.generation == _generation && !offline;
    final writable = canManageMenuImages(ref);
    final gallery = enabled
        ? ref.watch(menuGalleryProvider(widget.menuId))
        : null;
    final images = gallery?.asData?.value;
    final busy = _picking || _pending != null;
    final failure = gallery?.error;
    return Scaffold(
      appBar: AppBar(title: Text(writable ? 'Manage images' : 'Menu images')),
      bottomNavigationBar: enabled && (busy || _message != null)
          ? SafeArea(
              top: false,
              child: Material(
                color: Theme.of(context).colorScheme.surfaceContainer,
                child: Padding(
                  padding: const EdgeInsets.all(LayoutTokens.medium),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_refreshing)
                        const KitchenFlowPulse(
                          message: 'Checking the gallery…',
                          compact: true,
                        )
                      else if (_uploading && _progress != 1) ...[
                        Text(
                          _progress == null
                              ? 'Starting upload…'
                              : 'Uploading photos · ${(_progress! * 100).floor()}%',
                        ),
                        const SizedBox(height: LayoutTokens.tight),
                        LinearProgressIndicator(
                          value: _progress,
                          semanticsLabel: 'Photo upload progress',
                        ),
                      ] else if (_pending != null || _picking)
                        KitchenFlowPulse(
                          message: _uploading
                              ? 'Processing images…'
                              : _picking
                              ? 'Preparing photos…'
                              : 'Updating gallery…',
                          compact: true,
                        ),
                      if (_message case final message?)
                        Semantics(liveRegion: true, child: Text(message)),
                    ],
                  ),
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.all(LayoutTokens.medium),
              children: [
                if (!enabled)
                  PrototypeState.error(
                    title: offline
                        ? 'You’re offline'
                        : 'Image access unavailable',
                    detail: offline
                        ? 'Reconnect to see the gallery.'
                        : 'Sign in to view menu images.',
                    action: null,
                  )
                else ...[
                  Text(
                    widget.name,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (gallery!.isLoading)
                    const FoodImage(loading: true, aspectRatio: 16 / 9)
                  else if (images == null)
                    PrototypeState.error(
                      title: 'Gallery unavailable',
                      detail: failure is AppFailure
                          ? failure.userMessage ?? 'Refresh to try again.'
                          : 'Refresh to try again.',
                      action: FilledButton(
                        onPressed: _refresh,
                        child: const Text('Try again'),
                      ),
                    )
                  else ...[
                    const SizedBox(height: LayoutTokens.small),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: LayoutTokens.small,
                      children: [
                        Text('${images.length} of 10 images'),
                        if (writable)
                          FilledButton.icon(
                            onPressed:
                                busy || images.length >= maxImagesPerMenuItem
                                ? null
                                : () =>
                                      _pick(remainingImageSlots(images.length)),
                            icon: const Icon(
                              Icons.add_photo_alternate_outlined,
                            ),
                            label: const Text('Add photos'),
                          ),
                        if (writable && images.length > 1)
                          TextButton(
                            onPressed: busy ? null : () => _reorder(images),
                            child: const Text('Reorder'),
                          ),
                      ],
                    ),
                    if (images.isEmpty)
                      const PrototypeState.empty(
                        title: 'No images yet',
                        detail: 'The menu uses its branded placeholder.',
                        icon: Icons.restaurant_outlined,
                      ),
                    for (final image in images)
                      Padding(
                        padding: const EdgeInsets.only(top: LayoutTokens.small),
                        child: PrototypeCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              InkWell(
                                onTap: () => _view(image),
                                child: MenuPhotoView(image, showRetry: true),
                              ),
                              const SizedBox(height: LayoutTokens.tight),
                              Text(
                                image.isCover
                                    ? 'Cover image'
                                    : 'Image ${image.position}',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              if (image.altText.isNotEmpty) Text(image.altText),
                              if (writable)
                                Wrap(
                                  children: [
                                    TextButton(
                                      onPressed: busy || image.isCover
                                          ? null
                                          : () => _change(
                                              (cancel) => ref
                                                  .read(
                                                    menuImagesRepositoryProvider,
                                                  )
                                                  .cover(image, cancel: cancel),
                                            ),
                                      child: const Text('Set as cover'),
                                    ),
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => _editAlt(image),
                                      child: const Text('Edit alt text'),
                                    ),
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => _pick(1, image),
                                      child: const Text('Replace'),
                                    ),
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => _delete(image),
                                      child: const Text('Delete'),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.photos, required this.replacing});

  final List<MenuPhoto> photos;
  final bool replacing;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Padding(
        padding: const EdgeInsets.all(LayoutTokens.medium),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              replacing ? 'Preview replacement' : 'Preview photos',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: LayoutTokens.small),
            Flexible(
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: LayoutTokens.small,
                  runSpacing: LayoutTokens.small,
                  children: [
                    for (var index = 0; index < photos.length; index++)
                      FoodImage(
                        source: MemoryFoodImage(photos[index].bytes),
                        width: 96,
                        height: 80,
                        semanticLabel: 'Selected photo ${index + 1}',
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: LayoutTokens.small),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: LayoutTokens.small,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(replacing ? 'Replace' : 'Upload'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AltTextDialog extends StatefulWidget {
  const _AltTextDialog(this.initialValue);
  final String initialValue;

  @override
  State<_AltTextDialog> createState() => _AltTextDialogState();
}

class _AltTextDialogState extends State<_AltTextDialog> {
  late final _text = TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valid = utf8.encode(_text.text).length <= 250;
    return AlertDialog(
      title: const Text('Edit alternative text'),
      content: TextField(
        controller: _text,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: 'Image description',
          errorText: valid ? null : 'Use at most 250 UTF-8 bytes.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: valid && _text.text != widget.initialValue
              ? () => Navigator.pop(context, _text.text)
              : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
