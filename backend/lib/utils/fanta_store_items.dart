class FantaStoreItemSpec {
  final String id;
  final String categoria; // 'accessorio' | 'cornice' | 'targhetta'
  final String nome;
  final int prezzo;
  final int livelloRichiesto;
  final bool vipOnly;
  final bool founderOnly;

  const FantaStoreItemSpec({
    required this.id,
    required this.categoria,
    required this.nome,
    required this.prezzo,
    required this.livelloRichiesto,
    this.vipOnly = false,
    this.founderOnly = false,
  });
}

class FantaStoreItems {
  /// Normalizza un nickname rimuovendo spazi e forzando lowercase
  static String normalizeNick(String? nick) =>
      (nick ?? '').replaceAll(' ', '').trim().toLowerCase();

  /// Restituisce true ESCLUSIVAMENTE per i due Tester Ufficiali: Cloud e Zio Gab (MAI Ale04 o altri)
  static bool isOfficialTesterNickname(String? nick) {
    final clean = normalizeNick(nick);
    return clean == 'cloud' ||
        clean == 'claudio' ||
        clean == 'claude' ||
        clean == 'ziogab';
  }

  /// Restituisce l'ID della targhetta esclusiva Fondatore / Co-Fondatore / Team Ufficiale
  static String? founderTagIdForNickname(String? nick) {
    final clean = normalizeNick(nick);
    if (clean == 'cloud' || clean == 'claudio' || clean == 'claude') {
      return 'tag_founder_cloud';
    }
    if (clean == 'ziogab') {
      return 'tag_cofounder_ziogab';
    }
    if (clean == 'ale04') {
      return 'tag_cofounder_ale04';
    }
    if (clean == 'ca(senzatet)terina' || clean == 'casenzatetterina') {
      return 'tag_cofounder_caterina';
    }
    if (clean == 'andrejkoymaschi' || clean == 'andrejkoimaschi') {
      return 'tag_cofounder_andrej';
    }
    return null;
  }

