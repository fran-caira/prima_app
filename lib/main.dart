import 'package:flutter/material.dart';
import 'package:prima_app/screens/auth_page.dart';
import 'package:prima_app/auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:prima_app/widgets/custom_bottom_nav.dart';
import 'firebase_options.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
void main() async{
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await Supabase.initialize(
    url: 'https://jzjgmzqlcdriufjipxua.supabase.co',
    publishableKey: 'sb_publishable_16GOwLi8gyzRblp0v0IFcA_zNC4XiTZ',
  );
  await FirebaseAuth.instance.signOut();
  runApp(const MyApp());
}

//lo stateless widget non possiede uno stato interno modificabile
class MyApp extends StatelessWidget {
  const MyApp({super.key});
  
  @override
  Widget build(BuildContext context) {
    //materialapp raggruppa le applicazioni necessarie per le app
    return MaterialApp(
      //toglie il banner di debug
      debugShowCheckedModeBanner: false,
      //definisce la schermata principale
      //lo streambuilder prende un flusso continuo di dati
      home: StreamBuilder<User?>(
        stream: Auth().authStateChanges,
        builder: (context,snapshot){
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  backgroundColor: Colors.white,
                  body: Center(
                    child: CircularProgressIndicator(),
                  ),
                );
            }
          if(snapshot.hasData){
            return const CustomBottomNav();
          }
          else{
            return const AuthPage();
          }
        }
      ),
    );
  }
}
