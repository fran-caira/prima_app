import 'package:flutter/material.dart';
import 'package:prima_app/services/unical_api_service.dart';
import 'package:prima_app/screens/scelta_insegnamenti_page.dart';


// Permette allo studente di selezionare il proprio dipartimento, il corso di studi
// (filtrato per dipartimento) e l'anno di corso, per poi procedere alla scelta degli insegnamenti.
class CorsoStudiPage extends StatefulWidget {
  final String email;
  final String password;
  final String nomeUtente;
  final Map<String, dynamic>? avatar;

  const CorsoStudiPage({
    super.key,
    required this.email,
    required this.password,
    required this.nomeUtente,
    this.avatar,
  });

  @override
  State<CorsoStudiPage> createState() => _CorsoStudiPageState();
}

class _CorsoStudiPageState extends State<CorsoStudiPage> {
  
  static const Color _primary = Color(0xFF7A2E3A);
  static const Color _fondoPagina = Color(0xFFF4F8F9);
  static const Color _fondoCampo = Color(0xFFFAF8F6);
  static const Color _testoScuro = Color(0xFF2D3748);

  bool _isLoading = true;

  List<CorsoStudi> _tuttiICorsi = [];
  List<Map<String, String>> _dipartimentiList = []; // {'id','nome'}
  List<CorsoStudi> _corsiDisponibili = [];

  String? _selectedDipartimentoId;
  String? _selectedCorsoCod;
  String? _selectedAnno;

  // Download degli insegnamenti appena si sceglie il corso
  Future<List<Map<String, dynamic>>>? _insegnamentiFuture;

  final List<String> _anniCorso = ['1° Anno', '2° Anno', '3° Anno', 'Fuori Corso'];

  @override
  void initState() {
    super.initState();
    _caricaDati();
  }

  /// Effettua la chiamata API per scaricare l'elenco di tutti i corsi di studio
  /// ed estrae la lista unica dei dipartimenti ordinati alfabeticamente.
  Future<void> _caricaDati() async {
    setState(() => _isLoading = true);

    final corsi = await UnicalApiService.fetchCorsi();

    final map = <String, String>{};
    for (final c in corsi) {
      map[c.dipartimentoId] = c.dipartimentoNome;
    }
    final dipartimenti = map.entries
        .map((e) => {'id': e.key, 'nome': e.value})
        .toList()
      ..sort((a, b) => a['nome']!.compareTo(b['nome']!));

    if (!mounted) return;
    setState(() {
      _tuttiICorsi = corsi;
      _dipartimentiList = dipartimenti;
      _isLoading = false;
    });
  }

  /// Restituisce l'oggetto CorsoStudi corrispondente al codice selezionato nella lista
  CorsoStudi? get _corsoSelezionato {
    if (_selectedCorsoCod == null) return null;
    for (final c in _corsiDisponibili) {
      if (c.codice == _selectedCorsoCod) return c;
    }
    return null;
  }

  /// Mostra un messaggio di errore rapido in basso allo schermo.
  static const Color _textMuted = Color(0xFF7A869F);

