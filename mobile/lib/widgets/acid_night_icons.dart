import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Percorsi centralizzati di tutte le illustrazioni 3D ufficiali "Acid Night" di FantaEventi 2.0.
class AcidNightAssets {
  AcidNightAssets._();

  // Brand & Valuta
  static const String feMonogramma = 'assets/logo/fe_monogramma.png';
  static const String logoMonete = 'assets/fantaspicci/logo_monete.png';
  static const String packMonete = 'assets/fantaspicci/pack_1_monete.png';
  static const String negozio = 'assets/fantaspicci/negozio.png';
  static const String armadietto = 'assets/fantaspicci/armadietto.png';

  // I 6 Trofei Titoli & Riconoscimenti
  static const String campione = 'assets/titoli/campione.png';
  static const String reMalus = 'assets/titoli/re_malus.png';
  static const String avvocato = 'assets/titoli/avvocato.png';
  static const String fantasma = 'assets/titoli/fantasma.png';
  static const String sbirro = 'assets/titoli/sbirro.png';
  static const String giustiziere = 'assets/titoli/giustiziere.png';

  // Icon Pack UI 3D Acid Night
  static const String trofeoVittoria = 'assets/ui_icons/trofeo_vittoria.png';
  static const String medagliaBadge = 'assets/ui_icons/medaglia_badge.png';
  static const String vipCorona = 'assets/ui_icons/vip_corona.png';
  static const String amici = 'assets/ui_icons/amici_3d.png';
  static const String regaloDaily = 'assets/ui_icons/regalo_daily.png';
  static const String ciakVideo = 'assets/ui_icons/ciak_video.png';
  static const String eventoFesta = 'assets/ui_icons/evento_festa.png';
  static const String storicoAttivita = 'assets/ui_icons/storico_attivita.png';
  static const String bonusPlus = 'assets/ui_icons/bonus_plus_3d.png';
  static const String malusMinus = 'assets/ui_icons/malus_minus_3d.png';
  static const String votoUrna = 'assets/ui_icons/voto_urna.png';
  static const String fotocameraAlbum = 'assets/ui_icons/fotocamera_album.png';
  static const String fearTribunale = 'assets/ui_icons/fear_tribunale.png';
  static const String graphicDesignerBadge = 'assets/ui_icons/graphic_designer_badge.png';
  static const String papponeBadge = 'assets/ui_icons/pappone_badge.png';
}

/// Widget universale per visualizzare un'icona 3D Acid Night centrata al pixel.
class Acid3dIcon extends StatelessWidget {
  final String assetPath;
  final double size;
  final double? width;

