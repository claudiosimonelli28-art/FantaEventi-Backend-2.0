import 'package:flutter/material.dart';
import '../widgets/acid_night_icons.dart';

enum FantaStoreCategory {
  accessorio,
  cornice,
  targhetta,
}

class TesterHelper {
  static String normalize(String? nickname) =>
      (nickname ?? '').replaceAll(' ', '').trim().toLowerCase();

  /// Restituisce true ESCLUSIVAMENTE per Cloud e Zio Gab (MAI per Ale04 o altri)
  static bool isOfficialTester(String? nickname) {
    final clean = normalize(nickname);
    return clean == 'cloud' ||
        clean == 'claudio' ||
        clean == 'claude' ||
        clean == 'ziogab';
  }

  /// Restituisce l'ID della targhetta esclusiva Fondatore/Co-Fondatore/Team Ufficiale
  static String? founderTagIdForNickname(String? nickname) {
    final clean = normalize(nickname);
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
}

class FantaStoreItem {
  final String id;
  final FantaStoreCategory categoria;
  final String nome;
  final String descrizione;
  final int prezzo;
  final int livelloRichiesto;
  final bool vipOnly;
  final bool founderOnly;
  final Color primaryColor;
  final Color secondaryColor;
  final String emojiPreview;
  final String iconAsset;

  const FantaStoreItem({
    required this.id,
    required this.categoria,
    required this.nome,
    required this.descrizione,
    required this.prezzo,
    required this.livelloRichiesto,
    required this.primaryColor,
    required this.secondaryColor,
    required this.emojiPreview,
    this.iconAsset = AcidNightAssets.medagliaBadge,
    this.vipOnly = false,
    this.founderOnly = false,
  });

  String get categoriaWire {
    switch (categoria) {
      case FantaStoreCategory.accessorio:
        return 'accessorio';
      case FantaStoreCategory.cornice:
        return 'cornice';
      case FantaStoreCategory.targhetta:
        return 'targhetta';
    }
  }

  String get rarLabel {
    if (founderOnly) return 'ESCLUSIVA FONDATORE';
    if (vipOnly) return 'ESCLUSIVA VIP';
    if (livelloRichiesto >= 8) return 'LEGGENDARIO';
    if (livelloRichiesto >= 5) return 'EPICO';
    if (livelloRichiesto >= 2) return 'RARO';
    return 'COMUNE';
  }

