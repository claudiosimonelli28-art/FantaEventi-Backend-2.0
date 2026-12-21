import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/fanta_store_catalog.dart';
import '../models/utente.dart';
import 'avatar_helper.dart';
import 'founder_badge.dart';
import 'vip_badge.dart';

/// Icona 3D ufficiale della moneta FantaSpicci (monogramma FE dorato)
class FantaCoinIcon extends StatelessWidget {
  final double size;

  const FantaCoinIcon({
    super.key,
    this.size = 18,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/fantaspicci/logo_monete.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      alignment: Alignment.center,
      filterQuality: FilterQuality.high,
    );
  }
}

/// Icona 3D ufficiale del Negozio FantaEventi (stile Acid Night)
class FantaNegozioIcon extends StatelessWidget {
  final double size;

  const FantaNegozioIcon({
    super.key,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/fantaspicci/negozio.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      alignment: Alignment.center,
      filterQuality: FilterQuality.high,
    );
  }
}

/// Icona 3D ufficiale dell'Armadietto FantaEventi (stile Acid Night)
class FantaArmadiettoIcon extends StatelessWidget {
  final double size;

  const FantaArmadiettoIcon({
    super.key,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/fantaspicci/armadietto.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      alignment: Alignment.center,
      filterQuality: FilterQuality.high,
    );
  }
}

/// Badge compatto per mostrare un importo di FantaSpicci
class FantaSpicciBadge extends StatelessWidget {
  final int amount;
  final double fontSize;
  final bool showLabel;
  final EdgeInsetsGeometry padding;

  const FantaSpicciBadge({
    super.key,
    required this.amount,
    this.fontSize = 12.5,
    this.showLabel = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFCEFF32).withValues(alpha: 0.20),
            const Color(0xFFB36B16).withValues(alpha: 0.18),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.75), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FantaCoinIcon(size: fontSize + 5),
          const SizedBox(width: 5),
          Text(
            showLabel ? '$amount FantaSpicci' : '$amount',
            style: GoogleFonts.poppins(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: const Color(0xFFCEFF32),
            ),
          ),
        ],
      ),
    );
  }
}

/// Targhetta stilizzata sotto o accanto al Nickname dell'utente
class UserTarghettaPill extends StatelessWidget {
  final String? targhettaId;
  final bool compact;

