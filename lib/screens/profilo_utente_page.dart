import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/screens/chat_page.dart';
import 'package:prima_app/widgets/avatar_widget.dart';
import 'package:prima_app/widgets/visibilita_profilo.dart';

// Profilo di un altro utente che mostra solo ciò che l'utente ha scelto di
// rendere visibile (Utenti/{uid}.visibilita). Se uid è il proprio, mostra
// un'anteprima di come ti vedono gli altri.
class ProfiloUtentePage extends StatelessWidget {
  static const Color _primary = Color(0xFF2F5BEA);
  static const Color _cyan = Color(0xFF14B8D4);
  static const Color _violet = Color(0xFF7C5CFC);
  static const Color _amber = Color(0xFFFFA726);
  static const Color _bg = Color(0xFFF4F7FF);
  static const Color _textDark = Color(0xFF1F2A44);
  static const Color _textMuted = Color(0xFF7A869F);

  // stessi colori per anno usati nella home
  static const List<Color> _coloriAnno = [_primary, _violet, _cyan, _amber];

  static const LinearGradient _headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF3B7BF2), Color(0xFF5B9BFF), Color(0xFF86C1FF)],
  );

  final String uid;
  final String nomeFallback;
  // false quando si arriva dalla chat privata con la stessa persona
  final bool mostraMessaggio;

  const ProfiloUtentePage({
    super.key,
    required this.uid,
    this.nomeFallback = 'Studente',
    this.mostraMessaggio = true,
  });

  /// Ascolta in tempo reale le modifiche al documento Firestore dell'utente (`Utenti/{uid}`)
  /// per aggiornare dinamicamente il profilo in base ai dati e alle impostazioni di visibilità.
  @override
  Widget build(BuildContext context) {
    final bool isMio = uid == FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: _bg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream:
            FirebaseFirestore.instance.collection('Utenti').doc(uid).snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData && !snapshot.hasError) {
            return const Center(
                child: CircularProgressIndicator(color: _primary));
          }
          if (snapshot.hasError || !(snapshot.data?.exists ?? false)) {
            return const Center(
              child: Text('Impossibile caricare il profilo.',
                  style: TextStyle(color: _textMuted)),
            );
          }
          final data = snapshot.data!.data() ?? {};
          return _buildContenuto(context, data, isMio);
        },
      ),
    );
  }

  /// Estrae i campi del profilo (biografia, dipartimento, corso, anno, insegnamenti)
  /// e filtra cosa mostrare verificando le preferenze di privacy dell'utente (`leggiVisibilita`).
  Widget _buildContenuto(
      BuildContext context, Map<String, dynamic> data, bool isMio) {
    final String nome = (data['nomeUtente'] ?? nomeFallback).toString();
    final vis = leggiVisibilita(data);

    AvatarConfig? avatarConfig;
    if (data['avatar'] is Map) {
      avatarConfig =
          AvatarConfig.fromJson(Map<String, dynamic>.from(data['avatar']));
    }

    final String bio = (data['bio'] ?? '').toString(); 
    final String dipartimento = (data['dipartimento'] ?? '').toString();
    final String corso = (data['corsoStudi'] ?? '').toString();
    final String anno = (data['annoCorso'] ?? '').toString();

    final insegnamenti = (data['insegnamenti'] is List)
        ? (data['insegnamenti'] as List)
            .whereType()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : [];

    final righeAccademiche = <Widget>[];
    void aggiungi(Widget riga) {
      if (righeAccademiche.isNotEmpty) {
        righeAccademiche.add(const SizedBox(height: 16));
      }
      righeAccademiche.add(riga);
    }

    // se l'utente ha scelto di renderle visibili e non sono vuote, allora aggiungo:
    if (vis['bio']! && bio.isNotEmpty) {
      aggiungi(_riga(Icons.format_quote_rounded, 'Biografia', bio, _amber));
    }
    if (vis['dipartimento']! && dipartimento.isNotEmpty) {
      aggiungi(_riga(
          Icons.business_rounded, 'Dipartimento', dipartimento, _primary));
    }
    if (vis['corsoStudi']! && corso.isNotEmpty) {
      aggiungi(_riga(Icons.school_rounded, 'Corso di Studi', corso, _violet));
    }
    if (vis['annoCorso']! && anno.isNotEmpty) {
      aggiungi(
          _riga(Icons.calendar_today_rounded, 'Anno di Corso', anno, _cyan));
    }

    final mostraInsegnamenti = vis['insegnamenti']! && insegnamenti.isNotEmpty;
    final nienteDaMostrare = righeAccademiche.isEmpty && !mostraInsegnamenti;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        children: [
          _buildHeader(context, nome, avatarConfig, isMio),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
            child: Column(
              children: [
                if (isMio) ...[
                  _buildAnteprima(),
                  const SizedBox(height: 16),
                ],
                if (righeAccademiche.isNotEmpty) ...[
                  _card('Informazioni', _primary, righeAccademiche), 
                  const SizedBox(height: 20),
                ],
                if (mostraInsegnamenti)
                  _card('Insegnamenti', _violet, [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children:
                          insegnamenti.map((i) => _chipInsegnamento(i)).toList(),
                    ),
                  ]),
                if (nienteDaMostrare) _buildNienteDaMostrare(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Disegna la testata colorata con gradiente, avatar personalizzato dell'utente e il nome utente
  Widget _buildHeader(BuildContext context, String nome,
      AvatarConfig? avatarConfig, bool isMio) {
    final double topPadding =
        MediaQuery.of(context).padding.top + kToolbarHeight;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: _headerGradient,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(40),
          bottomRight: Radius.circular(40),
        ),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.30),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(40),
          bottomRight: Radius.circular(40),
        ),
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              top: -40,
              right: -30,
              child: _cerchio(140, Colors.white.withValues(alpha: 0.08)),
            ),
            Positioned(
              top: 90,
              left: -50,
              child: _cerchio(110, _cyan.withValues(alpha: 0.18)),
            ),
            Positioned(
              bottom: -30,
              right: 40,
              child: _cerchio(90, _violet.withValues(alpha: 0.20)),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, topPadding + 4, 20, 28),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: avatarConfig != null
                        ? AvatarView(
                            config: avatarConfig, size: 104, circular: true)
                        : const CircleAvatar(
                            radius: 52,
                            backgroundColor: Color(0xFFE8EEFF),
                            child: Icon(Icons.person_rounded,
                                size: 54, color: _primary),
                          ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    nome,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 0.2,
                    ),
                  ),
                  if (mostraMessaggio && !isMio) ...[
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: _primary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24)),
                      ),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              ChatPage(receiverId: uid, receiverName: nome),
                        ),
                      ),
                      icon: const Icon(Icons.chat_bubble_rounded, size: 18),
                      label: const Text('Scrivi un messaggio',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Helper geometrico per creare sfondi circolari sfumati nell'header.
  Widget _cerchio(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }

  // Mostrato solo quando guardi il tuo stesso profilo da questa pagina.
  Widget _buildAnteprima() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.visibility_rounded, size: 18, color: _amber),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Anteprima: così gli altri studenti vedono il tuo profilo. Puoi cambiare cosa mostrare dalla scheda Profilo.',
              style: TextStyle(fontSize: 12.5, color: _textDark, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }


  /// Mostrato quando l'utente ha impostato la privacy nascondendo tutte le informazioni.
  Widget _buildNienteDaMostrare() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: const Column(
        children: [
          Icon(Icons.lock_outline_rounded, size: 34, color: _textMuted),
          SizedBox(height: 10),
          Text(
            'Questo studente non ha condiviso altre informazioni.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _textMuted, height: 1.4),
          ),
        ],
      ),
    );
  }

  /// Card bianca con barra laterale colorata per raggruppare sezioni omogenee.
  Widget _card(String titolo, Color accent, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 5,
                height: 20,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                titolo,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    );
  }

  /// Costruisce una riga con icona stilizzata, etichetta e valore testuale.
  Widget _riga(IconData icon, String label, String value, Color accent) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(icon, size: 22, color: accent),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontSize: 12,
                      color: _textMuted,
                      fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: _textDark,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Crea un badge dinamico basato sull'anno di corso dell'insegnamento.
  Widget _chipInsegnamento(Map<String, dynamic> i) {
    final anno = i['anno'];
    final Color colore = (anno is int && anno >= 1)
        ? _coloriAnno[(anno - 1) % _coloriAnno.length]
        : _primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colore.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colore.withValues(alpha: 0.30)),
      ),
      child: Text(
        (i['nome'] ?? '').toString(),
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: colore,
        ),
      ),
    );
  }
}