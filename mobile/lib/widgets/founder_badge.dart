import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'acid_night_icons.dart';

class FounderInfo {
  final String title;
  final String subtitle;
  final String emoji;
  final String iconAsset;
  final double iconAspectRatio;
  final List<Color> gradientColors;
  final Color borderColor;
  final Color textColor;
  final Color shadowColor;

  const FounderInfo({
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.iconAsset,
    this.iconAspectRatio = 1.0,
    required this.gradientColors,
    required this.borderColor,
    required this.textColor,
    required this.shadowColor,
  });
}

class FounderBadge extends StatefulWidget {
  final String nickname;
  final bool isLarge;

  const FounderBadge({
    super.key,
    required this.nickname,
    this.isLarge = false,
  });

  static FounderInfo? getFounderInfo(String nickname) {
    final clean = nickname.replaceAll(' ', '').trim().toLowerCase();

    // 1. Cloud -> Fondatore & Mastermind
    if (clean == 'cloud' || clean == 'claude' || clean == 'claudio') {
      return const FounderInfo(
        title: 'FONDATORE • MASTERMIND',
        subtitle: 'Ideatore & Creatore di FantaEventi',
        emoji: '👑',
        iconAsset: AcidNightAssets.vipCorona,
        gradientColors: [Color(0xFF340C7A), Color(0xFF1D103F), Color(0xFF5C3E09)],
        borderColor: Color(0xFFCEFF32),
        textColor: Color(0xFFE5FF8A),
        shadowColor: Color(0xFFCEFF32),
      );
    }

    // 2. Ziogab / Zio Gab -> Co-Fondatore & Pilastro
    if (clean == 'ziogab' || clean == 'gab' || clean == 'zio') {
      return const FounderInfo(
        title: 'CO-FONDATORE • PILASTRO',
        subtitle: 'Colonna Portante & Stratega',
        emoji: '🛡️',
        iconAsset: AcidNightAssets.medagliaBadge,
        gradientColors: [Color(0xFF5A1A2B), Color(0xFF23133D), Color(0xFF7D490F)],
        borderColor: Color(0xFFFFB547),
        textColor: Color(0xFFFFE5D0),
        shadowColor: Color(0xFFFFB547),
      );
    }

    // 3. Ale04 -> Co-Fondatore & Pioniere
    if (clean == 'ale04' || clean == 'ale') {
      return const FounderInfo(
        title: 'CO-FONDATORE • PIONIERE',
        subtitle: 'Pioniere & Game Master Storico',
        emoji: '🚀',
        iconAsset: AcidNightAssets.trofeoVittoria,
        gradientColors: [Color(0xFF0E3E6E), Color(0xFF22134A), Color(0xFF511FD1)],
        borderColor: Color(0xFF55C7FF),
        textColor: Color(0xFFD9F4FF),
        shadowColor: Color(0xFF55C7FF),
      );
    }

    // 4. ca(senzatet)terina -> Graphic Designer & Art Director
    if (clean == 'ca(senzatet)terina' || clean == 'casenzatetterina') {
      return const FounderInfo(
        title: 'GRAPHIC DESIGNER • ART DIRECTOR',
        subtitle: 'Firma Visiva & Stile Ufficiale di FantaEventi',
        emoji: '🎨',
        iconAsset: AcidNightAssets.graphicDesignerBadge,
        iconAspectRatio: 1.0,
        gradientColors: [Color(0xFF3B0E78), Color(0xFF1F1142), Color(0xFF5C3E09)],
        borderColor: Color(0xFFCEFF32),
        textColor: Color(0xFFF3FFAD),
        shadowColor: Color(0xFFB99AFF),
      );
    }

    // 5. Andrej  koyMaschi -> Pappone • Buongustaio (Co-Fondatore & Socio in Azioni)
    if (clean == 'andrejkoymaschi' || clean == 'andrejkoimaschi') {
      return const FounderInfo(
        title: 'PAPPONE • BUONGUSTAIO',
        subtitle: 'Co-Fondatore & Socio in Azioni',
        emoji: '🎩',
        iconAsset: AcidNightAssets.papponeBadge,
        iconAspectRatio: 1.87,
        gradientColors: [Color(0xFF4A127A), Color(0xFF231144), Color(0xFF7A4E08)],
        borderColor: Color(0xFFFFD54F),
        textColor: Color(0xFFFFF0A8),
        shadowColor: Color(0xFFFFD54F),
      );
    }

    return null;
  }

