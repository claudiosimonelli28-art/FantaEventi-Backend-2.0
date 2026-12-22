import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/bonus_malus.dart';
import 'acid_night_icons.dart';

class BonusMalusCard extends StatefulWidget {
  final BonusMalus bonusMalus;
  final VoidCallback? onElimina;
  final VoidCallback? onAssegna;
  final VoidCallback? onRichiediVar;

  const BonusMalusCard({
    super.key,
    required this.bonusMalus,
    this.onElimina,
    this.onAssegna,
    this.onRichiediVar,
  });

  @override
  State<BonusMalusCard> createState() => _BonusMalusCardState();
}

class _BonusMalusCardState extends State<BonusMalusCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final bm = widget.bonusMalus;
    final isBonus = bm.punti > 0;
    final colorPunti = isBonus ? const Color(0xFF35E08A) : const Color(0xFFFF5C6C);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF100B20),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isBonus
              ? const Color(0xFF35E08A).withValues(alpha: 0.28)
              : const Color(0xFFFF5C6C).withValues(alpha: 0.28),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // INTESTAZIONE SU 2 LIVELLI ARIOSI:
          // Riga 1 a tutta larghezza per il Titolo completo (così non spezza mai le parole a metà!)
          // Riga 2 compatta per Punti (+PT/-PT) e chiamata rapida F.E.A.R.
          InkWell(
            onTap: () {
              setState(() {
                _isExpanded = !_isExpanded;
              });
            },
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    padding: const EdgeInsets.all(4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colorPunti.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Acid3dIcon(
                      isBonus ? AcidNightAssets.bonusPlus : AcidNightAssets.malusMinus,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bm.titolo,
                          softWrap: true,
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            height: 1.32,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: colorPunti,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${isBonus ? "+" : ""}${bm.punti} PT',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11,
                                  color: isBonus ? const Color(0xFF100B20) : Colors.white,
                                ),
                              ),
                            ),
                            if (widget.onRichiediVar != null)
                              InkWell(
                                onTap: widget.onRichiediVar,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF8B6CFF), Color(0xFF6E10F7)],
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: const Color(0xFFB99AFF).withValues(alpha: 0.45),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF8B6CFF).withValues(alpha: 0.35),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Acid3dIcon(AcidNightAssets.giustiziere, size: 15),
                                      const SizedBox(width: 4.5),
                                      Text(
                                        'F.E.A.R.',
                                        style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 10.5,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Icon(
                      _isExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: const Color(0xFFCEFF32),
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // CONTENUTO ESPANSO (SCHEDA DETTAGLIATA + TASTO ASSEGNA A GIOCATORE)
          if (_isExpanded) ...[
            const Divider(color: Color(0xFF493B73), height: 1),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (bm.descrizione.isNotEmpty) ...[
                    Text(
                      'Descrizione:',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFAAA1C7),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      bm.descrizione,
                      style: GoogleFonts.inter(fontSize: 13, color: Colors.white, height: 1.38),
                    ),
                    const SizedBox(height: 10),
                  ],

                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF6E10F7).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFF6E10F7)),
                        ),
                        child: Text(
                          'Cat: ${bm.categoria}',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (bm.riassegnabileMoltepliciVolte)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFCEFF32).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFCEFF32)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.repeat_rounded, size: 12, color: Color(0xFFCEFF32)),
                              const SizedBox(width: 4),
                              Text(
                                'Riassegnabile più volte',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  color: const Color(0xFFCEFF32),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      if (widget.onRichiediVar != null) ...[
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: widget.onRichiediVar,
                            icon: const Acid3dIcon(AcidNightAssets.giustiziere, size: 17),
                            label: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'RICHIEDI F.E.A.R.',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF8B6CFF),
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        if (widget.onAssegna != null) const SizedBox(width: 8),
                      ],
                      if (widget.onAssegna != null)
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: widget.onAssegna,
                            icon: const Icon(Icons.emoji_events_rounded, size: 16, color: Color(0xFF100B20)),
                            label: Text(
                              'ASSEGNA',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                                color: const Color(0xFF100B20),
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFCEFF32),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                      if (widget.onElimina != null) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF5C6C), size: 22),
                          tooltip: 'Elimina proposta',
                          onPressed: widget.onElimina,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
