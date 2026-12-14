import 'package:flutter/material.dart';

/// Network image with a neutral placeholder and a graceful broken-image state.
class AppImage extends StatelessWidget {
  const AppImage(
    this.url, {
    super.key,
    this.fit = BoxFit.cover,
    this.semanticLabel,
    this.alignment = Alignment.center,
  });

  final String? url;
  final BoxFit fit;
  final String? semanticLabel;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final placeholderColor = Theme.of(context).colorScheme.surfaceContainer;
    final placeholder = ColoredBox(color: placeholderColor, child: const SizedBox.expand());
    if (url == null || url!.isEmpty) return _Broken(color: placeholderColor);

    return Image.network(
      url!,
      fit: fit,
      alignment: alignment,
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, sync) => sync
          ? child
          : AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: frame == null ? placeholder : child,
            ),
      errorBuilder: (_, _, _) => _Broken(color: placeholderColor),
    );
  }
}

class _Broken extends StatelessWidget {
  const _Broken({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: color,
        child: Center(
          child: Icon(Icons.image_outlined, color: Theme.of(context).colorScheme.outline),
        ),
      );
}
