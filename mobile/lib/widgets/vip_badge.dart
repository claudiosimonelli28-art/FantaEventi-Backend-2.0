import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/utente.dart';
import 'acid_night_icons.dart';

class VipBadge extends StatefulWidget {
  final bool isLarge;

  const VipBadge({
    super.key,
    this.isLarge = false,
  });

  static bool isVip(Utente? u) {
    if (u == null) return false;
    if (u.isNoAds) return true;
    return u.badgeList.any((b) => b.toLowerCase().contains('vip no-ads'));
  }

  @override
  State<VipBadge> createState() => _VipBadgeState();
}

class _VipBadgeState extends State<VipBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final pulse = (math.sin(_controller.value * 2 * math.pi) + 1) / 2;
          final shimmerPos = _controller.value;

          if (widget.isLarge) {
            return Container(
              margin: const EdgeInsets.only(top: 6, bottom: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFFD54F).withValues(alpha: 0.22 + (pulse * 0.25)),
                    blurRadius: 8 + (pulse * 6),
                    spreadRadius: 0.5 + pulse,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF3B0E7A), Color(0xFF6B420B), Color(0xFF9E6F0E)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Color.lerp(const Color(0xFFFFD54F), Colors.white, pulse * 0.45)!,
                          width: 1.4,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            scale: 1.0 + (pulse * 0.08),
                            child: const Acid3dIcon(AcidNightAssets.vipCorona, size: 17),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            'VIP • CLUB SUPPORTER',
                            style: GoogleFonts.poppins(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.7,
                              color: const Color(0xFFFFF8D6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment(-2.5 + (shimmerPos * 4.5), -1.0),
                              end: Alignment(-1.5 + (shimmerPos * 4.5), 1.0),
                              colors: [
                                Colors.transparent,
                                Colors.white.withValues(alpha: 0.0),
                                Colors.white.withValues(alpha: 0.30),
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

          // Pill compatta per Lista Amici, Anteprima Store e Classifica Evento
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFD54F).withValues(alpha: 0.20 + (pulse * 0.22)),
                  blurRadius: 5 + (pulse * 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 2.5),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF3B0E7A), Color(0xFF8A5A0D)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: const Color(0xFFFFD54F),
                        width: 1.1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Acid3dIcon(AcidNightAssets.vipCorona, size: 12.5),
                        const SizedBox(width: 4),
                        Text(
                          'VIP',
                          style: GoogleFonts.poppins(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                            color: const Color(0xFFFFF8D6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment(-2.5 + (shimmerPos * 4.5), -1.0),
                            end: Alignment(-1.5 + (shimmerPos * 4.5), 1.0),
                            colors: [
                              Colors.transparent,
                              Colors.white.withValues(alpha: 0.0),
                              Colors.white.withValues(alpha: 0.34),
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
