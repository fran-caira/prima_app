// lib/widgets/visibilita_profilo.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// Definisce cosa vedono gli altri studenti del tuo profilo quando non hai ancora scelto impostazioni personalizzate.
// Nome e avatar rimangono sempre visibili per impostazione di sistema.
const Map<String, bool> kVisibilitaDefault = {
  'bio': true, // Visibilità della biografia
  'dipartimento': true,
  'corsoStudi': true,
  'annoCorso': true,
  'insegnamenti': false,
};

/// Legge le impostazioni di visibilità dal documento utente su Firestore, completando
/// automaticamente con i valori di default quelli mancanti (utile per gli utenti già registrati).
Map<String, bool> leggiVisibilita(Map<String, dynamic> userData) {
  final out = Map<String, bool>.from(kVisibilitaDefault);
  final raw = userData['visibilita'];
  if (raw is Map) {
    for (final k in out.keys.toList()) {
      final v = raw[k];
      if (v is bool) out[k] = v;
    }
  }
  return out;
}

// Card interattiva per il proprio profilo: mostra gli interruttori (Switch) per scegliere cosa mostrare agli altri.
// Salva le preferenze in tempo reale su Firestore al percorso `Utenti/{uid}.visibilita`.
class VisibilitaCard extends StatefulWidget {
  final String uid;
  final Map<String, bool> iniziale;

  const VisibilitaCard({super.key, required this.uid, required this.iniziale});

  @override
  State<VisibilitaCard> createState() => _VisibilitaCardState();
}

class _VisibilitaCardState extends State<VisibilitaCard> {
  static const Color _primary = Color(0xFF7A2E3A);
  static const Color _salvia = Color(0xFF6F8F72);
  static const Color _rose = Color(0xFFA8657A);
  static const Color _amber = Color(0xFFC98A1B);
  static const Color _bg = Color(0xFFFAF6F0);
  static const Color _cyan = Color(0xFF16616E);
  static const Color _violet = Color(0xFF46348F);
  static const Color _textDark = Color(0xFF2D3748);
  static const Color _textMuted = Color(0xFF7A869F);
  static const Color _hairline = Color(0xFFE2E8F0);

  late final Map<String, bool> _vis = Map<String, bool>.from(widget.iniziale);

  /// Modifica localmente lo stato del toggle e aggiorna il database Firestore in modo mirato.
  Future<void> _cambia(String chiave, bool valore) async {
    final precedente = _vis[chiave] ?? false;
    setState(() => _vis[chiave] = valore);
    try {
      await FirebaseFirestore.instance
          .collection('Utenti')
          .doc(widget.uid)
          .update({'visibilita.$chiave': valore});
    } catch (e) {
      if (!mounted) return;
      setState(() => _vis[chiave] = precedente);
    }
  }

  /// Costruisce una riga con icona colorata, titolo descrittivo e switch interattivo.
  Widget _opzione(String chiave, IconData icon, String titolo, Color colore) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: colore.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 20, color: colore),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              titolo,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: _textDark,
              ),
            ),
          ),
          Switch(
            value: _vis[chiave] ?? false,
            activeThumbColor: _primary,
            onChanged: (v) => _cambia(chiave, v),
          ),
        ],
      ),
    );
  }

  /// Assembla la card bianca con bordo, ombra, intestazione e l'elenco completo di tutte le opzioni di privacy.
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: _hairline),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.05),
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
                decoration: BoxDecoration(
                  color: _rose,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'Cosa vedono gli altri',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: _textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Nome e avatar sono sempre visibili. Scegli quali altre informazioni mostrare agli altri studenti.',
            style: TextStyle(fontSize: 12.5, color: _textMuted, height: 1.35, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          _opzione('bio', Icons.format_quote_rounded, 'Biografia', _amber), // Opzione Bio
          _opzione('dipartimento', Icons.business_rounded, 'Dipartimento', _primary),
          _opzione('corsoStudi', Icons.school_rounded, 'Corso di studi', _violet),
          _opzione('annoCorso', Icons.calendar_today_rounded, 'Anno di corso', _cyan),
          _opzione('insegnamenti', Icons.menu_book_rounded, 'I miei insegnamenti', _rose),
        ],
      ),
    );
  }
}