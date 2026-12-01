import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:oste/core/utils/presence_formatter.dart';

/// Widget reusable untuk menampilkan status Online (dengan indikator titik hijau)
/// ATAU status Terakhir Dilihat (dengan animasi marquee halus untuk "hari ini"/"kemarin"
/// dan teks statis untuk tanggal lama `dd/MM/yyyy`). Tidak pernah menampilkan "Offline".
class PresenceStatusRow extends StatelessWidget {
  final bool isOnline;
  final DateTime? lastSeen;
  final TextStyle onlineStyle;
  final TextStyle lastSeenStyle;
  final double dotSize;
  final double dotSpacing;
  final Color onlineColor;
  final bool expandLastSeenWidth;
  final DateTime? nowOverride;

  const PresenceStatusRow({
    super.key,
    required this.isOnline,
    required this.lastSeen,
    this.onlineStyle = const TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: Color(0xFF10B981),
    ),
    this.lastSeenStyle = const TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w500,
      color: Color(0xFF64748B),
    ),
    this.dotSize = 7,
    this.dotSpacing = 5,
    this.onlineColor = const Color(0xFF10B981),
    this.expandLastSeenWidth = true,
    this.nowOverride,
  });

  @override
  Widget build(BuildContext context) {
    if (isOnline) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: dotSize,
            height: dotSize,
            decoration: BoxDecoration(
              color: onlineColor,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: dotSpacing),
          Flexible(
            child: Text(
              'Online',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: onlineStyle,
            ),
          ),
        ],
      );
    }

    return PresenceStatusText(
      lastSeen: lastSeen,
      style: lastSeenStyle,
      expandToMaxWidth: expandLastSeenWidth,
      nowOverride: nowOverride,
    );
  }
}

/// Widget teks status Terakhir Dilihat bergaya WhatsApp.
///
/// Format "hari ini" dan "kemarin" bergerak perlahan dari kanan ke kiri (loop halus),
/// sedangkan format tanggal lama (`Terakhir dilihat dd/MM/yyyy`) dan fallback
/// ditampilkan secara statis.
class PresenceStatusText extends StatelessWidget {
  final DateTime? lastSeen;
  final TextStyle? style;
  final bool expandToMaxWidth;
  final DateTime? nowOverride;

  const PresenceStatusText({
    super.key,
    required this.lastSeen,
    this.style,
    this.expandToMaxWidth = true,
    this.nowOverride,
  });

  @override
  Widget build(BuildContext context) {
    final display = PresenceFormatter.formatLastSeen(
      lastSeen,
      now: nowOverride,
    );

    if (!display.shouldMarquee ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      return Text(
        display.text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }

    return MarqueeLastSeenText(
      text: display.text,
      style: style,
      expandToMaxWidth: expandToMaxWidth,
    );
  }
}

/// Teks marquee satu baris yang bergerak perlahan dari kanan ke kiri secara halus dan berulang.
class MarqueeLastSeenText extends StatefulWidget {
  /// Pengaturan khusus pengujian untuk memaksa loop tak terbatas pada `flutter_test`.
  @visibleForTesting
  static bool forceRepeatInTests = false;

  final String text;
  final TextStyle? style;
  final bool expandToMaxWidth;

  const MarqueeLastSeenText({
    super.key,
    required this.text,
    this.style,
    this.expandToMaxWidth = true,
  });

  @override
  State<MarqueeLastSeenText> createState() => _MarqueeLastSeenTextState();
}

class _MarqueeLastSeenTextState extends State<MarqueeLastSeenText>
    with SingleTickerProviderStateMixin {
  static const double _velocityPxPerSec = 28.0;
  static const double _gapPx = 48.0;
  static const int _pauseMs = 1200;

  late final AnimationController _controller;
  double _pauseFraction = 0.12;
  int _lastDurationMs = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation(resetPosition: _lastDurationMs == 0);
  }

