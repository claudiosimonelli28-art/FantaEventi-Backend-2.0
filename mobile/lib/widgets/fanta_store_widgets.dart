import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/fanta_store_catalog.dart';
import '../models/utente.dart';
import 'acid_night_icons.dart';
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

/// Mini anello neon 3D usato per rappresentare la categoria "Cornici" nei tab e negli slot attivi
class FantaFrameCategoryMiniIcon extends StatelessWidget {
  final double size;

  const FantaFrameCategoryMiniIcon({
    super.key,
    this.size = 16,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: const FantaFramePainter(
          frameId: 'cor_viola_arcade',
          primary: Color(0xFFCEFF32),
          secondary: Color(0xFFFF4FB3),
          strokeWidth: 2.8,
        ),
      ),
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

/// Targhetta 3D Glossy Acid Night sotto o accanto al Nickname dell'utente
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
    if (cleanId == 'tag_cofounder_caterina') {
      return FounderBadge(nickname: 'ca(senzatet)terina', isLarge: !compact);
    }
    if (cleanId == 'tag_cofounder_andrej') {
      return FounderBadge(nickname: 'andrejkoymaschi', isLarge: !compact);
    }
    if (cleanId == 'tag_vip_club') {
      return VipBadge(isLarge: !compact);
    }

    final item = FantaStoreCatalog.byId[cleanId];
    if (item == null || item.categoria != FantaStoreCategory.targhetta) {
      return const SizedBox.shrink();
    }

    final radius = BorderRadius.circular(compact ? 10 : 14);
    final topBg = Color.lerp(const Color(0xFF24164A), item.primaryColor, 0.34)!;
    final botBg = Color.lerp(const Color(0xFF120B26), item.secondaryColor, 0.28)!;
    final borderCol = Color.lerp(item.primaryColor, Colors.white, 0.16)!;

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF240642).withValues(alpha: 0.75),
            blurRadius: 0,
            offset: Offset(0, compact ? 1.5 : 2.2),
          ),
          if (!compact)
            BoxShadow(
              color: item.primaryColor.withValues(alpha: 0.30),
              blurRadius: 9,
              spreadRadius: 0.4,
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(
          children: [
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 7.5 : 11.5,
                vertical: compact ? 2.5 : 4.5,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [topBg, botBg],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: radius,
                border: Border.all(
                  color: borderCol.withValues(alpha: 0.92),
                  width: compact ? 1.1 : 1.4,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Acid3dIcon(
                    item.iconAsset,
                    size: compact ? 13.5 : 17.5,
                  ),
                  SizedBox(width: compact ? 4.5 : 6),
                  Flexible(
                    fit: FlexFit.loose,
                    child: Text(
                      item.nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: compact ? 9.5 : 11.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFF9F7FF),
                        letterSpacing: 0.25,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Riflesso superiore glossy 3D
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: compact ? 8 : 11,
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: 0.16),
                        Colors.white.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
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

/// Anteprima 3D Acid Night di un singolo oggetto per le card dello Store, dell'Armadietto e dei Dialoghi
class FantaStoreItemVisualPreview extends StatelessWidget {
  final FantaStoreItem item;
  final double size;
  final bool compactTarghettaEmblem;

  const FantaStoreItemVisualPreview({
    super.key,
    required this.item,
    this.size = 54,
    this.compactTarghettaEmblem = false,
  });

  @override
  Widget build(BuildContext context) {
    if (item.categoria == FantaStoreCategory.targhetta) {
      if (!compactTarghettaEmblem) {
        return Center(
          child: UserTarghettaPill(targhettaId: item.id, compact: false),
        );
      }
      // Emblema 3D Glossy Acid Night per il riquadro miniatura 68x62 delle card Negozio/Armadietto
      return SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: size * 0.92,
              height: size * 0.92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.25, -0.35),
                  radius: 0.95,
                  colors: [
                    Color.lerp(const Color(0xFF2E1D5E), item.primaryColor, 0.36)!,
                    const Color(0xFF140D29),
                  ],
                ),
                border: Border.all(
                  color: item.primaryColor.withValues(alpha: 0.88),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: item.primaryColor.withValues(alpha: 0.32),
                    blurRadius: 7,
                  ),
                ],
              ),
              child: Center(
                child: Acid3dIcon(
                  item.iconAsset,
                  size: (size * 0.62).clamp(22.0, 38.0),
                  width: item.iconAsset == AcidNightAssets.papponeBadge
                      ? (size * 0.86).clamp(30.0, 54.0)
                      : null,
                ),
              ),
            ),
            // Mini barra targhetta 3D alla base dell'emblema
            Positioned(
              bottom: 1,
              child: Container(
                width: size * 0.64,
                height: 6,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [item.primaryColor, item.secondaryColor],
                  ),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: const Color(0xFF240642), width: 1.1),
                ),
              ),
            ),
          ],
        ),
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
            strokeWidth: 4.4,
          ),
          child: Center(
            child: Container(
              width: size - 14,
              height: size - 14,
              decoration: const BoxDecoration(
                color: Color(0xFF160F2E),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Acid3dIcon(
                  AcidNightAssets.feMonogramma,
                  size: (size * 0.42).clamp(15.0, 26.0),
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Accessorio 3D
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

  static const Color _plum = Color(0xFF240642);

  void _drawSpecularArc(Canvas canvas, Rect rect, double sw) {
    final glossRect = rect.deflate(sw * 0.16);
    final glossPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (sw * 0.28).clamp(0.7, 1.8)
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.46);
    canvas.drawArc(glossRect, -math.pi * 0.80, math.pi * 0.48, false, glossPaint);
  }

  void _draw3dGem(Canvas canvas, Offset pos, double r, Color color) {
    final plumPaint = Paint()..color = _plum;
    canvas.drawCircle(pos, r + 1.0, plumPaint);

    final gemRect = Rect.fromCircle(center: pos, radius: r);
    final gemPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.35),
        radius: 0.95,
        colors: [
          Colors.white,
          Color.lerp(color, Colors.white, 0.30)!,
          color,
          Color.lerp(color, _plum, 0.45)!,
        ],
        stops: const [0.0, 0.25, 0.68, 1.0],
      ).createShader(gemRect);
    canvas.drawCircle(pos, r, gemPaint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - (strokeWidth / 2);
    if (radius <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // 1. Glow esterno neon morbido
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 1.85
      ..color = primary.withValues(alpha: 0.34)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5);
    canvas.drawCircle(center, radius, glowPaint);

    // 2. Bordo esterno/interno Dark-Plum #240642 stile sticker 3D Acid Night
    final casingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + (strokeWidth * 0.42).clamp(1.1, 2.2)
      ..color = _plum;
    canvas.drawCircle(center, radius, casingPaint);

    if (frameId == 'cor_sotto_var') {
      // Strisce 3D giallo-oro / notte profonda stile zona calda F.E.A.R.
      const int segments = 16;
      const double step = (2 * math.pi) / segments;
      for (int i = 0; i < segments; i++) {
        final segPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..color = i.isEven ? const Color(0xFFFFC928) : const Color(0xFF140D2B);
        canvas.drawArc(rect, i * step, step, false, segPaint);
      }
      final goldRim = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (strokeWidth * 0.22).clamp(0.7, 1.2)
        ..color = const Color(0xFFFFEA75);
      canvas.drawCircle(center, radius + strokeWidth * 0.46, goldRim);
      _drawSpecularArc(canvas, rect, strokeWidth);
      return;
    }

    if (frameId == 'cor_doppio_argento') {
      final outerRect = Rect.fromCircle(center: center, radius: radius + strokeWidth * 0.22);
      final innerRect = Rect.fromCircle(center: center, radius: radius - strokeWidth * 0.26);
      final outer = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 0.48
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFD8D2EE),
            Color(0xFF8E84B8),
            Color(0xFFFFFFFF),
          ],
        ).createShader(outerRect);
      final inner = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 0.40
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFB9B0D9),
            Color(0xFFFFFFFF),
            Color(0xFF7E74A6),
            Color(0xFFB9B0D9),
          ],
        ).createShader(innerRect);
      canvas.drawCircle(center, radius + strokeWidth * 0.22, outer);
      canvas.drawCircle(center, radius - strokeWidth * 0.26, inner);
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
            Color(0xFF00E5FF),
            Color(0xFF8C5CFF),
            Color(0xFFFF4FB3),
          ],
        ).createShader(rect);
      canvas.drawCircle(center, radius, rainbowPaint);
      _drawSpecularArc(canvas, rect, strokeWidth);
      return;
    }

    // Gradiente 3D principale per tutte le altre cornici
    final List<Color> gradColors = (frameId == 'cor_fiamma')
        ? const [
            Color(0xFFFF3D57),
            Color(0xFFFF8A3D),
            Color(0xFFFFD54F),
            Color(0xFFFF6D00),
            Color(0xFFFF3D57),
          ]
        : (frameId == 'cor_vip_gold' || frameId == 'cor_oro_puro')
            ? const [
                Color(0xFFFFF59D),
                Color(0xFFFFC928),
                Color(0xFFD97706),
                Color(0xFFFFF59D),
                Color(0xFFB45309),
                Color(0xFFFFF59D),
              ]
            : (frameId == 'cor_leggenda')
                ? const [
                    Color(0xFFFF4FB3),
                    Color(0xFFFFC928),
                    Color(0xFF67E8F9),
                    Color(0xFF9A45FF),
                    Color(0xFFFF4FB3),
                  ]
                : [
                    Color.lerp(primary, Colors.white, 0.28)!,
                    primary,
                    secondary,
                    Color.lerp(primary, _plum, 0.25)!,
                    Color.lerp(primary, Colors.white, 0.28)!,
                  ];

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..shader = SweepGradient(colors: gradColors).createShader(rect);
    canvas.drawCircle(center, radius, ringPaint);
    _drawSpecularArc(canvas, rect, strokeWidth);

    // Gemme 3D sferiche sfaccettate per le cornici di prestigio
    if (frameId == 'cor_ghiaccio' ||
        frameId == 'cor_tempesta' ||
        frameId == 'cor_leggenda' ||
        frameId == 'cor_vip_gold') {
      final gemColor = frameId == 'cor_leggenda'
          ? const Color(0xFF67E8F9)
          : (frameId == 'cor_vip_gold' ? const Color(0xFFFFE066) : secondary);
      final double dotR = (strokeWidth * 0.66).clamp(1.7, 4.2);
      for (int i = 0; i < 4; i++) {
        final angle = (i * math.pi / 2) - (math.pi / 4);
        final pos = Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        );
        _draw3dGem(canvas, pos, dotR, gemColor);
      }
    }
  }

  @override
  bool shouldRepaint(covariant FantaFramePainter oldDelegate) =>
      oldDelegate.frameId != frameId ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary;
}

