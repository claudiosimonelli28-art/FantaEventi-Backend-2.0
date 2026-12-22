import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/evento.dart';
import '../services/api_service.dart';
import 'event_detail_view.dart';
import 'var_decision_modal.dart';
import 'var_witness_modal.dart';
import 'profile_view.dart';
import '../services/tutorial_controller.dart';
import '../widgets/tutorial_spotlight_overlay.dart';
import '../widgets/app_toast.dart';

class NotificationsModal extends StatefulWidget {
  final VoidCallback onRefreshHome;
  final void Function(int tabIndex)? onNavigateTab;
  const NotificationsModal({super.key, required this.onRefreshHome, this.onNavigateTab});

  @override
  State<NotificationsModal> createState() => _NotificationsModalState();
}

class _NotificationsModalState extends State<NotificationsModal> {
  final ApiService _apiService = ApiService();
  List<Map<String, dynamic>> _notifiche = [];
  bool _isLoading = true;
  String? _respondingNotificaId;
  String? _respondingAction;

  // Gestione Sezioni: 0 = Da Leggere, 1 = Già Lette
  int _selectedTabIndex = 0;

  // Gestione Selezione Multipla (Stile Gmail)
  bool _isSelectionMode = false;
  final Set<String> _selectedNotificationIds = {};

  @override
  void initState() {
    super.initState();
    _caricaNotifiche();
  }

