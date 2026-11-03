import 'package:flutter/material.dart';
import 'package:prima_app/screens/scelta_corso.dart';
import 'package:prima_app/screens/crea_avatar_page.dart';
import 'package:prima_app/widgets/avatar_widget.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  final TextEditingController _nomeutenteController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  // Configurazione dell'avatar scelto dall'utente (null = non ancora creato)
  AvatarConfig? _avatarConfig;

  // Palette grafica
  static const Color _primary = Color(0xFF7A2E3A);
  static const Color _cyan = Color(0xFF1B2A41);
  static const Color _secondary = Color(0xFF2E1B41);
  static const Color _fondoCampo = Color(0xFFFAF6F0); // Sfondo dei campi ancora più chiaro e luminoso
  static const Color _testoScuro = Color(0xFF2D3748);

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nomeutenteController.dispose();
    super.dispose();
  }

  // Apre l'editor dell'avatar e riceve la configurazione scelta
  void _openAvatarCreator() async {
    final result = await Navigator.push<AvatarConfig>(
      context,
      MaterialPageRoute(
        builder: (context) => CreaAvatarPage(initialConfig: _avatarConfig),
      ),
    );

    if (result != null) {
      setState(() => _avatarConfig = result);
    }
  }

  // controllo se è una mail universitaria
  bool _isUniversityEmail(String email) {
    return email.endsWith('@studenti.unical.it');
  }

  // Controllo che la password contenga lettere, 1 numero e un segno
  bool _isValidPassword(String password) {
    final passwordRegex = RegExp(r'^(?=.*[A-Za-z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]{8,}$');
    return passwordRegex.hasMatch(password);
  }

  void _register() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();
    final nomeutente = _nomeutenteController.text.trim();

    // 1. Controllo email universitaria
    if (!_isUniversityEmail(email)) {
      _showError("Inserisci un'email universitaria valida!");
      return;
    }

    // 2. Controllo password
    if (!_isValidPassword(password)) {
      _showError("La password deve avere almeno 8 caratteri con almeno una lettera, un numero e un carattere speciale.");
      return;
    }

    // 3. Controllo corrispondenza password
    if (password != confirmPassword) {
      _showError("Le password non coincidono.");
      return;
    }

    // Passa alla pagina successiva (CorsoStudiPage) portando con sé i dati e l'avatar
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CorsoStudiPage(
          email: email,
          password: password,
          nomeUtente: nomeutente,
          // Salva questa mappa su Firestore nel campo 'avatar'
          avatar: _avatarConfig?.toJson(),
        ),
      ),
    );
  }

  void _showError(String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          backgroundColor: Colors.white,
          contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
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
                  color: Color(0xFFD32F2F),
                  size: 30,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Attenzione',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _testoScuro,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              _solidButton(
                label: 'Capito',
                height: 48,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      },
    );
  }

  // Pulsante a tinta unita (senza gradiente)
  Widget _solidButton({
    required String label,
    required VoidCallback onPressed,
    double height = 52,
  }) {
    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: _primary,
        borderRadius: BorderRadius.circular(height / 2),
        boxShadow: [
          BoxShadow(
            color: _primary.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(height / 2),
          ),
          elevation: 0,
        ),
        onPressed: onPressed,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }

  // Decorazione comune dei campi di testo (più chiara e pulita)
  BoxDecoration get _campoDecoration => BoxDecoration(
        color: _fondoCampo,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200, width: 1.2),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC), // Sfondo pastello coordinato
      appBar: AppBar(
        title: const Text(
          'Crea Account',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        backgroundColor: _primary,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Header con gradiente viola
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 70),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [_primary, _primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(40)),
                ),
                child: Column(
                  children: [
                    const Text(
                      'Crea il tuo Account',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Registrati con la tua mail universitaria!',
                      style: TextStyle(fontSize: 14, color: Colors.white.withValues(alpha: 0.8)),
                    ),
                    const SizedBox(height: 24),

                    // Anteprima Avatar (tocca per creare / modificare)
                    Center(
                      child: Stack(
                        children: [
                          GestureDetector(
                            onTap: _openAvatarCreator,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.35),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.15),
                                    blurRadius: 18,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: _avatarConfig != null
                                  ? AvatarView(config: _avatarConfig!, size: 100)
                                  : const CircleAvatar(
                                      radius: 50,
                                      backgroundColor: Color(0xFFF3EEFF),
                                      child: Icon(
                                        Icons.face_rounded,
                                        size: 50,
                                        color: _primary,
                                      ),
                                    ),
                            ),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              height: 36,
                              width: 36,
                              decoration: BoxDecoration(
                                color: _primary,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.white, width: 2.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.15),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                icon: const Icon(Icons.edit_rounded, size: 16, color: Colors.white),
                                onPressed: _openAvatarCreator,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Form Container Card (sovrapposta all'header)
              Transform.translate(
                offset: const Offset(0, -50),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: _primary.withValues(alpha: 0.12),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Campo nome utente
                        const Text('Nome Utente', style: TextStyle(fontWeight: FontWeight.w600, color: _testoScuro, fontSize: 13)),
                        const SizedBox(height: 8),
                        Container(
                          decoration: _campoDecoration,
                          child: TextField(
                            controller: _nomeutenteController,
                            keyboardType: TextInputType.text,
                            decoration: InputDecoration(
                              hintText: 'Nome utente',
                              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              prefixIcon: const Icon(Icons.person_outline_rounded, color: _secondary, size: 20),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Campo Email Universitaria
                        const Text('Indirizzo Email', style: TextStyle(fontWeight: FontWeight.w600, color: _testoScuro, fontSize: 13)),
                        const SizedBox(height: 8),
                        Container(
                          decoration: _campoDecoration,
                          child: TextField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                              hintText: 'codicefiscale@studenti.unical.it',
                              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              prefixIcon: const Icon(Icons.email_outlined, color: _secondary, size: 20),
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Campo Password
                        const Text('Password', style: TextStyle(fontWeight: FontWeight.w600, color: _testoScuro, fontSize: 13)),
                        const SizedBox(height: 8),
                        Container(
                          decoration: _campoDecoration,
                          child: TextField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              hintText: 'Crea password',
                              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              prefixIcon: const Icon(Icons.lock_outline_rounded, color: _secondary, size: 20),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                                  color: Colors.grey.shade400,
                                  size: 20,
                                ),
                                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4.0),
                          child: Text(
                            'Min. 8 caratteri, tra cui: \n • una lettera, \n • un numero, \n • un simbolo.',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade500, height: 1.3),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Campo Conferma Password
                        const Text('Conferma Password', style: TextStyle(fontWeight: FontWeight.w600, color: _testoScuro, fontSize: 13)),
                        const SizedBox(height: 8),
                        Container(
                          decoration: _campoDecoration,
                          child: TextField(
                            controller: _confirmPasswordController,
                            obscureText: _obscureConfirmPassword,
                            decoration: InputDecoration(
                              hintText: 'Ripeti password',
                              hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              prefixIcon: const Icon(Icons.lock_outline_rounded, color: _secondary, size: 20),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureConfirmPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                                  color: Colors.grey.shade400,
                                  size: 20,
                                ),
                                onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 32),

                        // Pulsante di Registrazione a tinta unita
                        _solidButton(
                          label: 'Procedi',
                          onPressed: _register,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}