  Color get rarColor {
    if (founderOnly) return const Color(0xFFB99AFF);
    if (vipOnly) return const Color(0xFFFFD54F);
    if (livelloRichiesto >= 8) return const Color(0xFFFF4FB3);
    if (livelloRichiesto >= 5) return const Color(0xFF9A45FF);
    if (livelloRichiesto >= 2) return const Color(0xFF55C7FF);
    return const Color(0xFF35E08A);
  }
}

class FantaStoreCatalog {
  static const List<FantaStoreItem> all = [
    // ====================================================
    // 1. ACCESSORI SOPRA IL CERCHIO FOTO (18)
    // Liv.1 (+25): 25, 50, 75, 100, 125
    // Liv.2 (+30): 125, 155, 185
    // Liv.3 (+35): 185, 220
    // Liv.4 (+40): 220, 260
    // Liv.5 (+45): 260, 305
    // Liv.6 (+50 singolo): 355 | Liv.7 (+55): 410 | Liv.8 (+60): 470 | Liv.10 (+70): 540
    // ====================================================
    FantaStoreItem(
      id: 'acc_fiocco_rosa',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Fiocco Rosa',
      descrizione: 'Fiocco rosa brillante appoggiato sopra il cerchio della tua foto.',
      prezzo: 25,
      livelloRichiesto: 1,
      primaryColor: Color(0xFFFF4FB3),
      secondaryColor: Color(0xFFFF9AD5),
      emojiPreview: '🎀',
      iconAsset: AcidNightAssets.vipCorona,
    ),
    FantaStoreItem(
      id: 'acc_fiocco_blu',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Fiocco Blu',
      descrizione: 'Fiocco blu elettrico sportivo sopra la tua foto profilo.',
      prezzo: 50,
      livelloRichiesto: 1,
      primaryColor: Color(0xFF3B82F6),
      secondaryColor: Color(0xFF80D8FF),
      emojiPreview: '🎀',
      iconAsset: AcidNightAssets.vipCorona,
    ),
    FantaStoreItem(
      id: 'acc_fiocco_nero',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Fiocco Nero Elegante',
      descrizione: 'Stile dark da gala con profili argento sopra il cerchio avatar.',
      prezzo: 75,
      livelloRichiesto: 1,
      primaryColor: Color(0xFF281D4A),
      secondaryColor: Color(0xFFE9E5F8),
      emojiPreview: '🖤',
      iconAsset: AcidNightAssets.vipCorona,
    ),
    FantaStoreItem(
      id: 'acc_cappello_festa',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Cappellino da Festa',
      descrizione: 'Cono party colorato con pon-pon per chi accende ogni serata.',
      prezzo: 100,
      livelloRichiesto: 1,
      primaryColor: Color(0xFF8C3BFF),
      secondaryColor: Color(0xFFFF4FB3),
      emojiPreview: '🎉',
      iconAsset: AcidNightAssets.eventoFesta,
    ),
    FantaStoreItem(
      id: 'acc_stella',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Stella Brillante',
      descrizione: 'Stella luminosa dorata in cima al tuo profilo.',
      prezzo: 125,
      livelloRichiesto: 1,
      primaryColor: Color(0xFFFFC928),
      secondaryColor: Color(0xFFFF8F00),
      emojiPreview: '⭐',
      iconAsset: AcidNightAssets.medagliaBadge,
    ),
    FantaStoreItem(
      id: 'acc_aureola',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Aureola da Angioletto',
      descrizione: 'Anello celestiale dorato per chi giura di non meritare mai un malus!',
      prezzo: 125,
      livelloRichiesto: 2,
      primaryColor: Color(0xFFFFD54F),
      secondaryColor: Color(0xFFFF9800),
      emojiPreview: '😇',
      iconAsset: AcidNightAssets.fantasma,
    ),
    FantaStoreItem(
      id: 'acc_corna_diavolo',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Corna da Diavoletto',
      descrizione: 'Corna rosse fiammanti per chi scatena il caos e manda tutti al F.E.A.R.!',
      prezzo: 155,
      livelloRichiesto: 2,
      primaryColor: Color(0xFFFF3D57),
      secondaryColor: Color(0xFF9E0028),
      emojiPreview: '😈',
      iconAsset: AcidNightAssets.reMalus,
    ),
    FantaStoreItem(
      id: 'acc_orecchie_neon',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Orecchie Gatto Neon',
      descrizione: 'Orecchie cyber-neon viola e fucsia sul bordo superiore della foto.',
      prezzo: 185,
      livelloRichiesto: 2,
      primaryColor: Color(0xFF8C3BFF),
      secondaryColor: Color(0xFFFF4FB3),
      emojiPreview: '🐱',
      iconAsset: AcidNightAssets.vipCorona,
    ),
    FantaStoreItem(
      id: 'acc_occhiali_boss',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Occhiali Scuri Boss',
      descrizione: 'Occhiali lucidi stile Boss con montatura d\'oro appoggiati sul tuo cerchio.',
      prezzo: 185,
      livelloRichiesto: 3,
      primaryColor: Color(0xFF160E2E),
      secondaryColor: Color(0xFFFFC928),
      emojiPreview: '🕶️',
      iconAsset: AcidNightAssets.sbirro,
    ),
    FantaStoreItem(
      id: 'acc_fischietto_var',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Fischietto d\'Oro F.E.A.R.',
      descrizione: 'Fischietto arbitrale 3D dorato per i veri giudici inflessibili del F.E.A.R.',
      prezzo: 220,
      livelloRichiesto: 3,
      primaryColor: Color(0xFFFFC928),
      secondaryColor: Color(0xFFFF6D00),
      emojiPreview: '📺',
      iconAsset: AcidNightAssets.fearTribunale,
    ),
    FantaStoreItem(
      id: 'acc_cilindro',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Cilindro Magico',
      descrizione: 'Cilindro da gran signore con fascia viola reale e fibbia dorata.',
      prezzo: 220,
      livelloRichiesto: 4,
      primaryColor: Color(0xFF281A52),
      secondaryColor: Color(0xFFB967FF),
      emojiPreview: '🎩',
      iconAsset: AcidNightAssets.vipCorona,
    ),
    FantaStoreItem(
      id: 'acc_cuffie_dj',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Cuffie da DJ Neon',
      descrizione: 'Archetto cuffie luminose ciano e viola per chi comanda la musica.',
      prezzo: 260,
      livelloRichiesto: 4,
      primaryColor: Color(0xFF00E5FF),
      secondaryColor: Color(0xFF7C2AE8),
      emojiPreview: '🎧',
      iconAsset: AcidNightAssets.eventoFesta,
    ),
    FantaStoreItem(
      id: 'acc_corona_argento',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Corona d\'Argento',
      descrizione: 'Corona nobile in argento lucido con gemme zaffiro.',
      prezzo: 260,
      livelloRichiesto: 5,
      primaryColor: Color(0xFFEAE6FA),
      secondaryColor: Color(0xFF38BDF8),
      emojiPreview: '👑',
      iconAsset: AcidNightAssets.vipCorona,
    ),
    FantaStoreItem(
      id: 'acc_corona_oro',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Corona Reale d\'Oro',
      descrizione: 'La classica corona d\'oro massiccio dei sovrani di FantaEventi.',
      prezzo: 305,
      livelloRichiesto: 5,
      primaryColor: Color(0xFFFFC928),
      secondaryColor: Color(0xFFFF3D57),
      emojiPreview: '👑',
      iconAsset: AcidNightAssets.vipCorona,
    ),
    FantaStoreItem(
      id: 'acc_fiamma_viva',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Fiamma Viva',
      descrizione: 'Cresta di fuoco ardente per chi è in striscia positiva inarrestabile.',
      prezzo: 355,
      livelloRichiesto: 6,
      primaryColor: Color(0xFFFF5722),
      secondaryColor: Color(0xFFFFD54F),
      emojiPreview: '🔥',
      iconAsset: AcidNightAssets.campione,
    ),
    FantaStoreItem(
      id: 'acc_alloro_imperiale',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Alloro Imperiale',
      descrizione: 'Corona d\'alloro dorata da imperatore assoluto della classifica.',
      prezzo: 410,
      livelloRichiesto: 7,
      primaryColor: Color(0xFFFFC928),
      secondaryColor: Color(0xFFFFF176),
      emojiPreview: '🏛️',
      iconAsset: AcidNightAssets.trofeoVittoria,
    ),
    FantaStoreItem(
      id: 'acc_fulmini_zeus',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Fulmini di Zeus',
      descrizione: 'Doppio fulmine elettrico celeste e oro degno dell\'Olimpo.',
      prezzo: 470,
      livelloRichiesto: 8,
      primaryColor: Color(0xFF38BDF8),
      secondaryColor: Color(0xFFFFD54F),
      emojiPreview: '⚡',
      iconAsset: AcidNightAssets.giustiziere,
    ),
    FantaStoreItem(
      id: 'acc_corona_diamanti',
      categoria: FantaStoreCategory.accessorio,
      nome: 'Corona Reale Diamanti',
      descrizione: 'Il trofeo supremo di Livello 10: corona regale tempestata di diamanti.',
      prezzo: 540,
      livelloRichiesto: 10,
      primaryColor: Color(0xFF67E8F9),
      secondaryColor: Color(0xFFFF4FB3),
      emojiPreview: '💎',
      iconAsset: AcidNightAssets.vipCorona,
    ),

    // ====================================================
    // 2. CORNICI ATTORNO AL CERCHIO FOTO (12 acquistabili + 1 VIP)
    // Liv.1 (+25): 25, 50, 75, 100
    // Liv.2 (+30): 100, 130
    // Livelli singoli: Liv.3=165 | Liv.4=205 | Liv.5=250 | Liv.6=300 | Liv.8=360 | Liv.10=430
    // ====================================================
    FantaStoreItem(
      id: 'cor_smeraldo',
      categoria: FantaStoreCategory.cornice,
      nome: 'Anello Smeraldo',
      descrizione: 'Cerchio verde smeraldo brillante attorno alla tua foto.',
      prezzo: 25,
      livelloRichiesto: 1,
      primaryColor: Color(0xFF35E08A),
      secondaryColor: Color(0xFFA0F7C8),
      emojiPreview: '🟢',
    ),
    FantaStoreItem(
      id: 'cor_rosa_neon',
      categoria: FantaStoreCategory.cornice,
      nome: 'Anello Rosa Neon',
      descrizione: 'Bagliore rosa shocking in perfetto stile nightlife.',
      prezzo: 50,
      livelloRichiesto: 1,
      primaryColor: Color(0xFFFF4FB3),
      secondaryColor: Color(0xFFFF9AD5),
      emojiPreview: '🩷',
    ),
    FantaStoreItem(
      id: 'cor_ciano_elettrico',
      categoria: FantaStoreCategory.cornice,
      nome: 'Anello Ciano Elettrico',
      descrizione: 'Anello laser azzurro acceso ad alta visibilità in classifica.',
      prezzo: 75,
      livelloRichiesto: 1,
      primaryColor: Color(0xFF06B6D4),
      secondaryColor: Color(0xFF67E8F9),
      emojiPreview: '🩵',
    ),
    FantaStoreItem(
      id: 'cor_doppio_argento',
      categoria: FantaStoreCategory.cornice,
      nome: 'Doppio Bordo Argento',
      descrizione: 'Elegante doppia ghiera metallica argentata.',
      prezzo: 100,
      livelloRichiesto: 1,
      primaryColor: Color(0xFFE9E5F8),
      secondaryColor: Color(0xFF8177A8),
      emojiPreview: '⚪',
    ),
    FantaStoreItem(
      id: 'cor_viola_arcade',
      categoria: FantaStoreCategory.cornice,
      nome: 'Cornice Viola Arcade',
      descrizione: 'Gradiente neon viola e fucsia ispirato alle sale giochi.',
      prezzo: 100,
      livelloRichiesto: 2,
      primaryColor: Color(0xFF6E10F7),
      secondaryColor: Color(0xFFFF4FB3),
      emojiPreview: '🟣',
    ),
    FantaStoreItem(
      id: 'cor_ghiaccio',
      categoria: FantaStoreCategory.cornice,
      nome: 'Cornice Ghiaccio Cristallo',
      descrizione: 'Anello glaciale bianco-azzurro per chi mantiene sangue freddo.',
      prezzo: 130,
      livelloRichiesto: 2,
      primaryColor: Color(0xFF55C7FF),
      secondaryColor: Color(0xFFE0F7FA),
      emojiPreview: '❄️',
    ),
    FantaStoreItem(
      id: 'cor_sotto_var',
      categoria: FantaStoreCategory.cornice,
      nome: 'Cornice Giallo-Nera F.E.A.R.',
      descrizione: 'Bordo a tacche giallo-nere stile zona calda del Tribunale F.E.A.R.!',
      prezzo: 165,
      livelloRichiesto: 3,
      primaryColor: Color(0xFFFFC928),
      secondaryColor: Color(0xFF100B20),
      emojiPreview: '🚧',
    ),
    FantaStoreItem(
      id: 'cor_oro_puro',
      categoria: FantaStoreCategory.cornice,
      nome: 'Cornice Oro Puro',
      descrizione: 'Cerchio dorato 3D lucido da vero campione del podio.',
      prezzo: 205,
      livelloRichiesto: 4,
      primaryColor: Color(0xFFFFC928),
      secondaryColor: Color(0xFFB45309),
      emojiPreview: '🟡',
    ),
    FantaStoreItem(
      id: 'cor_fiamma',
      categoria: FantaStoreCategory.cornice,
      nome: 'Cornice Fiamma Infernale',
      descrizione: 'Anello incandescente rosso-arancio-oro ad altissimo impatto.',
      prezzo: 250,
      livelloRichiesto: 5,
      primaryColor: Color(0xFFFF3D57),
      secondaryColor: Color(0xFFFFC928),
      emojiPreview: '🔥',
    ),
    FantaStoreItem(
      id: 'cor_arcobaleno',
      categoria: FantaStoreCategory.cornice,
      nome: 'Cornice Cyber Arcobaleno',
      descrizione: 'Spettro olografico completo a 360 gradi attorno al tuo avatar.',
      prezzo: 300,
      livelloRichiesto: 6,
      primaryColor: Color(0xFFFF4FB3),
      secondaryColor: Color(0xFF06B6D4),
      emojiPreview: '🌈',
    ),
    FantaStoreItem(
      id: 'cor_tempesta',
      categoria: FantaStoreCategory.cornice,
      nome: 'Cornice Tempesta Elettrica',
      descrizione: 'Doppia aura carica di energia blu cobalto e lampi ciano.',
      prezzo: 360,
      livelloRichiesto: 8,
      primaryColor: Color(0xFF2563EB),
      secondaryColor: Color(0xFF67E8F9),
      emojiPreview: '⚡',
    ),
    FantaStoreItem(
      id: 'cor_leggenda',
      categoria: FantaStoreCategory.cornice,
      nome: 'Cornice Leggenda Suprema',
      descrizione: 'Tripla aura cremisi, oro reale e diamante riservata al Livello 10.',
      prezzo: 430,
      livelloRichiesto: 10,
      primaryColor: Color(0xFFFF4FB3),
      secondaryColor: Color(0xFFFFC928),
      emojiPreview: '🏆',
    ),
    FantaStoreItem(
      id: 'cor_vip_gold',
      categoria: FantaStoreCategory.cornice,
      nome: 'Cornice VIP Gold',
      descrizione: 'Cornice reale dorata inclusa gratuitamente per tutti gli abbonati VIP.',
      prezzo: 0,
      livelloRichiesto: 1,
      vipOnly: true,
      primaryColor: Color(0xFFFFD54F),
      secondaryColor: Color(0xFFFF8F00),
      emojiPreview: '👑',
    ),

    // ====================================================
    // 3. TARGHETTE SOTTO IL NICKNAME (15 acquistabili + 1 VIP + 3 Fondatori)
    // Liv.1 (+25): 25, 50, 75, 100
    // Liv.2 (+30): 100, 130
    // Liv.3 (+35): 130, 165, 200
    // Liv.4 (+40 singolo): 240
    // Liv.5 (+45): 240, 285
    // Liv.6 (+50 singolo): 335 | Liv.8 (+60): 395 | Liv.10 (+70): 465
    // ====================================================
    FantaStoreItem(
      id: 'tag_anima_festa',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Anima della Festa',
      descrizione: 'Targhetta festosa sotto il tuo nome per chi trascina il gruppo.',
      prezzo: 25,
      livelloRichiesto: 1,
      primaryColor: Color(0xFFFFB547),
      secondaryColor: Color(0xFFFF4FB3),
      emojiPreview: '🎉',
      iconAsset: AcidNightAssets.eventoFesta,
    ),
    FantaStoreItem(
      id: 'tag_sempre_presente',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Sempre Presente',
      descrizione: 'Non salti una serata neanche con la febbre a quaranta.',
      prezzo: 50,
      livelloRichiesto: 1,
      primaryColor: Color(0xFF35E08A),
      secondaryColor: Color(0xFF087A50),
      emojiPreview: '🍕',
      iconAsset: AcidNightAssets.amici,
    ),
    FantaStoreItem(
      id: 'tag_re_brindisi',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Re del Brindisi',
      descrizione: 'Ogni scusa è buona per alzare i calici e fare punti bonus.',
      prezzo: 75,
      livelloRichiesto: 1,
      primaryColor: Color(0xFFCEFF32),
      secondaryColor: Color(0xFFFFB547),
      emojiPreview: '🥂',
      iconAsset: AcidNightAssets.regaloDaily,
    ),
    FantaStoreItem(
      id: 'tag_tutto_niente',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Tutto o Niente',
      descrizione: 'Per chi rischia le giocate più folli pur di ribaltare la classifica.',
      prezzo: 100,
      livelloRichiesto: 1,
      primaryColor: Color(0xFF8B6CFF),
      secondaryColor: Color(0xFF55C7FF),
      emojiPreview: '🎲',
      iconAsset: AcidNightAssets.votoUrna,
    ),
    FantaStoreItem(
      id: 'tag_santo_subito',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Santo Subito',
      descrizione: 'Targhetta celeste per chi si dichiara sempre innocente ai voti.',
      prezzo: 100,
      livelloRichiesto: 2,
      primaryColor: Color(0xFF55C7FF),
      secondaryColor: Color(0xFFFFD54F),
      emojiPreview: '😇',
      iconAsset: AcidNightAssets.fantasma,
    ),
    FantaStoreItem(
      id: 'tag_caos',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Seminatore di Caos',
      descrizione: 'Dove passi tu piovono proposte malus e risate.',
      prezzo: 130,
      livelloRichiesto: 2,
      primaryColor: Color(0xFFFF5C6C),
      secondaryColor: Color(0xFF6E10F7),
      emojiPreview: '😈',
      iconAsset: AcidNightAssets.reMalus,
    ),
    FantaStoreItem(
      id: 'tag_incubo_var',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Incubo del F.E.A.R.',
      descrizione: 'Hai sempre il telefono pronto a immortalare ogni passo falso per il F.E.A.R.!',
      prezzo: 130,
      livelloRichiesto: 3,
      primaryColor: Color(0xFFFF8A3D),
      secondaryColor: Color(0xFFFFC928),
      emojiPreview: '📺',
      iconAsset: AcidNightAssets.fearTribunale,
    ),
    FantaStoreItem(
      id: 'tag_mina_vagante',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Mina Vagante',
      descrizione: 'Imprevedibile dal primo minuto fino ai titoli di coda.',
      prezzo: 165,
      livelloRichiesto: 3,
      primaryColor: Color(0xFFFF4FB3),
      secondaryColor: Color(0xFFFF8A3D),
      emojiPreview: '💣',
      iconAsset: AcidNightAssets.malusMinus,
    ),
    FantaStoreItem(
      id: 'tag_sbirro_supremo',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Lo Sbirro Supremo',
      descrizione: 'Nessun malus sfugge al tuo radar durante l\'evento.',
      prezzo: 200,
      livelloRichiesto: 3,
      primaryColor: Color(0xFF4D8DFF),
      secondaryColor: Color(0xFF1D4ED8),
      emojiPreview: '🕵️',
      iconAsset: AcidNightAssets.sbirro,
    ),
    FantaStoreItem(
      id: 'tag_fuoriclasse',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Fuoriclasse',
      descrizione: 'Talento puro da podio fisso in ogni serata tra amici.',
      prezzo: 240,
      livelloRichiesto: 4,
      primaryColor: Color(0xFFFF8A3D),
      secondaryColor: Color(0xFFFF4FB3),
      emojiPreview: '🔥',
      iconAsset: AcidNightAssets.medagliaBadge,
    ),
    FantaStoreItem(
      id: 'tag_intoccabile',
      categoria: FantaStoreCategory.targhetta,
      nome: 'L\'Intoccabile',
      descrizione: 'Neanche il Tribunale del F.E.A.R. riesce mai a incastrarti.',
      prezzo: 240,
      livelloRichiesto: 5,
      primaryColor: Color(0xFF9A45FF),
      secondaryColor: Color(0xFF55C7FF),
      emojiPreview: '⚖️',
      iconAsset: AcidNightAssets.avvocato,
    ),
    FantaStoreItem(
      id: 'tag_cecchino_bonus',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Cecchino dei Bonus',
      descrizione: 'Collezioni punti positivi con precisione chirurgica.',
      prezzo: 285,
      livelloRichiesto: 5,
      primaryColor: Color(0xFF35E08A),
      secondaryColor: Color(0xFFCEFF32),
      emojiPreview: '🎯',
      iconAsset: AcidNightAssets.bonusPlus,
    ),
    FantaStoreItem(
      id: 'tag_boss_serata',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Boss della Serata',
      descrizione: 'Quando entri nell\'evento la classifica trema.',
      prezzo: 335,
      livelloRichiesto: 6,
      primaryColor: Color(0xFFFFC928),
      secondaryColor: Color(0xFF6E10F7),
      emojiPreview: '👑',
      iconAsset: AcidNightAssets.campione,
    ),
    FantaStoreItem(
      id: 'tag_divinita',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Divinità FantaEventi',
      descrizione: 'Titolo epico riservato a chi ha scalato l\'Olimpo al Livello 8.',
      prezzo: 395,
      livelloRichiesto: 8,
      primaryColor: Color(0xFF06B6D4),
      secondaryColor: Color(0xFFCEFF32),
      emojiPreview: '⚡',
      iconAsset: AcidNightAssets.giustiziere,
    ),
    FantaStoreItem(
      id: 'tag_immortale',
      categoria: FantaStoreCategory.targhetta,
      nome: 'Immortale',
      descrizione: 'La targhetta definitiva di Livello 10 per le leggende assolute.',
      prezzo: 465,
      livelloRichiesto: 10,
      primaryColor: Color(0xFFFF4FB3),
      secondaryColor: Color(0xFFFFC928),
      emojiPreview: '🏆',
      iconAsset: AcidNightAssets.trofeoVittoria,
    ),
    FantaStoreItem(
      id: 'tag_vip_club',
      categoria: FantaStoreCategory.targhetta,
      nome: 'VIP • CLUB SUPPORTER',
      descrizione: 'Targhetta dorata animata sbloccata automaticamente nell\'Armadietto con l\'abbonamento VIP No-Ads.',
      prezzo: 0,
      livelloRichiesto: 1,
      vipOnly: true,
      primaryColor: Color(0xFFFFD54F),
      secondaryColor: Color(0xFFB36B16),
      emojiPreview: '⭐',
      iconAsset: AcidNightAssets.vipCorona,
    ),
    FantaStoreItem(
      id: 'tag_founder_cloud',
      categoria: FantaStoreCategory.targhetta,
      nome: 'FONDATORE • MASTERMIND',
      descrizione: 'Targhetta leggendaria esclusiva dell\'Ideatore & Creatore di FantaEventi.',
      prezzo: 0,
      livelloRichiesto: 1,
      founderOnly: true,
      primaryColor: Color(0xFFCEFF32),
      secondaryColor: Color(0xFF6E10F7),
      emojiPreview: '👑',
      iconAsset: AcidNightAssets.vipCorona,
    ),
    FantaStoreItem(
      id: 'tag_cofounder_ziogab',
      categoria: FantaStoreCategory.targhetta,
      nome: 'CO-FONDATORE • PILASTRO',
      descrizione: 'Targhetta leggendaria esclusiva Co-Fondatore — Colonna Portante & Stratega.',
      prezzo: 0,
      livelloRichiesto: 1,
      founderOnly: true,
      primaryColor: Color(0xFFFFB547),
      secondaryColor: Color(0xFF9B7415),
      emojiPreview: '🛡️',
      iconAsset: AcidNightAssets.medagliaBadge,
    ),
    FantaStoreItem(
      id: 'tag_cofounder_ale04',
      categoria: FantaStoreCategory.targhetta,
      nome: 'CO-FONDATORE • PIONIERE',
      descrizione: 'Targhetta leggendaria esclusiva Co-Fondatore — Pioniere & Game Master Storico.',
      prezzo: 0,
      livelloRichiesto: 1,
      founderOnly: true,
      primaryColor: Color(0xFF55C7FF),
      secondaryColor: Color(0xFF4720B8),
      emojiPreview: '🚀',
      iconAsset: AcidNightAssets.trofeoVittoria,
    ),
    FantaStoreItem(
      id: 'tag_cofounder_caterina',
      categoria: FantaStoreCategory.targhetta,
      nome: 'GRAPHIC DESIGNER • ART DIRECTOR',
      descrizione: 'Targhetta leggendaria esclusiva — Firma Visiva & Stile Ufficiale di FantaEventi.',
      prezzo: 0,
      livelloRichiesto: 1,
      founderOnly: true,
      primaryColor: Color(0xFFCEFF32),
      secondaryColor: Color(0xFF9A45FF),
      emojiPreview: '🎨',
      iconAsset: AcidNightAssets.graphicDesignerBadge,
    ),
    FantaStoreItem(
      id: 'tag_cofounder_andrej',
      categoria: FantaStoreCategory.targhetta,
      nome: 'PAPPONE • BUONGUSTAIO',
      descrizione: 'Targhetta leggendaria esclusiva — Co-Fondatore & Socio in Azioni.',
      prezzo: 0,
      livelloRichiesto: 1,
      founderOnly: true,
      primaryColor: Color(0xFFFFD54F),
      secondaryColor: Color(0xFF9A45FF),
      emojiPreview: '🎩',
      iconAsset: AcidNightAssets.papponeBadge,
    ),
  ];

  static final Map<String, FantaStoreItem> byId = {
    for (final item in all) item.id: item,
  };

  /// Tutti gli oggetti di una categoria (inclusi VIP e Fondatore, per l'Armadietto)
  static List<FantaStoreItem> byCategory(FantaStoreCategory cat) =>
      all.where((e) => e.categoria == cat).toList();

  /// Solo gli oggetti acquistabili con FantaSpicci nel Negozio (tutti con prezzo reale > 0 FS)
  static List<FantaStoreItem> storeByCategory(FantaStoreCategory cat) =>
      all.where((e) => e.categoria == cat && !e.founderOnly && !e.vipOnly).toList();
}
