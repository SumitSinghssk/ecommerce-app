import 'package:flutter/material.dart';

import '../../../../domain/models/product.dart';
import '../../../core/widgets/app_image.dart';

/// Swipeable product images with page dots, optional thumbnails (tablets)
/// and a full-screen zoom view on tap.
class ProductGallery extends StatefulWidget {
  const ProductGallery({super.key, required this.images, required this.title, this.showThumbnails = false});

  final List<ProductImage> images;
  final String title;
  final bool showThumbnails;

  @override
  State<ProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<ProductGallery> {
  final _controller = PageController();
  int _index = 0;

  @override
  void didUpdateWidget(covariant ProductGallery old) {
    super.didUpdateWidget(old);
    // A different variant was picked: its photos start from the first one.
    if (old.images != widget.images && _controller.hasClients) {
      _controller.jumpToPage(0);
      _index = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openZoom() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _ZoomView(images: widget.images, initial: _index),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final scheme = Theme.of(context).colorScheme;
    if (images.isEmpty) {
      return const AspectRatio(aspectRatio: 1, child: AppImage(null));
    }

    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Stack(
            children: [
              PageView.builder(
                controller: _controller,
                itemCount: images.length,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: _openZoom,
                  child: AppImage(images[i].url, semanticLabel: '${widget.title}, image ${i + 1} of ${images.length}'),
                ),
              ),
              if (images.length > 1)
                Positioned(
                  bottom: 12,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < images.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _index ? 18 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _index ? scheme.onSurface : scheme.onSurface.withValues(alpha: .3),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (widget.showThumbnails && images.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: images.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => Semantics(
                  button: true,
                  selected: i == _index,
                  label: 'Show image ${i + 1}',
                  child: GestureDetector(
                    onTap: () => _controller.animateToPage(i, duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 72,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: i == _index ? scheme.onSurface : scheme.outlineVariant, width: i == _index ? 2 : 1),
                      ),
                      child: AppImage(images[i].url),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ZoomView extends StatelessWidget {
  const _ZoomView({required this.images, required this.initial});

  final List<ProductImage> images;
  final int initial;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
      body: PageView.builder(
        controller: PageController(initialPage: initial),
        itemCount: images.length,
        itemBuilder: (_, i) => InteractiveViewer(
          maxScale: 4,
          child: Center(child: AppImage(images[i].url, fit: BoxFit.contain)),
        ),
      ),
    );
  }
}
