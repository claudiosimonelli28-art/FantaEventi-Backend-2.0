import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/evento.dart';
import '../models/foto_album_evento.dart';
import '../services/api_service.dart';
import '../services/tutorial_controller.dart';
import 'app_toast.dart';
import 'avatar_helper.dart';
import 'acid_night_icons.dart';
import 'fanta_store_widgets.dart';

class EventAlbumSection extends StatefulWidget {
  final Evento evento;
  final bool isPartecipanteConfermato;
  final bool isCreatore;

  /// Durata minima evento (in minuti) per attivare l'Album (20 min per test, allineato al backend)
  static const int minDurataMinutiAlbum = 20;

  const EventAlbumSection({
    super.key,
    required this.evento,
    required this.isPartecipanteConfermato,
    required this.isCreatore,
  });

  static bool isEventoIdoneoPerAlbum(Evento ev) {
    if (ev.isAnnullato) return false;
    if (TutorialController.instance.isTutorialEvent(ev)) return false;
    final durataMinuti = ev.dataFine.difference(ev.data).inMinutes;
    return durataMinuti >= minDurataMinutiAlbum;
  }

  @override
  State<EventAlbumSection> createState() => _EventAlbumSectionState();
}

class _EventAlbumSectionState extends State<EventAlbumSection> {
  final ApiService _apiService = ApiService();
  final ImagePicker _picker = ImagePicker();
  late final PageController _pageController;

  StatoAlbumEvento? _statoAlbum;
  final List<FotoAlbumEvento> _fotoList = <FotoAlbumEvento>[];
  final Map<String, Uint8List> _decodedCache = <String, Uint8List>{};
  final Set<String> _loadingPhotoIds = <String>{};
  final Set<String> _failedPhotoIds = <String>{};
  final ValueNotifier<int> _galleryUpdateTick = ValueNotifier<int>(0);

  bool _isInitialLoading = true;
  bool _hasLoadError = false;
  bool _isUploading = false;
  bool _isSavingWholeAlbum = false;
  bool _isSavingRawOnly = false;
  int _exportProgressDone = 0;
  int _currentSlideIndex = 0;
  Timer? _pollTimer;

  bool get _canAccess =>
      (widget.isPartecipanteConfermato || widget.isCreatore) &&
      EventAlbumSection.isEventoIdoneoPerAlbum(widget.evento);

  bool get _isAdminCloud {
    final nick = (_apiService.currentUser?.nickname ?? '')
        .replaceAll(' ', '')
        .trim()
        .toLowerCase();
    return nick == 'cloud' || nick == 'claudio' || nick == 'claude';
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    if (_canAccess) {
      _caricaStatoAlbum();
      _avviaPollingSeNecessario();
    } else {
      _isInitialLoading = false;
    }
  }

  @override
  void didUpdateWidget(covariant EventAlbumSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldConcluso = oldWidget.evento.isConcluso;
    final newConcluso = widget.evento.isConcluso;
    final oldAccess = (oldWidget.isPartecipanteConfermato || oldWidget.isCreatore) &&
        EventAlbumSection.isEventoIdoneoPerAlbum(oldWidget.evento);

    if (_canAccess && (!oldAccess || oldConcluso != newConcluso || oldWidget.evento.id != widget.evento.id)) {
      _caricaStatoAlbum();
      _avviaPollingSeNecessario();
    }
  }

