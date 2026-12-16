import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../state/farm_cubit.dart';

/// Rounded cow photo with a placeholder when there is no photo (or offline).
class CowPhoto extends StatefulWidget {
  const CowPhoto({
    super.key,
    required this.photoRef,
    this.size = 56,
    this.bytes,
  });

  final String? photoRef;
  final double size;

  /// Freshly picked photo (shown before saving).
  final Uint8List? bytes;

  @override
  State<CowPhoto> createState() => _CowPhotoState();
}

class _CowPhotoState extends State<CowPhoto> {
  Future<Uint8List?>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(CowPhoto old) {
    super.didUpdateWidget(old);
    if (old.photoRef != widget.photoRef) _load();
  }

  void _load() {
    final ref = widget.photoRef;
    _future = ref == null ? null : context.read<FarmCubit>().cowPhoto(ref);
  }

  Widget _placeholder() => Container(
    width: widget.size,
    height: widget.size,
    decoration: BoxDecoration(
      color: AppColors.lavender,
      borderRadius: BorderRadius.circular(widget.size * 0.28),
    ),
    child: Icon(
      Icons.pets_rounded,
      color: AppColors.lavenderText,
      size: widget.size * 0.5,
    ),
  );

  Widget _image(Uint8List bytes) {
    final px = (widget.size * MediaQuery.devicePixelRatioOf(context)).round();
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.size * 0.28),
      child: Image.memory(
        bytes,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        cacheWidth: px,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _placeholder(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.bytes != null) return _image(widget.bytes!);
    if (_future == null) return _placeholder();
    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snap) {
        final data = snap.data;
        return data == null ? _placeholder() : _image(data);
      },
    );
  }
}