  Future<void> _apriEventoDaNotifica(String notId, String rawEventoId, {required bool forceRefresh}) async {
    final cleanId = rawEventoId.trim().toLowerCase();
    if (cleanId.isEmpty) return;

    final idx = _notifiche.indexWhere((n) => (n['id'] ?? n['notificaId'] ?? '').toString() == notId);
    if (idx != -1 && _notifiche[idx]['letto'] != true) {
      setState(() {
        _notifiche[idx]['letto'] = true;
      });
    }

    final markReadFuture = _apiService.segnaSingolaNotificaComeLetta(notId);
    Evento? targetEv;

    if (!forceRefresh) {
      for (final e in _apiService.eventi) {
        if (e.id.toLowerCase() == cleanId || e.titolo.toLowerCase() == cleanId) {
          targetEv = e;
          break;
        }
      }
    }

    if (targetEv == null) {
      try {
        final freshList = await _apiService.getEventi(forceRefresh: true);
        for (final e in freshList) {
          if (e.id.toLowerCase() == cleanId || e.titolo.toLowerCase() == cleanId) {
            targetEv = e;
            break;
          }
        }
      } catch (_) {}
    }

    try {
      await markReadFuture;
    } catch (_) {}

    if (!mounted) return;
    final nav = Navigator.of(context);
    final refreshCb = widget.onRefreshHome;
    refreshCb();
    nav.pop();

    if (targetEv != null) {
      final evToOpen = targetEv;
      nav.push(
        MaterialPageRoute(
          builder: (_) => EventDetailView(
            evento: evToOpen,
            onRefresh: refreshCb,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    if (TutorialController.instance.stage == TutorialStage.step8_tap_notification) {
      TutorialController.instance.setStage(TutorialStage.step9_tap_profile);
    }
    super.dispose();
  }

  Future<void> _caricaNotifiche() async {
    setState(() {
      _isLoading = true;
    });

    final curUser = _apiService.currentUser;
    final nick = _apiService.resolveNickname(curUser?.nickname.isNotEmpty == true ? curUser!.nickname : curUser?.nome);
    final res = await _apiService.getNotifiche(nick);

    if (mounted) {
      setState(() {
        _notifiche = res;
        _isLoading = false;
        // Se non ci sono notifiche da leggere ma ce ne sono di lette, posizionati su Già Lette
        if (_notifiche.isNotEmpty && !_notifiche.any((n) => n['letto'] != true)) {
          _selectedTabIndex = 1;
        }
      });
    }
  }

  List<Map<String, dynamic>> get _unreadNotifications => _notifiche.where((n) {
        final stato = (n['stato'] ?? '').toString().toLowerCase().trim();
        final tipo = (n['tipo'] ?? '').toString().toLowerCase().trim();
        final bool isActionPending = stato == 'in_attesa' &&
            (tipo.contains('var') || tipo.contains('invito') || tipo.contains('amicizia'));
        return n['letto'] != true || isActionPending;
      }).toList();

  List<Map<String, dynamic>> get _readNotifications => _notifiche.where((n) {
        final stato = (n['stato'] ?? '').toString().toLowerCase().trim();
        final tipo = (n['tipo'] ?? '').toString().toLowerCase().trim();
        final bool isActionPending = stato == 'in_attesa' &&
            (tipo.contains('var') || tipo.contains('invito') || tipo.contains('amicizia'));
        return n['letto'] == true && !isActionPending;
      }).toList();

  List<Map<String, dynamic>> get _currentTabNotifications =>
      _selectedTabIndex == 0 ? _unreadNotifications : _readNotifications;

  Future<void> _rispondi(String notificaId, String azione, {String? mittente, String? tipo}) async {
    if (_respondingNotificaId != null) return;

    setState(() {
      _respondingNotificaId = notificaId;
      _respondingAction = azione;
    });

    final curUser = _apiService.currentUser;
    final nick = _apiService.resolveNickname(curUser?.nickname.isNotEmpty == true ? curUser!.nickname : curUser?.nome);

    try {
      if (tipo == 'richiesta_amicizia' && mittente != null) {
        await _apiService.rispondiRichiestaAmicizia(notificaId, mittente, azione == 'accetta');
      } else {
        await _apiService.rispondiNotifica(notificaId, azione, nick);
      }

      if (mounted) {
        if (azione == 'accetta') {
          AppToast.showSuccess(
            context,
            tipo == 'richiesta_amicizia' ? 'Amicizia Accettata! 👥' : 'Invito Accettato! 🎉',
            tipo == 'richiesta_amicizia'
                ? 'Ora siete amici su FantaEventi.'
                : 'Sei ufficialmente iscritto all\'evento!',
          );
        } else {
          AppToast.showInfo(
            context,
            'Notifica Rifiutata',
            tipo == 'richiesta_amicizia' ? 'Richiesta di amicizia rifiutata.' : 'Invito rifiutato.',
          );
        }
      }

      widget.onRefreshHome();
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _respondingNotificaId = null;
          _respondingAction = null;
        });
        AppToast.showError(
          context,
          'Errore Notifica',
          e.toString().replaceAll("Exception: ", ""),
        );
      }
    }
  }

  Future<void> _segnaComeLetta(String notificaId) async {
    final idx = _notifiche.indexWhere((n) => (n['id'] ?? n['notificaId'] ?? '').toString() == notificaId);
    if (idx != -1 && _notifiche[idx]['letto'] != true) {
      try {
        await _apiService.segnaSingolaNotificaComeLetta(notificaId);
        if (!mounted) return;
        setState(() {
          _notifiche[idx]['letto'] = true;
        });
        widget.onRefreshHome();
        AppToast.showInfo(
          context,
          'Notifica Letta 📬',
          'Spostata nella sezione "Già Lette".',
        );
      } catch (e) {
        if (mounted) {
          AppToast.showError(
            context,
            'Errore Notifica',
            e.toString().replaceAll('Exception: ', ''),
          );
        }
      }
    }
  }

  Future<void> _segnaTutteComeLette() async {
    final curUser = _apiService.currentUser;
    final nick = _apiService.resolveNickname(curUser?.nickname.isNotEmpty == true ? curUser!.nickname : curUser?.nome);
    try {
      await _apiService.segnaNotificheComeLette(nick);
      if (!mounted) return;
      setState(() {
        for (var n in _notifiche) {
          n['letto'] = true;
        }
        _selectedNotificationIds.clear();
        _isSelectionMode = false;
        _selectedTabIndex = 1; // Sposta visivamente alla tab "Già Lette"
      });
      widget.onRefreshHome();
      AppToast.showSuccess(
        context,
        'Tutte Lette 🎉',
        'Tutte le notifiche sono state trasferite in "Già Lette".',
      );
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'Errore Notifiche',
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  Future<void> _eliminaSingolaNotifica(String notificaId) async {
    try {
      await _apiService.eliminaNotifica(notificaId);
      if (mounted) {
        setState(() {
          _notifiche.removeWhere((n) => (n['id'] ?? n['notificaId']) == notificaId);
          _selectedNotificationIds.remove(notificaId);
          if (_selectedNotificationIds.isEmpty) {
            _isSelectionMode = false;
          }
        });
        AppToast.showInfo(context, 'Eliminata', 'Notifica rimossa con successo.');
      }
      widget.onRefreshHome();
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          'Errore Eliminazione',
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  void _toggleSelection(String notId) {
    setState(() {
      if (_selectedNotificationIds.contains(notId)) {
        _selectedNotificationIds.remove(notId);
        if (_selectedNotificationIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedNotificationIds.add(notId);
      }
    });
  }

  void _toggleSelectAll() {
    setState(() {
      final currentList = _currentTabNotifications;
      final currentIds = currentList.map((n) => (n['id'] ?? n['notificaId'] ?? '').toString()).where((id) => id.isNotEmpty).toSet();
      if (_selectedNotificationIds.containsAll(currentIds)) {
        _selectedNotificationIds.removeAll(currentIds);
        if (_selectedNotificationIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedNotificationIds.addAll(currentIds);
      }
    });
  }

  void _confermaEliminazioneSelezionate() {
    final count = _selectedNotificationIds.length;
    if (count == 0) return;

    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1433),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.delete_sweep_rounded, color: Color(0xFFFF5C6C), size: 24),
            const SizedBox(width: 10),
            Text(
              'Elimina Selezionate',
              style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          'Vuoi eliminare definitivamente $count ${count == 1 ? "notifica selezionata" : "notifiche selezionate"}?',
          style: GoogleFonts.inter(color: const Color(0xFFD8D2EE), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: Text('Annulla', style: GoogleFonts.inter(color: const Color(0xFFAAA1C7))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5C6C),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(dCtx);
              final idsToDelete = _selectedNotificationIds.toList();
              try {
                await _apiService.eliminaNotificheMultiple(idsToDelete);
                if (!mounted) return;
                setState(() {
                  _notifiche.removeWhere((n) => idsToDelete.contains((n['id'] ?? n['notificaId']).toString()));
                  _selectedNotificationIds.clear();
                  _isSelectionMode = false;
                });
                widget.onRefreshHome();
                AppToast.showSuccess(context, 'Eliminate', '$count ${count == 1 ? "notifica rimossa" : "notifiche rimosse"}.');
              } catch (e) {
                if (mounted) {
                  AppToast.showError(
                    context,
                    'Errore Eliminazione',
                    e.toString().replaceAll('Exception: ', ''),
                  );
                }
              }
            },
            child: Text('Elimina ($count)', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _confermaSvuotaSezione() {
    final currentList = _currentTabNotifications;
    final count = currentList.length;
    if (count == 0) return;

    final isTabLette = _selectedTabIndex == 1;
    final String labelSezione = isTabLette ? 'Già Lette' : 'Da Leggere';

    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1433),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.delete_forever_rounded, color: Color(0xFFFF5C6C), size: 24),
            const SizedBox(width: 10),
            Text(
              'Svuota $labelSezione',
              style: GoogleFonts.poppins(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          'Vuoi cancellare tutte le $count notifiche della sezione "$labelSezione"? Questa azione è irreversibile.',
          style: GoogleFonts.inter(color: const Color(0xFFD8D2EE), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: Text('Annulla', style: GoogleFonts.inter(color: const Color(0xFFAAA1C7))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5C6C),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(dCtx);
              final curUser = _apiService.currentUser;
              final nick = _apiService.resolveNickname(curUser?.nickname.isNotEmpty == true ? curUser!.nickname : curUser?.nome);

              final idsToRemove = currentList.map((n) => (n['id'] ?? n['notificaId'] ?? '').toString()).where((id) => id.isNotEmpty).toList();

              try {
                if (isTabLette) {
                  await _apiService.eliminaTutteNotifiche(destinatario: nick, soloLette: true);
                } else {
                  await _apiService.eliminaNotificheMultiple(idsToRemove);
                }

                if (!mounted) return;
                setState(() {
                  _notifiche.removeWhere((n) => idsToRemove.contains((n['id'] ?? n['notificaId']).toString()));
                  _selectedNotificationIds.removeAll(idsToRemove);
                  if (_selectedNotificationIds.isEmpty) {
                    _isSelectionMode = false;
                  }
                });

                widget.onRefreshHome();
                AppToast.showSuccess(context, 'Sezione Svuotata', 'Tutte le notifiche in "$labelSezione" sono state rimosse.');
              } catch (e) {
                if (mounted) {
                  AppToast.showError(
                    context,
                    'Errore Eliminazione',
                    e.toString().replaceAll('Exception: ', ''),
                  );
                }
              }
            },
            child: Text('Svuota Tutte', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _unreadNotifications.length;
    final readCount = _readNotifications.length;
    final currentList = _currentTabNotifications;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: const BoxDecoration(
        color: Color(0xFF100B20),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Handle drag
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFF5D4E89),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Header: Modalità Selezione Stile Gmail vs Header Standard
          if (_isSelectionMode)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1433),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF8B6CFF).withValues(alpha: 0.5)),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    tooltip: 'Annulla selezione',
                    onPressed: () {
                      setState(() {
                        _isSelectionMode = false;
                        _selectedNotificationIds.clear();
                      });
                    },
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${_selectedNotificationIds.length} selezionate',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _selectedNotificationIds.containsAll(currentList.map((n) => (n['id'] ?? n['notificaId'] ?? '').toString()).where((id) => id.isNotEmpty))
                          ? Icons.select_all_rounded
                          : Icons.deselect_rounded,
                      color: const Color(0xFFCEFF32),
                      size: 22,
                    ),
                    tooltip: 'Seleziona tutte / Deseleziona',
                    onPressed: _toggleSelectAll,
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFFF5C6C), size: 24),
                    tooltip: 'Elimina selezionate',
                    onPressed: _confermaEliminazioneSelezionate,
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFCEFF32).withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.notifications_active, color: Color(0xFFCEFF32), size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Centro Notifiche',
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Aggiornamenti, inviti e chiamate al F.E.A.R.',
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFFAAA1C7)),
                      ),
                    ],
                  ),
                ),
                // Tasto Selezione Multipla
                if (currentList.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.checklist_rtl_rounded, color: Color(0xFFD8D2EE), size: 22),
                    tooltip: 'Selezione multipla (Gmail)',
                    onPressed: () {
                      setState(() {
                        _isSelectionMode = true;
                      });
                    },
                  ),
                // Tasto Segna tutte come lette (solo nella tab Da Leggere se ce ne sono)
                if (_selectedTabIndex == 0 && unreadCount > 0)
                  IconButton(
                    icon: const Icon(Icons.done_all_rounded, color: Color(0xFFCEFF32), size: 22),
                    tooltip: 'Segna tutte come lette',
                    onPressed: _segnaTutteComeLette,
                  ),
                // Tasto Cestino per svuotare l'intera sezione corrente
                if (currentList.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.delete_sweep_rounded, color: Color(0xFFFF8A96), size: 22),
                    tooltip: _selectedTabIndex == 0 ? 'Svuota non lette' : 'Svuota già lette',
                    onPressed: _confermaSvuotaSezione,
                  ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          const SizedBox(height: 14),

          // Selettore Sezioni: [ 📥 Da Leggere (X) ] | [ 📬 Già Lette (Y) ]
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFF1B1433),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF493B73)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      setState(() {
                        _selectedTabIndex = 0;
                        _isSelectionMode = false;
                        _selectedNotificationIds.clear();
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _selectedTabIndex == 0 ? const Color(0xFF8B6CFF) : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.mark_email_unread_rounded,
                            size: 15,
                            color: _selectedTabIndex == 0 ? Colors.white : const Color(0xFFAAA1C7),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Da Leggere',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: _selectedTabIndex == 0 ? FontWeight.bold : FontWeight.w500,
                              color: _selectedTabIndex == 0 ? Colors.white : const Color(0xFFAAA1C7),
                            ),
                          ),
                          if (unreadCount > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: _selectedTabIndex == 0 ? const Color(0xFFCEFF32) : const Color(0xFF5D4E89),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$unreadCount',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: _selectedTabIndex == 0 ? const Color(0xFF100B20) : Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      setState(() {
                        _selectedTabIndex = 1;
                        _isSelectionMode = false;
                        _selectedNotificationIds.clear();
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _selectedTabIndex == 1 ? const Color(0xFF8B6CFF) : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.drafts_rounded,
                            size: 15,
                            color: _selectedTabIndex == 1 ? Colors.white : const Color(0xFFAAA1C7),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Già Lette',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: _selectedTabIndex == 1 ? FontWeight.bold : FontWeight.w500,
                              color: _selectedTabIndex == 1 ? Colors.white : const Color(0xFFAAA1C7),
                            ),
                          ),
                          if (readCount > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF493B73),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$readCount',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFFD8D2EE),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (TutorialController.instance.stage == TutorialStage.step8_tap_notification)
            TutorialStepBanner(
              stepTag: 'Tappa 3 di 4 • Centro Notifiche',
              title: 'Ecco la tua prima Notifica!',
              description: 'La Redazione ti dà il benvenuto! Da qui gestirai gli inviti agli eventi e le chiamate al F.E.A.R. Puoi eliminare le notifiche vecchie toccando la "X" sulla card. Chiudi questo pannello con la "X" in alto per proseguire verso il tuo Profilo!',
              onSkip: TutorialController.instance.canSkip
                  ? () {
                      TutorialController.instance.skipTutorial();
                      setState(() {});
                    }
                  : null,
            ),

          _isLoading
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: CircularProgressIndicator(color: Color(0xFFCEFF32)),
                  ),
                )
              : currentList.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40.0, horizontal: 20),
                      child: Column(
                        children: [
                          Icon(
                            _selectedTabIndex == 0
                                ? Icons.mark_email_read_rounded
                                : Icons.delete_outline_rounded,
                            size: 48,
                            color: const Color(0xFF5D4E89),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _selectedTabIndex == 0
                                ? 'Nessuna notifica da leggere 🎉\nTutti i tuoi avvisi sono in "Già Lette"!'
                                : 'Nessuna notifica archiviata in "Già Lette".',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(color: const Color(0xFFAAA1C7), fontSize: 13),
                          ),
                        ],
                      ),
                    )
                  : Flexible(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.65,
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: currentList.length,
                          itemBuilder: (ctx, idx) {
                            final not = currentList[idx];
                            final notId = (not['id'] ?? not['notificaId'] ?? '').toString();
                            final tipo = (not['tipo'] ?? '').toString().toLowerCase().trim();
                            final titolo = (not['titolo'] ?? '').toString().toLowerCase();
                            final messaggio = (not['messaggio'] ?? '').toString().toLowerCase();
                            final stato = (not['stato'] ?? '').toString().toLowerCase().trim();
                            final bool isLetto = not['letto'] == true;
                            final bool haGiaVotato = not['haGiaVotato'] == true;
                            final bool votazioneChiusa = not['votazioneChiusa'] == true;
                            final String votoEspresso = (not['votoEspresso'] ?? '').toString();
                            final String esitoVotazione = (not['esitoVotazione'] ?? '').toString();

                            final bool isSelected = _selectedNotificationIds.contains(notId);

                            // Notifiche del VAR
                            final String varId = (not['varId'] ?? not['idRichiestaVar'] ?? not['richiestaVarId'] ?? (not['data'] is Map ? not['data']['varId'] : null) ?? '').toString().trim();
                            final bool isVarGiudice = (tipo == 'var_richiesta_giudice' ||
                                tipo == 'var_giudice' ||
                                tipo == 'richiesta_var' ||
                                tipo.contains('giudice')) && varId.isNotEmpty;
                            final bool isVarTestimone = (tipo == 'var_testimone' || tipo.contains('testimone')) && varId.isNotEmpty;
                            final bool isVarEsito = tipo == 'var_esito' || tipo.contains('var_esito');
                            final bool isVarRelated = isVarGiudice || isVarTestimone || isVarEsito;

                            // Notifiche ciclo di vita evento (-10 minuti, conclusione, risposta invito, uscita partecipante)
                            final bool isEventoInScadenza = tipo == 'evento_in_scadenza';
                            final bool isEventoConcluso = tipo == 'evento_concluso';
                            final bool isEventoInfoUpdate =
                                tipo == 'risposta_invito' || tipo == 'info_evento' || tipo == 'evento_annullato';
                            final bool isEventoLifecycle =
                                isEventoInScadenza || isEventoConcluso || isEventoInfoUpdate;
                            bool isLinkedEventAlreadyEnded = false;
                            if (isEventoInScadenza) {
                              final String evSt = (not['eventoStato'] ?? '').toString().toLowerCase();
                              final String evIdCheck = (not['eventoId'] ?? '').toString().trim().toLowerCase();
                              if (evSt == 'concluso' || evSt == 'annullato') {
                                isLinkedEventAlreadyEnded = true;
                              } else if (evIdCheck.isNotEmpty) {
                                for (final e in _apiService.eventi) {
                                  if (e.id.toLowerCase() == evIdCheck || e.titolo.toLowerCase() == evIdCheck) {
                                    if (e.isConcluso ||
                                        e.stato.toLowerCase() == 'concluso' ||
                                        e.stato.toLowerCase() == 'annullato') {
                                      isLinkedEventAlreadyEnded = true;
                                    }
                                    break;
                                  }
                                }
                              }
                            }
                            final bool hasLinkedEventId = (not['eventoId'] ?? '').toString().trim().isNotEmpty;
                            final bool showEventoLifecycleButton =
                                isEventoLifecycle &&
                                hasLinkedEventId &&
                                !isLetto &&
                                !(isEventoInScadenza && isLinkedEventAlreadyEnded);

                            // 1. Notifica di amicizia
                            final bool isAmicizia = !isEventoLifecycle &&
                                (tipo.contains('amicizia') ||
                                    tipo.contains('amico') ||
                                    titolo.contains('amicizia') ||
                                    messaggio.contains('amicizia') ||
                                    messaggio.contains('amici'));

                            // 2. Notifica di invito evento
                            final bool isInvito = !isEventoLifecycle &&
                                (tipo.contains('invito') ||
                                    titolo.contains('invito') ||
                                    messaggio.contains('invitato') ||
                                    messaggio.contains('partecipare all\'evento'));

                            // 3. Proposta attiva per Votazioni Live (bonus/malus proposto da votare)
                            final bool isProposal = !isEventoLifecycle &&
                                !isVarRelated &&
                                !isAmicizia &&
                                !isInvito &&
                                (tipo == 'proposta_bonus_malus' ||
                                    tipo == 'proposta_votazione' ||
                                    tipo == 'proposta' ||
                                    tipo == 'votazione' ||
                                    titolo.contains('proposta') ||
                                    titolo.contains('votazione') ||
                                    messaggio.contains('ha proposto') ||
                                    messaggio.contains('entra a votare') ||
                                    messaggio.contains('vota') ||
                                    (tipo == 'bonus_malus' && (titolo.contains('proposta') || messaggio.contains('ha proposto') || titolo.contains('votazione') || stato == 'in_attesa')));

                            // 4. Notifica di assegnazione o riassegnazione bonus/malus (punti già assegnati)
                            final bool isAssegnazioneBonusMalus = !isEventoLifecycle &&
                                !isProposal &&
                                !isVarRelated &&
                                !isAmicizia &&
                                !isInvito &&
                                (tipo == 'assegnazione_bonus' ||
                                    tipo == 'assegnazione_malus' ||
                                    tipo == 'bonus_assegnato' ||
                                    tipo == 'malus_assegnato' ||
                                    titolo.contains('assegnat') ||
                                    titolo.contains('ricevuto') ||
                                    messaggio.contains('ha ricevuto') ||
                                    messaggio.contains('assegnato') ||
                                    tipo == 'bonus' ||
                                    tipo == 'malus');

                            // 5. Richiesta in sospeso con opzione ACCETTA / RIFIUTA
                            final bool isPending = !isVarRelated &&
                                !isAssegnazioneBonusMalus &&
                                !isProposal &&
                                (tipo == 'invito' || tipo == 'richiesta_amicizia') &&
                                stato == 'in_attesa';

                            // 6. Etichetta di stato
                            final bool showStatusTag = (!isProposal &&
                                    !isAssegnazioneBonusMalus &&
                                    !titolo.contains('accettat') &&
                                    (tipo == 'invito' || tipo == 'richiesta_amicizia') &&
                                    (stato == 'accettato' || stato == 'rifiutato')) ||
                                (isVarRelated && stato != 'in_attesa');

                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? const Color(0xFF8B6CFF).withValues(alpha: 0.2)
                                    : (isLetto ? const Color(0xFF1B1433) : const Color(0xFF1B1433)),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isSelected
                                      ? const Color(0xFF8B6CFF)
                                      : (!isLetto
                                          ? const Color(0xFFCEFF32).withValues(alpha: 0.8)
                                          : (isPending ? const Color(0xFFCEFF32).withValues(alpha: 0.4) : const Color(0xFF493B73))),
                                  width: isSelected || !isLetto ? 1.5 : 1.0,
                                ),
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onLongPress: () {
                                    setState(() {
                                      _isSelectionMode = true;
                                      _toggleSelection(notId);
                                    });
                                  },
                                  onTap: () {
                                    if (_isSelectionMode) {
                                      _toggleSelection(notId);
                                    } else {
                                      // Se siamo in Da Leggere, tocca per segnare come letta e trasferire in Già Lette (tranne se richiede azione)
                                      if (!isLetto && !isPending && !(isVarGiudice && stato == 'in_attesa') && !(isVarTestimone && stato == 'in_attesa')) {
                                        _segnaComeLetta(notId);
                                      }
                                    }
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            // Checkbox in modalità selezione (Stile Gmail)
                                            if (_isSelectionMode) ...[
                                              Checkbox(
                                                value: isSelected,
                                                activeColor: const Color(0xFF8B6CFF),
                                                checkColor: Colors.white,
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                                                onChanged: (_) => _toggleSelection(notId),
                                              ),
                                              const SizedBox(width: 4),
                                            ],
                                            Expanded(
                                              child: Text(
                                                not['titolo'] ?? 'Notifica',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: GoogleFonts.poppins(
                                                  fontWeight: isLetto ? FontWeight.w600 : FontWeight.bold,
                                                  fontSize: 13.5,
                                                  color: isLetto ? const Color(0xFFE9E5F8) : Colors.white,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            if (!isLetto) ...[
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFCEFF32).withValues(alpha: 0.2),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(color: const Color(0xFFCEFF32), width: 1),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.stars_rounded, size: 11, color: Color(0xFFCEFF32)),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      'NUOVA',
                                                      style: GoogleFonts.poppins(fontSize: 9.5, fontWeight: FontWeight.bold, color: const Color(0xFFCEFF32)),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                            ],
                                            if (showStatusTag) ...[
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                                decoration: BoxDecoration(
                                                  color: (stato == 'accettato' ||
                                                          stato == 'accettata' ||
                                                          stato == 'approvato' ||
                                                          stato == 'approvata' ||
                                                          stato == 'confermato' ||
                                                          stato == 'confermata' ||
                                                          stato == 'convalidato' ||
                                                          stato == 'convalidata')
                                                      ? const Color(0xFF35E08A)
                                                      : const Color(0xFFFF5C6C),
                                                  borderRadius: BorderRadius.circular(8),
                                                ),
                                                child: Text(
                                                  (stato == 'approvata' || stato == 'approvato' || stato == 'convalidata' || stato == 'convalidato')
                                                      ? 'CONVALIDATA'
                                                      : (stato == 'rifiutata' || stato == 'rifiutato' || stato == 'respinta' || stato == 'negato')
                                                          ? 'RESPINTA'
                                                          : stato.toUpperCase(),
                                                  style: GoogleFonts.poppins(fontSize: 9.5, color: Colors.white, fontWeight: FontWeight.bold),
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                            ],
                                            // Tasto eliminazione singola
                                            IconButton(
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(),
                                              icon: const Icon(Icons.close_rounded, color: Color(0xFFAAA1C7), size: 18),
                                              tooltip: 'Elimina notifica',
                                              onPressed: () => _eliminaSingolaNotifica(notId),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 5),
                                        Text(
                                          not['messaggio'] ?? '',
                                          style: GoogleFonts.inter(
                                            fontSize: 12.5,
                                            color: isLetto ? const Color(0xFFAAA1C7) : const Color(0xFFD8D2EE),
                                            height: 1.35,
                                          ),
                                        ),
                                        if (!isLetto && !isPending && !isProposal && !showEventoLifecycleButton && tipo != 'segnalazione_utente' && !(isVarGiudice && stato == 'in_attesa') && !(isVarTestimone && stato == 'in_attesa')) ...[
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Icon(Icons.touch_app_outlined, size: 13, color: const Color(0xFFCEFF32).withValues(alpha: 0.85)),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Tocca per segnare come letta e spostare',
                                                style: GoogleFonts.inter(fontSize: 10.5, color: const Color(0xFFCEFF32).withValues(alpha: 0.85), fontWeight: FontWeight.w500),
                                              ),
                                            ],
                                          ),
                                        ],
                                        if (showEventoLifecycleButton) ...[
                                          const SizedBox(height: 10),
                                          SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton.icon(
                                              onPressed: () {
                                                final evId = (not['eventoId'] ?? '').toString().trim();
                                                _apriEventoDaNotifica(
                                                  notId,
                                                  evId,
                                                  forceRefresh: isEventoConcluso || isEventoInfoUpdate,
                                                );
                                              },
                                              icon: Icon(
                                                isEventoConcluso
                                                    ? Icons.emoji_events_rounded
                                                    : (isEventoInfoUpdate
                                                        ? Icons.event_note_rounded
                                                        : Icons.timer_rounded),
                                                size: 16,
                                                color: isEventoConcluso ? const Color(0xFF100B20) : Colors.white,
                                              ),
                                              label: Text(
                                                isEventoConcluso
                                                    ? '🏆 VEDI CLASSIFICA FINALE & TITOLI'
                                                    : (isEventoInfoUpdate
                                                        ? 'APRI DETTAGLI EVENTO'
                                                        : '⏳ VAI ALL\'EVENTO IN CORSO'),
                                                style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.bold),
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: isEventoConcluso
                                                    ? const Color(0xFFCEFF32)
                                                    : (isEventoInfoUpdate
                                                        ? const Color(0xFF6E10F7)
                                                        : const Color(0xFF24A9E8)),
                                                foregroundColor: isEventoConcluso
                                                    ? const Color(0xFF100B20)
                                                    : Colors.white,
                                                padding: const EdgeInsets.symmetric(vertical: 9),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                              ),
                                            ),
                                          ),
                                        ],
                                        if (isProposal) ...[
                                          const SizedBox(height: 10),
                                          if (haGiaVotato) ...[
                                            InkWell(
                                              onTap: () {
                                                Navigator.pop(context);
                                                if (widget.onNavigateTab != null) {
                                                  widget.onNavigateTab!(2);
                                                }
                                              },
                                              borderRadius: BorderRadius.circular(10),
                                              child: Container(
                                                width: double.infinity,
                                                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF35E08A).withValues(alpha: 0.15),
                                                  borderRadius: BorderRadius.circular(10),
                                                  border: Border.all(color: const Color(0xFF35E08A).withValues(alpha: 0.4)),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    const Icon(Icons.check_circle_outline, color: Color(0xFF35E08A), size: 15),
                                                    const SizedBox(width: 6),
                                                    Text(
                                                      '✓ VOTO GIÀ ESPRESSO${votoEspresso.isNotEmpty ? ' (${votoEspresso.toUpperCase()})' : ''} • VEDI LIVE',
                                                      style: GoogleFonts.poppins(color: const Color(0xFF35E08A), fontSize: 10.5, fontWeight: FontWeight.bold),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ] else if (votazioneChiusa) ...[
                                            Container(
                                              width: double.infinity,
                                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF8177A8).withValues(alpha: 0.15),
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(color: const Color(0xFF8177A8).withValues(alpha: 0.4)),
                                              ),
                                              child: Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  const Icon(Icons.flag_outlined, color: Color(0xFFAAA1C7), size: 15),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    '🏁 VOTAZIONE CONCLUSA${esitoVotazione.isNotEmpty ? ': ${esitoVotazione.toUpperCase()}' : ''}',
                                                    style: GoogleFonts.poppins(color: const Color(0xFFAAA1C7), fontSize: 10.5, fontWeight: FontWeight.bold),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ] else ...[
                                            SizedBox(
                                              width: double.infinity,
                                              child: ElevatedButton.icon(
                                                onPressed: () {
                                                  _segnaComeLetta(notId);
                                                  Navigator.pop(context);
                                                  if (widget.onNavigateTab != null) {
                                                    widget.onNavigateTab!(2);
                                                  }
                                                },
                                                icon: const Icon(Icons.how_to_vote_rounded, size: 15, color: Colors.white),
                                                label: Text(
                                                  '🗳️ VAI A VOTAZIONI LIVE',
                                                  style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.bold),
                                                ),
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: const Color(0xFF8B6CFF),
                                                  foregroundColor: Colors.white,
                                                  padding: const EdgeInsets.symmetric(vertical: 9),
                                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ] else if (isVarGiudice && stato == 'in_attesa') ...[
                                          const SizedBox(height: 10),
                                          SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton.icon(
                                              onPressed: () {
                                                showModalBottomSheet(
                                                  context: context,
                                                  isScrollControlled: true,
                                                  backgroundColor: Colors.transparent,
                                                  builder: (_) => VarDecisionModal(
                                                    varId: varId,
                                                    onResolved: () {
                                                      _caricaNotifiche();
                                                      widget.onRefreshHome();
                                                    },
                                                  ),
                                                );
                                              },
                                              icon: const Text('⚖️', style: TextStyle(fontSize: 14)),
                                              label: Text(
                                                'ESAMINA AL F.E.A.R.',
                                                style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.bold),
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: const Color(0xFF8B6CFF),
                                                foregroundColor: Colors.white,
                                                padding: const EdgeInsets.symmetric(vertical: 9),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                              ),
                                            ),
                                          ),
                                        ] else if (isVarTestimone && stato == 'in_attesa') ...[
                                          const SizedBox(height: 10),
                                          SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton.icon(
                                              onPressed: () {
                                                showModalBottomSheet(
                                                  context: context,
                                                  isScrollControlled: true,
                                                  backgroundColor: Colors.transparent,
                                                  builder: (_) => VarWitnessModal(
                                                    varId: varId,
                                                    onVoted: () {
                                                      _caricaNotifiche();
                                                      widget.onRefreshHome();
                                                    },
                                                  ),
                                                );
                                              },
                                              icon: const Text('🗳️', style: TextStyle(fontSize: 14)),
                                              label: Text(
                                                'VOTA AL F.E.A.R.',
                                                style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.bold),
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: const Color(0xFF55C7FF),
                                                foregroundColor: Colors.white,
                                                padding: const EdgeInsets.symmetric(vertical: 9),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                              ),
                                            ),
                                          ),
                                        ] else if (tipo == 'segnalazione_utente' && !isLetto) ...[
                                          const SizedBox(height: 10),
                                          SizedBox(
                                            width: double.infinity,
                                            child: ElevatedButton.icon(
                                              onPressed: () {
                                                _segnaComeLetta(notId);
                                                Navigator.pop(context);
                                                Navigator.of(context).push(
                                                  MaterialPageRoute(
                                                    builder: (_) => const ProfileView(openModerationOnStart: true),
                                                  ),
                                                );
                                              },
                                              icon: const Icon(Icons.shield_rounded, size: 15, color: Color(0xFF100B20)),
                                              label: Text(
                                                '🛡️ APRI CENTRO MODERAZIONE',
                                                style: GoogleFonts.poppins(fontSize: 11.5, fontWeight: FontWeight.bold),
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: const Color(0xFFFFB547),
                                                foregroundColor: const Color(0xFF100B20),
                                                padding: const EdgeInsets.symmetric(vertical: 9),
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                              ),
                                            ),
                                          ),
                                        ] else if (isPending) ...[
                                          const SizedBox(height: 10),
                                          () {
                                            String evStato = (not['eventoStato'] ?? '').toString().toLowerCase();
                                            final String evDataStr = (not['eventoDataInizio'] ?? '').toString();
                                            DateTime? evDataInizio = evDataStr.isNotEmpty ? DateTime.tryParse(evDataStr) : null;
                                            final String evId = (not['eventoId'] ?? '').toString().trim().toLowerCase();

                                            if ((evStato.isEmpty || evDataInizio == null) && evId.isNotEmpty) {
                                              for (final e in _apiService.eventi) {
                                                if (e.id.toLowerCase() == evId || e.titolo.toLowerCase() == evId) {
                                                  if (evStato.isEmpty) evStato = e.stato.toLowerCase();
                                                  evDataInizio ??= e.data;
                                                  break;
                                                }
                                              }
                                            }

                                            final bool isIscrizioniChiuse = isInvito &&
                                                (evStato == 'in_corso' ||
                                                    evStato == 'concluso' ||
                                                    (evDataInizio != null && DateTime.now().isAfter(evDataInizio)));

                                            if (isIscrizioniChiuse) {
                                              return Container(
                                                width: double.infinity,
                                                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFFF5C6C).withValues(alpha: 0.15),
                                                  borderRadius: BorderRadius.circular(10),
                                                  border: Border.all(color: const Color(0xFFFF5C6C).withValues(alpha: 0.4)),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    const Icon(Icons.timer_off_rounded, color: Color(0xFFFF5C6C), size: 15),
                                                    const SizedBox(width: 6),
                                                    Flexible(
                                                      child: Text(
                                                        '⚠️ ISCRIZIONI CHIUSE: EVENTO GIÀ INIZIATO',
                                                        style: GoogleFonts.poppins(
                                                          color: const Color(0xFFFF5C6C),
                                                          fontSize: 10.5,
                                                          fontWeight: FontWeight.bold,
                                                        ),
                                                        textAlign: TextAlign.center,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            }

                                            if (_respondingNotificaId == notId) {
                                              return Container(
                                                padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 14),
                                                decoration: BoxDecoration(
                                                  color: _respondingAction == 'accetta'
                                                      ? const Color(0xFF35E08A).withValues(alpha: 0.15)
                                                      : const Color(0xFFFF5C6C).withValues(alpha: 0.15),
                                                  borderRadius: BorderRadius.circular(10),
                                                  border: Border.all(
                                                    color: _respondingAction == 'accetta'
                                                        ? const Color(0xFF35E08A)
                                                        : const Color(0xFFFF5C6C),
                                                    width: 1.5,
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    SizedBox(
                                                      width: 14,
                                                      height: 14,
                                                      child: CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        valueColor: AlwaysStoppedAnimation<Color>(
                                                          _respondingAction == 'accetta'
                                                              ? const Color(0xFF35E08A)
                                                              : const Color(0xFFFF5C6C),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      _respondingAction == 'accetta'
                                                          ? '⏳ Accettazione in corso...'
                                                          : '⏳ Rifiuto in corso...',
                                                      style: GoogleFonts.poppins(
                                                        color: _respondingAction == 'accetta'
                                                            ? const Color(0xFF35E08A)
                                                            : const Color(0xFFFF5C6C),
                                                        fontWeight: FontWeight.bold,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            }

                                            return Row(
                                              children: [
                                                Expanded(
                                                  child: ElevatedButton.icon(
                                                    onPressed: _respondingNotificaId != null
                                                        ? null
                                                        : () {
                                                            _segnaComeLetta(notId);
                                                            _rispondi(notId, 'accetta', mittente: not['mittente'], tipo: not['tipo']);
                                                          },
                                                    icon: const Icon(Icons.check_circle_rounded, size: 15, color: Colors.white),
                                                    label: const Text('ACCETTA'),
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: const Color(0xFF35E08A),
                                                      foregroundColor: Colors.white,
                                                      padding: const EdgeInsets.symmetric(vertical: 9),
                                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: ElevatedButton.icon(
                                                    onPressed: _respondingNotificaId != null
                                                        ? null
                                                        : () {
                                                            _segnaComeLetta(notId);
                                                            _rispondi(notId, 'rifiuta', mittente: not['mittente'], tipo: not['tipo']);
                                                          },
                                                    icon: const Icon(Icons.cancel_rounded, size: 15, color: Colors.white),
                                                    label: const Text('RIFIUTA'),
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: const Color(0xFFFF5C6C),
                                                      foregroundColor: Colors.white,
                                                      padding: const EdgeInsets.symmetric(vertical: 9),
                                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          }(),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
        ],
      ),
    );
  }
}
