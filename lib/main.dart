import 'package:flutter/material.dart';
import 'package:prima_app/widgets/custom_bottom_nav.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
void main() async{
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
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
