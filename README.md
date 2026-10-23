# prima_app

Funzioni sviluppate (attualmente):
* login e registrazione:
    - classe auth.dart che gestisce la logica di base richiamando firebase
    - classe register_page che gestisce la registrazione 
        - controlla che la mail inserita termini con "studenti.unical.it"
        - controlla che la password abbia minimo 8 caratteri , tra cui una lettera, un numero e un simbolo 
        - immagine profilo(con logica ancora da definire) per inserire un avatar e non una foto
    - classe auth_page che gestisce l'autenticazione
        - controlla che l'utente inserisca la mail corretta e sia effettivamente registrato
        - controlla che la password sia corretta
    - per motivi di debug, ad ogni restart effettua il logout
    - classe profile_page che riguarda il profilo dell'utente e contiene:
        - il nome utente (che per ora corrisponde al nome)
        - dettagli accademici (dipartimento, corso di studi e anno di corso)
    - classe lista_utenti_page che riguarda la selezione degli studenti con cui avviare una chat
        - contiene le chat attive, gli studenti consigliati (dello stesso corso), altri studenti
    - classe chat_page che gestisce le chat 

* navigation bar
    - contiene i 5 pulsanti che dovrebbero formare l'app
        - azioni:  per le notifiche 
        - home: home page
        - mappa: per l'inserimento delle sessioni di studio 
        - chat: per le chat private
        - profilo: per l'account

Nella cartella assets/images:
* immagini delle schermate dell'applicazione vista dal mio telefono
    