  void _showError(String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFFFFEBEE),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: Color(0xFFEF4444),
                  size: 30,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Attenzione',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: _testoScuro,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: _textMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text(
                    'Capito',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Valida che tutti i campi siano compilati e naviga verso la schermata successiva
  /// passando i dati personali e accademici dell'utente.
  void _avanti() {
    final corso = _corsoSelezionato;
    if (_selectedDipartimentoId == null || corso == null || _selectedAnno == null) {
      _showError('Seleziona dipartimento, corso di studi e anno.');
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SceltaInsegnamentiPage(
          email: widget.email,
          password: widget.password,
          nomeUtente: widget.nomeUtente,
          avatar: widget.avatar,
          corso: corso,
          annoCorso: _selectedAnno!,
          insegnamentiFuture:
              _insegnamentiFuture ?? UnicalApiService.fetchInsegnamenti(corso),
        ),
      ),
    );
  }

  /// Crea un'intestazione di testo per i campi del form.
  Widget _label(String text) => Text(
        text,
        style: const TextStyle(
            fontWeight: FontWeight.w600, color: _testoScuro, fontSize: 13),
      );

  /// Inserisce un DropdownButton all'interno di un Container con bordo e stile coordinati.
  Widget _dropdown<T>({
    required IconData icon,
    required T? value,
    required String hint,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?>? onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: _fondoCampo,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _primary.withValues(alpha: 0.12), width: 1),
      ),
      child: Row(
        children: [
          Icon(icon, color: _primary, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                value: value,
                hint: Text(hint,
                    style: TextStyle(color: Colors.grey.shade400, fontSize: 13)),
                isExpanded: true,
                dropdownColor: Colors.white,
                borderRadius: BorderRadius.circular(16),
                icon: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade400),
                items: items,
                onChanged: onChanged,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Genera la singola voce testuale per i menu a tendina.
  DropdownMenuItem<T> _item<T>(T value, String text) => DropdownMenuItem<T>(
        value: value,
        child: Text(
          text,
          style: const TextStyle(fontSize: 13, color: _testoScuro),
          overflow: TextOverflow.ellipsis,
        ),
      );

  /// Struttura la pagina gestendo lo stato di caricamento iniziale e l'eventuale errore di rete.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _fondoPagina,
      appBar: AppBar(
        title: const Text(
          'Informazioni Accademiche',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: _primary,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: _primary))
            : _tuttiICorsi.isEmpty
                ? _buildErrore()
                : _buildForm(),
      ),
    );
  }

  /// Mostrato quando il download dei corsi fallisce, offrendo un tasto per riprovare.
  Widget _buildErrore() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Impossibile caricare i corsi di studio.',
                style: TextStyle(color: _testoScuro)),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              onPressed: _caricaDati,
              child: const Text('Riprova'),
            ),
          ],
        ),
      ),
    );
  }

  /// Costruisce l'header con cerchi e la card centrale bianca contenente i menu a tendina.
  Widget _buildForm() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Stack(
        children: [
          // Header a tinta unita con due cerchi decorativi
          ClipRRect(
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(40)),
            child: Container(
              width: double.infinity,
              height: 190,
              color: _primary,
              child: Stack(
                children: [
                  Positioned(
                    top: -40,
                    right: -30,
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -50,
                    left: -40,
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Scegli il tuo Corso di Studio',
                            style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: -0.5)),
                        const SizedBox(height: 6),
                        Text('Compila i campi',
                            style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withValues(alpha: 0.8))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Card del form, sovrapposta all'header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 120, 20, 24),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
                boxShadow: [
                  BoxShadow(
                    color: _primary.withValues(alpha: 0.10),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. DIPARTIMENTO
                  _label('Dipartimento'),
                  const SizedBox(height: 8),
                  _dropdown<String>(
                    icon: Icons.account_balance_outlined,
                    value: _selectedDipartimentoId,
                    hint: 'Seleziona dipartimento...',
                    items: _dipartimentiList
                        .map((d) => _item<String>(d['id']!, d['nome']!))
                        .toList(),
                    onChanged: (v) {
                      setState(() {
                        _selectedDipartimentoId = v;
                        _selectedCorsoCod = null;
                        _insegnamentiFuture = null;
                        _corsiDisponibili = _tuttiICorsi
                            .where((c) => c.dipartimentoId == v)
                            .toList()
                          ..sort((a, b) => a.nome.compareTo(b.nome));
                      });
                    },
                  ),
                  const SizedBox(height: 20),

                  // 2. CORSO DI STUDI (triennali e magistrali)
                  _label('Corso di Studi'),
                  const SizedBox(height: 8),
                  _dropdown<String>(
                    icon: Icons.school_outlined,
                    value: _selectedCorsoCod,
                    hint: _selectedDipartimentoId == null
                        ? 'Prima seleziona un dipartimento'
                        : 'Seleziona corso...',
                    items: _selectedDipartimentoId == null
                        ? <DropdownMenuItem<String>>[]
                        : _corsiDisponibili
                            .map((c) =>
                                _item<String>(c.codice, '${c.nome} (${c.tipo})'))
                            .toList(),
                    onChanged: _selectedDipartimentoId == null
                        ? null
                        : (v) {
                            setState(() {
                              _selectedCorsoCod = v;
                              final corso = _corsoSelezionato;
                              if (corso != null) {
                                _insegnamentiFuture =
                                    UnicalApiService.fetchInsegnamenti(corso);
                              }
                            });
                          },
                  ),
                  const SizedBox(height: 20),

                  // 3. ANNO
                  _label('Anno di Corso'),
                  const SizedBox(height: 8),
                  _dropdown<String>(
                    icon: Icons.calendar_today_outlined,
                    value: _selectedAnno,
                    hint: 'Seleziona anno...',
                    items: _anniCorso.map((a) => _item<String>(a, a)).toList(),
                    onChanged: (v) => setState(() => _selectedAnno = v),
                  ),
                  const SizedBox(height: 32),

                  // Pulsante
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _primary,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26)),
                        elevation: 0,
                      ),
                      onPressed: _avanti,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Avanti',
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 0.3),
                          ),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded,
                              color: Colors.white, size: 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}