  const Acid3dIcon(
    this.assetPath, {
    super.key,
    this.size = 24,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveWidth = width ?? size;
    return SizedBox(
      width: effectiveWidth,
      height: size,
      child: Center(
        child: Image.asset(
          assetPath,
          width: effectiveWidth,
          height: size,
          fit: BoxFit.contain,
          alignment: Alignment.center,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

/// Risolve l'icona 3D Acid Night e ripulisce eventuali emoji iniziali per i Badge di Carriera.
class AcidBadgeStyler {
  AcidBadgeStyler._();

  static final RegExp _leadingEmojiRegex = RegExp(
    r'^[\s\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}]+',
    unicode: true,
  );

  static String cleanText(String rawBadge) {
    final cleaned = rawBadge.replaceFirst(_leadingEmojiRegex, '').trim();
    return cleaned.isNotEmpty ? cleaned : rawBadge.trim();
  }

  static ({String assetPath, Color accentColor}) resolveVisual(String rawBadge) {
    final low = rawBadge.toLowerCase();
    if (low.contains('fondatore') || low.contains('mastermind') || low.contains('vip')) {
      return (assetPath: AcidNightAssets.vipCorona, accentColor: const Color(0xFFCEFF32));
    }
    if (low.contains('vincitor') || low.contains('campion') || low.contains('1°') || low.contains('vittori')) {
      return (assetPath: AcidNightAssets.trofeoVittoria, accentColor: const Color(0xFFCEFF32));
    }
    if (low.contains('giudice') || low.contains('f.e.a.R.') || low.contains('fear') || low.contains('var')) {
      return (assetPath: AcidNightAssets.giustiziere, accentColor: const Color(0xFF55C7FF));
    }
    if (low.contains('avvocato') || low.contains('vot')) {
      return (assetPath: AcidNightAssets.votoUrna, accentColor: const Color(0xFF8C5CFF));
    }
    if (low.contains('sbirro')) {
      return (assetPath: AcidNightAssets.sbirro, accentColor: const Color(0xFFFF8A3D));
    }
    if (low.contains('malus')) {
      return (assetPath: AcidNightAssets.reMalus, accentColor: const Color(0xFFFF5C6C));
    }
    if (low.contains('partecipant') || low.contains('evento') || low.contains('festa')) {
      return (assetPath: AcidNightAssets.eventoFesta, accentColor: const Color(0xFF6E10F7));
    }
    if (low.contains('amic')) {
      return (assetPath: AcidNightAssets.amici, accentColor: const Color(0xFF35E08A));
    }
    return (assetPath: AcidNightAssets.medagliaBadge, accentColor: const Color(0xFFB99AFF));
  }
}

/// Card singola dello "Storico Voti & Attività" in pieno stile Acid Night:
/// - Riconosce il tipo di attività e mostra la corretta illustrazione 3D a sinistra.
/// - Formatta la data/ora in un badge pulito.
/// - Sostituisce automaticamente qualsiasi emoji `🪙` (e affianca la parola "FantaSpicci")
///   con il vero logo 3D dorato `FE` del FantaSpiccio inline nel testo!
class AcidActivityLogCard extends StatelessWidget {
  final String rawItem;

  const AcidActivityLogCard({
    super.key,
    required this.rawItem,
  });

  static final RegExp _bracketDateRegex = RegExp(r'^\[(\d{4})-(\d{2})-(\d{2})\s+(\d{2}:\d{2})\]\s*');
  static final RegExp _leadingEmojiRegex = RegExp(
    r'^[\s\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}]+',
    unicode: true,
  );
  static final RegExp _allMiscEmojisToClean = RegExp(
    r'[\u{1FA99}\u{1F3C6}\u{1F381}\u{1F504}\u{1F6CD}\u{1F4FA}\u{1F6A8}\u{26A0}\u{1F451}]\u{FE0F}?',
    unicode: true,
  );

  static ({String? timeLabel, String cleanBody, String assetPath, Color accentColor}) _parse(String raw) {
    String working = raw.trim();
    String? timeLabel;

    final m = _bracketDateRegex.firstMatch(working);
    if (m != null) {
      final dd = m.group(3)!;
      final mm = m.group(2)!;
      final hhmm = m.group(4)!;
      timeLabel = '$dd/$mm • $hhmm';
      working = working.substring(m.end).trim();
    }

    final low = working.toLowerCase();

    String assetPath = AcidNightAssets.storicoAttivita;
    Color accentColor = const Color(0xFFB99AFF);

    if (low.contains('bonus giornaliero') || low.contains('regalo giornaliero')) {
      assetPath = AcidNightAssets.regaloDaily;
      accentColor = const Color(0xFFCEFF32);
    } else if (low.contains('spot video')) {
      assetPath = AcidNightAssets.ciakVideo;
      accentColor = const Color(0xFF8C5CFF);
    } else if (low.contains('sbloccato') && low.contains('fantastore')) {
      assetPath = AcidNightAssets.negozio;
      accentColor = const Color(0xFFCEFF32);
    } else if (low.contains('armadietto')) {
      assetPath = AcidNightAssets.armadietto;
      accentColor = const Color(0xFF6E10F7);
    } else if (low.contains('tesoretto mensile vip') || low.contains('vip')) {
      assetPath = AcidNightAssets.vipCorona;
      accentColor = const Color(0xFFCEFF32);
    } else if (low.contains('convertiti') ||
        low.contains('premio podio') ||
        low.contains('pacchetto shop') ||
        low.contains('fantaspicci')) {
      assetPath = AcidNightAssets.logoMonete;
      accentColor = const Color(0xFFCEFF32);
    } else if (low.contains('vincitore dell\'evento') || low.contains('1° posto')) {
      assetPath = AcidNightAssets.trofeoVittoria;
      accentColor = const Color(0xFFCEFF32);
    } else if (low.contains('sanzione') || low.contains('falsa testimonianza')) {
      assetPath = AcidNightAssets.malusMinus;
      accentColor = const Color(0xFFFF5C6C);
    } else if (low.contains('f.e.a.r.') || low.contains('var:')) {
      assetPath = AcidNightAssets.giustiziere;
      accentColor = const Color(0xFF55C7FF);
    } else if (low.contains('annullata assegnazione') || low.contains('malus')) {
      assetPath = AcidNightAssets.malusMinus;
      accentColor = const Color(0xFFFF4FB3);
    } else if (low.contains('bonus')) {
      assetPath = AcidNightAssets.bonusPlus;
      accentColor = const Color(0xFF35E08A);
    } else if (low.contains('votato')) {
      assetPath = AcidNightAssets.votoUrna;
      accentColor = const Color(0xFF8C5CFF);
    } else if (low.contains('tutorial')) {
      assetPath = AcidNightAssets.medagliaBadge;
      accentColor = const Color(0xFF35E08A);
    } else if (low.contains('evento')) {
      assetPath = AcidNightAssets.eventoFesta;
      accentColor = const Color(0xFF6E10F7);
    }

    // Rimuove emoji iniziali vecchie
    working = working.replaceFirst(_leadingEmojiRegex, '').trim();
    // Normalizza la moneta emoji `🪙`: la rimuove perché inietteremo il vero logo 3D FE accanto a "FantaSpicci"
    working = working.replaceAll('🪙', '').replaceAll(_allMiscEmojisToClean, '');
    // Pulisce eventuali spazi doppi prima di parentesi chiuse es. "(+20 FantaSpicci )" -> "(+20 FantaSpicci)"
    working = working.replaceAll(RegExp(r'\s+\)'), ')').replaceAll(RegExp(r'\s{2,}'), ' ').trim();

    return (
      timeLabel: timeLabel,
      cleanBody: working,
      assetPath: assetPath,
      accentColor: accentColor,
    );
  }

  /// Costruisce gli InlineSpan inserendo il vero logo 3D `logo_monete.png` subito dopo ogni occorrenza di "FantaSpicci" o "FantaSpiccio".
  List<InlineSpan> _buildRichSpans(String text, TextStyle baseStyle) {
    final RegExp fsWord = RegExp(r'FantaSpicci(?:o)?', caseSensitive: false);
    final matches = fsWord.allMatches(text).toList();
    if (matches.isEmpty) {
      return [TextSpan(text: text, style: baseStyle)];
    }

    final List<InlineSpan> spans = [];
    int cursor = 0;
    for (final m in matches) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, m.start), style: baseStyle));
      }
      final matchedWord = text.substring(m.start, m.end);
      spans.add(
        TextSpan(
          text: '$matchedWord ',
          style: baseStyle.copyWith(
            color: const Color(0xFFCEFF32),
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Image.asset(
              AcidNightAssets.logoMonete,
              width: 15,
              height: 15,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
            ),
          ),
        ),
      );
      cursor = m.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: baseStyle));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parse(rawItem);
    final baseStyle = GoogleFonts.inter(
      fontSize: 12.2,
      height: 1.38,
      color: const Color(0xFFF7F5FF),
      fontWeight: FontWeight.w500,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF1B1433),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: parsed.accentColor.withValues(alpha: 0.32),
          width: 1.1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            padding: const EdgeInsets.all(5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF100B20),
              shape: BoxShape.circle,
              border: Border.all(
                color: parsed.accentColor.withValues(alpha: 0.55),
                width: 1.1,
              ),
            ),
            child: Acid3dIcon(parsed.assetPath, size: 25),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (parsed.timeLabel != null) ...[
                  Text(
                    parsed.timeLabel!,
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: parsed.accentColor,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text.rich(
                  TextSpan(children: _buildRichSpans(parsed.cleanBody, baseStyle)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