  void _avviaPollingSeNecessario() {
    _pollTimer?.cancel();
    if (!_canAccess) return;
    if (!widget.evento.isConcluso) {
      _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
        if (mounted && _canAccess) {
          _caricaStatoAlbum(silent: true);
        }
      });
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _pageController.dispose();
    _galleryUpdateTick.dispose();
    super.dispose();
  }

  Uint8List? _decodeBase64Safe(String fotoId, String rawB64) {
    if (rawB64.isEmpty) return null;
    final cached = _decodedCache[fotoId];
    if (cached != null) return cached;
    try {
      String clean = rawB64;
      final commaIdx = clean.indexOf(',');
      if (commaIdx > 0) {
        clean = clean.substring(commaIdx + 1).trim();
      }
      final bytes = base64Decode(clean);
      if (bytes.isNotEmpty) {
        _decodedCache[fotoId] = bytes;
        return bytes;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _caricaStatoAlbum({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _isInitialLoading = true;
        _hasLoadError = false;
      });
    }
    StatoAlbumEvento? res = await _apiService.getAlbumEvento(widget.evento.id);
    if (res == null && mounted && !silent) {
      // Retry automatico dopo 1.5s su reti 4G/5G instabili
      await Future.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
      res = await _apiService.getAlbumEvento(widget.evento.id);
    }
    if (!mounted) return;

    if (res != null) {
      final loadedState = res;
      setState(() {
        _statoAlbum = loadedState;
        _isInitialLoading = false;
        _hasLoadError = false;
        if (loadedState.isConcluso) {
          _pollTimer?.cancel();
          _fotoList
            ..clear()
            ..addAll(loadedState.foto);
          for (final f in _fotoList) {
            if (f.fotoBase64.isNotEmpty) {
              _decodeBase64Safe(f.id, f.fotoBase64);
            }
          }
          if (_currentSlideIndex >= _fotoList.length) {
            _currentSlideIndex = _fotoList.isEmpty ? 0 : _fotoList.length - 1;
          }
        }
      });
      if (loadedState.isConcluso && _fotoList.isNotEmpty) {
        unawaited(_preloadVicini(_currentSlideIndex));
      }
    } else if (!silent) {
      setState(() {
        _isInitialLoading = false;
        if (_statoAlbum == null || _fotoList.isEmpty) {
          _hasLoadError = true;
        }
      });
    }
  }

  Future<void> _preloadVicini(int centerIndex) async {
    if (centerIndex >= 0 && centerIndex < _fotoList.length) {
      final currentItem = _fotoList[centerIndex];
      if (!_decodedCache.containsKey(currentItem.id) &&
          !_loadingPhotoIds.contains(currentItem.id)) {
        await _scaricaSingolaFoto(centerIndex, currentItem.id);
      }
    }
    if (!mounted) return;
    for (final offset in const [1, -1, 2]) {
      final idx = centerIndex + offset;
      if (idx >= 0 && idx < _fotoList.length) {
        final item = _fotoList[idx];
        if (!_decodedCache.containsKey(item.id) && !_loadingPhotoIds.contains(item.id)) {
          unawaited(_scaricaSingolaFoto(idx, item.id));
        }
      }
    }
  }

  Future<void> _scaricaSingolaFoto(int indexHint, String fotoId) async {
    if (_loadingPhotoIds.contains(fotoId)) return;
    _loadingPhotoIds.add(fotoId);
    if (_failedPhotoIds.remove(fotoId) && mounted) {
      setState(() {});
      _galleryUpdateTick.value++;
    }
    try {
      final res = await _apiService.getSingolaFotoAlbum(fotoId);
      if (!mounted) return;
      if (res == null) {
        setState(() => _failedPhotoIds.add(fotoId));
        _galleryUpdateTick.value++;
        return;
      }
      _decodeBase64Safe(fotoId, res.fotoBase64);
      final realIdx = _fotoList.indexWhere((f) => f.id == fotoId);
      if (realIdx != -1) {
        setState(() {
          _failedPhotoIds.remove(fotoId);
          _fotoList[realIdx] = _fotoList[realIdx].copyWith(
            fotoBase64: res.fotoBase64,
            commentoIronico: res.commentoIronico.isNotEmpty
                ? res.commentoIronico
                : _fotoList[realIdx].commentoIronico,
          );
        });
        _galleryUpdateTick.value++;
      }
    } finally {
      _loadingPhotoIds.remove(fotoId);
    }
  }

  Future<void> _scegliESigillaFoto(ImageSource source) async {
    if (_isUploading) return;
    if (widget.evento.isConcluso) {
      AppToast.showWarning(
        context,
        'Rullino Chiuso 🎞️',
        'L\'evento è concluso! Non è più possibile caricare nuove foto.',
      );
      return;
    }

    Uint8List? pickedBytes;
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 72,
      );
      if (file == null) return;
      pickedBytes = await file.readAsBytes();
    } catch (_) {
      if (mounted) {
        AppToast.showError(
          context,
          'Accesso Fotocamera/Galleria',
          'Impossibile acquisire la foto. Verifica i permessi nelle impostazioni del telefono.',
        );
      }
      return;
    }

    if (!mounted || pickedBytes.isEmpty) return;

    // Modale di conferma prima di sigillare la foto nel Rullino Segreto
    final bool? confermata = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1433),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Color(0xFFCEFF32), width: 1.5),
        ),
        title: Row(
          children: [
            const CenteredEmoji('📸', fontSize: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Sigilla nel Rullino Segreto',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: Image.memory(
                    pickedBytes!,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFF100B20),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFFB547).withValues(alpha: 0.45)),
                ),
                child: Text(
                  '🔒 Ultima occhiata! Appena premi conferma, questa foto verrà chiusa a chiave nel rullino dell\'evento e NESSUNO (nemmeno tu!) potrà più rivederla fino alla conclusione dell\'evento.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    color: const Color(0xFFE5FF8A),
                    fontSize: 11.8,
                    height: 1.38,
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: Text(
              'ANNULLA',
              style: GoogleFonts.poppins(
                color: const Color(0xFFAAA1C7),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(dCtx, true),
            icon: const Icon(Icons.lock_rounded, size: 16),
            label: Text(
              'CONFERMA E SIGILLA',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 12),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFCEFF32),
              foregroundColor: const Color(0xFF100B20),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );

    if (confermata != true || !mounted) return;

    setState(() => _isUploading = true);
    try {
      final b64Payload = 'data:image/jpeg;base64,${base64Encode(pickedBytes)}';
      final counts = await _apiService.caricaFotoAlbumEvento(
        eventoId: widget.evento.id,
        fotoBase64: b64Payload,
      );
      if (!mounted) return;
      setState(() {
        _statoAlbum = StatoAlbumEvento(
          eligible: true,
          isConcluso: false,
          totaleFoto: counts.totaleFoto,
          mieFotoCount: counts.mieFotoCount,
          autoriDistinti: counts.autoriDistinti,
          foto: const [],
        );
      });
      AppToast.showSuccess(
        context,
        'Foto Sigillata nel Rullino! 🔒',
        'Potrete sfogliarla tutti insieme (con i commenti pungenti dell\'AI!) appena l\'evento sarà concluso.',
        const Duration(seconds: 4),
      );
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'Caricamento non riuscito',
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<ui.Image> _decodeUiImage(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  /// Genera la card PNG ad alta risoluzione identica alla slide dell'Album:
  /// Header autore + data/ora + contatore, foto nitida completa e banner Roast AI sotto.
  Future<Uint8List> _renderFotoCardConRoastPng({
    required FotoAlbumEvento foto,
    required Uint8List photoBytes,
    required int slideNumber,
    required int totalSlides,
  }) async {
    final ui.Image srcImg = await _decodeUiImage(photoBytes);
    ui.Image? avatarImg;
    ui.Image? feLogoImg;

    try {
      // Prova a decodificare l'avatar reale in base64 o personaggio predefinito dell'autore
      final autoreUtente = _apiService.getUtenteInMemoria(foto.autore);
      final String avRaw = (autoreUtente?.avatarUrl.isNotEmpty == true)
          ? autoreUtente!.avatarUrl
          : _apiService.getAvatarPerUtente(foto.autore);
      if (avRaw.startsWith('data:image/')) {
        try {
          final comma = avRaw.indexOf(',');
          if (comma > 0) {
            final avBytes = base64Decode(avRaw.substring(comma + 1).trim());
            if (avBytes.isNotEmpty) {
              avatarImg = await _decodeUiImage(avBytes);
            }
          }
        } catch (_) {}
      } else {
        final String? presetPath = resolvePresetAvatarAssetPath(avRaw);
        try {
          final ByteData avData = await rootBundle.load(presetPath ?? 'assets/icon/app_icon.png');
          avatarImg = await _decodeUiImage(avData.buffer.asUint8List());
        } catch (_) {}
      }

      const double cardWidth = 900.0;
      const double outerPad = 24.0;
      const double innerWidth = cardWidth - (outerPad * 2); // 852 px
      const double topTitleHeight = 62.0;
      const double authorBarHeight = 96.0;

      final double naturalRatio =
          srcImg.height / (srcImg.width <= 0 ? 1.0 : srcImg.width.toDouble());
      final double photoBoxHeight = (innerWidth * naturalRatio).clamp(480.0, 1140.0);

      final String cleanRoast = foto.commentoIronico.trim().isNotEmpty
          ? foto.commentoIronico.trim()
          : 'Uno scatto talmente assurdo che persino l\'AI è rimasta senza parole.';

      final TextPainter roastPainter = TextPainter(
        text: TextSpan(
          text: '"$cleanRoast"',
          style: GoogleFonts.poppins(
            color: const Color(0xFFE5FF8A),
            fontSize: 24.0,
            fontWeight: FontWeight.w600,
            fontStyle: FontStyle.italic,
            height: 1.36,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: innerWidth - 104.0);

      final double roastBoxHeight = (roastPainter.height + 48.0).clamp(98.0, 420.0);
      final double innerCardHeight = authorBarHeight + photoBoxHeight + roastBoxHeight;
      final double totalHeight = outerPad + topTitleHeight + innerCardHeight + outerPad;

      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final ui.Canvas canvas = ui.Canvas(
        recorder,
        Rect.fromLTWH(0, 0, cardWidth, totalHeight),
      );

      // 1. SFONDO ESTERNO CARD (Navy-Dark + Bordo Oro FantaEventi)
      final Rect fullRect = Rect.fromLTWH(0, 0, cardWidth, totalHeight);
      final RRect outerRRect = RRect.fromRectAndRadius(fullRect, const Radius.circular(38));

      final Paint bgPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(cardWidth, totalHeight),
          const [Color(0xFF1B1433), Color(0xFF100B20)],
        );
      canvas.drawRRect(outerRRect, bgPaint);

      final Paint outerBorderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..color = const Color(0xFFCEFF32).withValues(alpha: 0.72);
      canvas.drawRRect(outerRRect.deflate(1.5), outerBorderPaint);

      // 2. INTESTAZIONE EVENTO + BADGE X / N
      final TextPainter badgeCountPainter = TextPainter(
        text: TextSpan(
          text: '$slideNumber / $totalSlides',
          style: GoogleFonts.poppins(
            color: const Color(0xFFCEFF32),
            fontSize: 20.0,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final double pillW = badgeCountPainter.width + 34.0;
      const double pillH = 38.0;
      final Rect pillRect = Rect.fromLTWH(
        cardWidth - outerPad - pillW,
        outerPad + 4.0,
        pillW,
        pillH,
      );
      final RRect pillRRect = RRect.fromRectAndRadius(pillRect, const Radius.circular(20));
      canvas.drawRRect(pillRRect, Paint()..color = const Color(0xFF100B20));
      canvas.drawRRect(
        pillRRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFCEFF32).withValues(alpha: 0.65),
      );
      badgeCountPainter.paint(
        canvas,
        Offset(
          pillRect.left + (pillW - badgeCountPainter.width) / 2,
          pillRect.top + (pillH - badgeCountPainter.height) / 2,
        ),
      );

      try {
        final ByteData logoData = await rootBundle.load('assets/logo/fe_monogramma.png');
        final ui.Codec logoCodec = await ui.instantiateImageCodec(
          logoData.buffer.asUint8List(),
          targetWidth: 88,
        );
        final ui.FrameInfo logoFrame = await logoCodec.getNextFrame();
        feLogoImg = logoFrame.image;
      } catch (_) {}

      double headerTextLeft = outerPad + 4.0;
      if (feLogoImg != null) {
        final Rect logoDst = Rect.fromLTWH(outerPad + 2.0, outerPad + 2.0, 42.0, 42.0);
        paintImage(
          canvas: canvas,
          rect: logoDst,
          image: feLogoImg,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        );
        headerTextLeft = outerPad + 52.0;
      }

      final TextPainter evHeaderPainter = TextPainter(
        text: TextSpan(
          text: '${widget.evento.titolo.toUpperCase()}  •  FANTA EVENTI',
          style: GoogleFonts.poppins(
            color: const Color(0xFFCEFF32),
            fontSize: 19.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: innerWidth - pillW - (headerTextLeft - outerPad) - 14.0);
      evHeaderPainter.paint(
        canvas,
        Offset(headerTextLeft, outerPad + 4.0 + (pillH - evHeaderPainter.height) / 2),
      );

      // 3. CARD INTERNA SLIDE (con clip arrotondato)
      final double slideTop = outerPad + topTitleHeight;
      final Rect innerRect = Rect.fromLTWH(outerPad, slideTop, innerWidth, innerCardHeight);
      final RRect innerRRect = RRect.fromRectAndRadius(innerRect, const Radius.circular(28));

      canvas.save();
      canvas.clipRRect(innerRRect);

      // 3A. Barra Superiore Autore + Data/Ora
      final Rect authorRect = Rect.fromLTWH(outerPad, slideTop, innerWidth, authorBarHeight);
      canvas.drawRect(authorRect, Paint()..color = const Color(0xFF100B20));

      final Offset avCenter = Offset(outerPad + 48.0, slideTop + (authorBarHeight / 2));
      const double avRadius = 27.0;
      final Rect avRect = Rect.fromCircle(center: avCenter, radius: avRadius);

      if (avatarImg != null) {
        canvas.save();
        canvas.clipPath(Path()..addOval(avRect));
        paintImage(
          canvas: canvas,
          rect: avRect,
          image: avatarImg,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        );
        canvas.restore();
      } else {
        canvas.drawCircle(avCenter, avRadius, Paint()..color = const Color(0xFF1B1433));
        final String initial =
            foto.autore.trim().isNotEmpty ? foto.autore.trim()[0].toUpperCase() : '?';
        final TextPainter initPainter = TextPainter(
          text: TextSpan(
            text: initial,
            style: GoogleFonts.poppins(
              color: const Color(0xFFCEFF32),
              fontSize: 24.0,
              fontWeight: FontWeight.w800,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        initPainter.paint(
          canvas,
          Offset(avCenter.dx - initPainter.width / 2, avCenter.dy - initPainter.height / 2),
        );
      }
      canvas.drawCircle(
        avCenter,
        avRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = const Color(0xFFCEFF32),
      );

      final TextPainter nickPainter = TextPainter(
        text: TextSpan(
          text: '@${foto.autore}',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 24.0,
            fontWeight: FontWeight.w700,
          ),
        ),
        maxLines: 1,
        ellipsis: '…',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: innerWidth - 120.0);

      final String timeText = foto.orarioFormattato.isNotEmpty
          ? '🕒 Scattata il ${foto.orarioFormattato}'
          : '🕒 Rullino Segreto FantaEventi';
      final TextPainter timePainter = TextPainter(
        text: TextSpan(
          text: timeText,
          style: GoogleFonts.inter(
            color: const Color(0xFFAAA1C7),
            fontSize: 18.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: innerWidth - 120.0);

      final double textBlockH = nickPainter.height + 4.0 + timePainter.height;
      final double textStartY = slideTop + (authorBarHeight - textBlockH) / 2;
      nickPainter.paint(canvas, Offset(outerPad + 92.0, textStartY));
      timePainter.paint(canvas, Offset(outerPad + 92.0, textStartY + nickPainter.height + 4.0));

      // 3B. Area Foto Centrale (100% visibile e nitida senza tagli)
      final double photoTop = slideTop + authorBarHeight;
      final Rect photoRect = Rect.fromLTWH(outerPad, photoTop, innerWidth, photoBoxHeight);
      canvas.drawRect(photoRect, Paint()..color = const Color(0xFF080512));
      paintImage(
        canvas: canvas,
        rect: photoRect,
        image: srcImg,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      );

      // 3C. Box Inferiore Roast Pungente AI (Viola scuro -> Navy + linea oro superiore)
      final double roastTop = photoTop + photoBoxHeight;
      final Rect roastRect = Rect.fromLTWH(outerPad, roastTop, innerWidth, roastBoxHeight);
      final Paint roastBgPaint = Paint()
        ..shader = ui.Gradient.linear(
          Offset(outerPad, roastTop),
          Offset(outerPad + innerWidth, roastTop + roastBoxHeight),
          const [Color(0xFF211044), Color(0xFF100B20)],
        );
      canvas.drawRect(roastRect, roastBgPaint);

      canvas.drawLine(
        Offset(outerPad, roastTop + 1.0),
        Offset(outerPad + innerWidth, roastTop + 1.0),
        Paint()
          ..color = const Color(0xFFCEFF32).withValues(alpha: 0.55)
          ..strokeWidth = 2.2,
      );

      final TextPainter firePainter = TextPainter(
        text: const TextSpan(
          text: '🔥',
          style: TextStyle(fontSize: 32.0),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final double roastContentTop = roastTop + (roastBoxHeight - roastPainter.height) / 2;
      firePainter.paint(canvas, Offset(outerPad + 24.0, roastContentTop + 2.0));
      roastPainter.paint(canvas, Offset(outerPad + 72.0, roastContentTop));

      canvas.restore();

      // Bordo sottile attorno alla card interna
      canvas.drawRRect(
        innerRRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFF493B73),
      );

      final ui.Picture picture = recorder.endRecording();
      final ui.Image renderedImg = await picture.toImage(
        cardWidth.round(),
        totalHeight.round(),
      );
      picture.dispose();

      final ByteData? byteData =
          await renderedImg.toByteData(format: ui.ImageByteFormat.png);
      renderedImg.dispose();

      if (byteData == null) {
        return photoBytes;
      }
      return byteData.buffer.asUint8List();
    } finally {
      srcImg.dispose();
      avatarImg?.dispose();
      feLogoImg?.dispose();
    }
  }

  Future<void> _condividiOSalvaFoto(
    FotoAlbumEvento foto,
    Uint8List bytes, {
    int? slideNumber,
  }) async {
    try {
      final int idx = slideNumber ??
          (_fotoList.indexWhere((f) => f.id == foto.id) >= 0
              ? _fotoList.indexWhere((f) => f.id == foto.id) + 1
              : foto.ordine);
      final int tot = _fotoList.isNotEmpty ? _fotoList.length : 1;

      final Uint8List cardPng = await _renderFotoCardConRoastPng(
        foto: foto,
        photoBytes: bytes,
        slideNumber: idx,
        totalSlides: tot,
      );

      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/FantaEventi_card_${foto.id}.png');
      await file.writeAsBytes(cardPng);

      Rect? origin;
      if (mounted) {
        final box = context.findRenderObject() as RenderBox?;
        if (box != null) {
          origin = box.localToGlobal(Offset.zero) & box.size;
        }
      }

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text:
              '📸 Album "${widget.evento.titolo}" (scatto di @${foto.autore})\n🔥 "${foto.commentoIronico}"',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (mounted) {
        AppToast.showError(context, 'Errore', 'Impossibile generare o condividere la card foto.');
      }
    }
  }

  /// Esporta e condivide l'intero Album dell'evento:
  /// - se [conGraficaRoast] == true (default): genera ogni foto come Card completa con la frase ironica dell'AI stampata sotto!
  /// - se [conGraficaRoast] == false: esporta le sole foto originali senza scritte.
  Future<void> _esportaInteroAlbum({bool conGraficaRoast = true}) async {
    if (_isSavingWholeAlbum || _isSavingRawOnly || _fotoList.isEmpty) return;

    Rect? origin;
    if (mounted) {
      final box = context.findRenderObject() as RenderBox?;
      if (box != null) {
        origin = box.localToGlobal(Offset.zero) & box.size;
      }
    }

    setState(() {
      if (conGraficaRoast) {
        _isSavingWholeAlbum = true;
      } else {
        _isSavingRawOnly = true;
      }
      _exportProgressDone = 0;
    });

    try {
      final tempDir = await getTemporaryDirectory();
      final cleanTitle = widget.evento.titolo
          .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')
          .replaceAll(RegExp(r'_+'), '_');
      final List<XFile> filesToSave = <XFile>[];
      final int totalCount = _fotoList.length;

      for (int i = 0; i < totalCount; i++) {
        FotoAlbumEvento item = _fotoList[i];
        Uint8List? bytes = _decodeBase64Safe(item.id, item.fotoBase64);
        if (bytes == null) {
          final fetched = await _apiService.getSingolaFotoAlbum(item.id);
          if (fetched != null) {
            bytes = _decodeBase64Safe(item.id, fetched.fotoBase64);
            item = item.copyWith(
              fotoBase64: fetched.fotoBase64,
              commentoIronico: fetched.commentoIronico.isNotEmpty
                  ? fetched.commentoIronico
                  : item.commentoIronico,
            );
            if (mounted && i < _fotoList.length) {
              _fotoList[i] = item;
            }
          }
        }

        if (bytes != null && bytes.isNotEmpty) {
          final numStr = (i + 1).toString().padLeft(2, '0');
          if (conGraficaRoast) {
            final Uint8List cardPng = await _renderFotoCardConRoastPng(
              foto: item,
              photoBytes: bytes,
              slideNumber: i + 1,
              totalSlides: totalCount,
            );
            final f = File('${tempDir.path}/FantaEventi_${cleanTitle}_roast_$numStr.png');
            await f.writeAsBytes(cardPng);
            filesToSave.add(XFile(f.path, mimeType: 'image/png'));
          } else {
            final f = File('${tempDir.path}/FantaEventi_${cleanTitle}_foto_$numStr.jpg');
            await f.writeAsBytes(bytes);
            filesToSave.add(XFile(f.path, mimeType: 'image/jpeg'));
          }
        }

        if (mounted) {
          setState(() => _exportProgressDone = i + 1);
        }
      }

      if (!mounted) return;
      if (filesToSave.isEmpty) {
        AppToast.showError(
          context,
          'Esportazione non riuscita',
          'Verifica la connessione internet e riprova.',
        );
        return;
      }

      await SharePlus.instance.share(
        ShareParams(
          files: filesToSave,
          text: conGraficaRoast
              ? '🔥 Album completo con Roast AI di "${widget.evento.titolo}" (${filesToSave.length} foto) su FantaEventi!'
              : '🎞️ Album foto originali di "${widget.evento.titolo}" (${filesToSave.length} foto) su FantaEventi!',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (mounted) {
        AppToast.showError(
          context,
          'Errore Esportazione Album',
          'Impossibile generare il set completo di foto. Riprova.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSavingWholeAlbum = false;
          _isSavingRawOnly = false;
        });
      }
    }
  }

  void _apriFotoSchermoIntero(int initialIndex) {
    if (_fotoList.isEmpty) return;
    final int safeInitial = initialIndex.clamp(0, _fotoList.length - 1);

    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.94),
      useSafeArea: false,
      builder: (dCtx) => _FullscreenAlbumGalleryDialog(
        initialIndex: safeInitial,
        galleryUpdateTick: _galleryUpdateTick,
        getFotoList: () => _fotoList,
        getBytesForFoto: (foto) => _decodeBase64Safe(foto.id, foto.fotoBase64),
        isFailedFoto: (fotoId) => _failedPhotoIds.contains(fotoId),
        onRetryFoto: (idx, fotoId) => _scaricaSingolaFoto(idx, fotoId),
        onPageVisited: (idx) {
          if (mounted) {
            setState(() => _currentSlideIndex = idx);
            if (_pageController.hasClients) {
              _pageController.jumpToPage(idx);
            }
            unawaited(_preloadVicini(idx));
          }
        },
        onShareFoto: (foto, bytes, slideNumber) =>
            _condividiOSalvaFoto(foto, bytes, slideNumber: slideNumber),
      ),
    );
  }

  Future<void> _mostraMenuModerazioneFoto(FotoAlbumEvento foto) async {
    final bool puoRimuovereDiretto = widget.isCreatore || _isAdminCloud;
    final String? scelta = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF1B1433),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF5D4E89),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(Icons.flag_rounded, color: Color(0xFFFFB547)),
                title: Text(
                  'Segnala contenuto inappropriato',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  'Invia una segnalazione per foto offensiva di @${foto.autore}',
                  style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 11.5),
                ),
                onTap: () => Navigator.pop(sCtx, 'segnala'),
              ),
              if (puoRimuovereDiretto)
                ListTile(
                  leading: const Icon(Icons.delete_forever_rounded, color: Color(0xFFFF5C6C)),
                  title: Text(
                    'Rimuovi foto dall\'album (Moderazione)',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFFFF8A96),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'Visibile solo all\'Organizzatore dell\'evento o Admin',
                    style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 11.5),
                  ),
                  onTap: () => Navigator.pop(sCtx, 'rimuovi'),
                ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || scelta == null) return;

    if (scelta == 'segnala') {
      final ok = await _apiService.inviaSegnalazione(
        segnalato: foto.autore,
        motivo: 'Foto inappropriata nell\'Album Evento',
        dettagli: 'Evento "${widget.evento.titolo}" (${widget.evento.id}) - Foto #${foto.ordine} (${foto.id})',
      );
      if (!mounted) return;
      if (ok) {
        AppToast.showSuccess(
          context,
          'Segnalazione Inviata 🛡️',
          'Grazie! La foto è stata segnalata al Centro Moderazione.',
        );
      } else {
        AppToast.showError(context, 'Errore', 'Verifica la connessione internet e riprova.');
      }
    } else if (scelta == 'rimuovi') {
      try {
        await _apiService.eliminaFotoAlbumModerazione(foto.id);
        if (!mounted) return;
        setState(() {
          _fotoList.removeWhere((f) => f.id == foto.id);
          _decodedCache.remove(foto.id);
          if (_currentSlideIndex >= _fotoList.length) {
            _currentSlideIndex = _fotoList.isEmpty ? 0 : _fotoList.length - 1;
          }
        });
        AppToast.showInfo(context, 'Foto Rimossa', 'La foto è stata eliminata dall\'album.');
      } catch (e) {
        if (mounted) {
          AppToast.showError(
            context,
            'Rimozione non riuscita',
            e.toString().replaceAll('Exception: ', ''),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_canAccess) {
      return const SizedBox.shrink();
    }

    final bool isEventoConcluso = widget.evento.isConcluso || (_statoAlbum?.isConcluso == true);

    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0),
      child: isEventoConcluso ? _buildUnlockedCarouselCard() : _buildLockedTimeCapsuleCard(),
    );
  }

  /// VISTA 1: EVENTO IN PROGRAMMA O IN CORSO -> RULLINO SEGRETO / CAPSULA DEL TEMPO
  Widget _buildLockedTimeCapsuleCard() {
    final int totFoto = _statoAlbum?.totaleFoto ?? 0;
    final int mieFoto = _statoAlbum?.mieFotoCount ?? 0;
    final int fotografi = _statoAlbum?.autoriDistinti ?? 0;

    final dtEnd = widget.evento.dataFine;
    final fineStr =
        '${dtEnd.day.toString().padLeft(2, '0')}/${dtEnd.month.toString().padLeft(2, '0')} alle ${dtEnd.hour.toString().padLeft(2, '0')}:${dtEnd.minute.toString().padLeft(2, '0')}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF6E10F7).withValues(alpha: 0.20),
            const Color(0xFF1B1433),
            const Color(0xFFFFB547).withValues(alpha: 0.12),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.6), width: 1.3),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6E10F7).withValues(alpha: 0.15),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF100B20),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFCEFF32), width: 1.3),
                ),
                child: const Acid3dIcon(AcidNightAssets.fotocameraAlbum, size: 29),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RULLINO SEGRETO DELL\'EVENTO',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFCEFF32),
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      'Scatta ora, sfoglia tutto solo a fine serata!',
                      style: GoogleFonts.inter(
                        fontSize: 11.5,
                        color: const Color(0xFFD8D2EE),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF100B20),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFB99AFF).withValues(alpha: 0.7)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.lock_rounded, color: Color(0xFFB99AFF), size: 13),
                    const SizedBox(width: 4),
                    Text(
                      '$totFoto foto',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF100B20).withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF493B73)),
            ),
            child: Column(
              children: [
                Text(
                  totFoto == 0
                      ? '🎞️ Il rullino è ancora vergine! Rompi il ghiaccio con il primo scatto imbarazzante.'
                      : '🔒 $totFoto foto sigillate nella capsula ($mieFoto tue • $fotografi ${fotografi == 1 ? "fotografo" : "fotografi"})',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Nessuno può rivedere le foto finché l\'evento non sarà concluso ($fineStr). Allo sblocco l\'AI massacrerà ogni scatto con i suoi commenti pungenti!',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: const Color(0xFFAAA1C7),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_isUploading)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                color: const Color(0xFF100B20),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFFCEFF32)),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Sigillando la foto nel rullino segreto...',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFCEFF32),
                    ),
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _scegliESigillaFoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_rounded, size: 18),
                    label: Text(
                      'SCATTA FOTO',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFCEFF32),
                      foregroundColor: const Color(0xFF100B20),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _scegliESigillaFoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_rounded, size: 18, color: Color(0xFFB99AFF)),
                    label: Text(
                      'DA GALLERIA',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        color: Colors.white,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: const Color(0xFF100B20).withValues(alpha: 0.75),
                      side: const BorderSide(color: Color(0xFFB99AFF), width: 1.3),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// VISTA 2: EVENTO CONCLUSO -> CAROSELLO ORIZZONTALE CRONOLOGICO CON ROAST AI PUNGENTE
  Widget _buildUnlockedCarouselCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B1433), Color(0xFF100B20)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.65), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Album Sbloccato
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                padding: const EdgeInsets.all(6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF100B20),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFCEFF32)),
                ),
                child: const Acid3dIcon(AcidNightAssets.fotocameraAlbum, size: 28),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ALBUM DELL\'EVENTO SBLOCCATO',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFCEFF32),
                        letterSpacing: 0.4,
                      ),
                    ),
                    Text(
                      _fotoList.isEmpty
                          ? 'Rullino chiuso a fine serata'
                          : 'Scorri in orizzontale dal 1° all\'ultimo scatto 🔥',
                      style: GoogleFonts.inter(fontSize: 11.2, color: const Color(0xFFAAA1C7)),
                    ),
                  ],
                ),
              ),
              if (_fotoList.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF100B20),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.6)),
                  ),
                  child: Text(
                    '${_currentSlideIndex + 1} / ${_fotoList.length}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFFCEFF32),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),

          if (_isInitialLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFFCEFF32)),
              ),
            )
          else if (_hasLoadError && _fotoList.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF100B20),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFFB547).withValues(alpha: 0.5)),
              ),
              child: Column(
                children: [
                  const CenteredEmoji('📡', fontSize: 32),
                  const SizedBox(height: 8),
                  Text(
                    'Impossibile scaricare l\'album in questo istante',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Le foto del rullino sono al sicuro sul server! Verifica la connessione e tocca Riprova.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () => _caricaStatoAlbum(),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(
                      'RIPROVA A CARICARE L\'ALBUM',
                      style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFCEFF32),
                      foregroundColor: const Color(0xFF100B20),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            )
          else if (_fotoList.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF100B20),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF493B73)),
              ),
              child: Column(
                children: [
                  const CenteredEmoji('📷', fontSize: 34),
                  const SizedBox(height: 8),
                  Text(
                    'Nessuna foto nel rullino',
                    style: GoogleFonts.poppins(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Durante questo evento non sono state scattate foto nel Rullino Segreto.',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12),
                  ),
                ],
              ),
            )
          else ...[
            // CAROSELLO ORIZZONTALE (Da sinistra a destra in ordine cronologico: 1 -> 2 -> 3...)
            SizedBox(
              height: 430,
              child: PageView.builder(
                controller: _pageController,
                itemCount: _fotoList.length,
                onPageChanged: (idx) {
                  setState(() => _currentSlideIndex = idx);
                  unawaited(_preloadVicini(idx));
                },
                itemBuilder: (context, index) {
                  final foto = _fotoList[index];
                  return _buildCarouselSlide(foto, index);
                },
              ),
            ),

            if (_fotoList.length > 1) ...[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _currentSlideIndex > 0
                        ? () => _pageController.previousPage(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                            )
                        : null,
                    icon: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 18,
                      color: _currentSlideIndex > 0
                          ? const Color(0xFFCEFF32)
                          : const Color(0xFF5D4E89),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(
                            _fotoList.length > 18 ? 18 : _fotoList.length,
                            (dotIdx) {
                              final int mappedIdx = _fotoList.length > 18
                                  ? ((_currentSlideIndex / _fotoList.length) * 18).floor().clamp(0, 17)
                                  : dotIdx;
                              final bool active = dotIdx == mappedIdx;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: const EdgeInsets.symmetric(horizontal: 3),
                                width: active ? 18 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: active
                                      ? const Color(0xFFCEFF32)
                                      : const Color(0xFF5D4E89),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: _currentSlideIndex < _fotoList.length - 1
                        ? () => _pageController.nextPage(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                            )
                        : null,
                    icon: Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 18,
                      color: _currentSlideIndex < _fotoList.length - 1
                          ? const Color(0xFFCEFF32)
                          : const Color(0xFF5D4E89),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: (_isSavingWholeAlbum || _isSavingRawOnly)
                    ? null
                    : () => _esportaInteroAlbum(conGraficaRoast: true),
                icon: _isSavingWholeAlbum
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFFCEFF32)),
                      )
                    : const Icon(Icons.ios_share_rounded, size: 18),
                label: Text(
                  _isSavingWholeAlbum
                      ? 'GENERAZIONE CARD CON FRASI AI ($_exportProgressDone / ${_fotoList.length})...'
                      : 'CONDIVIDI / SALVA ALBUM CON FRASI AI (${_fotoList.length} FOTO) 🔥',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFCEFF32),
                  foregroundColor: const Color(0xFF100B20),
                  disabledBackgroundColor: const Color(0xFF493B73),
                  disabledForegroundColor: const Color(0xFFE5FF8A),
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: (_isSavingWholeAlbum || _isSavingRawOnly)
                    ? null
                    : () => _esportaInteroAlbum(conGraficaRoast: false),
                icon: _isSavingRawOnly
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFAAA1C7)),
                      )
                    : const Icon(Icons.download_rounded, size: 16, color: Color(0xFFAAA1C7)),
                label: Text(
                  _isSavingRawOnly
                      ? 'Salvataggio foto originali ($_exportProgressDone / ${_fotoList.length})...'
                      : 'Salva solo foto originali senza frasi',
                  style: GoogleFonts.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFAAA1C7),
                  ),
                ),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCarouselSlide(FotoAlbumEvento foto, int index) {
    final Uint8List? bytes = _decodeBase64Safe(foto.id, foto.fotoBase64);
    final autoreUtente = _apiService.getUtenteInMemoria(foto.autore);
    final String fallbackAv = _apiService.getAvatarPerUtente(foto.autore);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Barra Autore + Orario + Azioni (Condividi/Salva + Segnala UGC)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFF100B20),
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                DecoratedUserAvatar.fromUtente(
                  utente: autoreUtente,
                  fallbackNickname: foto.autore,
                  fallbackAvatarUrl: fallbackAv,
                  radius: 15,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '@${foto.autore}',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (foto.orarioFormattato.isNotEmpty)
                        Text(
                          '🕒 Scattata il ${foto.orarioFormattato}',
                          style: GoogleFonts.inter(
                            color: const Color(0xFFAAA1C7),
                            fontSize: 10.5,
                          ),
                        ),
                    ],
                  ),
                ),
                if (bytes != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Condividi o salva card con frase AI',
                    onPressed: () => _condividiOSalvaFoto(foto, bytes, slideNumber: index + 1),
                    icon: const Icon(Icons.ios_share_rounded, color: Color(0xFFCEFF32), size: 20),
                  ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Segnala o modera foto',
                  onPressed: () => _mostraMenuModerazioneFoto(foto),
                  icon: const Icon(Icons.flag_outlined, color: Color(0xFF8177A8), size: 18),
                ),
              ],
            ),
          ),

          // Immagine Foto (toccabile per zoom intero con scorrimento orizzontale)
          Expanded(
            child: GestureDetector(
              onTap: bytes != null ? () => _apriFotoSchermoIntero(index) : null,
              child: Container(
                color: const Color(0xFF080512),
                alignment: Alignment.center,
                child: bytes != null
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(
                            bytes,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                          ),
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.62),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.zoom_out_map_rounded, color: Colors.white, size: 12),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Ingrandisci',
                                    style: GoogleFonts.inter(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : _failedPhotoIds.contains(foto.id)
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.cloud_off_rounded, color: Color(0xFFCEFF32), size: 28),
                              const SizedBox(height: 8),
                              Text(
                                'Connessione lenta sullo scatto #${index + 1}',
                                style: GoogleFonts.inter(
                                  color: const Color(0xFFD8D2EE),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: () => _scaricaSingolaFoto(index, foto.id),
                                icon: const Icon(Icons.refresh_rounded, size: 16, color: Color(0xFFCEFF32)),
                                label: Text(
                                  'RICARICA FOTO',
                                  style: GoogleFonts.poppins(
                                    color: const Color(0xFFCEFF32),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: Color(0xFFCEFF32)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Color(0xFFCEFF32),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Sviluppando lo scatto #${index + 1}...',
                                style: GoogleFonts.inter(
                                  color: const Color(0xFFAAA1C7),
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
              ),
            ),
          ),

          // BOX ROAST PUNGENTE DELL'AI SOTTO OGNI FOTO!
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF211044).withValues(alpha: 0.85),
                  const Color(0xFF100B20),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
              border: Border(
                top: BorderSide(color: const Color(0xFFCEFF32).withValues(alpha: 0.45), width: 1.0),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: CenteredEmoji('🔥', fontSize: 17),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '"${foto.commentoIronico.isNotEmpty ? foto.commentoIronico : "Uno scatto talmente assurdo che persino l'AI è rimasta senza parole."}"',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      color: const Color(0xFFE5FF8A),
                      fontSize: 11.8,
                      fontWeight: FontWeight.w600,
                      fontStyle: FontStyle.italic,
                      height: 1.32,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Galleria a schermo intero dell'Album con supporto completo per:
/// - Zoom pinch-to-zoom (fino a 4x) e doppio tocco (1x <-> 2.5x)
/// - Scorrimento orizzontale fluido verso sinistra/destra tra TUTTE le foto dell'album,
///   sia quando l'immagine è rimpicciolita (1x) sia quando è ingrandita (trascinando oltre il bordo sinistro/destro
///   dell'immagine zoomata oppure toccando le frecce laterali).
class _FullscreenAlbumGalleryDialog extends StatefulWidget {
  final int initialIndex;
  final ValueNotifier<int> galleryUpdateTick;
  final List<FotoAlbumEvento> Function() getFotoList;
  final Uint8List? Function(FotoAlbumEvento foto) getBytesForFoto;
  final bool Function(String fotoId) isFailedFoto;
  final void Function(int index, String fotoId) onRetryFoto;
  final void Function(int index) onPageVisited;
  final Future<void> Function(FotoAlbumEvento foto, Uint8List bytes, int slideNumber) onShareFoto;

  const _FullscreenAlbumGalleryDialog({
    required this.initialIndex,
    required this.galleryUpdateTick,
    required this.getFotoList,
    required this.getBytesForFoto,
    required this.isFailedFoto,
    required this.onRetryFoto,
    required this.onPageVisited,
    required this.onShareFoto,
  });

  @override
  State<_FullscreenAlbumGalleryDialog> createState() => _FullscreenAlbumGalleryDialogState();
}

class _FullscreenAlbumGalleryDialogState extends State<_FullscreenAlbumGalleryDialog> {
  late final PageController _fullPageController;
  final Map<int, TransformationController> _zoomControllers = <int, TransformationController>{};

  late int _currentIndex;
  int _activePointers = 0;
  bool _isCurrentSlideZoomed = false;
  double _edgeOverscrollDx = 0.0;
  bool _triggeredEdgeNavigation = false;
  Offset? _lastDoubleTapLocalPos;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _fullPageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    for (final ctrl in _zoomControllers.values) {
      ctrl.dispose();
    }
    _zoomControllers.clear();
    _fullPageController.dispose();
    super.dispose();
  }

  TransformationController _controllerForIndex(int index) {
    return _zoomControllers.putIfAbsent(index, () {
      final ctrl = TransformationController();
      ctrl.addListener(() {
        if (index == _currentIndex && mounted) {
          final bool zoomed = ctrl.value.getMaxScaleOnAxis() > 1.03;
          if (zoomed != _isCurrentSlideZoomed) {
            setState(() => _isCurrentSlideZoomed = zoomed);
          }
        }
      });
      return ctrl;
    });
  }

  void _goToPage(int targetIdx, int total) {
    if (targetIdx < 0 || targetIdx >= total) return;
    _triggeredEdgeNavigation = true;
    _edgeOverscrollDx = 0.0;
    _fullPageController.animateToPage(
      targetIdx,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleDoubleTap(int index, Size viewportSize) {
    final ctrl = _controllerForIndex(index);
    final double currentScale = ctrl.value.getMaxScaleOnAxis();
    if (currentScale > 1.05) {
      ctrl.value = Matrix4.identity();
      setState(() => _isCurrentSlideZoomed = false);
    } else {
      const double targetScale = 2.5;
      final Offset focal = _lastDoubleTapLocalPos ??
          Offset(viewportSize.width / 2, viewportSize.height / 2);
      final double dx =
          (-focal.dx * (targetScale - 1.0)).clamp(-viewportSize.width * (targetScale - 1.0), 0.0);
      final double dy =
          (-focal.dy * (targetScale - 1.0)).clamp(-viewportSize.height * (targetScale - 1.0), 0.0);
      ctrl.value = Matrix4.identity()
        ..translateByDouble(dx, dy, 0.0, 1.0)
        ..scaleByDouble(targetScale, targetScale, 1.0, 1.0);
      setState(() => _isCurrentSlideZoomed = true);
    }
  }

  void _handlePointerMoveWhenZoomed(
    PointerMoveEvent event, {
    required int index,
    required int totalCount,
    required double viewportWidth,
  }) {
    if (_activePointers != 1 || _triggeredEdgeNavigation || viewportWidth <= 0) return;
    final ctrl = _controllerForIndex(index);
    final double scale = ctrl.value.getMaxScaleOnAxis();
    if (scale <= 1.03) {
      _edgeOverscrollDx = 0.0;
      return;
    }

    // Solo se il gesto è prevalentemente orizzontale
    if (event.delta.dx.abs() < event.delta.dy.abs() * 1.15) {
      return;
    }

    final double tx = ctrl.value.getTranslation().x;
    final double minTx = -viewportWidth * (scale - 1.0);
    final bool atLeftEdge = tx >= -2.5;
    final bool atRightEdge = tx <= minTx + 2.5;

    if (atLeftEdge && event.delta.dx > 0 && index > 0) {
      // Trascinamento verso destra oltre il bordo sinistro -> passa alla foto precedente!
      _edgeOverscrollDx += event.delta.dx;
      if (_edgeOverscrollDx > 56.0) {
        _goToPage(index - 1, totalCount);
      }
    } else if (atRightEdge && event.delta.dx < 0 && index < totalCount - 1) {
      // Trascinamento verso sinistra oltre il bordo destro -> passa alla foto successiva!
      _edgeOverscrollDx += event.delta.dx;
      if (_edgeOverscrollDx < -56.0) {
        _goToPage(index + 1, totalCount);
      }
    } else {
      _edgeOverscrollDx = 0.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: widget.galleryUpdateTick,
      builder: (context, _, _) {
        final fotos = widget.getFotoList();
        if (fotos.isEmpty) {
          return const SizedBox.shrink();
        }
        final int safeIdx = _currentIndex.clamp(0, fotos.length - 1);
        final FotoAlbumEvento currentFoto = fotos[safeIdx];
        final Uint8List? currentBytes = widget.getBytesForFoto(currentFoto);

        final ScrollPhysics pagePhysics = (_activePointers >= 2 || _isCurrentSlideZoomed)
            ? const NeverScrollableScrollPhysics()
            : const BouncingScrollPhysics();

        return Material(
          color: Colors.transparent,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Column(
                    children: [
                      // BARRA SUPERIORE: AUTORE + CONTATORE X / N + CONDIVIDI + CHIUDI
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '📸 @${currentFoto.autore}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (currentFoto.orarioFormattato.isNotEmpty)
                                    Text(
                                      '🕒 ${currentFoto.orarioFormattato}',
                                      style: GoogleFonts.inter(
                                        color: const Color(0xFFAAA1C7),
                                        fontSize: 11,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1B1433),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFCEFF32).withValues(alpha: 0.7),
                                ),
                              ),
                              child: Text(
                                '${safeIdx + 1} / ${fotos.length}',
                                style: GoogleFonts.poppins(
                                  color: const Color(0xFFCEFF32),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            if (currentBytes != null)
                              IconButton(
                                tooltip: 'Condividi o salva card con frase AI',
                                onPressed: () =>
                                    widget.onShareFoto(currentFoto, currentBytes, safeIdx + 1),
                                icon: const Icon(Icons.ios_share_rounded, color: Color(0xFFCEFF32)),
                              ),
                            IconButton(
                              tooltip: 'Chiudi schermo intero',
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(Icons.close_rounded, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // AREA CENTRALE FULLSCREEN CON PAGEVIEW + ZOOM + SCORRIMENTO ANCHE DA INGRANDITA
                      Expanded(
                        child: Listener(
                          onPointerDown: (_) {
                            setState(() {
                              _activePointers++;
                              _edgeOverscrollDx = 0.0;
                              _triggeredEdgeNavigation = false;
                            });
                          },
                          onPointerUp: (_) {
                            setState(() {
                              _activePointers = (_activePointers - 1).clamp(0, 10);
                              _edgeOverscrollDx = 0.0;
                              _triggeredEdgeNavigation = false;
                            });
                          },
                          onPointerCancel: (_) {
                            setState(() {
                              _activePointers = (_activePointers - 1).clamp(0, 10);
                              _edgeOverscrollDx = 0.0;
                              _triggeredEdgeNavigation = false;
                            });
                          },
                          child: PageView.builder(
                            controller: _fullPageController,
                            physics: pagePhysics,
                            itemCount: fotos.length,
                            onPageChanged: (newIdx) {
                              final nextCtrl = _controllerForIndex(newIdx);
                              setState(() {
                                _currentIndex = newIdx;
                                _isCurrentSlideZoomed =
                                    nextCtrl.value.getMaxScaleOnAxis() > 1.03;
                                _edgeOverscrollDx = 0.0;
                                _triggeredEdgeNavigation = false;
                              });
                              widget.onPageVisited(newIdx);
                            },
                            itemBuilder: (context, idx) {
                              final item = fotos[idx];
                              final bytes = widget.getBytesForFoto(item);
                              final ctrl = _controllerForIndex(idx);

                              return LayoutBuilder(
                                builder: (context, constraints) {
                                  final Size vpSize = Size(
                                    constraints.maxWidth,
                                    constraints.maxHeight,
                                  );

                                  if (bytes == null) {
                                    final bool failed = widget.isFailedFoto(item.id);
                                    return Center(
                                      child: failed
                                          ? Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.cloud_off_rounded,
                                                  color: Color(0xFFCEFF32),
                                                  size: 32,
                                                ),
                                                const SizedBox(height: 10),
                                                OutlinedButton.icon(
                                                  onPressed: () =>
                                                      widget.onRetryFoto(idx, item.id),
                                                  icon: const Icon(
                                                    Icons.refresh_rounded,
                                                    color: Color(0xFFCEFF32),
                                                    size: 18,
                                                  ),
                                                  label: Text(
                                                    'RICARICA SCATTO #${idx + 1}',
                                                    style: GoogleFonts.poppins(
                                                      color: const Color(0xFFCEFF32),
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w700,
                                                    ),
                                                  ),
                                                  style: OutlinedButton.styleFrom(
                                                    side: const BorderSide(
                                                      color: Color(0xFFCEFF32),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            )
                                          : Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const CircularProgressIndicator(
                                                  color: Color(0xFFCEFF32),
                                                ),
                                                const SizedBox(height: 10),
                                                Text(
                                                  'Sviluppando lo scatto #${idx + 1}...',
                                                  style: GoogleFonts.inter(
                                                    color: const Color(0xFFD8D2EE),
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                    );
                                  }

                                  return Listener(
                                    behavior: HitTestBehavior.translucent,
                                    onPointerMove: (ev) => _handlePointerMoveWhenZoomed(
                                      ev,
                                      index: idx,
                                      totalCount: fotos.length,
                                      viewportWidth: vpSize.width,
                                    ),
                                    child: GestureDetector(
                                      onDoubleTapDown: (d) =>
                                          _lastDoubleTapLocalPos = d.localPosition,
                                      onDoubleTap: () => _handleDoubleTap(idx, vpSize),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(18),
                                        child: InteractiveViewer(
                                          transformationController: ctrl,
                                          minScale: 1.0,
                                          maxScale: 4.5,
                                          panEnabled: true,
                                          scaleEnabled: true,
                                          child: SizedBox(
                                            width: vpSize.width,
                                            height: vpSize.height,
                                            child: Image.memory(
                                              bytes,
                                              fit: BoxFit.contain,
                                              gaplessPlayback: true,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ),

                      // BOX ROAST PUNGENTE AI SOTTO LA FOTO A SCHERMO INTERO (SI AGGIORNA SCORRENDO!)
                      if (currentFoto.commentoIronico.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF211044), Color(0xFF1B1433)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFFCEFF32).withValues(alpha: 0.65),
                            ),
                          ),
                          child: Text(
                            '🔥 "${currentFoto.commentoIronico}"',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              color: const Color(0xFFE5FF8A),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              fontStyle: FontStyle.italic,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Frecce laterali ANCORATE A POSIZIONE FISSA SULLO SCHERMO
                  // (non si spostano mai in altezza quando cambia la lunghezza del banner AI sotto!)
                  if (safeIdx > 0)
                    Align(
                      alignment: const Alignment(-1.0, -0.06),
                      child: Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Material(
                          color: Colors.black.withValues(alpha: 0.52),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => _goToPage(safeIdx - 1, fotos.length),
                            child: const Padding(
                              padding: EdgeInsets.all(9),
                              child: Icon(
                                Icons.chevron_left_rounded,
                                color: Color(0xFFCEFF32),
                                size: 26,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (safeIdx < fotos.length - 1)
                    Align(
                      alignment: const Alignment(1.0, -0.06),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Material(
                          color: Colors.black.withValues(alpha: 0.52),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => _goToPage(safeIdx + 1, fotos.length),
                            child: const Padding(
                              padding: EdgeInsets.all(9),
                              child: Icon(
                                Icons.chevron_right_rounded,
                                color: Color(0xFFCEFF32),
                                size: 26,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
