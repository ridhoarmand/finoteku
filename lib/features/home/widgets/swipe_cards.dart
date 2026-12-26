import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';

/// Cards side by side, one per swipe, with dots below. As tall as the tallest card
/// (a PageView needs a fixed height, which clips with a large system font).
class SwipeCards extends StatefulWidget {
  final List<Widget> children;
  const SwipeCards({super.key, required this.children});

  @override
  State<SwipeCards> createState() => _SwipeCardsState();
}

class _SwipeCardsState extends State<SwipeCards> {
  // not kept in PageStorage: a restored offset would not match _page
  final _scroll = ScrollController(keepScrollOffset: false);
  int _page = 0;
  double _width = 0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    final page = (n.metrics.pixels / n.metrics.viewportDimension).round().clamp(0, widget.children.length - 1);
    if (page != _page) setState(() => _page = page);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.children;
    if (cards.isEmpty) return const SizedBox.shrink();
    if (cards.length == 1) {
      _page = 0;
      return cards.single;
    }
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, box) {
            // rotated or resized: stay on the same card
            if (_width != box.maxWidth) {
              _width = box.maxWidth;
              final page = _page;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _scroll.hasClients) _scroll.jumpTo(page * _width);
              });
            }
            return NotificationListener<ScrollUpdateNotification>(
              onNotification: _onScroll,
              child: ScrollConfiguration(
                // Flutter does not drag with a mouse by default (Linux, Windows, web)
                behavior: ScrollConfiguration.of(
                  context,
                ).copyWith(scrollbars: false, dragDevices: PointerDeviceKind.values.toSet()),
                child: SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  physics: const PageScrollPhysics(),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [for (final c in cards) SizedBox(width: box.maxWidth, child: c)],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < cards.length; i++)
              AnimatedContainer(
                key: ValueKey('dot-$i'),
                duration: const Duration(milliseconds: 200),
                width: i == _page ? 16 : 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: i == _page
                      ? Theme.of(context).colorScheme.primary
                      : context.colors.muted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