  const UserTarghettaPill({
    super.key,
    required this.targhettaId,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final cleanId = (targhettaId ?? '').trim();
    if (cleanId.isEmpty) {
      return const SizedBox.shrink();
    }
    if (cleanId == 'tag_founder_cloud') {
      return FounderBadge(nickname: 'Cloud', isLarge: !compact);
    }
    if (cleanId == 'tag_cofounder_ziogab') {
      return FounderBadge(nickname: 'ziogab', isLarge: !compact);
    }
    if (cleanId == 'tag_cofounder_ale04') {
      return FounderBadge(nickname: 'ale04', isLarge: !compact);
    }
    if (cleanId == 'tag_vip_club') {
      return VipBadge(isLarge: !compact);
    }

    final item = FantaStoreCatalog.byId[cleanId];
    if (item == null || item.categoria != FantaStoreCategory.targhetta) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 11,
        vertical: compact ? 1.5 : 4,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            item.primaryColor.withValues(alpha: 0.25),
            item.secondaryColor.withValues(alpha: 0.20),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: item.primaryColor.withValues(alpha: 0.85),
          width: compact ? 1.0 : 1.3,
        ),
        boxShadow: compact
            ? null
            : [
                BoxShadow(
                  color: item.primaryColor.withValues(alpha: 0.25),
                  blurRadius: 8,
                ),
              ],
      ),
      child: Text(
        item.nome,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: GoogleFonts.poppins(
          fontSize: compact ? 9.5 : 11.5,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

/// Avatar circolare universale con Cornice attorno al cerchio e Accessorio sopra il cerchio.
/// Scala proporzionalmente a qualsiasi `radius` (14 in classifica/podio, 22 in lista amici, 46-52 nel profilo).
class DecoratedUserAvatar extends StatelessWidget {
  final String avatarUrl;
  final String nickname;
  final double radius;
  final String? accessorioId;
  final String? corniceId;
  final ImageProvider? overrideImageProvider;
  final Color? fallbackBorderColor;
  final double fallbackBorderWidth;
  final Widget? bottomRightBadge;

  const DecoratedUserAvatar({
    super.key,
    required this.avatarUrl,
    required this.nickname,
    this.radius = 20,
    this.accessorioId,
    this.corniceId,
    this.overrideImageProvider,
    this.fallbackBorderColor,
    this.fallbackBorderWidth = 0,
    this.bottomRightBadge,
  });

  factory DecoratedUserAvatar.fromUtente({
    Key? key,
    required Utente? utente,
    required String fallbackNickname,
    required String fallbackAvatarUrl,
    double radius = 20,
    ImageProvider? overrideImageProvider,
    Color? fallbackBorderColor,
    double fallbackBorderWidth = 0,
    Widget? bottomRightBadge,
  }) {
    return DecoratedUserAvatar(
      key: key,
      avatarUrl: (utente?.avatarUrl.isNotEmpty == true) ? utente!.avatarUrl : fallbackAvatarUrl,
      nickname: (utente?.nickname.isNotEmpty == true) ? utente!.nickname : fallbackNickname,
      radius: radius,
      accessorioId: utente?.accessorioEquipaggiato,
      corniceId: utente?.corniceEquipaggiata,
      overrideImageProvider: overrideImageProvider,
      fallbackBorderColor: fallbackBorderColor,
      fallbackBorderWidth: fallbackBorderWidth,
      bottomRightBadge: bottomRightBadge,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cleanCornice = (corniceId ?? '').trim();
    final cleanAccessorio = (accessorioId ?? '').trim();
    final corniceItem = cleanCornice.isNotEmpty ? FantaStoreCatalog.byId[cleanCornice] : null;
    final accessorioItem = cleanAccessorio.isNotEmpty ? FantaStoreCatalog.byId[cleanAccessorio] : null;

    final double ringThickness = corniceItem != null
        ? (radius >= 40 ? 4.5 : (radius >= 20 ? 2.8 : 2.2))
        : fallbackBorderWidth;
    final double outerRadius = radius + ringThickness;
    final double totalDiameter = outerRadius * 2;

    final String trimmedUrl = avatarUrl.trim();
    final bool hasImage = overrideImageProvider != null || trimmedUrl.isNotEmpty;
    final ImageProvider? provider = overrideImageProvider ??
        (trimmedUrl.isNotEmpty ? getAvatarImageProvider(trimmedUrl) : null);
    final String initial = nickname.trim().isNotEmpty ? nickname.trim()[0].toUpperCase() : 'U';

    Widget circleCore = CircleAvatar(
      radius: radius,
      backgroundColor: hasImage ? const Color(0xFF493B73) : const Color(0xFF6E10F7),
      backgroundImage: provider,
      child: !hasImage
          ? Text(
              initial,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: radius * 0.85,
              ),
            )
          : null,
    );

    final double topHeadroom = accessorioItem != null ? (radius * 0.36).clamp(5.0, 18.0) : 0.0;

    return Padding(
      padding: EdgeInsets.only(top: topHeadroom),
      child: SizedBox(
        width: totalDiameter,
        height: totalDiameter,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (corniceItem != null)
              Positioned.fill(
                child: CustomPaint(
                  painter: FantaFramePainter(
                    frameId: corniceItem.id,
                    primary: corniceItem.primaryColor,
                    secondary: corniceItem.secondaryColor,
                    strokeWidth: ringThickness,
                  ),
                ),
              )
            else if (fallbackBorderColor != null && fallbackBorderWidth > 0)
              Container(
                width: totalDiameter,
                height: totalDiameter,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: fallbackBorderColor!, width: fallbackBorderWidth),
                ),
              ),
            circleCore,
            if (accessorioItem != null)
              Positioned(
                top: -radius * 0.56,
                width: radius * 2.2,
                height: radius * 1.15,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: FantaAccessoryPainter(
                      accessoryId: accessorioItem.id,
                      primary: accessorioItem.primaryColor,
                      secondary: accessorioItem.secondaryColor,
                    ),
                  ),
                ),
              ),
            if (bottomRightBadge != null)
              Positioned(
                right: -2,
                bottom: -2,
                child: bottomRightBadge!,
              ),
          ],
        ),
      ),
    );
  }
}

