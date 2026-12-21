import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../services/admob_service.dart';
import '../models/evento.dart';
import '../models/utente.dart';
import '../widgets/avatar_helper.dart';
import '../services/tutorial_controller.dart';
import '../widgets/tutorial_spotlight_overlay.dart';
import '../widgets/map_location_picker_modal.dart';
import '../widgets/app_toast.dart';
import '../widgets/context_info_modal.dart';

class CreateEventView extends StatefulWidget {
  const CreateEventView({super.key});

  @override
  State<CreateEventView> createState() => _CreateEventViewState();
}

class _CreateEventViewState extends State<CreateEventView> {
  final _formKey = GlobalKey<FormState>();
  final _titoloController = TextEditingController();
  final _descrizioneController = TextEditingController();
  final _luogoController = TextEditingController();
  double? _selectedLat;
  double? _selectedLng;
  final _copertinaController = TextEditingController();
  final _searchController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  final List<Map<String, String>> _copertinePredefinite = [
    {
      'label': '🎤 Concerto',
      'url': 'https://images.unsplash.com/photo-1511671782779-c97d3d27a1d4?auto=format&fit=crop&w=800&q=80',
    },
    {
      'label': '🍕 Cena',
      'url': 'https://images.unsplash.com/photo-1517248135467-4c7edcad34c4?auto=format&fit=crop&w=800&q=80',
    },
    {
      'label': '🍾 Party',
      'url': 'https://images.unsplash.com/photo-1492684223066-81342ee5ff30?auto=format&fit=crop&w=800&q=80',
    },
    {
      'label': '🪩 Club / DJ',
      'url': 'https://images.unsplash.com/photo-1514525253161-7a46d19cd819?auto=format&fit=crop&w=800&q=80',
    },
    {
      'label': '🏖️ Viaggio',
      'url': 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=800&q=80',
    },
  ];

  String _selectedCoverUrl = 'https://images.unsplash.com/photo-1511671782779-c97d3d27a1d4?auto=format&fit=crop&w=800&q=80';

  DateTime _selectedStartDate = DateTime.now().add(const Duration(hours: 1));
  DateTime _selectedEndDate = DateTime.now().add(const Duration(days: 1, hours: 1));
  final List<String> _partecipantiSelezionati = [];
  String _creatorNick = 'Cloud';
  int _penalitaFalsaTestimonianza = -10;
  List<Utente> _utentiMongoDB = [];
  List<Utente> _utentiFiltrati = [];
  bool _isLoading = false;
  bool _isLoadingUtenti = true;

  final ApiService _apiService = ApiService();

