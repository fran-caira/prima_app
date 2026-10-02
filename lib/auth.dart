import 'package:firebase_auth/firebase_auth.dart';

class Auth{
  final FirebaseAuth _firebaseAuth =FirebaseAuth.instance;
  User? get currentUser => _firebaseAuth.currentUser;
  //flusso costante di tipo user, prendiamo in modo costante i cambiamenti dell'autenticazione
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  //un'operazione che richiede tempo ha Future davanti, e dato che non deve restituire nulla, ha come tipo void
  //async perchè verranno eseguite delle operazioni asincrone
  Future<void> signInWithEmailAndPassword(
    //come parametri metto required email e password
    {required String email, required String password}) async{
    //senza bloccare la grafica, await permette di stoppare l'esecuzione finchè firebase non risponde
    await _firebaseAuth.signInWithEmailAndPassword(email: email, password: password);
  }
  Future<void> createUserWithEmailAndPassword(
    //come parametri metto required email e password
    {required String email, required String password}) async{
    //senza bloccare la grafica await permette di stoppare l'esecuzione finchè firebase non risponde
    await _firebaseAuth.createUserWithEmailAndPassword(email: email, password: password);
  }
  Future<void> signOut() async{
    await _firebaseAuth.signOut();
  }

}