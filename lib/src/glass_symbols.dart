import 'package:flutter/widgets.dart';

/// Names accepted by [GlassSymbol], matching the SF Symbol names in the
/// native wire contract.
const Set<String> glassSymbolNames = {
  'house',
  'magnifyingglass',
  'heart',
  'star',
  'gear',
  'person',
  'plus',
  'checkmark',
  'xmark',
  'bell',
  'envelope',
  'trash',
  'pencil',
  'info.circle',
  'sparkles',
};

/// A small vector icon drawn on a 20x20 grid, used by the Flutter glass
/// renderers so they need no icon font or asset.
class GlassSymbol extends StatelessWidget {
  /// Creates a symbol. Unknown names render nothing.
  const GlassSymbol(
    this.name, {
    super.key,
    this.size = 24,
    required this.color,
    this.filled = false,
  });

  /// SF Symbol name from [glassSymbolNames].
  final String name;

  /// Width and height in logical pixels.
  final double size;

  /// Stroke and fill color.
  final Color color;

  /// Fills closed shapes, like the selected tab icons on iOS.
  final bool filled;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _SymbolPainter(name, color, filled)),
      );
}

class _SymbolPainter extends CustomPainter {
  const _SymbolPainter(this.name, this.color, this.filled);

  final String name;
  final Color color;
  final bool filled;

  static const _fillable = {
    'house',
    'heart',
    'star',
    'bell',
    'envelope',
    'person',
    'trash',
    'pencil',
    'sparkles',
  };

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    switch (name) {
      case 'house':
        path
          ..moveTo(2, 10)
          ..lineTo(10, 3)
          ..lineTo(18, 10)
          ..moveTo(5, 9)
          ..lineTo(5, 18)
          ..lineTo(9, 18)
          ..lineTo(9, 13)
          ..lineTo(12, 13)
          ..lineTo(12, 18)
          ..lineTo(16, 18)
          ..lineTo(16, 9);
      case 'magnifyingglass':
        path
          ..addOval(const Rect.fromLTWH(2, 2, 12, 12))
          ..moveTo(13, 13)
          ..lineTo(19, 19);
      case 'heart':
        path
          ..moveTo(10, 18)
          ..cubicTo(8, 16, 2, 12, 2, 8)
          ..cubicTo(2, 3, 8, 2, 10, 7)
          ..cubicTo(13, 2, 18, 3, 18, 8)
          ..cubicTo(18, 12, 12, 16, 10, 18);
      case 'star':
        path
          ..moveTo(10, 2)
          ..lineTo(12, 8)
          ..lineTo(19, 8)
          ..lineTo(14, 12)
          ..lineTo(16, 19)
          ..lineTo(10, 15)
          ..lineTo(4, 19)
          ..lineTo(6, 12)
          ..lineTo(1, 8)
          ..lineTo(8, 8)
          ..close();
      case 'person':
        path
          ..addOval(const Rect.fromLTWH(7, 2, 6, 6))
          ..moveTo(3, 19)
          ..cubicTo(3, 12, 17, 12, 17, 19);
      case 'plus':
        path
          ..moveTo(10, 3)
          ..lineTo(10, 17)
          ..moveTo(3, 10)
          ..lineTo(17, 10);
      case 'checkmark':
        path
          ..moveTo(2, 10)
          ..lineTo(8, 16)
          ..lineTo(18, 3);
      case 'xmark':
        path
          ..moveTo(3, 3)
          ..lineTo(17, 17)
          ..moveTo(17, 3)
          ..lineTo(3, 17);
      case 'gear':
        path
          ..addOval(const Rect.fromLTWH(6, 6, 8, 8))
          ..moveTo(10, 1)
          ..lineTo(10, 5)
          ..moveTo(10, 15)
          ..lineTo(10, 19)
          ..moveTo(1, 10)
          ..lineTo(5, 10)
          ..moveTo(15, 10)
          ..lineTo(19, 10);
      case 'bell':
        path
          ..moveTo(3, 15)
          ..lineTo(17, 15)
          ..lineTo(15, 12)
          ..lineTo(15, 8)
          ..cubicTo(15, 2, 5, 2, 5, 8)
          ..lineTo(5, 12)
          ..close()
          ..moveTo(8, 18)
          ..lineTo(12, 18);
      case 'envelope':
        path
          ..addRect(const Rect.fromLTWH(2, 4, 16, 12))
          ..moveTo(3, 5)
          ..lineTo(10, 11)
          ..lineTo(17, 5);
      case 'trash':
        path
          ..moveTo(3, 5)
          ..lineTo(17, 5)
          ..moveTo(7, 3)
          ..lineTo(13, 3)
          ..moveTo(5, 6)
          ..lineTo(6, 18)
          ..lineTo(14, 18)
          ..lineTo(15, 6);
      case 'pencil':
        path
          ..moveTo(3, 15)
          ..lineTo(2, 19)
          ..lineTo(6, 18)
          ..lineTo(18, 6)
          ..lineTo(14, 2)
          ..close();
      case 'info.circle':
        path
          ..addOval(const Rect.fromLTWH(2, 2, 16, 16))
          ..moveTo(10, 8)
          ..lineTo(10, 15)
          ..moveTo(10, 5)
          ..lineTo(10, 5.1);
      case 'sparkles':
        path
          ..moveTo(8, 2)
          ..cubicTo(8.6, 6, 10, 7.4, 14, 8)
          ..cubicTo(10, 8.6, 8.6, 10, 8, 14)
          ..cubicTo(7.4, 10, 6, 8.6, 2, 8)
          ..cubicTo(6, 7.4, 7.4, 6, 8, 2)
          ..moveTo(15, 12)
          ..cubicTo(15.3, 14, 16, 14.7, 18, 15)
          ..cubicTo(16, 15.3, 15.3, 16, 15, 18)
          ..cubicTo(14.7, 16, 14, 15.3, 12, 15)
          ..cubicTo(14, 14.7, 14.7, 14, 15, 12);
      default:
        return;
    }
    canvas.scale(size.width / 20, size.height / 20);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (filled && _fillable.contains(name)) {
      canvas.drawPath(path, Paint()..color = color);
    }
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant _SymbolPainter old) =>
      old.name != name || old.color != color || old.filled != filled;
}
