import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

// Pagina "Crediti e licenze" dell'app.
// Contiene: attribuzione degli avatar (CC BY 4.0), crediti della mappa,
// servizi utilizzati e l'elenco automatico delle licenze dei pacchetti.
class CreditiPage extends StatelessWidget {
  const CreditiPage({super.key});

  // stessi colori usati nel resto dell'app
  static const Color _paper = Color(0xFFF7F5F0);
  static const Color _ink = Color(0xFF14181F);
  static const Color _primary = Color(0xFF7A2E3A);
  static const Color _muted = Color(0xFF80857E);
  static const Color _hairline = Color(0xFFE4E1D8);

  // cambia con il nome della tua app
  static const String _nomeApp = 'HUB: Find your mate';

  // apre un link nel browser esterno
  Future<void> _apri(BuildContext context, String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url),
          mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) _errore(context);
    } catch (_) {
      if (context.mounted) _errore(context);
    }
  }

  void _errore(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Impossibile aprire il link')),
    );
  }

  // titolo di sezione
  Widget _titolo(String testo) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
      child: Text(
        testo.toUpperCase(),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: _ink.withValues(alpha: 0.7),
        ),
      ),
    );
  }

  // riquadro bianco con bordo sottile
  Widget _card(List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _testo(String t) {
    return Text(t,
        style: const TextStyle(fontSize: 13.5, height: 1.45, color: _ink));
  }

  // link cliccabile
  Widget _link(BuildContext context, String etichetta, String url) {
    return InkWell(
      onTap: () => _apri(context, url),
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.open_in_new_rounded, size: 14, color: _primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                etichetta,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // riga con il nome del servizio e a cosa serve
  Widget _servizio(String nome, String uso) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(nome,
                style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: _ink)),
          ),
          Expanded(
            child: Text(uso,
                style: const TextStyle(fontSize: 13.5, color: _muted)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        foregroundColor: _ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Crediti e licenze',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            // ---- avatar (attribuzione obbligatoria CC BY 4.0)
            _titolo('Avatar'),
            _card([
              _testo(
                'Gli avatar sono basati sullo stile «Adventurer» di '
                'Lisa Wischofsky, distribuito con licenza CC BY 4.0. '
                'Lo stile è stato adattato e viene generato con DiceBear.',
              ),
              _link(context, 'Stile Adventurer su DiceBear',
                  'https://www.dicebear.com/styles/adventurer'),
              _link(context, 'Lisa Wischofsky',
                  'https://www.instagram.com/lischi_art/'),
              _link(context, 'Licenza CC BY 4.0',
                  'https://creativecommons.org/licenses/by/4.0/'),
              _link(context, 'DiceBear', 'https://www.dicebear.com/'),
            ]),

            // ---- mappa
            _titolo('Mappa'),
            _card([
              _testo('Dati della mappa © OpenStreetMap contributors, '
                  'disponibili con licenza ODbL.'),
              _link(context, 'Copyright di OpenStreetMap',
                  'https://www.openstreetmap.org/copyright'),
            ]),

            // ---- servizi
            _titolo('Servizi utilizzati'),
            _card([
              _servizio('Firebase', 'Accesso, database dei messaggi e delle sessioni'),
              _servizio('Supabase', 'Archiviazione dei file condivisi'),
              _servizio('Cloudinary', 'Archiviazione delle immagini condivise'),
            ]),

            // ---- pacchetti open source
            _titolo('Software open source'),
            _card([
              _testo('L\'app usa pacchetti open source. '
                  'Qui trovi l\'elenco completo con le rispettive licenze.'),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => showLicensePage(
                    context: context,
                    applicationName: _nomeApp,
                  ),
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('Licenze dei pacchetti'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primary,
                    side: const BorderSide(color: _primary, width: 1.2),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    textStyle: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}