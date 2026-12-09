import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'servilink_theme.dart';

class ServiLinkBackdrop extends StatelessWidget {
  const ServiLinkBackdrop({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      const Positioned.fill(child: _PetrolScene()),
      child,
    ],
  );
}

class _PetrolScene extends StatelessWidget {
  const _PetrolScene();

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: paper),
      Image.asset(
        'assets/petrol-neighborhood.webp',
        fit: BoxFit.cover,
        alignment: const Alignment(.27, 0),
        excludeFromSemantics: true,
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x9209151c), Color(0x2c0b2330), Color(0xb009151c)],
          ),
        ),
      ),
    ],
  );
}

class GlassPanel extends StatelessWidget {
  const GlassPanel({required this.child, this.radius = 24, super.key});
  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final border = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: border,
        boxShadow: const [
          BoxShadow(
            color: Color(0x2c02080c),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: border,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: CustomPaint(
            foregroundPainter: _GlassEdge(radius),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    petrolGlass.withValues(alpha: .32),
                    paper.withValues(alpha: .57),
                  ],
                ),
                borderRadius: border,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassEdge extends CustomPainter {
  const _GlassEdge(this.radius);
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = (Offset.zero & size).deflate(.7);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xb7ddf8ef), Color(0x35a8dacb), Color(0x6882d0b8)],
      ).createShader(bounds);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, Radius.circular(radius - .7)),
      edge,
    );
  }

  @override
  bool shouldRepaint(covariant _GlassEdge oldDelegate) =>
      oldDelegate.radius != radius;
}

class RouteSurface extends StatelessWidget {
  const RouteSurface({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0x78c3e9dd)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: const [
            Color(0x8c203842),
            Color(0x4a296a6b),
            Color(0xcd09151c),
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: IgnorePointer(child: CustomPaint(painter: _RouteArtwork())),
          ),
          child,
        ],
      ),
    ),
  );
}

class _RouteArtwork extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final grid = Paint()
      ..color = const Color(0x41acd1c8)
      ..strokeWidth = 1;
    for (var x = -h; x < w; x += 34) {
      canvas.drawLine(Offset(x, h), Offset(x + h * .8, 0), grid);
    }
    for (var y = 18.0; y < h; y += 32) {
      canvas.drawLine(Offset(0, y), Offset(w, y), grid);
    }
    final start = Offset(w * .33, h * .66);
    final end = Offset(w * .83, h * .26);
    final route = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(w * .46, h * .83, w * .48, h * .19, w * .63, h * .34)
      ..quadraticBezierTo(w * .74, h * .44, end.dx, end.dy);
    canvas.drawPath(
      route,
      Paint()
        ..color = const Color(0x8870f0d4)
        ..strokeWidth = 10
        ..style = PaintingStyle.stroke
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawPath(
      route,
      Paint()
        ..color = lagoon
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );
    canvas.drawCircle(start, 6, Paint()..color = mint);
    canvas.drawCircle(end, 24, Paint()..color = const Color(0x3370f0d4));
    canvas.drawCircle(end, 8, Paint()..color = lagoon);
  }

  @override
  bool shouldRepaint(covariant _RouteArtwork oldDelegate) => false;
}
