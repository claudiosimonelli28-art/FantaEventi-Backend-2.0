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

  /// Restituisce l'ID della targhetta esclusiva Fondatore / Co-Fondatore per Cloud, Zio Gab e Ale04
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
    return null;
  }

  static const List<FantaStoreItemSpec> all = [
    // --- ACCESSORI SOPRA IL CERCHIO FOTO (18) ---
    FantaStoreItemSpec(id: 'acc_fiocco_rosa', categoria: 'accessorio', nome: 'Fiocco Rosa', prezzo: 20, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'acc_fiocco_blu', categoria: 'accessorio', nome: 'Fiocco Blu', prezzo: 20, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'acc_fiocco_nero', categoria: 'accessorio', nome: 'Fiocco Nero Elegante', prezzo: 30, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'acc_cappello_festa', categoria: 'accessorio', nome: 'Cappellino da Festa', prezzo: 40, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'acc_stella', categoria: 'accessorio', nome: 'Stella Brillante', prezzo: 50, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'acc_aureola', categoria: 'accessorio', nome: 'Aureola da Angioletto', prezzo: 70, livelloRichiesto: 2),
    FantaStoreItemSpec(id: 'acc_corna_diavolo', categoria: 'accessorio', nome: 'Corna da Diavoletto', prezzo: 80, livelloRichiesto: 2),
    FantaStoreItemSpec(id: 'acc_orecchie_neon', categoria: 'accessorio', nome: 'Orecchie Gatto Neon', prezzo: 90, livelloRichiesto: 2),
    FantaStoreItemSpec(id: 'acc_occhiali_boss', categoria: 'accessorio', nome: 'Occhiali Scuri Boss', prezzo: 110, livelloRichiesto: 3),
    FantaStoreItemSpec(id: 'acc_fischietto_var', categoria: 'accessorio', nome: 'Fischietto d\'Oro VAR', prezzo: 120, livelloRichiesto: 3),
    FantaStoreItemSpec(id: 'acc_cilindro', categoria: 'accessorio', nome: 'Cilindro Magico', prezzo: 150, livelloRichiesto: 4),
    FantaStoreItemSpec(id: 'acc_cuffie_dj', categoria: 'accessorio', nome: 'Cuffie da DJ Neon', prezzo: 180, livelloRichiesto: 4),
    FantaStoreItemSpec(id: 'acc_corona_argento', categoria: 'accessorio', nome: 'Corona d\'Argento', prezzo: 200, livelloRichiesto: 5),
    FantaStoreItemSpec(id: 'acc_corona_oro', categoria: 'accessorio', nome: 'Corona Reale d\'Oro', prezzo: 250, livelloRichiesto: 5),
    FantaStoreItemSpec(id: 'acc_fiamma_viva', categoria: 'accessorio', nome: 'Fiamma Viva', prezzo: 280, livelloRichiesto: 6),
    FantaStoreItemSpec(id: 'acc_alloro_imperiale', categoria: 'accessorio', nome: 'Alloro Imperiale', prezzo: 340, livelloRichiesto: 7),
    FantaStoreItemSpec(id: 'acc_fulmini_zeus', categoria: 'accessorio', nome: 'Fulmini di Zeus', prezzo: 420, livelloRichiesto: 8),
    FantaStoreItemSpec(id: 'acc_corona_diamanti', categoria: 'accessorio', nome: 'Corona Reale Diamanti', prezzo: 500, livelloRichiesto: 10),

    // --- CORNICI ATTORNO AL CERCHIO FOTO (13) ---
    FantaStoreItemSpec(id: 'cor_smeraldo', categoria: 'cornice', nome: 'Anello Smeraldo', prezzo: 25, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'cor_rosa_neon', categoria: 'cornice', nome: 'Anello Rosa Neon', prezzo: 25, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'cor_ciano_elettrico', categoria: 'cornice', nome: 'Anello Ciano Elettrico', prezzo: 30, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'cor_doppio_argento', categoria: 'cornice', nome: 'Doppio Bordo Argento', prezzo: 50, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'cor_viola_arcade', categoria: 'cornice', nome: 'Cornice Viola Arcade', prezzo: 75, livelloRichiesto: 2),
    FantaStoreItemSpec(id: 'cor_ghiaccio', categoria: 'cornice', nome: 'Cornice Ghiaccio Cristallo', prezzo: 95, livelloRichiesto: 2),
    FantaStoreItemSpec(id: 'cor_sotto_var', categoria: 'cornice', nome: 'Cornice Giallo-Nera VAR', prezzo: 120, livelloRichiesto: 3),
    FantaStoreItemSpec(id: 'cor_oro_puro', categoria: 'cornice', nome: 'Cornice Oro Puro', prezzo: 160, livelloRichiesto: 4),
    FantaStoreItemSpec(id: 'cor_fiamma', categoria: 'cornice', nome: 'Cornice Fiamma Infernale', prezzo: 210, livelloRichiesto: 5),
    FantaStoreItemSpec(id: 'cor_arcobaleno', categoria: 'cornice', nome: 'Cornice Cyber Arcobaleno', prezzo: 260, livelloRichiesto: 6),
    FantaStoreItemSpec(id: 'cor_tempesta', categoria: 'cornice', nome: 'Cornice Tempesta Elettrica', prezzo: 360, livelloRichiesto: 8),
    FantaStoreItemSpec(id: 'cor_leggenda', categoria: 'cornice', nome: 'Cornice Leggenda Suprema', prezzo: 480, livelloRichiesto: 10),
    FantaStoreItemSpec(id: 'cor_vip_gold', categoria: 'cornice', nome: 'Cornice VIP Gold', prezzo: 0, livelloRichiesto: 1, vipOnly: true),

    // --- TARGHETTE SOTTO IL NICKNAME (16 + 3 Esclusive Fondatori) ---
    FantaStoreItemSpec(id: 'tag_anima_festa', categoria: 'targhetta', nome: '🎉 Anima della Festa', prezzo: 20, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'tag_sempre_presente', categoria: 'targhetta', nome: '🍕 Sempre Presente', prezzo: 25, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'tag_re_brindisi', categoria: 'targhetta', nome: '🥂 Re del Brindisi', prezzo: 35, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'tag_tutto_niente', categoria: 'targhetta', nome: '🎲 Tutto o Niente', prezzo: 50, livelloRichiesto: 1),
    FantaStoreItemSpec(id: 'tag_santo_subito', categoria: 'targhetta', nome: '😇 Santo Subito', prezzo: 70, livelloRichiesto: 2),
    FantaStoreItemSpec(id: 'tag_caos', categoria: 'targhetta', nome: '😈 Seminatore di Caos', prezzo: 85, livelloRichiesto: 2),
    FantaStoreItemSpec(id: 'tag_incubo_var', categoria: 'targhetta', nome: '📺 Incubo del VAR', prezzo: 110, livelloRichiesto: 3),
    FantaStoreItemSpec(id: 'tag_mina_vagante', categoria: 'targhetta', nome: '💣 Mina Vagante', prezzo: 120, livelloRichiesto: 3),
    FantaStoreItemSpec(id: 'tag_sbirro_supremo', categoria: 'targhetta', nome: '🕵️ Lo Sbirro Supremo', prezzo: 130, livelloRichiesto: 3),
    FantaStoreItemSpec(id: 'tag_fuoriclasse', categoria: 'targhetta', nome: '🔥 Fuoriclasse', prezzo: 160, livelloRichiesto: 4),
    FantaStoreItemSpec(id: 'tag_intoccabile', categoria: 'targhetta', nome: '⚖️ L\'Intoccabile', prezzo: 190, livelloRichiesto: 5),
    FantaStoreItemSpec(id: 'tag_cecchino_bonus', categoria: 'targhetta', nome: '🎯 Cecchino dei Bonus', prezzo: 220, livelloRichiesto: 5),
    FantaStoreItemSpec(id: 'tag_boss_serata', categoria: 'targhetta', nome: '👑 Boss della Serata', prezzo: 260, livelloRichiesto: 6),
    FantaStoreItemSpec(id: 'tag_divinita', categoria: 'targhetta', nome: '⚡ Divinità FantaEventi', prezzo: 380, livelloRichiesto: 8),
    FantaStoreItemSpec(id: 'tag_immortale', categoria: 'targhetta', nome: '🏆 Immortale', prezzo: 490, livelloRichiesto: 10),
    FantaStoreItemSpec(id: 'tag_vip_club', categoria: 'targhetta', nome: '⭐ VIP • CLUB SUPPORTER', prezzo: 0, livelloRichiesto: 1, vipOnly: true),
    FantaStoreItemSpec(id: 'tag_founder_cloud', categoria: 'targhetta', nome: '👑 FONDATORE • MASTERMIND', prezzo: 0, livelloRichiesto: 1, founderOnly: true),
    FantaStoreItemSpec(id: 'tag_cofounder_ziogab', categoria: 'targhetta', nome: '🛡️ CO-FONDATORE • PILASTRO', prezzo: 0, livelloRichiesto: 1, founderOnly: true),
    FantaStoreItemSpec(id: 'tag_cofounder_ale04', categoria: 'targhetta', nome: '🚀 CO-FONDATORE • PIONIERE', prezzo: 0, livelloRichiesto: 1, founderOnly: true),
  ];

  /// Solo gli oggetti acquistabili con FantaSpicci nel Negozio
  static List<FantaStoreItemSpec> get purchasableItems =>
      all.where((e) => !e.vipOnly && !e.founderOnly).toList();

  static final Map<String, FantaStoreItemSpec> byId = {
    for (final item in all) item.id: item,
  };
}
