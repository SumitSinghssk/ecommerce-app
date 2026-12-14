import 'dart:async';

import 'package:flutter/material.dart';

/// "Ends in 01:59:30" style countdown for flash sales.
class Countdown extends StatefulWidget {
  const Countdown({super.key, required this.remaining, this.prefix = 'Ends in', this.onEnd, this.compact = false});

  final Duration remaining;
  final String prefix;
  final VoidCallback? onEnd;
  final bool compact;

  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  late DateTime _endsAt;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _endsAt = DateTime.now().add(widget.remaining);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_left == Duration.zero) {
        t.cancel();
        widget.onEnd?.call();
      }
      setState(() {});
    });
  }

  Duration get _left {
    final d = _endsAt.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = _left;
    String two(int n) => n.toString().padLeft(2, '0');
    final days = left.inDays;
    final clock = '${days > 0 ? '${days}d ' : ''}${two(left.inHours % 24)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)}';
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: '${widget.prefix} $days days ${left.inHours % 24} hours ${left.inMinutes % 60} minutes',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(color: scheme.error, borderRadius: BorderRadius.circular(999)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: widget.compact ? 8 : 12, vertical: widget.compact ? 3 : 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.bolt, size: widget.compact ? 14 : 16, color: scheme.onError),
            const SizedBox(width: 4),
            Text(
              '${widget.prefix} $clock',
              style: (widget.compact ? Theme.of(context).textTheme.labelSmall : Theme.of(context).textTheme.labelLarge)
                  ?.copyWith(color: scheme.onError, fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ]),
        ),
      ),
    );
  }
}
