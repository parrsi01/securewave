import 'package:flutter/material.dart';

import 'theme.dart';

/// Vector version of the shield and signal in the SecureWave website mark.
class _Shield extends CustomPainter {
  const _Shield();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 36);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.25
      ..color = const Color(0xff275284);
    canvas.drawPath(
        Path()
          ..moveTo(18, 1)
          ..lineTo(33, 9.5)
          ..lineTo(33, 25.5)
          ..lineTo(18, 35)
          ..lineTo(3, 25.5)
          ..lineTo(3, 9.5)
          ..close(),
        pen);
    final shield = Path()
      ..moveTo(18, 5)
      ..lineTo(29, 11)
      ..lineTo(29, 19)
      ..cubicTo(29, 25, 22, 29, 18, 31)
      ..cubicTo(14, 29, 7, 25, 7, 19)
      ..lineTo(7, 11)
      ..close();
    canvas.drawPath(shield, Paint()..color = const Color(0xff082446));
    canvas.drawPath(
        shield,
        pen
          ..color = AppTheme.accentPrimary
          ..strokeWidth = 1.6);
    canvas.drawPath(
        Path()
          ..moveTo(9, 18)
          ..quadraticBezierTo(11.5, 13, 14, 18)
          ..quadraticBezierTo(16.5, 23, 19, 18)
          ..quadraticBezierTo(21.5, 13, 24, 18)
          ..quadraticBezierTo(25.5, 21, 27, 18),
        pen
          ..color = AppTheme.textPrimary
          ..strokeWidth = 1.8);
  }

  @override
  bool shouldRepaint(_Shield oldDelegate) => false;
}

class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.large = false});
  final bool large;

  @override
  Widget build(BuildContext context) {
    final style =
        large ? AppTheme.type(42, 600, 1.15, spacing: -1.5) : AppTheme.wordmark;
    final text = Text.rich(TextSpan(children: [
      TextSpan(text: 'Secure', style: style),
      TextSpan(
          text: 'Wave', style: style.copyWith(color: AppTheme.accentPrimary)),
    ]));
    final mark = CustomPaint(
      size: Size.square(large ? 92 : 36),
      painter: const _Shield(),
    );
    return Semantics(
      label: 'SecureWave',
      excludeSemantics: true,
      child: large
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [mark, const SizedBox(height: 16), text])
          : Row(mainAxisSize: MainAxisSize.min, children: [
              mark,
              const SizedBox(width: 10),
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: text))
            ]),
    );
  }
}

class TestNotice extends StatelessWidget {
  const TestNotice({super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: const Color(0xff292316),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
          child: Text(
              'Test service · Use a test account only. VPN servers may be unavailable.',
              textAlign: TextAlign.center,
              style: AppTheme.smallBody.copyWith(color: AppTheme.warning)),
        ),
      );
}

/// A static, resolution-independent wave motif. It never represents traffic.
class WaveArtwork extends StatelessWidget {
  const WaveArtwork({super.key, this.active = false});
  final bool active;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
            child: CustomPaint(painter: _Waves(active), size: Size.infinite)),
      );
}

class _Waves extends CustomPainter {
  const _Waves(this.active);
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final crest = active ? AppTheme.connected : AppTheme.accentPrimary;
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < 32; i++) {
      final t = i / 31;
      canvas.drawPath(
          Path()
            ..moveTo(-1, h * (.52 - .41 * t))
            ..cubicTo(.24 * w, h * (.08 + .3 * t), .53 * w,
                h * (1.28 - .24 * t), w + 1, h * (.41 - .22 * t)),
          pen
            ..color = const Color(0xff2866e6).withValues(alpha: .12 + .36 * t));
      canvas.drawPath(
          Path()
            ..moveTo(-1, h * (.88 - .32 * t))
            ..cubicTo(.3 * w, h * (1.01 - .31 * t), .51 * w,
                h * (.04 + .31 * t), w + 1, h * (.35 + .45 * t)),
          pen
            ..color = Color.lerp(const Color(0xff2656ed), crest, t)!
                .withValues(alpha: .23 + .49 * t));
    }
  }

  @override
  bool shouldRepaint(_Waves oldDelegate) => oldDelegate.active != active;
}
