import 'dart:ui' show PointMode;
import 'package:flutter/material.dart';

// Sfondo decorativo per le schermate: carta crema con puntini "da quaderno",
// aloni morbidi bordeaux e oro, e grandi icone di studio appena visibili.
// Uso: SfondoDecorativo(child: ...contenuto della schermata...)
class SfondoDecorativo extends StatelessWidget {
  final Widget child;
  const SfondoDecorativo({super.key, required this.child});

  static const Color _paper = Color(0xFFF7F5F0);
  static const Color _primary = Color(0xFF7A2E3A);
  static const Color _gold = Color(0xFFB8862B);

  // alone circolare che sfuma verso il trasparente
  Widget _alone(double diametro, Color colore, double opacita) {
    return IgnorePointer(
      child: Container(
        width: diametro,
        height: diametro,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              colore.withValues(alpha: opacita),
              colore.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }

  // grande icona ruotata, quasi invisibile
  Widget _icona(IconData icona, double size, double angolo, Color colore) {
    return IgnorePointer(
      child: Transform.rotate(
        angle: angolo,
        child: Icon(icona, size: size, color: colore),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: ColoredBox(color: _paper)),

        // griglia di puntini (effetto quaderno)
        const Positioned.fill(
          child: IgnorePointer(child: CustomPaint(painter: _PuntiniPainter())),
        ),

        // aloni di colore
        Positioned(top: -80, right: -60, child: _alone(260, _primary, 0.12)),
        Positioned(top: 420, left: -120, child: _alone(280, _gold, 0.12)),
        Positioned(bottom: 100, right: -100, child: _alone(240, _primary, 0.08)),

        // icone grandi di studio
        Positioned(
          top: 130,
          right: -30,
          child: _icona(Icons.menu_book_rounded, 150, 0.3,
              _primary.withValues(alpha: 0.05)),
        ),
        Positioned(
          bottom: 190,
          left: -30,
          child: _icona(Icons.school_rounded, 140, -0.3,
              _gold.withValues(alpha: 0.08)),
        ),

        // contenuto della schermata, sopra a tutto
        child,
      ],
    );
  }
}

// disegna una griglia regolare di puntini molto leggeri
class _PuntiniPainter extends CustomPainter {
  const _PuntiniPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const double passo = 26;
    final punti = <Offset>[];
    for (double y = passo; y < size.height; y += passo) {
      for (double x = passo; x < size.width; x += passo) {
        punti.add(Offset(x, y));
      }
    }
    final paint = Paint()
      ..color = const Color(0xFF7A2E3A).withValues(alpha: 0.08)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawPoints(PointMode.points, punti, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}