/// Anteprima compatta di un singolo oggetto per le card dello Store e dell'Armadietto
class FantaStoreItemVisualPreview extends StatelessWidget {
  final FantaStoreItem item;
  final double size;

  const FantaStoreItemVisualPreview({
    super.key,
    required this.item,
    this.size = 54,
  });

  @override
  Widget build(BuildContext context) {
    if (item.categoria == FantaStoreCategory.targhetta) {
      return Center(
        child: UserTarghettaPill(targhettaId: item.id, compact: false),
      );
    }
    if (item.categoria == FantaStoreCategory.cornice) {
      return SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: FantaFramePainter(
            frameId: item.id,
            primary: item.primaryColor,
            secondary: item.secondaryColor,
            strokeWidth: 4.2,
          ),
          child: Center(
            child: Container(
              width: size - 14,
              height: size - 14,
              decoration: const BoxDecoration(
                color: Color(0xFF1B1433),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_rounded, color: Color(0xFF8177A8), size: 22),
            ),
          ),
        ),
      );
    }
    // Accessorio
    return SizedBox(
      width: size * 1.25,
      height: size * 0.95,
      child: CustomPaint(
        painter: FantaAccessoryPainter(
          accessoryId: item.id,
          primary: item.primaryColor,
          secondary: item.secondaryColor,
        ),
      ),
    );
  }
}

class FantaFramePainter extends CustomPainter {
  final String frameId;
  final Color primary;
  final Color secondary;
  final double strokeWidth;

  const FantaFramePainter({
    required this.frameId,
    required this.primary,
    required this.secondary,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - (strokeWidth / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Glow esterno morbido
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 1.7
      ..color = primary.withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(center, radius, glowPaint);

    if (frameId == 'cor_sotto_var') {
      // Strisce giallo-nere stile VAR / Hazard
      const int segments = 16;
      const double step = (2 * math.pi) / segments;
      for (int i = 0; i < segments; i++) {
        final segPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..color = i.isEven ? const Color(0xFFCEFF32) : const Color(0xFF100B20);
        canvas.drawArc(rect, i * step, step, false, segPaint);
      }
      final thinBorder = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = const Color(0xFFCEFF32);
      canvas.drawCircle(center, radius + strokeWidth * 0.45, thinBorder);
      return;
    }

    if (frameId == 'cor_doppio_argento') {
      final outer = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 0.48
        ..color = const Color(0xFFE9E5F8);
      final inner = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 0.42
        ..color = const Color(0xFFAAA1C7);
      canvas.drawCircle(center, radius + strokeWidth * 0.22, outer);
      canvas.drawCircle(center, radius - strokeWidth * 0.28, inner);
      return;
    }

    if (frameId == 'cor_arcobaleno') {
      final rainbowPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFFF4FB3),
            Color(0xFFFFB547),
            Color(0xFFCEFF32),
            Color(0xFF35E08A),
            Color(0xFF06B6D4),
            Color(0xFF8C5CFF),
            Color(0xFFFF4FB3),
          ],
        ).createShader(rect);
      canvas.drawCircle(center, radius, rainbowPaint);
      return;
    }

