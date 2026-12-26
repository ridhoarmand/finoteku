import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import '../../../theme/app_theme.dart';

/// Cards side by side, one per swipe, with dots below. They loop, and move on by
/// themselves every [_every] unless touched or a screen reader is on. As tall as the tallest card
/// (a PageView needs a fixed height, which clips with a large system font).
class SwipeCards extends StatefulWidget {
  final List<Widget> children;
  const SwipeCards({super.key, required this.children});

  @override
  State<SwipeCards> createState() => _SwipeCardsState();
}

class _SwipeCardsState extends State<SwipeCards> {
  static const _every = Duration(seconds: 5);

  // Row: copy of the last card, the cards, copy of the first card. Landing on a copy
  // jumps to the real one, so the loop has no visible rewind.
  // not kept in PageStorage: a restored offset would not match _page
  ScrollController? _scroll;
  Timer? _timer;
  bool _touched = false;
  int _page = 0;
  double _width = 0;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll?.dispose();
    super.dispose();
  }

  void _restart() {
    _timer?.cancel();
    if (!_touched) _timer = Timer(_every, _next);
  }

  void _next() {
    final media = MediaQuery.of(context);
    if (_scroll?.hasClients != true || media.accessibleNavigation) return _restart();
    // system animations off: still move on, without the slide
    if (media.disableAnimations) return _scroll!.jumpTo((_page + 2) * _width);
    // its end notification starts the next wait
    _scroll!.animateTo((_page + 2) * _width, duration: const Duration(milliseconds: 450), curve: Curves.easeInOutCubic);
  }

  void _touch(bool down) {
    _touched = down;
    _restart();
  }

  bool _onScroll(ScrollNotification n) {
    final count = widget.children.length;
    final at = n.metrics.pixels / n.metrics.viewportDimension;
    final page = (at.round() - 1) % count;
    if (page != _page) setState(() => _page = page);
    if (n is ScrollEndNotification) {
      final settled = (at - at.round()).abs() < 0.01;
      if (settled && (at.round() == 0 || at.round() == count + 1)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll!.hasClients) _scroll!.jumpTo((page + 1) * _width);
        });
      }
      _restart();
    }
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
              if (_scroll == null) {
                _scroll = ScrollController(initialScrollOffset: _width, keepScrollOffset: false);
              } else {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && _scroll!.hasClients) _scroll!.jumpTo((page + 1) * _width);
                });
              }
            }
            return NotificationListener<ScrollNotification>(
              onNotification: _onScroll,
              child: ScrollConfiguration(
                // Flutter does not drag with a mouse by default (Linux, Windows, web)
                behavior: ScrollConfiguration.of(
                  context,
                ).copyWith(scrollbars: false, dragDevices: PointerDeviceKind.values.toSet()),
                child: Listener(
                  onPointerDown: (_) => _touch(true),
                  onPointerUp: (_) => _touch(false),
                  onPointerCancel: (_) => _touch(false),
                  child: SingleChildScrollView(
                    controller: _scroll,
                    scrollDirection: Axis.horizontal,
                    physics: const PageScrollPhysics(),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final c in [cards.last, ...cards, cards.first]) SizedBox(width: box.maxWidth, child: c),
                        ],
                      ),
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