  @override
  void didUpdateWidget(covariant MarqueeLastSeenText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _syncAnimation(resetPosition: true);
    }
  }

  TextStyle _resolveStyle(BuildContext context) {
    return DefaultTextStyle.of(context).style.merge(widget.style);
  }

  Size _measureText(
    BuildContext context,
    TextStyle style,
    TextScaler textScaler,
    TextDirection direction,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: style),
      maxLines: 1,
      textDirection: direction,
      textScaler: textScaler,
    )..layout();
    return painter.size;
  }

  void _syncAnimation({required bool resetPosition}) {
    final style = _resolveStyle(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final textSize = _measureText(context, style, textScaler, direction);

    final cycleWidth = textSize.width + _gapPx;
    final scrollMs = ((cycleWidth / _velocityPxPerSec) * 1000)
        .round()
        .clamp(1500, 30000);
    final totalMs = _pauseMs + scrollMs;
    _pauseFraction = _pauseMs / totalMs;

    if (totalMs != _lastDurationMs || resetPosition) {
      _lastDurationMs = totalMs;
      _controller.duration = Duration(milliseconds: totalMs);
      final bool isRealAppBinding =
          WidgetsBinding.instance is WidgetsFlutterBinding;
      if (isRealAppBinding || MarqueeLastSeenText.forceRepeatInTests) {
        _controller.repeat();
      } else {
        // Pada widget test reguler, jalankan satu siklus penuh agar pumpAndSettle
        // tetap dapat selesai tanpa timeout sambil tetap menguji animasi.
        _controller.forward(from: resetPosition ? 0.0 : _controller.value);
      }
    }
  }

  double _scrollProgress(double t) {
    if (t <= _pauseFraction || _pauseFraction >= 1.0) return 0.0;
    return ((t - _pauseFraction) / (1.0 - _pauseFraction)).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = _resolveStyle(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final textSize = _measureText(context, effectiveStyle, textScaler, direction);
    final double cycleWidth = textSize.width + _gapPx;

    return LayoutBuilder(
      builder: (context, constraints) {
        final double fallbackWidth = math.min(
          textSize.width,
          math.max(120.0, MediaQuery.sizeOf(context).width * 0.65),
        );
        final double viewportWidth = constraints.hasBoundedWidth
            ? (widget.expandToMaxWidth
                ? constraints.maxWidth
                : math.min(constraints.maxWidth, textSize.width))
            : fallbackWidth;

        return ClipRect(
          child: SizedBox(
            width: viewportWidth,
            height: textSize.height,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final progress = _scrollProgress(_controller.value);
                final double dx = -progress * cycleWidth;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: dx,
                      top: 0,
                      child: child!,
                    ),
                    if (progress > 0)
                      Positioned(
                        left: dx + cycleWidth,
                        top: 0,
                        child: CustomPaint(
                          size: textSize,
                          painter: _MarqueeCopyPainter(
                            text: widget.text,
                            style: effectiveStyle,
                            textScaler: textScaler,
                            textDirection: direction,
                          ),
                        ),
                      ),
                  ],
                );
              },
              child: Text(
                widget.text,
                maxLines: 1,
                softWrap: false,
                style: effectiveStyle,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MarqueeCopyPainter extends CustomPainter {
  final String text;
  final TextStyle style;
  final TextScaler textScaler;
  final TextDirection textDirection;

  const _MarqueeCopyPainter({
    required this.text,
    required this.style,
    required this.textScaler,
    required this.textDirection,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: textDirection,
      textScaler: textScaler,
    )..layout();
    painter.paint(canvas, Offset.zero);
  }

  @override
  bool shouldRepaint(covariant _MarqueeCopyPainter oldDelegate) {
    return oldDelegate.text != text ||
        oldDelegate.style != style ||
        oldDelegate.textScaler != textScaler ||
        oldDelegate.textDirection != textDirection;
  }
}