    // Gradiente principale per tutte le altre cornici
    final List<Color> gradColors = (frameId == 'cor_fiamma')
        ? const [Color(0xFFFF5C6C), Color(0xFFFF8A3D), Color(0xFFCEFF32), Color(0xFFFF5C6C)]
        : (frameId == 'cor_vip_gold' || frameId == 'cor_oro_puro')
            ? const [Color(0xFFE5FF8A), Color(0xFFFFB547), Color(0xFFE5FF8A), Color(0xFFB36B16), Color(0xFFE5FF8A)]
            : [primary, secondary, primary];

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = SweepGradient(colors: gradColors).createShader(rect);
    canvas.drawCircle(center, radius, ringPaint);

    // Nodi decorativi per cornici speciali (Ghiaccio, Tempesta, Leggenda, VIP Gold)
    if (frameId == 'cor_ghiaccio' ||
        frameId == 'cor_tempesta' ||
        frameId == 'cor_leggenda' ||
        frameId == 'cor_vip_gold') {
      final gemColor = frameId == 'cor_leggenda'
          ? const Color(0xFF67E8F9)
          : (frameId == 'cor_vip_gold' ? const Color(0xFFE5FF8A) : secondary);
      final gemPaint = Paint()..color = gemColor;
      final gemStroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = const Color(0xFF100B20);
      final double dotR = (strokeWidth * 0.62).clamp(1.6, 4.0);
      for (int i = 0; i < 4; i++) {
        final angle = (i * math.pi / 2) - (math.pi / 4);
        final pos = Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        );
        canvas.drawCircle(pos, dotR, gemPaint);
        canvas.drawCircle(pos, dotR, gemStroke);
      }
    }
  }

  @override
  bool shouldRepaint(covariant FantaFramePainter oldDelegate) =>
      oldDelegate.frameId != frameId ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.primary != primary;
}

class FantaAccessoryPainter extends CustomPainter {
  final String accessoryId;
  final Color primary;
  final Color secondary;

  const FantaAccessoryPainter({
    required this.accessoryId,
    required this.primary,
    required this.secondary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h * 0.56;

    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.032).clamp(1.0, 2.2)
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF100B20);

    final fillPrimary = Paint()
      ..style = PaintingStyle.fill
      ..color = primary;

    final fillSecondary = Paint()
      ..style = PaintingStyle.fill
      ..color = secondary;

    if (accessoryId.startsWith('acc_fiocco_')) {
      // Fiocco farfalla sopra il cerchio
      final bw = w * 0.26;
      final bh = h * 0.34;
      final leftWing = Path()
        ..moveTo(cx, cy)
        ..cubicTo(cx - bw * 0.4, cy - bh, cx - bw * 1.15, cy - bh * 0.85, cx - bw, cy)
        ..cubicTo(cx - bw * 1.15, cy + bh * 0.85, cx - bw * 0.4, cy + bh, cx, cy)
        ..close();
      final rightWing = Path()
        ..moveTo(cx, cy)
        ..cubicTo(cx + bw * 0.4, cy - bh, cx + bw * 1.15, cy - bh * 0.85, cx + bw, cy)
        ..cubicTo(cx + bw * 1.15, cy + bh * 0.85, cx + bw * 0.4, cy + bh, cx, cy)
        ..close();

      canvas.drawPath(leftWing, fillPrimary);
      canvas.drawPath(rightWing, fillPrimary);
      if (accessoryId == 'acc_fiocco_nero') {
        final silverStroke = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (w * 0.028).clamp(1.0, 2.0)
          ..color = secondary;
        canvas.drawPath(leftWing, silverStroke);
        canvas.drawPath(rightWing, silverStroke);
      } else {
        canvas.drawPath(leftWing, outline);
        canvas.drawPath(rightWing, outline);
      }

      // Nodo centrale del fiocco
      final knotR = (w * 0.068).clamp(2.2, 6.5);
      canvas.drawCircle(Offset(cx, cy), knotR, fillSecondary);
      canvas.drawCircle(Offset(cx, cy), knotR, outline);
      return;
    }