  static const List<FantaStoreItemSpec> all = [
    // --- ACCESSORI SOPRA IL CERCHIO FOTO (18) ---
    // Livello 1 (5 oggetti, step +25: 25, 50, 75, 100, 125)
    FantaStoreItemSpec(id: 'acc_fiocco_rosa', categoria: 'accessorio', nome: 'Fiocco Rosa', prezzo: 25, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'acc_fiocco_blu', categoria: 'accessorio', nome: 'Fiocco Blu', prezzo: 50, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'acc_fiocco_nero', categoria: 'accessorio', nome: 'Fiocco Nero Elegante', prezzo: 75, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'acc_cappello_festa', categoria: 'accessorio', nome: 'Cappellino da Festa', prezzo: 100, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'acc_stella', categoria: 'accessorio', nome: 'Stella Brillante', prezzo: 125, livelloRichiesto: 1),
    // Livello 2 (3 oggetti, parte da 125, step +30: 125, 155, 185)
    FantaStoreItemSpec(id: 'acc_aureola', categoria: 'accessorio', nome: 'Aureola da Angioletto', prezzo: 125, livelloRichiesto: 2),
    FantaStoreItemSpec(id: 'acc_corna_diavolo', categoria: 'accessorio', nome: 'Corna da Diavoletto', prezzo: 155, livelloRichiesto: 2),
    FantaStoreItemSpec(id: 'acc_orecchie_neon', categoria: 'accessorio', nome: 'Orecchie Gatto Neon', prezzo: 185, livelloRichiesto: 2),
    // Livello 3 (2 oggetti, parte da 185, step +35: 185, 220)
    FantaStoreItemSpec(id: 'acc_occhiali_boss', categoria: 'accessorio', nome: 'Occhiali Scuri Boss', prezzo: 185, livelloRichiesto: 3),
    FantaStoreItemSpec(id: 'acc_fischietto_var', categoria: 'accessorio', nome: 'Fischietto d\'Oro F.E.A.R.', prezzo: 220, livelloRichiesto: 3),
    // Livello 4 (2 oggetti, parte da 220, step +40: 220, 260)
    FantaStoreItemSpec(id: 'acc_cilindro', categoria: 'accessorio', nome: 'Cilindro Magico', prezzo: 220, livelloRichiesto: 4),
    FantaStoreItemSpec(id: 'acc_cuffie_dj', categoria: 'accessorio', nome: 'Cuffie da DJ Neon', prezzo: 260, livelloRichiesto: 4),
    // Livello 5 (2 oggetti, parte da 260, step +45: 260, 305)
    FantaStoreItemSpec(id: 'acc_corona_argento', categoria: 'accessorio', nome: 'Corona d\'Argento', prezzo: 260, livelloRichiesto: 5),
    FantaStoreItemSpec(id: 'acc_corona_oro', categoria: 'accessorio', nome: 'Corona Reale d\'Oro', prezzo: 305, livelloRichiesto: 5),
    // Livelli singoli (scatto immediato: Liv.6 +50=355, Liv.7 +55=410, Liv.8 +60=470, Liv.10 +70=540)
    FantaStoreItemSpec(id: 'acc_fiamma_viva', categoria: 'accessorio', nome: 'Fiamma Viva', prezzo: 355, livelloRichiesto: 6),
    FantaStoreItemSpec(id: 'acc_alloro_imperiale', categoria: 'accessorio', nome: 'Alloro Imperiale', prezzo: 410, livelloRichiesto: 7),
    FantaStoreItemSpec(id: 'acc_fulmini_zeus', categoria: 'accessorio', nome: 'Fulmini di Zeus', prezzo: 470, livelloRichiesto: 8),
    FantaStoreItemSpec(id: 'acc_corona_diamanti', categoria: 'accessorio', nome: 'Corona Reale Diamanti', prezzo: 540, livelloRichiesto: 10),

    // --- CORNICI ATTORNO AL CERCHIO FOTO (12 acquistabili + 1 VIP) ---
    // Livello 1 (4 oggetti, step +25: 25, 50, 75, 100)
    FantaStoreItemSpec(id: 'cor_smeraldo', categoria: 'cornice', nome: 'Anello Smeraldo', prezzo: 25, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'cor_rosa_neon', categoria: 'cornice', nome: 'Anello Rosa Neon', prezzo: 50, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'cor_ciano_elettrico', categoria: 'cornice', nome: 'Anello Ciano Elettrico', prezzo: 75, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'cor_doppio_argento', categoria: 'cornice', nome: 'Doppio Bordo Argento', prezzo: 100, livelloRichiesto: 1),
    // Livello 2 (2 oggetti, parte da 100, step +30: 100, 130)
    FantaStoreItemSpec(id: 'cor_viola_arcade', categoria: 'cornice', nome: 'Cornice Viola Arcade', prezzo: 100, livelloRichiesto: 2),
    FantaStoreItemSpec(id: 'cor_ghiaccio', categoria: 'cornice', nome: 'Cornice Ghiaccio Cristallo', prezzo: 130, livelloRichiesto: 2),
    // Livelli singoli (scatto immediato: Liv.3 +35=165, Liv.4 +40=205, Liv.5 +45=250, Liv.6 +50=300, Liv.8 +60=360, Liv.10 +70=430)
    FantaStoreItemSpec(id: 'cor_sotto_var', categoria: 'cornice', nome: 'Cornice Giallo-Nera F.E.A.R.', prezzo: 165, livelloRichiesto: 3),
    FantaStoreItemSpec(id: 'cor_oro_puro', categoria: 'cornice', nome: 'Cornice Oro Puro', prezzo: 205, livelloRichiesto: 4),
    FantaStoreItemSpec(id: 'cor_fiamma', categoria: 'cornice', nome: 'Cornice Fiamma Infernale', prezzo: 250, livelloRichiesto: 5),
    FantaStoreItemSpec(id: 'cor_arcobaleno', categoria: 'cornice', nome: 'Cornice Cyber Arcobaleno', prezzo: 300, livelloRichiesto: 6),
    FantaStoreItemSpec(id: 'cor_tempesta', categoria: 'cornice', nome: 'Cornice Tempesta Elettrica', prezzo: 360, livelloRichiesto: 8),
    FantaStoreItemSpec(id: 'cor_leggenda', categoria: 'cornice', nome: 'Cornice Leggenda Suprema', prezzo: 430, livelloRichiesto: 10),
    FantaStoreItemSpec(id: 'cor_vip_gold', categoria: 'cornice', nome: 'Cornice VIP Gold', prezzo: 0, livelloRichiesto: 1, vipOnly: true),

    // --- TARGHETTE SOTTO IL NICKNAME (15 acquistabili + 1 VIP + 3 Fondatori) ---
    // Livello 1 (4 oggetti, step +25: 25, 50, 75, 100)
    FantaStoreItemSpec(id: 'tag_anima_festa', categoria: 'targhetta', nome: '🎉 Anima della Festa', prezzo: 25, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'tag_sempre_presente', categoria: 'targhetta', nome: '🍕 Sempre Presente', prezzo: 50, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'tag_re_brindisi', categoria: 'targhetta', nome: '🥂 Re del Brindisi', prezzo: 75, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'tag_tutto_niente', categoria: 'targhetta', nome: '🎲 Tutto o Niente', prezzo: 100, livelloRichiesto: 1),
    // Livello 2 (2 oggetti, parte da 100, step +30: 100, 130)
    FantaStoreItemSpec(id: 'tag_santo_subito', categoria: 'targhetta', nome: '😇 Santo Subito', prezzo: 100, livelloRichiesto: 2),
    FantaStoreItemSpec(id: 'tag_caos', categoria: 'targhetta', nome: '😈 Seminatore di Caos', prezzo: 130, livelloRichiesto: 2),
    // Livello 3 (3 oggetti, parte da 130, step +35: 130, 165, 200)
    FantaStoreItemSpec(id: 'tag_incubo_var', categoria: 'targhetta', nome: '📺 Incubo del F.E.A.R.', prezzo: 130, livelloRichiesto: 3),
    FantaStoreItemSpec(id: 'tag_mina_vagante', categoria: 'targhetta', nome: '💣 Mina Vagante', prezzo: 165, livelloRichiesto: 3),
    FantaStoreItemSpec(id: 'tag_sbirro_supremo', categoria: 'targhetta', nome: '🕵️ Lo Sbirro Supremo', prezzo: 200, livelloRichiesto: 3),
    // Livello 4 (1 oggetto singolo, scatto immediato +40: 240)
    FantaStoreItemSpec(id: 'tag_fuoriclasse', categoria: 'targhetta', nome: '🔥 Fuoriclasse', prezzo: 240, livelloRichiesto: 4),
    // Livello 5 (2 oggetti, parte da 240, step +45: 240, 285)
    FantaStoreItemSpec(id: 'tag_intoccabile', categoria: 'targhetta', nome: '⚖️ L\'Intoccabile', prezzo: 240, livelloRichiesto: 5),
    FantaStoreItemSpec(id: 'tag_cecchino_bonus', categoria: 'targhetta', nome: '🎯 Cecchino dei Bonus', prezzo: 285, livelloRichiesto: 5),
    // Livelli singoli (scatto immediato: Liv.6 +50=335, Liv.8 +60=395, Liv.10 +70=465)
    FantaStoreItemSpec(id: 'tag_boss_serata', categoria: 'targhetta', nome: '👑 Boss della Serata', prezzo: 335, livelloRichiesto: 6),
    FantaStoreItemSpec(id: 'tag_divinita', categoria: 'targhetta', nome: '⚡ Divinità FantaEventi', prezzo: 395, livelloRichiesto: 8),
    FantaStoreItemSpec(id: 'tag_immortale', categoria: 'targhetta', nome: '🏆 Immortale', prezzo: 465, livelloRichiesto: 10),
    FantaStoreItemSpec(id: 'tag_vip_club', categoria: 'targhetta', nome: '⭐ VIP • CLUB SUPPORTER', prezzo: 0, livelloRichiesto: 1, vipOnly: true),
    FantaStoreItemSpec(id: 'tag_founder_cloud', categoria: 'targhetta', nome: '👑 FONDATORE • MASTERMIND', prezzo: 0, livelloRichiesto: 1, founderOnly: true),
    FantaStoreItemSpec(id: 'tag_cofounder_ziogab', categoria: 'targhetta', nome: '🛡️ CO-FONDATORE • PILASTRO', prezzo: 0, livelloRichiesto: 1, founderOnly: true),
    FantaStoreItemSpec(id: 'tag_cofounder_ale04', categoria: 'targhetta', nome: '🚀 CO-FONDATORE • PIONIERE', prezzo: 0, livelloRichiesto: 1, founderOnly: true),
    FantaStoreItemSpec(id: 'tag_cofounder_caterina', categoria: 'targhetta', nome: '🎨 GRAPHIC DESIGNER • ART DIRECTOR', prezzo: 0, livelloRichiesto: 1, founderOnly: true),
    FantaStoreItemSpec(id: 'tag_cofounder_andrej', categoria: 'targhetta', nome: '🎩 PAPPONE • BUONGUSTAIO', prezzo: 0, livelloRichiesto: 1, founderOnly: true),
  ];

  /// Solo gli oggetti acquistabili con FantaSpicci nel Negozio
  static List<FantaStoreItemSpec> get purchasableItems =>
      all.where((e) => !e.vipOnly && !e.founderOnly).toList();

  static final Map<String, FantaStoreItemSpec> byId = {
    for (final item in all) item.id: item,
  };
}
