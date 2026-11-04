// lib/screens/profile_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/auth.dart';
import 'package:prima_app/screens/auth_page.dart';
import 'package:prima_app/screens/crea_avatar_page.dart';
import 'package:prima_app/screens/crediti_page.dart';
import 'package:prima_app/widgets/avatar_widget.dart';
import 'package:prima_app/widgets/visibilita_profilo.dart';

// Gestisce la visualizzazione e la modifica del profilo dell'utente loggato,
// incluse le informazioni accademiche, le abitudini di studio e la privacy.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const Color _primaryColor = Color(0xFF7A2E3A);
  static const Color _cyan = Color(0xFF1B2A41);
  static const Color _violet = Color(0xFF2E1B41);
  static const Color _amber = Color(0xFFFFA726);
  static const Color _backgroundColor = Color(0xFFFAF6F0);
  static const Color _textDark = Color(0xFF2D3748);
  static const Color _textMuted = Color(0xFF7A869F);
  static const Color _hairline = Color(0xFFE2E8F0);
  static const Color _danger = Color(0xFFEF4444);

  bool _isEditing = false;
  bool _saving = false;

  final TextEditingController _dipartimentoController = TextEditingController();
  final TextEditingController _corsoController = TextEditingController();
  final TextEditingController _annoController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  
  List<String> _abitudini = [];
  bool _controllersInitialized = false;

  late Future<DocumentSnapshot> _userFuture;

  @override
  void initState() {
    super.initState();
    _userFuture = _getUserFuture();
  }

  @override
  void dispose() {
    _dipartimentoController.dispose();
    _corsoController.dispose();
    _annoController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  // Popola i campi di testo con i dati prelevati da Firestore una sola volta all'avvio.
  void _inizializzaController(Map<String, dynamic> data) {
    if (!_controllersInitialized) {
      _dipartimentoController.text = data['dipartimento'] ?? '';
      _corsoController.text = data['corsoStudi'] ?? '';
      _annoController.text = data['annoCorso'] ?? '';
      _bioController.text = data['bio'] ?? '';
      
      if (data['abitudiniStudio'] is List) {
        _abitudini = List<String>.from(data['abitudiniStudio']);
      } else {
        _abitudini = [];
      }
      _controllersInitialized = true;
    }
  }

  // Recupera il documento Firestore associato all'utente attualmente autenticato.
  Future<DocumentSnapshot> _getUserFuture() {
    final User? currentUser = Auth().currentUser;
    if (currentUser != null) {
      return FirebaseFirestore.instance
          .collection('Utenti')
          .doc(currentUser.uid)
          .get(const GetOptions(source: Source.server));
    }
    throw Exception("Nessun utente loggato");
  }

  
  // Apre la schermata di creazione/modifica dell'avatar e aggiorna Firestore se viene salvata una nuova configurazione.
  Future<void> _editOrCreateAvatar(AvatarConfig? currentConfig) async {
    final User? currentUser = Auth().currentUser;
    if (currentUser == null) return;

    final AvatarConfig? newConfig = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreaAvatarPage(initialConfig: currentConfig),
      ),
    );

    if (newConfig != null) {
      try {
        await FirebaseFirestore.instance
            .collection('Utenti')
            .doc(currentUser.uid)
            .update({
          'avatar': newConfig.toJson(),
        });
        setState(() {
          _userFuture = _getUserFuture(); // Ricarica solo l'avatar se viene modificato
        });
      } catch (e) {
        // Gestione silenziosa
      }
    }
  }

  // Esegue l'update sul documento Firestore con i nuovi valori inseriti nei campi di testo e nelle liste.
  Future<void> _salvaModifiche(String uid) async {
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.collection('Utenti').doc(uid).update({
        'dipartimento': _dipartimentoController.text.trim(),
        'corsoStudi': _corsoController.text.trim(),
        'annoCorso': _annoController.text.trim(),
        'bio': _bioController.text.trim(),
        'abitudiniStudio': _abitudini,
      });

      setState(() => _isEditing = false);
    } catch (e) {
      // Gestione silenziosa
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // Mostra un dialog interattivo per aggiungere nuove abitudini di studio personalizzate o tramite suggerimenti rapidi.
  void _mostraAggiungiAbitudineDialog() {
    final TextEditingController customController = TextEditingController();
    final List<String> abitudiniTemporanee = List.from(_abitudini);
    
    final List<String> suggerimenti = [
      'Sessioni serali',
      'Sessioni mattutine',
      'Sessioni pomeridiane',
      'Ambiente silenzioso',
      'Ambiente rumoroso',
      'In grandi gruppi',
      'Con poche persone',
    ];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              title: const Text('Aggiungi abitudine di studio', style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w900, color: _textDark)),
              content: SizedBox(
                width: double.maxFinite,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: customController,
                        style: const TextStyle(fontSize: 14, color: _textDark),
                        decoration: InputDecoration(
                          hintText: 'Scrivi abitudine personalizzata...',
                          hintStyle: TextStyle(color: _textMuted.withValues(alpha: 0.7), fontSize: 13),
                          filled: true,
                          fillColor: _backgroundColor,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text('Oppure scegli dai suggerimenti:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _textMuted)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: suggerimenti.map((suggerimento) {
                          final giaPresente = abitudiniTemporanee.contains(suggerimento);
                          return FilterChip(
                            label: Text(suggerimento, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: giaPresente ? _primaryColor : _textDark)),
                            selected: giaPresente,
                            selectedColor: _primaryColor.withValues(alpha: 0.15),
                            backgroundColor: _backgroundColor,
                            checkmarkColor: _primaryColor,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: giaPresente ? _primaryColor.withValues(alpha: 0.4) : _hairline)),
                            onSelected: (selezionato) {
                              setDialogState(() {
                                if (selezionato) {
                                  if (!abitudiniTemporanee.contains(suggerimento)) abitudiniTemporanee.add(suggerimento);
                                } else {
                                  abitudiniTemporanee.remove(suggerimento);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annulla', style: TextStyle(color: _textMuted, fontWeight: FontWeight.bold)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  ),
                  onPressed: () {
                    final text = customController.text.trim();
                    if (text.isNotEmpty && !abitudiniTemporanee.contains(text)) {
                      abitudiniTemporanee.add(text);
                    }
                    setState(() {
                      _abitudini = abitudiniTemporanee;
                    });
                    Navigator.pop(context);
                  },
                  child: const Text('Aggiungi', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // Costruisce l'interfaccia della pagina gestendo lo stato di autenticazione, la AppBar reattiva
  // e il caricamento asincrono tramite FutureBuilder.
  @override
  Widget build(BuildContext context) {
    final User? currentUser = Auth().currentUser;

    if (currentUser == null) {
      return const Scaffold(
        body: Center(child: Text("Nessun utente loggato.")),
      );
    }

    final String emailUtente = currentUser.email ?? 'Non disponibile';

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          title: const Text.rich(
          TextSpan(
            children: [
              TextSpan(text: 'Profilo'),
              TextSpan(text: '.', style: TextStyle(color: _amber)),
            ],
          ),
          style: TextStyle(
            color: _hairline,
            fontWeight: FontWeight.w900,
            fontSize: 32,
            letterSpacing: -1,
          ),
        ),
          backgroundColor: _primaryColor,
          elevation: 0,
          centerTitle: true,
          actions: [
            if (_isEditing)
              TextButton.icon(
                onPressed: _saving ? null : () => _salvaModifiche(currentUser.uid),
                icon: _saving 
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_rounded, color: Colors.white, size: 20),
                label: const Text('Salva', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              )
            else
              IconButton(
                icon: const Icon(Icons.edit_rounded, color: Colors.white),
                tooltip: 'Modifica',
                onPressed: () {
                  setState(() {
                    _isEditing = true;
                  });
                },
              ),
          ],
        ),
        body: FutureBuilder<DocumentSnapshot>(
          future: _userFuture, // Usa il Future memorizzato per evitare ricaricamenti continui
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting && !_controllersInitialized) {
              return const Center(child: CircularProgressIndicator(color: _primaryColor));
            }

            if (snapshot.hasData && snapshot.data!.exists) {
              final userData = snapshot.data!.data() as Map<String, dynamic>;
              _inizializzaController(userData);
            }

            final Map<String, dynamic> userData = snapshot.hasData && snapshot.data!.exists 
                ? (snapshot.data!.data() as Map<String, dynamic>) 
                : {};

            final String nome = userData['nomeUtente'] ?? 'Studente';
            AvatarConfig? avatarConfig;
            if (userData.containsKey('avatar') && userData['avatar'] != null) {
              avatarConfig = AvatarConfig.fromJson(userData['avatar'] as Map<String, dynamic>);
            }

            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                children: [
                  _buildHeader(context, nome, avatarConfig),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 120),
                    child: Column(
                      children: [

                        _buildSectionCard(
                          title: 'Informazioni Accademiche',
                          accent: _primaryColor,
                          children: [
                            _isEditing
                                ? Column(
                                    children: [
                                      _buildInfoRow(Icons.email_rounded, 'Email (Visibile solo a te)', emailUtente, _violet),
                                      const SizedBox(height: 16),
                                      _buildEditableRow('Dipartimento', _dipartimentoController, Icons.business_rounded),
                                      const SizedBox(height: 14),
                                      _buildEditableRow('Corso di Studi', _corsoController, Icons.school_rounded),
                                      const SizedBox(height: 14),
                                      _buildEditableRow('Anno di Corso', _annoController, Icons.calendar_today_rounded),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      _buildInfoRow(Icons.email_rounded, 'Email (Visibile solo a te)', emailUtente, _cyan),
                                      const SizedBox(height: 16),
                                      _buildInfoRow(Icons.business_rounded, 'Dipartimento', _dipartimentoController.text, _primaryColor),
                                      const SizedBox(height: 16),
                                      _buildInfoRow(Icons.school_rounded, 'Corso di Studi', _corsoController.text, _primaryColor),
                                      const SizedBox(height: 16),
                                      _buildInfoRow(Icons.calendar_today_rounded, 'Anno di Corso', _annoController.text, _primaryColor),
                                    ],
                                  ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        //abitudini di studio
                        _buildSectionCard(
                          title: 'Abitudini di Studio',
                          accent: _amber,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_abitudini.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.only(bottom: 12),
                                    child: Text(
                                      'Nessuna abitudine aggiunta. Tocca il tasto sotto per inserirne una.',
                                      style: TextStyle(fontSize: 13, color: _textMuted),
                                    ),
                                  ),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    ..._abitudini.map((abitudine) {
                                      return Chip(
                                        label: Text(abitudine, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: _textDark)),
                                        backgroundColor: _amber.withValues(alpha: 0.12),
                                        deleteIcon: _isEditing ? const Icon(Icons.close, size: 16) : null,
                                        onDeleted: _isEditing
                                            ? () {
                                                setState(() {
                                                  _abitudini.remove(abitudine);
                                                });
                                              }
                                            : null,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: _amber.withValues(alpha: 0.3))),
                                      );
                                    }),
                                    
                                    ActionChip(
                                      avatar: const Icon(Icons.add, size: 16, color: _primaryColor),
                                      label: const Text('Aggiungi', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: _primaryColor)),
                                      backgroundColor: _primaryColor.withValues(alpha: 0.1),
                                      onPressed: _mostraAggiungiAbitudineDialog,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: _primaryColor.withValues(alpha: 0.3))),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),

                    
                        VisibilitaCard(
                          uid: currentUser.uid,
                          iniziale: leggiVisibilita(userData),
                        ),
                        const SizedBox(height: 32),
                                                // pulsante per aprire la pagina dei crediti e delle licenze
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: _primaryColor.withValues(alpha: 0.06),
                              side: const BorderSide(color: _primaryColor, width: 1.5),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(26),
                              ),
                              foregroundColor: _primaryColor,
                            ),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (context) => const CreditiPage()),
                            ),
                            icon: const Icon(Icons.info_outline_rounded, size: 20),
                            label: const Text(
                              'Crediti e licenze',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: _danger.withValues(alpha: 0.06),
                              side: const BorderSide(color: _danger, width: 1.5),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(26),
                              ),
                              foregroundColor: _danger,
                            ),
                            onPressed: () async {
                              await Auth().signOut();
                              if (context.mounted) {
                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(builder: (context) => const AuthPage()),
                                  (route) => false,
                                );
                              }
                            },
                            icon: const Icon(Icons.logout_rounded, size: 20),
                            label: const Text(
                              'Esci dall\'account',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // Disegna la parte superiore con il blocco colorato, l'avatar interattivo,
  // il nome utente e il campo bio (modificabile o statico).
  // [MEMO - HEADER PROFILO CON GRAFICHE]:
// Disegna l'intestazione superiore con il blocco colorato, cerchi decorativi di sfondo,
// l'avatar interattivo, il nome utente e il campo bio (modificabile o statico).
Widget _buildHeader(BuildContext context, String nome, AvatarConfig? avatarConfig) {
  return SizedBox(
    width: double.infinity,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        // Sfondo blu principale con bordo inferiore sfumato
        Container(
          width: double.infinity,
          height: 140,
          decoration: BoxDecoration(
            color: _primaryColor,
            border: Border(
              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.15), width: 1.5),
            ),
          ),
        ),
        
        // --- GRAFICHE / CERCHI DECORATIVI DI SFONDO ---
        Positioned(
          top: -30,
          right: -20,
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.07),
            ),
          ),
        ),
        Positioned(
          top: 40,
          left: -40,
          child: Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _cyan.withValues(alpha: 0.20),
            ),
          ),
        ),
        

        Padding(
          padding: const EdgeInsets.fromLTRB(24, 85, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Stack(
                    children: [
                      GestureDetector(
                        onTap: () => _editOrCreateAvatar(avatarConfig),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: avatarConfig != null
                              ? AvatarView(config: avatarConfig, size: 92, circular: true)
                              : const CircleAvatar(
                                  radius: 46,
                                  backgroundColor: Color(0xFFEEF2FF),
                                  child: Icon(Icons.person_rounded, size: 48, color: _primaryColor),
                                ),
                        ),
                      ),
                      Positioned(
                        bottom: 2,
                        right: 2,
                        child: GestureDetector(
                          onTap: () => _editOrCreateAvatar(avatarConfig),
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: _amber,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2.5),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(Icons.edit_rounded, size: 14, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                nome.isNotEmpty ? nome : 'Studente',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                  color: _textDark,
                  letterSpacing: -0.4,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 6),
              if (_isEditing)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Material(
                    color: Colors.transparent,
                    child: TextField(
                      controller: _bioController,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => FocusScope.of(context).unfocus(),
                      style: const TextStyle(fontSize: 13.5, color: _textDark, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'Scrivi una breve bio...',
                        hintStyle: TextStyle(color: _textMuted.withValues(alpha: 0.7), fontSize: 13),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: _hairline)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: _hairline)),
                        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: _primaryColor, width: 1.5)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                    ),
                  ),
                )
              else
                Text(
                  _bioController.text.isNotEmpty ? _bioController.text : 'Nessuna bio inserita.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _bioController.text.isNotEmpty ? _textDark : _textMuted,
                    height: 1.3,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}


  // Widget contenitore standardizzato con bordo colorato laterale per raggruppare i contenuti.
  Widget _buildSectionCard({required String title, required Color accent, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _hairline),
        boxShadow: [
          BoxShadow(
            color: _primaryColor.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 18,
                decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(4)),
              ),
              const SizedBox(width: 10),
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: _textDark)),
            ],
          ),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    );
  }

  // Mostra una riga di dettaglio non modificabile con icona e etichetta.
  Widget _buildInfoRow(IconData icon, String label, String value, Color accent) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
          child: Icon(icon, size: 22, color: accent),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11.5, color: _textMuted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(value.isNotEmpty ? value : 'Non specificato', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: _textDark)),
            ],
          ),
        ),
      ],
    );
  }

  // Crea un TextField stilizzato per permettere la modifica diretta dei dati utente.
  Widget _buildEditableRow(String label, TextEditingController controller, IconData icon) {
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.next,
      style: const TextStyle(fontSize: 14, color: _textDark, fontWeight: FontWeight.w700),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: _textMuted, fontSize: 13, fontWeight: FontWeight.w600),
        prefixIcon: Icon(icon, color: _primaryColor, size: 22),
        filled: true,
        fillColor: _backgroundColor,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: _hairline)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: _hairline)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: _primaryColor, width: 1.5)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}