/// Disegnatore vettoriale 3D Glossy "Acid Night" per tutti i 18 Accessori del FantaStore.
/// Ogni oggetto combina: alone neon morbido, contorno sticker Dark-Plum `#240642`,
/// shading volumetrico a 3 stop, bisellature interne e riflessi speculari lucidi.
class FantaAccessoryPainter extends CustomPainter {
  final String accessoryId;
  final Color primary;
  final Color secondary;

  const FantaAccessoryPainter({
    required this.accessoryId,
    required this.primary,
    required this.secondary,
  });

  static const Color _plum = Color(0xFF240642);

  Shader _volumetricShader(
    Rect bounds,
    Color base, {
    Color? topLight,
    Color? bottomShade,
  }) {
    final safeRect = bounds.isEmpty ? const Rect.fromLTWH(0, 0, 10, 10) : bounds;
    return LinearGradient(
      begin: const Alignment(-0.35, -0.92),
      end: const Alignment(0.38, 0.98),
      colors: [
        topLight ?? Color.lerp(base, Colors.white, 0.42)!,
        base,
        bottomShade ?? Color.lerp(base, const Color(0xFF1A0536), 0.45)!,
      ],
      stops: const [0.0, 0.48, 1.0],
    ).createShader(safeRect);
  }

  void _draw3dShape(
    Canvas canvas,
    Path path,
    Color base,
    double strokeW, {
    Color? glowColor,
    Color? topLight,
    Color? bottomShade,
    Color? innerRimColor,
  }) {
    final bounds = path.getBounds();
    if (glowColor != null) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW * 2.2
          ..color = glowColor.withValues(alpha: 0.30)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, (strokeW * 1.6).clamp(1.5, 4.5)),
      );
    }

    // Contorno esterno Dark-Plum #240642 disegnato dietro il riempimento (effetto sticker 3D pulito)
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW * 2.15
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..color = _plum,
    );

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = _volumetricShader(
          bounds,
          base,
          topLight: topLight,
          bottomShade: bottomShade,
        ),
    );

    if (innerRimColor != null) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (strokeW * 0.65).clamp(0.8, 1.8)
          ..strokeJoin = StrokeJoin.round
          ..color = innerRimColor,
      );
    }
  }

  void _draw3dSphere(
    Canvas canvas,
    Offset center,
    double r,
    Color base,
    double strokeW,
  ) {
    canvas.drawCircle(center, r + strokeW * 0.9, Paint()..color = _plum);
    final rect = Rect.fromCircle(center: center, radius: r);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.38),
          radius: 0.95,
          colors: [
            Colors.white,
            Color.lerp(base, Colors.white, 0.35)!,
            base,
            Color.lerp(base, _plum, 0.50)!,
          ],
          stops: const [0.0, 0.22, 0.65, 1.0],
        ).createShader(rect),
    );
    if (r >= 2.2) {
      canvas.drawCircle(
        Offset(center.dx - r * 0.28, center.dy - r * 0.28),
        (r * 0.24).clamp(0.6, 2.0),
        Paint()..color = Colors.white.withValues(alpha: 0.78),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h * 0.55;
    final sw = (w * 0.032).clamp(1.05, 2.35);

    final glossStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (sw * 0.85).clamp(0.9, 2.1)
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.62);

    // 1-3. FIOCCHI 3D GLOSSY (Rosa, Blu, Nero Elegante)
    if (accessoryId.startsWith('acc_fiocco_')) {
      final bool isBlack = accessoryId == 'acc_fiocco_nero';
      final bw = w * 0.28;
      final bh = h * 0.36;

      // Codine inferiori del fiocco
      for (final dir in [-1.0, 1.0]) {
        final tail = Path()
          ..moveTo(cx + dir * w * 0.02, cy + bh * 0.15)
          ..lineTo(cx + dir * bw * 0.58, cy + bh * 0.82)
          ..lineTo(cx + dir * bw * 0.34, cy + bh * 0.66)
          ..lineTo(cx + dir * bw * 0.25, cy + bh * 0.88)
          ..lineTo(cx, cy + bh * 0.30)
          ..close();
        _draw3dShape(
          canvas,
          tail,
          Color.lerp(primary, _plum, 0.22)!,
          sw * 0.88,
          innerRimColor: isBlack ? secondary.withValues(alpha: 0.7) : null,
        );
      }

      final leftWing = Path()
        ..moveTo(cx, cy)
        ..cubicTo(cx - bw * 0.38, cy - bh * 1.06, cx - bw * 1.18, cy - bh * 0.90, cx - bw, cy)
        ..cubicTo(cx - bw * 1.18, cy + bh * 0.90, cx - bw * 0.38, cy + bh * 1.06, cx, cy)
        ..close();
      final rightWing = Path()
        ..moveTo(cx, cy)
        ..cubicTo(cx + bw * 0.38, cy - bh * 1.06, cx + bw * 1.18, cy - bh * 0.90, cx + bw, cy)
        ..cubicTo(cx + bw * 1.18, cy + bh * 0.90, cx + bw * 0.38, cy + bh * 1.06, cx, cy)
        ..close();

      _draw3dShape(
        canvas,
        leftWing,
        primary,
        sw,
        glowColor: isBlack ? secondary : primary,
        topLight: isBlack ? const Color(0xFF56428F) : null,
        bottomShade: isBlack ? const Color(0xFF130B28) : null,
        innerRimColor: isBlack ? secondary.withValues(alpha: 0.88) : null,
      );
      _draw3dShape(
        canvas,
        rightWing,
        primary,
        sw,
        glowColor: isBlack ? secondary : primary,
        topLight: isBlack ? const Color(0xFF56428F) : null,
        bottomShade: isBlack ? const Color(0xFF130B28) : null,
        innerRimColor: isBlack ? secondary.withValues(alpha: 0.88) : null,
      );

      // Pieghe 3D interne vicino al nodo + riflessi speculari superiori
      final creasePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (sw * 0.75).clamp(0.8, 1.7)
        ..strokeCap = StrokeCap.round
        ..color = _plum.withValues(alpha: 0.55);
      canvas.drawLine(Offset(cx - bw * 0.18, cy - bh * 0.06), Offset(cx - bw * 0.54, cy - bh * 0.14), creasePaint);
      canvas.drawLine(Offset(cx + bw * 0.18, cy - bh * 0.06), Offset(cx + bw * 0.54, cy - bh * 0.14), creasePaint);

      final leftShine = Path()
        ..moveTo(cx - bw * 0.82, cy - bh * 0.24)
        ..quadraticBezierTo(cx - bw * 0.68, cy - bh * 0.56, cx - bw * 0.36, cy - bh * 0.42);
      final rightShine = Path()
        ..moveTo(cx + bw * 0.36, cy - bh * 0.42)
        ..quadraticBezierTo(cx + bw * 0.68, cy - bh * 0.56, cx + bw * 0.82, cy - bh * 0.24);
      canvas.drawPath(leftShine, glossStroke);
      canvas.drawPath(rightShine, glossStroke);

      // Nodo centrale sferico 3D
      final knotR = (w * 0.076).clamp(2.4, 7.2);
      _draw3dSphere(canvas, Offset(cx, cy), knotR, isBlack ? secondary : primary, sw);
      return;
    }

    // 4. CAPPELLINO DA FESTA 3D (Cono Acid Night con strisce diagonali + pon-pon 3D)
    if (accessoryId == 'acc_cappello_festa') {
      final topPt = Offset(cx + w * 0.02, h * 0.15);
      final leftBase = Offset(cx - w * 0.19, h * 0.65);
      final rightBase = Offset(cx + w * 0.20, h * 0.65);

      final cone = Path()
        ..moveTo(leftBase.dx, leftBase.dy)
        ..lineTo(topPt.dx, topPt.dy)
        ..lineTo(rightBase.dx, rightBase.dy)
        ..quadraticBezierTo(cx, h * 0.71, leftBase.dx, leftBase.dy)
        ..close();

      _draw3dShape(
        canvas,
        cone,
        primary,
        sw,
        glowColor: secondary,
      );

      // Strisce festive 3D Acid Lime & Amber ritagliate dentro il cono
      canvas.save();
      canvas.clipPath(cone);
      final stripeLime = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (h * 0.095).clamp(2.0, 6.0)
        ..color = const Color(0xFFCEFF32);
      final stripeAmber = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (h * 0.085).clamp(1.8, 5.4)
        ..color = const Color(0xFFFFB547);
      canvas.drawLine(Offset(cx - w * 0.22, h * 0.44), Offset(cx + w * 0.22, h * 0.34), stripeLime);
      canvas.drawLine(Offset(cx - w * 0.22, h * 0.60), Offset(cx + w * 0.24, h * 0.50), stripeAmber);
      // Riflesso verticale lucido sul lato sinistro del cono
      canvas.drawLine(
        Offset(topPt.dx - w * 0.015, topPt.dy + h * 0.07),
        Offset(leftBase.dx + w * 0.055, leftBase.dy - h * 0.05),
        glossStroke,
      );
      canvas.restore();

      // Ridisegna solo il profilo netto Dark-Plum sopra le strisce
      canvas.drawPath(
        cone,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = sw
          ..strokeJoin = StrokeJoin.round
          ..color = _plum,
      );

      // Pon-pon sferico 3D Neon Pink in cima
      final pomR = (w * 0.064).clamp(2.2, 5.8);
      _draw3dSphere(canvas, topPt, pomR, secondary, sw);
      return;
    }

    // 5. STELLA BRILLANTE D'ORO 3D
    if (accessoryId == 'acc_stella') {
      final star = Path();
      final outerR = w * 0.21;
      final innerR = outerR * 0.48;
      final sc = Offset(cx, h * 0.43);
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

      _draw3dShape(
        canvas,
        star,
        primary,
        sw,
        glowColor: const Color(0xFFFFD54F),
        topLight: const Color(0xFFFFF8B8),
        bottomShade: const Color(0xFFD97706),
      );

      // Sfaccettatura interna 3D luminosa
      final innerStar = Path();
      for (int i = 0; i < 10; i++) {
        final r = (i.isEven ? outerR : innerR) * 0.56;
        final a = (i * math.pi / 5) - (math.pi / 2);
        final p = Offset(sc.dx + r * math.cos(a), sc.dy + r * math.sin(a));
        if (i == 0) {
          innerStar.moveTo(p.dx, p.dy);
        } else {
          innerStar.lineTo(p.dx, p.dy);
        }
      }
      innerStar.close();
      canvas.drawPath(
        innerStar,
        Paint()..color = const Color(0xFFFFF9C4).withValues(alpha: 0.45),
      );
      canvas.drawLine(
        Offset(sc.dx - outerR * 0.14, sc.dy - outerR * 0.58),
        Offset(sc.dx - outerR * 0.48, sc.dy - outerR * 0.18),
        glossStroke,
      );
      return;
    }

    // 6. AUREOLA DA ANGIOLETTO 3D DORATA
    if (accessoryId == 'acc_aureola') {
      final haloRect = Rect.fromCenter(
        center: Offset(cx, h * 0.37),
        width: w * 0.58,
        height: h * 0.25,
      );
      final tubeW = (w * 0.062).clamp(2.0, 5.2);

      // Alone celestiale dorato
      canvas.drawOval(
        haloRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = tubeW * 2.1
          ..color = const Color(0xFFFFD54F).withValues(alpha: 0.42)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
      );

      // Contorno sticker Dark-Plum
      canvas.drawOval(
        haloRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = tubeW + sw * 1.9
          ..color = _plum,
      );

      // Anello toroidale d'oro 3D
      canvas.drawOval(
        haloRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = tubeW
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFFFF9C4),
              Color(0xFFFFC928),
              Color(0xFFE67E00),
            ],
          ).createShader(haloRect),
      );

      // Riflesso lucido sull'arco superiore dell'aureola
      canvas.drawArc(
        haloRect.deflate(tubeW * 0.12),
        -math.pi * 0.85,
        math.pi * 0.70,
        false,
        glossStroke,
      );
      return;
    }

    // 7. CORNA DA DIAVOLETTO 3D GLOSSY
    if (accessoryId == 'acc_corna_diavolo') {
      for (final dir in [-1.0, 1.0]) {
        final baseX = cx + dir * w * 0.20;
        final baseY = h * 0.67;
        final horn = Path()
          ..moveTo(baseX - dir * w * 0.075, baseY)
          ..cubicTo(
            baseX - dir * w * 0.03,
            h * 0.36,
            baseX + dir * w * 0.05,
            h * 0.21,
            baseX + dir * w * 0.16,
            h * 0.15,
          )
          ..cubicTo(
            baseX + dir * w * 0.14,
            h * 0.34,
            baseX + dir * w * 0.12,
            h * 0.50,
            baseX + dir * w * 0.065,
            baseY + h * 0.04,
          )
          ..quadraticBezierTo(baseX, baseY + h * 0.06, baseX - dir * w * 0.075, baseY)
          ..close();

        _draw3dShape(
          canvas,
          horn,
          primary,
          sw,
          glowColor: const Color(0xFFFF3D57),
          topLight: const Color(0xFFFF8FA3),
          bottomShade: secondary,
        );

        final hornShine = Path()
          ..moveTo(baseX - dir * w * 0.03, baseY - h * 0.10)
          ..quadraticBezierTo(
            baseX + dir * w * 0.02,
            h * 0.34,
            baseX + dir * w * 0.11,
            h * 0.22,
          );
        canvas.drawPath(hornShine, glossStroke);
      }
      return;
    }

    // 8. ORECCHIE GATTO CYBER-NEON 3D
    if (accessoryId == 'acc_orecchie_neon') {
      for (final dir in [-1.0, 1.0]) {
        final bx = cx + dir * w * 0.22;
        final by = h * 0.69;
        final outer = Path()
          ..moveTo(bx - dir * w * 0.11, by)
          ..quadraticBezierTo(bx + dir * w * 0.02, h * 0.22, bx + dir * w * 0.06, h * 0.18)
          ..quadraticBezierTo(bx + dir * w * 0.13, h * 0.38, bx + dir * w * 0.15, by + h * 0.05)
          ..close();
        final inner = Path()
          ..moveTo(bx - dir * w * 0.055, by - h * 0.03)
          ..lineTo(bx + dir * w * 0.055, h * 0.31)
          ..lineTo(bx + dir * w * 0.105, by + h * 0.01)
          ..close();

        _draw3dShape(
          canvas,
          outer,
          primary,
          sw,
          glowColor: secondary,
        );
        canvas.drawPath(
          inner,
          Paint()
            ..shader = _volumetricShader(
              inner.getBounds(),
              secondary,
              topLight: const Color(0xFFFFA8DC),
              bottomShade: const Color(0xFF9D174D),
            ),
        );
        // LED cyber Acid Lime
        canvas.drawLine(
          Offset(bx - dir * w * 0.06, by - h * 0.14),
          Offset(bx + dir * w * 0.035, h * 0.26),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (sw * 0.75).clamp(0.8, 1.7)
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFFCEFF32),
        );
      }
      return;
    }

    // 9. OCCHIALI SCURI BOSS 3D CON MONTATURA D'ORO
    if (accessoryId == 'acc_occhiali_boss') {
      final y = h * 0.60;
      final lw = w * 0.21;
      final lh = h * 0.21;
      final rad = Radius.circular((w * 0.04).clamp(1.8, 4.5));

      final leftRect = Rect.fromCenter(center: Offset(cx - w * 0.125, y), width: lw, height: lh);
      final rightRect = Rect.fromCenter(center: Offset(cx + w * 0.125, y), width: lw, height: lh);
      final topBar = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, y - lh * 0.38), width: w * 0.48, height: lh * 0.26),
        const Radius.circular(3),
      );

      final leftRRect = RRect.fromRectAndRadius(leftRect, rad);
      final rightRRect = RRect.fromRectAndRadius(rightRect, rad);

      final fullFrame = Path()
        ..addRRect(topBar)
        ..addRRect(leftRRect.inflate(sw * 0.55))
        ..addRRect(rightRRect.inflate(sw * 0.55));

      // Montatura d'oro 3D con contorno Dark-Plum
      _draw3dShape(
        canvas,
        fullFrame,
        secondary,
        sw * 0.9,
        glowColor: secondary,
        topLight: const Color(0xFFFFF8B8),
        bottomShade: const Color(0xFFB45309),
      );

      // Lenti ossidiana-viola lucide
      for (final rrect in [leftRRect, rightRRect]) {
        final rBounds = rrect.outerRect;
        canvas.drawRRect(
          rrect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF34245E),
                primary,
                const Color(0xFF070412),
              ],
            ).createShader(rBounds),
        );
        // Doppio riflesso diagonale glossy sul vetro
        final slash = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (sw * 0.85).clamp(0.9, 1.9)
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.78);
        canvas.drawLine(
          Offset(rBounds.left + lw * 0.20, rBounds.bottom - lh * 0.22),
          Offset(rBounds.left + lw * 0.52, rBounds.top + lh * 0.20),
          slash,
        );
      }
      return;
    }

    // 10. FISCHIETTO D'ORO F.E.A.R. 3D
    if (accessoryId == 'acc_fischietto_var') {
      final drumCenter = Offset(cx - w * 0.06, h * 0.49);
      final drumR = (h * 0.20).clamp(4.0, 13.0);

      // Anellino metallico portafischietto a sinistra
      final ringCenter = Offset(drumCenter.dx - drumR * 1.15, drumCenter.dy + drumR * 0.05);
      final ringR = drumR * 0.36;
      canvas.drawCircle(
        ringCenter,
        ringR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = sw * 1.8
          ..color = _plum,
      );
      canvas.drawCircle(
        ringCenter,
        ringR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = sw * 0.9
          ..color = const Color(0xFFFFF59D),
      );

      // Corpo sagomato 3D del fischietto (camera cilindrica + beccuccio a destra)
      final whistle = Path()
        ..addOval(Rect.fromCircle(center: drumCenter, radius: drumR))
        ..moveTo(drumCenter.dx, drumCenter.dy - drumR)
        ..lineTo(cx + w * 0.22, drumCenter.dy - drumR * 0.78)
        ..lineTo(cx + w * 0.24, drumCenter.dy - drumR * 0.12)
        ..lineTo(drumCenter.dx + drumR * 0.55, drumCenter.dy + drumR * 0.52)
        ..close();

      _draw3dShape(
        canvas,
        whistle,
        primary,
        sw,
        glowColor: const Color(0xFFFFD54F),
        topLight: const Color(0xFFFFF9C4),
        bottomShade: const Color(0xFFC66900),
      );

      // Fessura scura dell'aria in alto
      final vent = Path()
        ..moveTo(drumCenter.dx + drumR * 0.35, drumCenter.dy - drumR * 0.92)
        ..lineTo(drumCenter.dx + drumR * 0.95, drumCenter.dy - drumR * 0.85)
        ..lineTo(drumCenter.dx + drumR * 0.65, drumCenter.dy - drumR * 0.32)
        ..close();
      canvas.drawPath(vent, Paint()..color = _plum);

      // Medaglione circolare laterale con nucleo Acid Lime F.E.A.R.
      canvas.drawCircle(
        drumCenter,
        drumR * 0.54,
        Paint()
          ..style = PaintingStyle.fill
          ..color = const Color(0xFFE67E00),
      );
      _draw3dSphere(canvas, drumCenter, drumR * 0.36, const Color(0xFFCEFF32), sw * 0.65);

      // Tacche sonore neon Acid Lime sopra il fischietto
      final wavePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (sw * 0.85).clamp(0.9, 1.9)
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFCEFF32);
      canvas.drawLine(
        Offset(drumCenter.dx + drumR * 0.48, h * 0.22),
        Offset(drumCenter.dx + drumR * 0.58, h * 0.13),
        wavePaint,
      );
      canvas.drawLine(
        Offset(drumCenter.dx + drumR * 0.95, h * 0.24),
        Offset(drumCenter.dx + drumR * 1.20, h * 0.16),
        wavePaint,
      );
      return;
    }

    // 11. CILINDRO MAGICO REALE 3D
    if (accessoryId == 'acc_cilindro') {
      final topCrown = Path()
        ..moveTo(cx - w * 0.14, h * 0.56)
        ..lineTo(cx - w * 0.165, h * 0.19)
        ..quadraticBezierTo(cx, h * 0.14, cx + w * 0.165, h * 0.19)
        ..lineTo(cx + w * 0.14, h * 0.56)
        ..close();

      _draw3dShape(
        canvas,
        topCrown,
        primary,
        sw,
        glowColor: secondary,
        topLight: const Color(0xFF4D368C),
        bottomShade: const Color(0xFF120A2A),
      );

      // Fascia in raso Electric Purple + fibbia d'oro 3D
      final bandRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.50), width: w * 0.29, height: h * 0.10),
        const Radius.circular(2),
      );
      canvas.drawRRect(
        bandRect,
        Paint()
          ..shader = LinearGradient(
            colors: [secondary, const Color(0xFFFF4FB3)],
          ).createShader(bandRect.outerRect),
      );
      final buckle = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.50), width: w * 0.08, height: h * 0.09),
        const Radius.circular(2),
      );
      canvas.drawRRect(
        buckle,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (sw * 0.75).clamp(0.9, 1.8)
          ..color = const Color(0xFFFFD54F),
      );

      // Riflesso verticale seta sul cilindro
      canvas.drawLine(
        Offset(cx - w * 0.10, h * 0.22),
        Offset(cx - w * 0.09, h * 0.43),
        glossStroke,
      );

      // Tesa curva 3D del cilindro
      final brimRRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, h * 0.58), width: w * 0.50, height: h * 0.095),
        const Radius.circular(6),
      );
      final brimPath = Path()..addRRect(brimRRect);
      _draw3dShape(
        canvas,
        brimPath,
        primary,
        sw,
        topLight: const Color(0xFF563D99),
        bottomShade: const Color(0xFF100824),
      );
      return;
    }

    // 12. CUFFIE DA DJ NEON 3D
    if (accessoryId == 'acc_cuffie_dj') {
      final archRect = Rect.fromCenter(center: Offset(cx, h * 0.73), width: w * 0.64, height: h * 0.88);
      final bandW = (w * 0.068).clamp(2.2, 5.4);

      // Alone neon ciano
      canvas.drawArc(
        archRect,
        math.pi * 1.08,
        math.pi * 0.84,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = bandW * 2.0
          ..strokeCap = StrokeCap.round
          ..color = primary.withValues(alpha: 0.32)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );

      // Contorno Dark-Plum archetto
      canvas.drawArc(
        archRect,
        math.pi * 1.08,
        math.pi * 0.84,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = bandW + sw * 1.8
          ..strokeCap = StrokeCap.round
          ..color = _plum,
      );

      // Archetto 3D ciano-viola
      canvas.drawArc(
        archRect,
        math.pi * 1.08,
        math.pi * 0.84,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = bandW
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            colors: [primary, const Color(0xFF9A45FF), primary],
          ).createShader(archRect),
      );

      // Riflesso bianco in cima all'archetto
      canvas.drawArc(
        archRect.deflate(bandW * 0.1),
        math.pi * 1.32,
        math.pi * 0.36,
        false,
        glossStroke,
      );

      // Padiglioni 3D laterali con anello LED Acid Lime
      for (final dir in [-1.0, 1.0]) {
        final padCenter = Offset(cx + dir * w * 0.315, h * 0.70);
        final padRRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: padCenter, width: w * 0.105, height: h * 0.26),
          const Radius.circular(5),
        );
        final padPath = Path()..addRRect(padRRect);
        _draw3dShape(
          canvas,
          padPath,
          secondary,
          sw * 0.85,
          glowColor: const Color(0xFFCEFF32),
        );
        canvas.drawOval(
          Rect.fromCenter(center: padCenter, width: w * 0.048, height: h * 0.14),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (sw * 0.65).clamp(0.8, 1.5)
            ..color = const Color(0xFFCEFF32),
        );
      }
      return;
    }

    // 13, 14, 18. CORONE REALI 3D (Argento, Oro Massiccio, Diamanti Liv.10)
    if (accessoryId == 'acc_corona_argento' ||
        accessoryId == 'acc_corona_oro' ||
        accessoryId == 'acc_corona_diamanti') {
      final bool isGold = accessoryId == 'acc_corona_oro';
      final bool isDiamond = accessoryId == 'acc_corona_diamanti';
      final cw = w * 0.48;
      final topY = h * 0.19;
      final botY = h * 0.64;

      // Punte posteriori arretrate per dare vera profondità 3D alla corona
      final backCrown = Path()
        ..moveTo(cx - cw * 0.38, botY - h * 0.04)
        ..lineTo(cx - cw * 0.24, topY + h * 0.08)
        ..lineTo(cx, botY - h * 0.14)
        ..lineTo(cx + cw * 0.24, topY + h * 0.08)
        ..lineTo(cx + cw * 0.38, botY - h * 0.04)
        ..close();
      _draw3dShape(
        canvas,
        backCrown,
        Color.lerp(primary, _plum, 0.35)!,
        sw * 0.85,
      );

      // Corpo anteriore 3D della corona
      final crown = Path()
        ..moveTo(cx - cw * 0.48, botY)
        ..lineTo(cx - cw * 0.56, topY + h * 0.08)
        ..lineTo(cx - cw * 0.22, botY - h * 0.17)
        ..lineTo(cx, topY)
        ..lineTo(cx + cw * 0.22, botY - h * 0.17)
        ..lineTo(cx + cw * 0.56, topY + h * 0.08)
        ..lineTo(cx + cw * 0.48, botY)
        ..quadraticBezierTo(cx, botY + h * 0.05, cx - cw * 0.48, botY)
        ..close();

      _draw3dShape(
        canvas,
        crown,
        primary,
        sw,
        glowColor: isDiamond
            ? const Color(0xFF67E8F9)
            : (isGold ? const Color(0xFFFFD54F) : const Color(0xFF55C7FF)),
        topLight: isDiamond
            ? Colors.white
            : (isGold ? const Color(0xFFFFF8B8) : Colors.white),
        bottomShade: isDiamond
            ? const Color(0xFF0284C7)
            : (isGold ? const Color(0xFFC66900) : const Color(0xFF7E74A3)),
      );

      // Fascia reale alla base della corona
      final baseBand = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, botY - h * 0.03), width: cw * 0.98, height: h * 0.10),
        const Radius.circular(4),
      );
      canvas.drawRRect(
        baseBand,
        Paint()
          ..color = isDiamond
              ? const Color(0xFF9A45FF).withValues(alpha: 0.65)
              : _plum.withValues(alpha: 0.25),
      );

      // Riflesso speculare sulla punta centrale
      canvas.drawLine(
        Offset(cx - cw * 0.04, topY + h * 0.06),
        Offset(cx - cw * 0.11, botY - h * 0.14),
        glossStroke,
      );

      // Sfere-gioiello 3D sulle punte e al centro
      final gemR = (w * 0.038).clamp(1.4, 3.8);
      final sideGemCol = isGold ? const Color(0xFFCEFF32) : secondary;
      _draw3dSphere(canvas, Offset(cx - cw * 0.56, topY + h * 0.08), gemR * 0.92, sideGemCol, sw * 0.7);
      _draw3dSphere(canvas, Offset(cx + cw * 0.56, topY + h * 0.08), gemR * 0.92, sideGemCol, sw * 0.7);
      _draw3dSphere(canvas, Offset(cx, topY), gemR * 1.05, secondary, sw * 0.75);
      _draw3dSphere(canvas, Offset(cx, (topY + botY) * 0.53), gemR * 1.08, secondary, sw * 0.75);
      return;
    }

    // 15. FIAMMA VIVA 3D A 3 STRATI
    if (accessoryId == 'acc_fiamma_viva') {
      final flameOuter = Path()
        ..moveTo(cx - w * 0.21, h * 0.65)
        ..cubicTo(cx - w * 0.27, h * 0.42, cx - w * 0.18, h * 0.25, cx - w * 0.11, h * 0.20)
        ..quadraticBezierTo(cx - w * 0.06, h * 0.36, cx, h * 0.10)
        ..quadraticBezierTo(cx + w * 0.07, h * 0.36, cx + w * 0.12, h * 0.20)
        ..cubicTo(cx + w * 0.19, h * 0.25, cx + w * 0.27, h * 0.42, cx + w * 0.21, h * 0.65)
        ..quadraticBezierTo(cx, h * 0.70, cx - w * 0.21, h * 0.65)
        ..close();

      _draw3dShape(
        canvas,
        flameOuter,
        primary,
        sw,
        glowColor: const Color(0xFFFF6D00),
        topLight: const Color(0xFFFF9E40),
        bottomShade: const Color(0xFFB71C1C),
      );

      final flameMid = Path()
        ..moveTo(cx - w * 0.13, h * 0.64)
        ..quadraticBezierTo(cx - w * 0.13, h * 0.40, cx, h * 0.24)
        ..quadraticBezierTo(cx + w * 0.13, h * 0.40, cx + w * 0.13, h * 0.64)
        ..close();
      canvas.drawPath(
        flameMid,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [secondary, const Color(0xFFFF9100)],
          ).createShader(flameMid.getBounds()),
      );

      final flameCore = Path()
        ..moveTo(cx - w * 0.065, h * 0.64)
        ..quadraticBezierTo(cx - w * 0.05, h * 0.48, cx, h * 0.39)
        ..quadraticBezierTo(cx + w * 0.05, h * 0.48, cx + w * 0.065, h * 0.64)
        ..close();
      canvas.drawPath(
        flameCore,
        Paint()..color = const Color(0xFFFFFDE7),
      );
      return;
    }

    // 16. ALLORO IMPERIALE D'ORO 3D (Foglie scolpite singolarmente + gemma centrale)
    if (accessoryId == 'acc_alloro_imperiale') {
      for (final dir in [-1.0, 1.0]) {
        for (int i = 0; i < 4; i++) {
          final t = i / 3.0;
          final angle = (dir < 0)
              ? (math.pi * (1.06 + t * 0.32))
              : (math.pi * (1.94 - t * 0.32));
          final rx = w * 0.29;
          final ry = h * 0.37;
          final lx = cx + rx * math.cos(angle);
          final ly = (h * 0.72) + ry * math.sin(angle);

          canvas.save();
          canvas.translate(lx, ly);
          canvas.rotate(angle + (dir < 0 ? math.pi * 0.45 : -math.pi * 0.45));
          final leafW = w * (0.12 - t * 0.015);
          final leafH = h * 0.105;
          final leaf = Path()
            ..moveTo(-leafW * 0.5, 0)
            ..quadraticBezierTo(0, -leafH, leafW * 0.5, 0)
            ..quadraticBezierTo(0, leafH, -leafW * 0.5, 0)
            ..close();
          _draw3dShape(
            canvas,
            leaf,
            primary,
            sw * 0.75,
            glowColor: i == 3 ? const Color(0xFFFFD54F) : null,
            topLight: const Color(0xFFFFF9C4),
            bottomShade: const Color(0xFFC66900),
          );
          canvas.restore();
        }
      }
      // Gemma imperiale centrale 3D
      _draw3dSphere(
        canvas,
        Offset(cx, h * 0.35),
        (w * 0.048).clamp(1.8, 4.4),
        const Color(0xFFCEFF32),
        sw * 0.8,
      );
      return;
    }

    // 17. FULMINI DI ZEUS 3D BISELLATI
    if (accessoryId == 'acc_fulmini_zeus') {
      for (final dir in [-1.0, 1.0]) {
        final bx = cx + dir * w * 0.17;
        final bolt = Path()
          ..moveTo(bx + dir * w * 0.045, h * 0.12)
          ..lineTo(bx - dir * w * 0.065, h * 0.42)
          ..lineTo(bx + dir * w * 0.018, h * 0.42)
          ..lineTo(bx - dir * w * 0.055, h * 0.68)
          ..lineTo(bx + dir * w * 0.11, h * 0.35)
          ..lineTo(bx + dir * w * 0.022, h * 0.35)
          ..close();

        final col = dir < 0 ? primary : secondary;
        _draw3dShape(
          canvas,
          bolt,
          col,
          sw * 0.9,
          glowColor: col,
          topLight: Colors.white,
          bottomShade: dir < 0 ? const Color(0xFF0284C7) : const Color(0xFFD97706),
        );
      }
      return;
    }

    // Fallback medaglione 3D Acid Night
    _draw3dSphere(canvas, Offset(cx, h * 0.45), w * 0.16, primary, sw);
  }

  @override
  bool shouldRepaint(covariant FantaAccessoryPainter oldDelegate) =>
      oldDelegate.accessoryId != accessoryId ||
      oldDelegate.primary != primary ||
      oldDelegate.secondary != secondary;
}
