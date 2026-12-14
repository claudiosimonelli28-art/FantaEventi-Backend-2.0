class FotoAlbumEvento {
  final String id;
  final String eventoId;
  final String autore;
  final String dataCaricamento;
  final int timestampMs;
  final String commentoIronico;
  final String fotoBase64;
  final int ordine;

  const FotoAlbumEvento({
    required this.id,
    required this.eventoId,
    required this.autore,
    required this.dataCaricamento,
    required this.timestampMs,
    required this.commentoIronico,
    required this.fotoBase64,
    required this.ordine,
  });

  factory FotoAlbumEvento.fromJson(Map<String, dynamic> json) {
    return FotoAlbumEvento(
      id: (json['id'] ?? json['_id'] ?? '').toString().trim(),
      eventoId: (json['eventoId'] ?? '').toString().trim(),
      autore: (json['autore'] ?? 'Partecipante').toString().trim(),
      dataCaricamento: (json['dataCaricamento'] ?? '').toString().trim(),
      timestampMs: (json['timestampMs'] as num?)?.toInt() ?? 0,
      commentoIronico: (json['commentoIronico'] ?? '').toString().trim(),
      fotoBase64: (json['fotoBase64'] ?? '').toString().trim(),
      ordine: (json['ordine'] as num?)?.toInt() ?? 1,
    );
  }

  FotoAlbumEvento copyWith({
    String? fotoBase64,
    String? commentoIronico,
  }) {
    return FotoAlbumEvento(
      id: id,
      eventoId: eventoId,
      autore: autore,
      dataCaricamento: dataCaricamento,
      timestampMs: timestampMs,
      commentoIronico: commentoIronico ?? this.commentoIronico,
      fotoBase64: fotoBase64 ?? this.fotoBase64,
      ordine: ordine,
    );
  }

  String get orarioFormattato {
    final dt = DateTime.tryParse(dataCaricamento)?.toLocal() ??
        (timestampMs > 0 ? DateTime.fromMillisecondsSinceEpoch(timestampMs).toLocal() : null);
    if (dt == null) return '';
    final gg = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$gg/$mm • $hh:$min';
  }
}

class StatoAlbumEvento {
  final bool eligible;
  final bool isConcluso;
  final int totaleFoto;
  final int mieFotoCount;
  final int autoriDistinti;
  final List<FotoAlbumEvento> foto;

  const StatoAlbumEvento({
    required this.eligible,
    required this.isConcluso,
    required this.totaleFoto,
    required this.mieFotoCount,
    required this.autoriDistinti,
    required this.foto,
  });

  factory StatoAlbumEvento.fromJson(Map<String, dynamic> json) {
    final rawList = json['foto'] as List<dynamic>? ?? const [];
    return StatoAlbumEvento(
      eligible: json['eligible'] != false,
      isConcluso: json['isConcluso'] == true,
      totaleFoto: (json['totaleFoto'] as num?)?.toInt() ?? rawList.length,
      mieFotoCount: (json['mieFotoCount'] as num?)?.toInt() ?? 0,
      autoriDistinti: (json['autoriDistinti'] as num?)?.toInt() ?? 0,
      foto: rawList
          .whereType<Map>()
          .map((m) => FotoAlbumEvento.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
    );
  }
}