  static bool isFounder(String nickname) {
    return getFounderInfo(nickname) != null;
  }

  @override
  State<FounderBadge> createState() => _FounderBadgeState();
}

class _FounderBadgeState extends State<FounderBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = FounderBadge.getFounderInfo(widget.nickname);
    if (info == null) return const SizedBox.shrink();

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _animController,
        builder: (context, child) {
          final pulse = (math.sin(_animController.value * 2 * math.pi) + 1) / 2;
          final shimmerPos = _animController.value;

          if (widget.isLarge) {
            final double largeIconH = info.iconAspectRatio > 1.2 ? 27.0 : 25.0;
            final double largeIconW = largeIconH * info.iconAspectRatio;

            return Container(
              margin: const EdgeInsets.only(top: 8, bottom: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: info.shadowColor.withValues(alpha: 0.25 + (pulse * 0.35)),
                    blurRadius: 10 + (pulse * 8),
                    spreadRadius: 1 + (pulse * 1.5),
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: info.gradientColors,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Color.lerp(info.borderColor, Colors.white, pulse * 0.4) ?? info.borderColor,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: largeIconW,
                            height: largeIconH,
                            child: Center(
                              child: Transform.scale(
                                scale: 1.0 + (pulse * 0.10),
                                child: Acid3dIcon(
                                  info.iconAsset,
                                  size: largeIconH,
                                  width: largeIconW,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            fit: FlexFit.loose,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  info.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.7,
                                    color: info.textColor,
                                  ),
                                ),
                                Text(
                                  info.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.9),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: LinearGradient(
                              begin: Alignment(-2.5 + (shimmerPos * 4.5), -1.0),
                              end: Alignment(-1.5 + (shimmerPos * 4.5), 1.0),
                              colors: [
                                Colors.transparent,
                                Colors.white.withValues(alpha: 0.0),
                                Colors.white.withValues(alpha: 0.28),
                                Colors.white.withValues(alpha: 0.0),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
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

          // Versione Pill Compatta 3D Acid Night (per liste amici, store e classifiche)
          final double compactIconH = info.iconAspectRatio > 1.2 ? 15.0 : 14.0;
          final double compactIconW = compactIconH * info.iconAspectRatio;

          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              boxShadow: [
                BoxShadow(
                  color: info.shadowColor.withValues(alpha: 0.20 + (pulse * 0.25)),
                  blurRadius: 5 + (pulse * 4),
                  spreadRadius: pulse * 0.8,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: info.gradientColors,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: Color.lerp(info.borderColor, Colors.white, pulse * 0.3) ?? info.borderColor,
                        width: 1.1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.scale(
                          scale: 1.0 + (pulse * 0.08),
                          child: Acid3dIcon(
                            info.iconAsset,
                            size: compactIconH,
                            width: compactIconW,
                          ),
                        ),
                        const SizedBox(width: 4.5),
                        Flexible(
                          fit: FlexFit.loose,
                          child: Text(
                            info.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.4,
                              color: info.textColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          gradient: LinearGradient(
                            begin: Alignment(-2.5 + (shimmerPos * 4.5), -1.0),
                            end: Alignment(-1.5 + (shimmerPos * 4.5), 1.0),
                            colors: [
                              Colors.transparent,
                              Colors.white.withValues(alpha: 0.0),
                              Colors.white.withValues(alpha: 0.32),
                              Colors.white.withValues(alpha: 0.0),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
