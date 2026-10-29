import 'package:flutter/material.dart';
import 'package:prima_app/widgets/avatar_widget.dart';

class _Category {
  final String title;
  final int count;
  final List<Color>? colors; // se presente: pallini colore, altrimenti mini-anteprime
  final int Function(AvatarConfig) get;
  final AvatarConfig Function(AvatarConfig, int) set;

  _Category(
    this.title, {
    required this.count,
    required this.get,
    required this.set,
    this.colors,
  });
}

class CreaAvatarPage extends StatefulWidget {
  /// Passa la configurazione esistente per modificare un avatar già creato.
  final AvatarConfig? initialConfig;

  const CreaAvatarPage({super.key, this.initialConfig});

  @override
  State<CreaAvatarPage> createState() => _CreaAvatarPageState();
}

class _CreaAvatarPageState extends State<CreaAvatarPage> {
  // Palette grafica (coordinata con la pagina di registrazione)
  static const Color _primary=Color(0xFF376ADA);
  static const Color _secondary=Color(0xFF6E95EA);
  static const _fondoCampo = Color(0xFFFCFBFF); // Sfondo delle schede ancora più chiaro e luminoso
 
  // Altezze usate per far sovrapporre la card all'header
  static const double _headerContentHeight = 240;
  static const double _headerGradientHeight = 205;

  late AvatarConfig _config;
  late final List<_Category> _categories;

  @override
  void initState() {
    super.initState();
    _config = widget.initialConfig ?? const AvatarConfig();

    _categories = [
      _Category('Pelle',
          count: AvatarOptions.skinHex.length,
          colors: AvatarOptions.skinColors,
          get: (c) => c.skin,
          set: (c, i) => c.copyWith(skin: i)),
      _Category('Capelli',
          count: AvatarOptions.hairCount,
          get: (c) => c.hair,
          set: (c, i) => c.copyWith(hair: i)),
      _Category('Colore capelli',
          count: AvatarOptions.hairHex.length,
          colors: AvatarOptions.hairColors,
          get: (c) => c.hairColor,
          set: (c, i) => c.copyWith(hairColor: i)),
      _Category('Occhi',
          count: AvatarOptions.eyesCount,
          get: (c) => c.eyes,
          set: (c, i) => c.copyWith(eyes: i)),
      _Category('Colore occhi',
          count: AvatarOptions.eyesHex.length,
          colors: AvatarOptions.eyesColors,
          get: (c) => c.eyesColor,
          set: (c, i) => c.copyWith(eyesColor: i)),
      _Category('Sopracciglia',
          count: AvatarOptions.eyebrowsCount,
          get: (c) => c.eyebrows,
          set: (c, i) => c.copyWith(eyebrows: i)),
      _Category('Bocca',
          count: AvatarOptions.mouthCount,
          get: (c) => c.mouth,
          set: (c, i) => c.copyWith(mouth: i)),
      _Category('Occhiali',
          count: AvatarOptions.glassesCount,
          get: (c) => c.glasses,
          set: (c, i) => c.copyWith(glasses: i)),
      _Category('Orecchini',
          count: AvatarOptions.earringsCount,
          get: (c) => c.earrings,
          set: (c, i) => c.copyWith(earrings: i)),
      _Category('Sfondo',
          count: AvatarOptions.backgroundHex.length,
          colors: AvatarOptions.backgroundColors,
          get: (c) => c.background,
          set: (c, i) => c.copyWith(background: i)),
    ];
  }

  Widget _buildOption(_Category cat, int index) {
    final selected = cat.get(_config) == index;
    final isColor = cat.colors != null;

    return GestureDetector(
      onTap: () => setState(() => _config = cat.set(_config, index)),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: isColor ? Colors.transparent : _fondoCampo,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? _primary : Colors.grey.shade200,
            width: selected ? 3 : 1.5,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: _primary.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [],
        ),
        child: isColor
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: cat.colors![index],
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.black12),
                ),
              )
            : LayoutBuilder(
                builder: (context, constraints) => AvatarView(
                  config: cat.set(_config, index),
                  size: constraints.biggest.shortestSide,
                ),
              ),
      ),
    );
  }

  Widget _buildGrid(_Category cat) {
    final isColor = cat.colors != null;
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: isColor ? 60 : 84,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
      ),
      itemCount: cat.count,
      itemBuilder: (context, i) => _buildOption(cat, i),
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

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _categories.length,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F9FC),
        appBar: AppBar(
          title: const Text(
            'Il tuo Avatar',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          backgroundColor: _primary,
          elevation: 0,
          centerTitle: true,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: SafeArea(
          child: Stack(
            children: [
              // Sfondo gradiente dell'header
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: _headerGradientHeight,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [_primary, _secondary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius:
                        BorderRadius.vertical(bottom: Radius.circular(40)),
                  ),
                ),
              ),

              Column(
                children: [
                  SizedBox(
                    height: _headerContentHeight,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Anteprima
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.5), width: 4),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.18),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: AvatarView(config: _config, size: 160),
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () =>
                              setState(() => _config = AvatarConfig.random()),
                          icon: const Icon(Icons.casino_rounded, size: 18),
                          label: const Text('Casuale'),
                          style: TextButton.styleFrom(
                            foregroundColor: _primary,
                            backgroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 6),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Selettore parti
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16),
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
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
                            child: TabBar(
                              isScrollable: true,
                              tabAlignment: TabAlignment.start,
                              labelColor: Colors.white,
                              unselectedLabelColor: Colors.grey.shade500,
                              indicatorSize: TabBarIndicatorSize.tab,
                              indicator: BoxDecoration(
                                color: _primary,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              dividerColor: Colors.transparent,
                              labelPadding:
                                  const EdgeInsets.symmetric(horizontal: 4),
                              labelStyle: const TextStyle(
                                  fontWeight: FontWeight.w600, fontSize: 13),
                              tabs: _categories
                                  .map((c) => Tab(
                                        height: 36,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14),
                                          child: Text(c.title),
                                        ),
                                      ))
                                  .toList(),
                            ),
                          ),
                          Expanded(
                            child: TabBarView(
                              children: _categories.map(_buildGrid).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Conferma
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                    child: _solidButton(
                      label: 'Conferma avatar',
                      onPressed: () => Navigator.pop(context, _config),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}