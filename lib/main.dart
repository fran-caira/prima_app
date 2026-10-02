import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

//lo stateless widget non possiede uno stato interno modificabile
class MyApp extends StatelessWidget {
  const MyApp({super.key});
  
  @override
  Widget build(BuildContext context) {
    //materialapp raggruppa le applicazioni necessarie per le app
    return const MaterialApp(
      //toglie il banner di debug
      debugShowCheckedModeBanner: false,
      //definisce la schermata principale
      home: CustomBottomNav(),
    );
  }
}

// 1. StatefulWidget (Gestione dello Stato) può cambiare il suo aspetto visto il suo stato interno mutabile
class CustomBottomNav extends StatefulWidget {
  const CustomBottomNav({super.key});
  
  //crea la barra di navigazione
  @override
  State<CustomBottomNav> createState() => _CustomBottomNavState();
}

class _CustomBottomNavState extends State<CustomBottomNav> {
  // Teniamo traccia di quale tab è attualmente selezionata
  int _selectedIndex = 0;

  // Le icone che corrispondono all'immagine fornita
  final List<IconData> _icons = [
    Icons.notifications_outlined,
    Icons.home_outlined,
    Icons.map_outlined,
    Icons.chat_outlined,
    Icons.person_outline,
  ];

  // Le etichette di testo sotto le icone
  final List<String> _labels = [
    "Azioni",
    "Home",
    "Mappa",
    "Chat",
    "Profilo"
  ];

  @override
  Widget build(BuildContext context) {
    // 2. MediaQuery (Dimensioni dello schermo)
    final screenWidth = MediaQuery.of(context).size.width;
    final tabWidth = screenWidth / _icons.length;
    //lo scaffold implementa il layout standard di base di Material Design
    return Scaffold(
      backgroundColor: const Color.fromARGB(172, 93, 155, 255), 
      // 3. Stack (Sovrapposizione dei Widget) permette di sovrapporre i widget
      body: Stack(
        children: [
          // Qui andranno le varie schermate della tua app
          const Center(
            child: Text(
              'Contenuto della pagina',
              style: TextStyle(color: Colors.white, fontSize: 24),
            ),
          ),

          // LA BARRA BIANCA INFERIORE
          //positioned serve a posizionare un widget in punti precisi
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            // 4. Container e BoxDecoration
            child: Container(
              height: 80,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(_icons.length, (index) {
                  // 5. GestureDetector (Interattività) intercetta i tocchi dell'utente
                  return GestureDetector(
                    //quando viene toccata una tab
                    onTap: () {
                      //comunica a flutter quando lo stato cambia (ovvero quando cambio icona)
                      setState(() {
                        _selectedIndex = index;
                      });
                    },
                    child: SizedBox(
                      width: tabWidth,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Nascondiamo l'icona normale se è selezionata per evitare doppioni
                          Icon(
                            _icons[index],
                            color: _selectedIndex == index
                                ? Colors.transparent
                                : Colors.grey.shade400,
                            size: 28,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _labels[index],
                            style: TextStyle(
                              color: _selectedIndex == index
                                  ? Colors.black
                                  : Colors.grey.shade400,
                              fontWeight: _selectedIndex == index
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),

          // IL CERCHIO FLUTTUANTE ANIMATO (L'illusione ottica)
          // 6. AnimatedPositioned
          AnimatedPositioned(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutBack,
            // Calcolo per posizionare il cerchio esattamente sopra il tab selezionato
            left: (_selectedIndex * tabWidth) + (tabWidth / 2) - 35,
            bottom: 45,
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                // Questo bordo spesso blu crea l'illusione della "rientranza" nella barra bianca sottostante
                border: Border.all(
                  color: const Color.fromARGB(172, 93, 155, 255),
                  width: 8,
                ),
              ),
              child: Icon(
                _icons[_selectedIndex],
                color: const Color.fromARGB(172, 43, 96, 183),
                size: 30,
              ),
            ),
          ),
        ],
      ),
    );
  }
}