  Future<void> _scattaFotoCopertina() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1080,
        maxHeight: 1080,
      );
      if (photo != null) {
        final bytes = await photo.readAsBytes();
        final base64String = 'data:image/png;base64,${base64Encode(bytes)}';
        setState(() {
          _selectedCoverUrl = base64String;
        });
      }
    } catch (_) {}
  }

  Future<void> _scegliFotoCopertinaDaGalleria() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1080,
        maxHeight: 1080,
      );
      if (photo != null) {
        final bytes = await photo.readAsBytes();
        final base64String = 'data:image/png;base64,${base64Encode(bytes)}';
        setState(() {
          _selectedCoverUrl = base64String;
        });
      }
    } catch (_) {}
  }

  Future<void> _pickStartDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedStartDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (pickedDate != null && mounted) {
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_selectedStartDate),
      );
      if (pickedTime != null) {
        setState(() {
          _selectedStartDate = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
          if (_selectedEndDate.isBefore(_selectedStartDate)) {
            _selectedEndDate = _selectedStartDate.add(const Duration(hours: 24));
          }
        });
      }
    }
  }

  Future<void> _pickEndDateTime() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedEndDate,
      firstDate: _selectedStartDate,
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (pickedDate != null && mounted) {
      final pickedTime = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_selectedEndDate),
      );
      if (pickedTime != null) {
        setState(() {
          _selectedEndDate = DateTime(
            pickedDate.year,
            pickedDate.month,
            pickedDate.day,
            pickedTime.hour,
            pickedTime.minute,
          );
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    final curUser = _apiService.currentUser;
    if (curUser != null && curUser.nome.isNotEmpty) {
      _creatorNick = curUser.nickname.isNotEmpty ? curUser.nickname : curUser.nome;
    }
    if (!_partecipantiSelezionati.contains(_creatorNick)) {
      _partecipantiSelezionati.add(_creatorNick);
    }
    if (TutorialController.instance.stage == TutorialStage.step3_in_create_event) {
      _titoloController.text = 'Festa di Benvenuto 🎉';
      _descrizioneController.text = 'Il mio primo evento su FantaEventi!';
      _luogoController.text = 'Casa mia';
    }
    _caricaUtentiMongoDB();
  }

  Future<void> _caricaUtentiMongoDB() async {
    try {
      final amiciUtenti = await _apiService.getGiocatoriInvitabili();
      if (mounted) {
        setState(() {
          _utentiMongoDB = amiciUtenti;
          _utentiFiltrati = amiciUtenti;
          _isLoadingUtenti = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingUtenti = false;
        });
      }
    }
  }

  void _filtraUtenti(String query) {
    final cleanQuery = query.toLowerCase().trim();
    setState(() {
      if (cleanQuery.isEmpty) {
        _utentiFiltrati = _utentiMongoDB;
      } else {
        _utentiFiltrati = _utentiMongoDB.where((u) {
          final nick = (u.nickname.isNotEmpty ? u.nickname : u.nome).toLowerCase();
          final email = u.email.toLowerCase();
          return nick.contains(cleanQuery) || email.contains(cleanQuery);
        }).toList();
      }
    });
  }

  void _togglePartecipante(String nickname) {
    if (nickname == _creatorNick) return;
    setState(() {
      if (_partecipantiSelezionati.contains(nickname)) {
        _partecipantiSelezionati.remove(nickname);
      } else {
        _partecipantiSelezionati.add(nickname);
      }
    });
  }

  @override
  void dispose() {
    _titoloController.dispose();
    _descrizioneController.dispose();
    _luogoController.dispose();
    _copertinaController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _apriMappaPicker() async {
    final result = await MapLocationPickerModal.mostra(
      context,
      initialLat: _selectedLat,
      initialLng: _selectedLng,
      initialName: _luogoController.text,
    );

    if (result != null) {
      setState(() {
        _luogoController.text = result.displayName;
        _selectedLat = result.latitude;
        _selectedLng = result.longitude;
      });
    }
  }

  Future<void> _submitForm() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      AppToast.showError(
        context,
        'Dati incompleti',
        'Compila tutti i campi obbligatori (titolo, descrizione e luogo)',
      );
      return;
    }

    final curUser = _apiService.currentUser;
    final rawCreatore = (curUser?.nickname.isNotEmpty == true
        ? curUser!.nickname
        : (curUser?.nome.isNotEmpty == true ? curUser!.nome : 'Cloud')).trim();
    final creatore = _apiService.resolveNickname(rawCreatore);

      final bool isTutorial = TutorialController.instance.stage == TutorialStage.step3_in_create_event;
      final invitatiAmici = _partecipantiSelezionati.where((p) => !_apiService.isSamePerson(p, creatore)).toList();
      if (!isTutorial && invitatiAmici.isEmpty) {
        AppToast.showWarning(
          context,
          'Invita almeno 1 amico',
          'FantaEventi è un gioco di gruppo! Devi selezionare e invitare almeno 1 amico per poter creare l\'evento.',
        );
        return;
      }

      if (!_partecipantiSelezionati.any((p) => _apiService.isSamePerson(p, creatore))) {
        _partecipantiSelezionati.add(creatore);
      }

      setState(() {
        _isLoading = true;
      });

      final nuovoEvento = Evento(
        id: 'e_${DateTime.now().millisecondsSinceEpoch}',
        titolo: _titoloController.text.trim(),
        descrizione: _descrizioneController.text.trim(),
        data: _selectedStartDate,
        dataFine: _selectedEndDate,
        luogo: _luogoController.text.trim(),
        latitudine: _selectedLat,
        longitudine: _selectedLng,
        stato: 'in_programma',
        propostoDa: creatore,
        partecipanti: _partecipantiSelezionati,
        bonusMalusApplicati: [],
        votazioniAttive: [],
        copertinaUrl: _selectedCoverUrl,
        penalitaFalsaTestimonianza: _penalitaFalsaTestimonianza,
      );

      try {
        final savedEvento = await _apiService.creaEvento(nuovoEvento, awardXp: !isTutorial);

        if (isTutorial) {
          TutorialController.instance.tutorialCreatedEventId = savedEvento.id;
          TutorialController.instance.setStage(TutorialStage.step4_tap_event_card);
        }

        if (!mounted) return;

        AppToast.showSuccess(
          context,
          'Evento creato con successo! 🎉',
          'L\'evento "${nuovoEvento.titolo}" è pronto!',
        );

        Navigator.pop(context);
        if (!isTutorial) {
          unawaited(AdMobService.instance.showInterstitialAfterEventCreation());
        }
      } catch (e) {
        if (mounted) {
          AppToast.showError(
            context,
            'Errore creazione evento',
            e.toString().replaceAll('Exception: ', ''),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
  }

  @override
  Widget build(BuildContext context) {
    final bool isTutorial = TutorialController.instance.stage == TutorialStage.step3_in_create_event;
    return PopScope(
      canPop: !isTutorial,
      child: Scaffold(
        backgroundColor: const Color(0xFF100B20),
        appBar: AppBar(
          automaticallyImplyLeading: !isTutorial,
          backgroundColor: const Color(0xFF1B1433),
          title: Text(
            'Nuovo Evento Fanta',
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white),
          ),
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            IconButton(
              icon: const Icon(Icons.info_outline_rounded, color: Color(0xFFCEFF32), size: 24),
              tooltip: 'Guida Creazione Evento',
              onPressed: () => ContextInfoModal.mostra(context, tipo: ContextInfoType.creazioneEvento),
            ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(20.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (TutorialController.instance.stage == TutorialStage.step3_in_create_event)
                    TutorialStepBanner(
                      stepTag: 'Tappa 1 di 4 • Creazione Evento',
                      title: 'Crea il tuo Evento di Prova!',
                      description: 'I campi sono già precompilati per questa simulazione iniziale (non serve ancora avere amici in lista, a fine tutorial questo evento di prova verrà rimosso automaticamente!). Scorri in fondo e tocca "CREA EVENTO (TUTORIAL)"!',
                      onSkip: TutorialController.instance.canSkip
                          ? () {
                              TutorialController.instance.skipTutorial();
                              if (mounted) {
                                Navigator.of(context).pop();
                              }
                            }
                          : null,
                    ),
                Text(
                  'Crea una nuova esperienza',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Invita i tuoi amici e partecipanti all\'evento',
                  style: GoogleFonts.inter(fontSize: 13, color: const Color(0xFFAAA1C7)),
                ),
                const SizedBox(height: 20),

                // FOTO COPERTINA EVENTO
                Text(
                  'Foto Copertina Evento',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 140,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.4), width: 1.5),
                    image: DecorationImage(
                      image: getEventCoverImageProvider(_selectedCoverUrl),
                      fit: BoxFit.cover,
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.2),
                          Colors.black.withValues(alpha: 0.65),
                        ],
                      ),
                    ),
                    alignment: Alignment.bottomRight,
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _scattaFotoCopertina,
                          icon: const Icon(Icons.camera_alt, size: 16, color: Color(0xFF100B20)),
                          label: const Text('SCATTA'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFCEFF32),
                            foregroundColor: const Color(0xFF100B20),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            textStyle: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: _scegliFotoCopertinaDaGalleria,
                          icon: const Icon(Icons.photo_library, size: 16, color: Colors.white),
                          label: const Text('GALLERIA'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6E10F7),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            textStyle: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.bold),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Oppure scegli un tema rapido predefinito:',
                  style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _copertinePredefinite.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (ctx, idx) {
                      final item = _copertinePredefinite[idx];
                      final isSel = _selectedCoverUrl == item['url'];
                      return ChoiceChip(
                        label: Text(item['label']!),
                        labelStyle: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isSel ? const Color(0xFF100B20) : Colors.white70,
                        ),
                        selected: isSel,
                        selectedColor: const Color(0xFFCEFF32),
                        backgroundColor: const Color(0xFF1B1433),
                        side: BorderSide(
                          color: isSel ? const Color(0xFFCEFF32) : const Color(0xFF493B73),
                        ),
                        onSelected: (_) {
                          setState(() {
                            _selectedCoverUrl = item['url']!;
                          });
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),

                // Titolo
                TextFormField(
                  controller: _titoloController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Titolo Evento',
                    labelStyle: const TextStyle(color: Color(0xFFAAA1C7)),
                    prefixIcon: const Icon(Icons.title, color: Color(0xFFCEFF32)),
                    filled: true,
                    fillColor: const Color(0xFF1B1433),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF493B73)),
                    ),
                  ),
                  validator: (val) => val == null || val.isEmpty ? 'Inserisci il titolo dell\'evento' : null,
                ),
                const SizedBox(height: 16),

                // Descrizione
                TextFormField(
                  controller: _descrizioneController,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Descrizione / Regole goliardiche',
                    labelStyle: const TextStyle(color: Color(0xFFAAA1C7)),
                    prefixIcon: const Icon(Icons.description, color: Color(0xFF6E10F7)),
                    filled: true,
                    fillColor: const Color(0xFF1B1433),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF493B73)),
                    ),
                  ),
                  validator: (val) => val == null || val.isEmpty ? 'Inserisci la descrizione' : null,
                ),
                const SizedBox(height: 16),

                // Luogo
                TextFormField(
                  controller: _luogoController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'Luogo / Location (a mano o da mappa)',
                    labelStyle: const TextStyle(color: Color(0xFFAAA1C7)),
                    prefixIcon: const Icon(Icons.place, color: Color(0xFFCEFF32)),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.map_rounded, color: Color(0xFFCEFF32)),
                      tooltip: 'Scegli sulla Mappa',
                      onPressed: _apriMappaPicker,
                    ),
                    filled: true,
                    fillColor: const Color(0xFF1B1433),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF493B73)),
                    ),
                  ),
                  validator: (val) => val == null || val.isEmpty ? 'Inserisci il luogo' : null,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    InkWell(
                      onTap: _apriMappaPicker,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: const Color(0xFFCEFF32).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFCEFF32).withValues(alpha: 0.5)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.explore_rounded, color: Color(0xFFCEFF32), size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Scegli o cerca sulla Mappa 🗺️',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFCEFF32),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_selectedLat != null && _selectedLng != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF064532).withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFF35E08A)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.gps_fixed_rounded, size: 13, color: Color(0xFF6AF0AA)),
                            const SizedBox(width: 5),
                            Text(
                              'GPS Collegato',
                              style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF6AF0AA), fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 6),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedLat = null;
                                  _selectedLng = null;
                                });
                              },
                              child: const Icon(Icons.close_rounded, size: 14, color: Color(0xFF6AF0AA)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                // Date & Time Picker Inizio
                InkWell(
                  onTap: _pickStartDateTime,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1433),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF493B73)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF35E08A)),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Data & Ora di Inizio',
                              style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 11),
                            ),
                            Text(
                              '${_selectedStartDate.day}/${_selectedStartDate.month}/${_selectedStartDate.year} alle ${_selectedStartDate.hour.toString().padLeft(2, '0')}:${_selectedStartDate.minute.toString().padLeft(2, '0')}',
                              style: GoogleFonts.poppins(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const Spacer(),
                        const Icon(Icons.edit_calendar_rounded, color: Color(0xFFAAA1C7), size: 20),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Date & Time Picker Fine
                InkWell(
                  onTap: _pickEndDateTime,
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1B1433),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFFF5C6C).withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.stop_circle_rounded, color: Color(0xFFFF5C6C)),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Data & Ora di Fine (Rimozione Automatica)',
                              style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 11),
                            ),
                            Text(
                              '${_selectedEndDate.day}/${_selectedEndDate.month}/${_selectedEndDate.year} alle ${_selectedEndDate.hour.toString().padLeft(2, '0')}:${_selectedEndDate.minute.toString().padLeft(2, '0')}',
                              style: GoogleFonts.poppins(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const Spacer(),
                        const Icon(Icons.edit_calendar_rounded, color: Color(0xFFAAA1C7), size: 20),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // SEZIONE SANZIONE FALSA TESTIMONIANZA F.E.A.R.
                Row(
                  children: [
                    const Text('🚨', style: TextStyle(fontSize: 20)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Sanzione Falsa Testimonianza F.E.A.R.',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Punti decurtati a chi inoltra una denuncia malus infondata o falsa (clicca per scegliere):',
                  style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFAAA1C7)),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [-5, -10, -15, -20].map((val) {
                    final bool isSel = _penalitaFalsaTestimonianza == val;
                    return Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              _penalitaFalsaTestimonianza = val;
                            });
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: isSel ? const Color(0xFFFF5C6C) : const Color(0xFF1B1433),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSel ? const Color(0xFFFF5C6C) : const Color(0xFF493B73),
                                width: isSel ? 2 : 1,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                '$val PT',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 28),

                // SEZIONE INVITO PARTECIPANTI CON BARRA DI RICERCA
                Row(
                  children: [
                    const Icon(Icons.group_add, color: Color(0xFFCEFF32), size: 22),
                    const SizedBox(width: 8),
                    Text(
                      'Invita Amici',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Cerca tra i tuoi amici per Nickname ed aggiungili con un tap:',
                  style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFFAAA1C7)),
                ),
                const SizedBox(height: 12),

                // Barra di Ricerca Utenti
                TextField(
                  controller: _searchController,
                  onChanged: _filtraUtenti,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Cerca per Nickname (es. Marco, Giulia, Bomber99...)',
                    hintStyle: const TextStyle(color: Color(0xFF8177A8), fontSize: 13),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFFCEFF32)),
                    filled: true,
                    fillColor: const Color(0xFF1B1433),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: Color(0xFF493B73)),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Partecipanti Selezionati (Chips)
                if (_partecipantiSelezionati.isNotEmpty) ...[
                  Text(
                    'Partecipanti selezionati (${_partecipantiSelezionati.length}):',
                    style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFFCEFF32)),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _partecipantiSelezionati.map((p) {
                      final isCreator = p == _creatorNick;
                      return Chip(
                        avatar: isCreator
                            ? const Icon(Icons.star_rounded, size: 18, color: Color(0xFFCEFF32))
                            : null,
                        label: Text(
                          isCreator ? '$p (Organizzatore)' : p,
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        backgroundColor: isCreator
                            ? const Color(0xFFCEFF32).withValues(alpha: 0.15)
                            : const Color(0xFF6E10F7).withValues(alpha: 0.3),
                        side: BorderSide(
                          color: isCreator ? const Color(0xFFCEFF32) : const Color(0xFF6E10F7),
                        ),
                        deleteIcon: isCreator ? null : const Icon(Icons.close, size: 16, color: Colors.white),
                        onDeleted: isCreator ? null : () => _togglePartecipante(p),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                ],

                // Lista Utenti Filtrati da MongoDB
                Container(
                  constraints: const BoxConstraints(maxHeight: 220),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1433),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFF493B73)),
                  ),
                  child: _isLoadingUtenti
                      ? const Center(child: Padding(
                          padding: EdgeInsets.all(16.0),
                          child: CircularProgressIndicator(color: Color(0xFFCEFF32)),
                        ))
                      : _utentiFiltrati.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Text(
                                isTutorial
                                    ? '🎓 Modalità Tutorial: per questo evento di prova puoi procedere direttamente senza amici! Nell\'ultima tappa scoprirai il tuo Codice Amico per aggiungerli.'
                                    : 'Nessun amico trovato. Aggiungi prima i tuoi amici tramite il Codice Amico nel Profilo!',
                                style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 13),
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: _utentiFiltrati.length,
                              separatorBuilder: (ctx, idx) => const Divider(color: Color(0xFF493B73), height: 1),
                              itemBuilder: (ctx, idx) {
                                final user = _utentiFiltrati[idx];
                                final nick = user.nickname.isNotEmpty ? user.nickname : (user.nome.isNotEmpty ? user.nome : 'Utente');
                                final isSelected = _partecipantiSelezionati.contains(nick);
                                final isCreator = nick == _creatorNick;

                                return ListTile(
                                  onTap: isCreator ? null : () => _togglePartecipante(nick),
                                  leading: CircleAvatar(
                                    backgroundColor: isSelected ? const Color(0xFFCEFF32) : const Color(0xFF493B73),
                                    child: Text(
                                      nick.isNotEmpty ? nick[0].toUpperCase() : 'U',
                                      style: TextStyle(
                                        color: isSelected ? const Color(0xFF100B20) : Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    isCreator ? '$nick (Tu)' : nick,
                                    style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                                  ),
                                  subtitle: Text(
                                    isCreator ? 'Organizzatore dell\'evento' : user.email,
                                    style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 12),
                                  ),
                                  trailing: Icon(
                                    isCreator
                                        ? Icons.star_rounded
                                        : (isSelected ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded),
                                    color: (isCreator || isSelected) ? const Color(0xFFCEFF32) : const Color(0xFF8177A8),
                                  ),
                                );
                              },
                            ),
                ),

                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _submitForm,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFCEFF32),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Color(0xFF100B20))
                        : Text(
                            isTutorial ? 'CREA EVENTO (TUTORIAL)' : 'CREA EVENTO (+100 XP)',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF100B20),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
}
