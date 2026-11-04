// lib/screens/home_page.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/widgets/avatar_widget.dart';
import 'package:prima_app/widgets/sfondo_decorativo.dart';
import 'package:prima_app/services/unical_api_service.dart';
import 'package:prima_app/screens/chat_insegnamento_page.dart';
import 'package:prima_app/screens/modifica_insegnamenti_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _secondary = Color(0xFF1B2A41);
  static const _primary = Color(0xFF7A2E3A);
  static const _violet = Color(0xFF2E1B41); 
  static const _amber = Color(0xFF321F03);
  static const _bg = Color(0xFFFAF6F0);
  static const _textDark = Color(0xFF1E293B);
  static const _textMuted = Color(0xFF64748B);
  static const _hairline = Color(0xFFE2E8F0);

  // Lista di colori che usiamo ciclicamente in base all'anno di corso (1°, 2°, 3° anno...)
  static const _coloriAnno = [_primary, _violet, _secondary];

  // anno attualmente selezionato nei tab. Si memorizza come numero: 0 = "Altri"
  // (esami senza anno), -1 = nessuna scelta ancora, quindi si parte dal primo anno
  int _annoSelezionato = -1;

  // converte l'anno (che può essere null) nella chiave numerica usata dai tab
  int _chiaveAnno(int? anno) => anno ?? 0;

  /// Quando l'utente clicca sulla card di un insegnamento, _aprichat si occupa di portarlo
  /// dentro la chat specifica di quell'esame. 
  
  /// 1. Usa `idChatInsegnamento` (funzione di chat_insegnamento_page) passando l'ID del corso e i dati dell'insegnamento
  ///    per generare un ID univoco della chat su Firebase.
  /// 2. Spinge sul Navigator la `ChatInsegnamentoPage` passando ID, nome dell'esame e nome del corso.
  void _apriChat(BuildContext context, Map insegnamento, String corso, String corsoId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatInsegnamentoPage(
          chatId: idChatInsegnamento(corsoId, insegnamento as Map<String, dynamic>),
          nomeInsegnamento: (insegnamento['nome'] ?? '').toString(),
          corsoStudi: corso,
        ),
      ),
    );
  }


  /// Permette all'utente di aprire la schermata in cui può aggiungere o rimuovere gli insegnamenti
  /// dal proprio piano di studi. Passiamo alla pagina successiva l'UID dell'utente loggato, 
  /// l'oggetto del corso e la lista attuale degli esami salvati 
  void _apriModifica(
    BuildContext context, {
    required String uid,
    required CorsoStudi corso,
    required String corsoId,
    required dynamic insegnamenti,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ModificaInsegnamentiPage(
          uid: uid,
          corsoId: corsoId,
          corso: corso,
          insegnamentiAttuali: insegnamenti is List ? List.from(insegnamenti) : [],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Recuperiamo l'ID dell'utente attualmente autenticato tramite Firebase Auth.
    // Ci serve per sapere quale documento puntare sul database.
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: _bg,
      // Lo sfondo decorativo avvolge tutto il contenuto della home
      body: SfondoDecorativo(
        child: SafeArea(
          top: false,
          child: uid == null
              ? const SizedBox() // Se per qualsiasi motivo l'utente non è loggato, restituiamo un box vuoto di sicurezza.

              // [MEMO IMPORTANTE]: Usiamo uno StreamBuilder collegato al documento Firestore dell'utente (`Utenti/{uid}`).
              // lo Stream rimane "in ascolto" live: se l'utente aggiunge un esame da un'altra parte o modifica il profilo,
              // la Home si aggiorna istantaneamente senza dover ricaricare la pagina manualmente.
              : StreamBuilder(
                  stream: FirebaseFirestore.instance
                    .collection('Utenti')
                    .doc(uid)
                    .snapshots(),
                  builder: (context, snapshot) {
                    // Controllo di caricamento: se i dati non sono ancora arrivati da Firebase, mostriamo un loader centrato.
                    if (!snapshot.hasData || !snapshot.data!.exists) {
                      return const Center(
                          child: CircularProgressIndicator(color: _primary));
                    }

                    // Estraiamo la mappa dei dati grezzi dal documento Firestore. 
                    // Usiamo un operatore di cast e di fallback (`?? {}`) per evitare crash se qualche campo manca.
                    final data = snapshot.data!.data() ?? {};
                    final nome = (data['nomeUtente'] ?? '').toString();
                    final corso = (data['corsoStudi'] ?? '').toString();
                    final corsoId = (data['corsoStudiCod'] ?? corso).toString();

                    // Ricostruiamo l'oggetto strutturato `CorsoStudi` leggendo i dati salvati nel profilo utente.
                    // Questo oggetto serve quando dobbiamo passare le informazioni del corso alle API o alle pagine di modifica.
                    final corsoObj = CorsoStudi(
                      codice: (data['corsoStudiCod'] ?? '').toString(),
                      cdsId: data['cdsId']?.toString(),
                      nome: corso,
                      tipo: (data['tipoCorso'] ?? '').toString(),
                      dipartimentoId: (data['dipartimentoId'] ?? '').toString(),
                      dipartimentoNome: (data['dipartimento'] ?? '').toString(),
                    );

                    // Gestione sicura dell'avatar personalizzato: se nel documento esiste la chiave 'avatar',
                    // la deserializziamo nell'oggetto `AvatarConfig` per mostrarlo graficamente.
                    AvatarConfig? avatarConfig;
                    if (data.containsKey('avatar') && data['avatar'] != null) {
                      avatarConfig = AvatarConfig.fromJson(
                          data['avatar'] as Map<String, dynamic>);
                    }

                    // Estraiamo la lista degli insegnamenti salvati nel piano di studi dell'utente.
                    final rawInsegnamenti = data['insegnamenti'] ?? [];
                    final insegnamenti = List.from(rawInsegnamenti);

                    // Vogliamo mostrare gli insegnamenti suddivisi per anno (es. 1° anno, 2° anno, 3° anno).
                    // Per farlo, creiamo una mappa di supporto (`perAnno`) dove la chiave è l'anno (int) 
                    // e il valore è una lista di insegnamenti che appartengono a quell'anno.
                    final perAnno = {};
                    for (final i in insegnamenti) {
                      final mappa = i as Map;
                      final anno = mappa['anno'] is int ? mappa['anno'] as int : null;
                      perAnno.putIfAbsent(anno, () => []).add(mappa);
                    }
                    
                    // Estraiamo le chiavi (gli anni) e le ordiniamo in modo crescente (1, 2, 3...).
                    // Se un esame non ha l'anno specificato, lo posizioniamo alla fine (`?? 99`).
                    final anni = perAnno.keys.toList()
                      ..sort((a, b) => (a ?? 99).compareTo(b ?? 99));

                    // Decidiamo quale anno mostrare: quello scelto nei tab, oppure il primo
                    // se la scelta non esiste più (ad esempio dopo aver tolto tutti gli esami di quell'anno).
                    final int selChiave = anni.isEmpty
                        ? -1
                        : (anni.map((a) => _chiaveAnno(a as int?)).contains(_annoSelezionato)
                            ? _annoSelezionato
                            : _chiaveAnno(anni.first as int?));
                    final int? annoCorrente = selChiave == 0 ? null : selChiave;
                    final List esamiAnno = perAnno[annoCorrente] ?? [];

                    // Funzione di comodo richiamata nei vari punti in cui bisogna aprire la pagina di modifica esami.
                    void modifica() => _apriModifica(
                          context,
                          uid: uid,
                          corso: corsoObj,
                          corsoId: corsoId,
                          insegnamenti: insegnamenti,
                        );

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(0, 0, 0, 120),
                      children: [
                        // 1. Barra superiore con avatar e saluto personalizzato
                        _buildTopBar(context, nome, avatarConfig),
                        
                        // 2. Banner centrale che riassume il nome del corso e il conteggio esami
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                          child: _buildBanner(corso, insegnamenti.length),
                        ),
                        
                        // 3. Controllo condizionale: Se l'utente non ha esami, mostriamo lo stato vuoto (Empty State).
                        if (insegnamenti.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: _buildEmptyState(modifica),
                          )
                        else ...[
                          // Se ci sono esami, mostriamo il titolo della sezione con il bottone "Modifica"
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                            child: _buildSectionTitle(modifica),
                          ),
                          
                          // 4. Tab per scegliere l'anno: uno per ogni anno trovato
                          _buildYearTabs(anni, perAnno, selChiave),
                          const SizedBox(height: 18),

                          // 5. Griglia con gli insegnamenti dell'anno selezionato
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: GridView.builder(
                              key: ValueKey(selChiave),
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 14,
                                crossAxisSpacing: 14,
                                childAspectRatio: 0.92,
                              ),
                              itemCount: esamiAnno.length,
                              itemBuilder: (context, index) => _card(
                                context,
                                esamiAnno[index],
                                _colorePerAnno(annoCorrente),
                                corso,
                                corsoId,
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }

  
  /// Prende in input un anno numerico (es. 1, 2, 3) e restituisce un colore coordinato 
  /// pescando dall'array `_coloriAnno` tramite operatore modulo (`%`). 
  /// In questo modo i colori si ripetono ciclicamente se ci sono più di 4 anni.
  Color _colorePerAnno(int? anno) {
    if (anno == null || anno < 1) return _primary;
    return _coloriAnno[(anno - 1) % _coloriAnno.length];
  }

  /// Costruisce la barra in alto nella Home:
  /// - Mostra l'avatar personalizzato dell'utente (o una icona di fallback se non configurato).
  /// - Mostra il nome dell'utente recuperato da Firestore 

  Widget _buildTopBar(
      BuildContext context, String nome, AvatarConfig? avatarConfig) {
    final double topPadding = MediaQuery.of(context).padding.top;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, topPadding + 16, 20, 0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: _hairline, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: _primary.withValues(alpha: 0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: avatarConfig != null
                ? AvatarView(config: avatarConfig, size: 50, circular: true)
                : const CircleAvatar(
                    radius: 25,
                    backgroundColor: Color(0xFFEEF2FF),
                    child: Icon(Icons.person_rounded, size: 28, color: _primary),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bentornato!',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  nome.isEmpty ? 'Studente' : nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: _textDark,
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _hairline),
            ),
            
          ),
        ],
      ),
    );
  }

  /// Banner di riepilogo accademico, mostra il nome del corso di studi scelto 
  /// e il numero totale di esami inseriti 
  Widget _buildBanner(String corso, int numInsegnamenti) {
    final String riepilogo = numInsegnamenti == 0
        ? 'Nessun insegnamento selezionato'
        : '$numInsegnamenti insegnamenti attivi nel piano';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_primary,Color(0xFF2B1101)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF38160A).withValues(alpha: 0.2),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.school_rounded, size: 32, color: Colors.white),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Il tuo Corso di Studi',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  corso.isNotEmpty ? corso : 'Seleziona il corso',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  riepilogo,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Intestazione della sezione esami che contiene il titolo "I miei insegnamenti"
  /// e il pulsante d'azione "Modifica" per aprire la schermata di gestione esami.
  Widget _buildSectionTitle(VoidCallback onModifica) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'I Miei Insegnamenti',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: _textDark,
            letterSpacing: -0.4,
          ),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: _primary,
            elevation: 0,
            side: const BorderSide(color: _hairline),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: onModifica,
          icon: const Icon(Icons.edit_rounded, size: 16),
          label: const Text(
            'Modifica',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  /// Schermata di cortesia (Empty State) mostrata quando l'utente non ha ancora associato
  /// alcun insegnamento al proprio piano di studi, invitandolo a farlo con un bottone dedicato.
  Widget _buildEmptyState(VoidCallback onAggiungi) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _hairline),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Color(0xFFEEF2FF),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.menu_book_rounded, size: 36, color: _primary),
          ),
          const SizedBox(height: 12),
          const Text(
            'Nessun insegnamento nel piano di studi.',
            textAlign: TextAlign.center,
            style: TextStyle(color: _textMuted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            onPressed: onAggiungi,
            child: const Text('Aggiungi insegnamenti', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  /// Fila di tab selezionabili, uno per ogni anno accademico (es. "1° Anno").
  /// Ogni tab ha un badge con il numero di esami di quell'anno; toccandolo
  /// la griglia sotto mostra solo gli insegnamenti di quell'anno.
  Widget _buildYearTabs(List anni, Map perAnno, int selChiave) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: anni.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final int? anno = anni[index] as int?;
          final int chiave = _chiaveAnno(anno);
          final bool selezionato = chiave == selChiave;
          final Color colore = _colorePerAnno(anno);
          final int quanti = perAnno[anno]!.length;

          return GestureDetector(
            onTap: () => setState(() => _annoSelezionato = chiave),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: selezionato ? colore : Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: selezionato ? colore : _hairline,
                  width: 1.3,
                ),
                boxShadow: selezionato
                    ? [
                        BoxShadow(
                          color: colore.withValues(alpha: 0.28),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : [],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    anno != null ? '$anno° Anno' : 'Altri',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: selezionato ? Colors.white : _textDark,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: selezionato
                          ? Colors.white.withValues(alpha: 0.22)
                          : colore.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$quanti',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: selezionato ? Colors.white : colore,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Rappresenta il singolo box esame visualizzato nella griglia.
  /// - Contiene il nome dell'esame 
  /// - Mostra l'indicazione del semestre se disponibile.
  // [MEMO - WIDGET CARD INSEGNAMENTO DECORATA]:
  // Disegna una card moderna e raffinata per ogni insegnamento,
  // con gradiente delicato, bordi rifiniti, badge semestre e pillola d'azione.
  Widget _card(BuildContext context, Map i, Color colore,
      String corso, String corsoId) {
    final String? semestre = i['semestre']?.toString();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colore.withValues(alpha: 0.18), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: colore.withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => _apriChat(context, i, corso, corsoId),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                
                // --- INTESTAZIONE CARD: Icona e Semestre ---
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colore.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.menu_book_rounded, color: colore, size: 20),
                    ),
                    if (semestre != null && semestre.isNotEmpty)
                      Flexible( // <-- AGGIUNTO FLEXIBLE QUI
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                          margin: const EdgeInsets.only(left: 6),
                          decoration: BoxDecoration(
                            color: colore.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: colore.withValues(alpha: 0.2), width: 1),
                          ),
                          child: Text(
                            semestre,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                              color: colore,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                
                // --- NOME DELL'INSEGNAMENTO ---
                Text(
                  (i['nome'] ?? '').toString(),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: _textDark,
                    height: 1.25,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),
                
                // --- AZIONE IN BASSO (Pillola "Apri Gruppo") ---
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Apri Gruppo',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: _textMuted,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: colore,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: colore.withValues(alpha: 0.3),
                            blurRadius: 6,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.arrow_forward_rounded,
                          color: Colors.white, size: 13),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}