    if (accessoryId == 'acc_aureola') {
      final haloRect = Rect.fromCenter(
        center: Offset(cx, h * 0.38),
        width: w * 0.56,
        height: h * 0.24,
      );
      final glow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.09).clamp(2.5, 7.0)
        ..color = const Color(0xFFCEFF32).withValues(alpha: 0.38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.055).clamp(1.8, 4.5)
        ..color = const Color(0xFFE5FF8A);
      canvas.drawOval(haloRect, glow);
      canvas.drawOval(haloRect, outline..strokeWidth = (w * 0.075).clamp(2.4, 5.8));
      canvas.drawOval(haloRect, ring);
      return;
    }

    if (accessoryId == 'acc_corna_diavolo') {
      for (final dir in [-1.0, 1.0]) {
        final baseX = cx + dir * w * 0.21;
        final baseY = h * 0.68;
        final horn = Path()
          ..moveTo(baseX - dir * w * 0.07, baseY)
          ..quadraticBezierTo(
            baseX + dir * w * 0.04,
            h * 0.30,
            baseX + dir * w * 0.14,
            h * 0.18,
          )
          ..quadraticBezierTo(
            baseX + dir * w * 0.13,
            h * 0.45,
            baseX + dir * w * 0.06,
            baseY + h * 0.04,
          )
          ..close();
        canvas.drawPath(horn, fillPrimary);
        canvas.drawPath(horn, outline);
      }
      return;
    }

    if (accessoryId == 'acc_orecchie_neon') {
      for (final dir in [-1.0, 1.0]) {
        final bx = cx + dir * w * 0.22;
        final by = h * 0.70;
        final outer = Path()
          ..moveTo(bx - dir * w * 0.10, by)
          ..lineTo(bx + dir * w * 0.06, h * 0.20)
          ..lineTo(bx + dir * w * 0.14, by + h * 0.05)
          ..close();
        final inner = Path()
          ..moveTo(bx - dir * w * 0.05, by - h * 0.03)
          ..lineTo(bx + dir * w * 0.05, h * 0.32)
          ..lineTo(bx + dir * w * 0.10, by + h * 0.01)
          ..close();
        canvas.drawPath(outer, fillPrimary);
        canvas.drawPath(outer, outline);
        canvas.drawPath(inner, fillSecondary);
      }
      return;
    }

    if (accessoryId == 'acc_corona_argento' ||
        accessoryId == 'acc_corona_oro' ||
        accessoryId == 'acc_corona_diamanti') {
      final cw = w * 0.46;
      final topY = h * 0.20;
      final botY = h * 0.64;
      final crown = Path()
        ..moveTo(cx - cw / 2, botY)
        ..lineTo(cx - cw * 0.56, topY + h * 0.08)
        ..lineTo(cx - cw * 0.22, botY - h * 0.17)
        ..lineTo(cx, topY)
        ..lineTo(cx + cw * 0.22, botY - h * 0.17)
        ..lineTo(cx + cw * 0.56, topY + h * 0.08)
        ..lineTo(cx + cw / 2, botY)
        ..close();
      canvas.drawPath(crown, fillPrimary);
      canvas.drawPath(crown, outline);

      final gemR = (w * 0.036).clamp(1.3, 3.6);
      for (final pt in [
        Offset(cx - cw * 0.56, topY + h * 0.08),
        Offset(cx, topY),
        Offset(cx + cw * 0.56, topY + h * 0.08),
        Offset(cx, (topY + botY) * 0.54),
      ]) {
        canvas.drawCircle(pt, gemR, fillSecondary);
        canvas.drawCircle(pt, gemR, outline..strokeWidth = 0.9);
      }
      return;
    }

    if (accessoryId == 'acc_cappello_festa') {
      final cone = Path()
        ..moveTo(cx - w * 0.18, h * 0.65)
        ..lineTo(cx + w * 0.03, h * 0.16)
        ..lineTo(cx + w * 0.19, h * 0.65)
        ..close();
      canvas.drawPath(cone, fillPrimary);
      canvas.drawPath(cone, outline);
      final pomR = (w * 0.052).clamp(1.8, 4.5);
      canvas.drawCircle(Offset(cx + w * 0.03, h * 0.16), pomR, fillSecondary);
      canvas.drawCircle(Offset(cx + w * 0.03, h * 0.16), pomR, outline);
      return;
    }

    if (accessoryId == 'acc_stella') {
      final star = Path();
      final outerR = w * 0.19;
      final innerR = outerR * 0.45;
      final sc = Offset(cx, h * 0.44);
      for (int i = 0; i < 10; i++) {
        final r = i.isEven ? outerR : innerR;
        final a = (i * math.pi / 5) - (math.pi / 2);
        final p = Offset(sc.dx + r * math.cos(a), sc.dy + r * math.sin(a));
        if (i == 0) {
          star.moveTo(p.dx, p.dy);
        } else {
          star.lineTo(p.dx, p.dy);
        }
      }
      star.close();
      canvas.drawPath(star, fillPrimary);
      canvas.drawPath(star, outline);
      return;
    }

    if (accessoryId == 'acc_cilindro') {
      final hatTop = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.38), width: w * 0.30, height: h * 0.36),
        const Radius.circular(3),
      );
      final band = Rect.fromCenter(center: Offset(cx, h * 0.51), width: w * 0.30, height: h * 0.08);
      final brim = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.58), width: w * 0.48, height: h * 0.09),
        const Radius.circular(4),
      );
      canvas.drawRRect(hatTop, fillPrimary);
      canvas.drawRRect(hatTop, outline);
      canvas.drawRect(band, fillSecondary);
      canvas.drawRRect(brim, fillPrimary);
      canvas.drawRRect(brim, outline);
      return;
    }

    if (accessoryId == 'acc_occhiali_boss') {
      final y = h * 0.62;
      final lw = w * 0.19;
      final lh = h * 0.18;
      final leftLens = Rect.fromCenter(center: Offset(cx - w * 0.12, y), width: lw, height: lh);
      final rightLens = Rect.fromCenter(center: Offset(cx + w * 0.12, y), width: lw, height: lh);
      final bridge = Rect.fromCenter(center: Offset(cx, y - lh * 0.15), width: w * 0.08, height: lh * 0.28);
      canvas.drawRect(leftLens, fillPrimary);
      canvas.drawRect(rightLens, fillPrimary);
      canvas.drawRect(bridge, fillSecondary);
      final goldOutline = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.025).clamp(1.0, 2.0)
        ..color = secondary;
      canvas.drawRect(leftLens, goldOutline);
      canvas.drawRect(rightLens, goldOutline);
      final shine = Paint()..color = Colors.white;
      canvas.drawRect(Rect.fromLTWH(leftLens.left + 2, leftLens.top + 2, lw * 0.25, lh * 0.25), shine);
      canvas.drawRect(Rect.fromLTWH(rightLens.left + 2, rightLens.top + 2, lw * 0.25, lh * 0.25), shine);
      return;
    }

    if (accessoryId == 'acc_cuffie_dj') {
      final archRect = Rect.fromCenter(center: Offset(cx, h * 0.72), width: w * 0.64, height: h * 0.86);
      final archPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.065).clamp(2.0, 5.0)
        ..strokeCap = StrokeCap.round
        ..color = primary;
      canvas.drawArc(archRect, math.pi * 1.08, math.pi * 0.84, false, outline..strokeWidth = (w * 0.09).clamp(2.8, 6.8));
      canvas.drawArc(archRect, math.pi * 1.08, math.pi * 0.84, false, archPaint);
      for (final dir in [-1.0, 1.0]) {
        final pad = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx + dir * w * 0.31, h * 0.70), width: w * 0.09, height: h * 0.24),
          const Radius.circular(4),
        );
        canvas.drawRRect(pad, fillSecondary);
        canvas.drawRRect(pad, outline..strokeWidth = 1.2);
      }
      return;
    }

    if (accessoryId == 'acc_fiamma_viva') {
      final flameOuter = Path()
        ..moveTo(cx - w * 0.20, h * 0.64)
        ..quadraticBezierTo(cx - w * 0.24, h * 0.32, cx - w * 0.10, h * 0.22)
        ..quadraticBezierTo(cx - w * 0.05, h * 0.38, cx, h * 0.12)
        ..quadraticBezierTo(cx + w * 0.07, h * 0.38, cx + w * 0.12, h * 0.22)
        ..quadraticBezierTo(cx + w * 0.24, h * 0.34, cx + w * 0.20, h * 0.64)
        ..close();
      final flameInner = Path()
        ..moveTo(cx - w * 0.10, h * 0.63)
        ..quadraticBezierTo(cx - w * 0.08, h * 0.42, cx, h * 0.28)
        ..quadraticBezierTo(cx + w * 0.08, h * 0.42, cx + w * 0.10, h * 0.63)
        ..close();
      canvas.drawPath(flameOuter, fillPrimary);
      canvas.drawPath(flameOuter, outline);
      canvas.drawPath(flameInner, fillSecondary);
      return;
    }

    if (accessoryId == 'acc_alloro_imperiale') {
      final leafPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.055).clamp(1.8, 4.2)
        ..strokeCap = StrokeCap.round
        ..color = primary;
      final leftArc = Rect.fromCenter(center: Offset(cx, h * 0.72), width: w * 0.56, height: h * 0.74);
      canvas.drawArc(leftArc, math.pi * 1.05, math.pi * 0.36, false, outline..strokeWidth = (w * 0.08).clamp(2.5, 5.5));
      canvas.drawArc(leftArc, math.pi * 1.59, math.pi * 0.36, false, outline);
      canvas.drawArc(leftArc, math.pi * 1.05, math.pi * 0.36, false, leafPaint);
      canvas.drawArc(leftArc, math.pi * 1.59, math.pi * 0.36, false, leafPaint);
      canvas.drawCircle(Offset(cx, h * 0.35), (w * 0.045).clamp(1.5, 3.8), fillSecondary);
      return;
    }

    if (accessoryId == 'acc_fulmini_zeus') {
      for (final dir in [-1.0, 1.0]) {
        final bx = cx + dir * w * 0.16;
        final bolt = Path()
          ..moveTo(bx + dir * w * 0.04, h * 0.14)
          ..lineTo(bx - dir * w * 0.06, h * 0.42)
          ..lineTo(bx + dir * w * 0.02, h * 0.42)
          ..lineTo(bx - dir * w * 0.05, h * 0.66)
          ..lineTo(bx + dir * w * 0.10, h * 0.36)
          ..lineTo(bx + dir * w * 0.02, h * 0.36)
          ..close();
        canvas.drawPath(bolt, dir < 0 ? fillPrimary : fillSecondary);
        canvas.drawPath(bolt, outline..strokeWidth = 1.1);
      }
      return;
    }

    // Fischietto d'Oro VAR (acc_fischietto_var) & fallback medaglione
    final badgeRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, h * 0.46), width: w * 0.34, height: h * 0.30),
      const Radius.circular(6),
    );
    canvas.drawRRect(badgeRect, fillPrimary);
    canvas.drawRRect(badgeRect, outline);
    final screenRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, h * 0.46), width: w * 0.22, height: h * 0.17),
      const Radius.circular(3),
    );
    canvas.drawRRect(screenRect, Paint()..color = const Color(0xFF100B20));
  }

  @override
  bool shouldRepaint(covariant FantaAccessoryPainter oldDelegate) =>
      oldDelegate.accessoryId != accessoryId ||
      oldDelegate.primary != primary;
}
