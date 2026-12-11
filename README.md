# Bonsai 27B sur Windows

1. Téléchargez **Kit-Bonsai-27B-Windows.zip** depuis [les versions publiées](https://github.com/0PYUs/bonsai-27b-windows/releases/latest), puis extrayez le ZIP dans un dossier où vous pouvez écrire.
2. Double-cliquez sur **`Lancer-Bonsai.cmd`**. La première exécution télécharge environ **6,2 Go**, vérifie les fichiers, installe Ollama et ouvre le chat.
3. Écrivez dans le terminal. Entrez `/bye` pour fermer le chat et arrêter le serveur. Relancez le même fichier pour rouvrir le chat, y compris hors ligne.

Le kit cible **Windows x64 (Windows 10 22H2 ou Windows 11)**, une **RTX 4080 Laptop de 12 Go** et **16 Go de RAM**. Prévoyez un pilote NVIDIA à jour, Internet pour la première installation et environ **15 Go libres** pendant l’importation. L’archive Ollama fournit les bibliothèques GPU. [Prérequis Windows d’Ollama](https://docs.ollama.com/windows#system-requirements)

## Utilisation

Le profil `bonsai-27b:q1_0` charge les poids **1 bit Q1_0** et le projecteur **Q8_0** publiés par Prism ML. Pour joindre une image, ajoutez son chemin absolu à la question dans le terminal, par exemple `Quelle couleur domine dans C:\Images\photo.png ?`. Le contexte est fixé à **8 192 jetons** et le serveur traite une demande à la fois pour limiter la mémoire occupée. [Fiche du modèle Bonsai 27B](https://huggingface.co/prism-ml/Bonsai-27B-gguf)

Pour vérifier l’inférence et le placement du modèle, lancez `.\Lancer-Bonsai.cmd -Verifier` depuis PowerShell dans le dossier du kit. Le script pose une question courte, puis `ollama ps` affiche la colonne `PROCESSOR`. `100% GPU` indique que le modèle réside entièrement sur le GPU. L’initialisation GPU peut prendre un moment au premier lancement.

Pendant le chat, une application locale compatible Ollama peut utiliser `http://127.0.0.1:11435` et le nom `bonsai-27b:q1_0`.

## Relire le kit

- `Lancer-Bonsai.cmd` ouvre Windows PowerShell avec `-NoProfile`. Son paramètre `-ExecutionPolicy Bypass` s’applique au seul processus qu’il démarre.
- `Bonsai.ps1` fixe les trois URL, leurs tailles et leurs SHA-256. Il appelle les `curl.exe` et `tar.exe` fournis par Windows et contrôle les empreintes avant extraction ou importation. Les téléchargements interrompus reprennent à la relance. [Ollama v0.40.22](https://github.com/ollama/ollama/releases/tag/v0.40.22) · [SHA-256 d’Ollama](https://github.com/ollama/ollama/releases/download/v0.40.22/sha256sum.txt) · [Métadonnées des GGUF à la révision utilisée](https://huggingface.co/api/models/prism-ml/Bonsai-27B-gguf/revision/f10afb355f104535e3e3e98cf7ab7795c72bd292?blobs=true)
- `Modelfile` contient les deux fichiers importés et les paramètres de génération. Le serveur écoute sur `127.0.0.1` avec `OLLAMA_NO_CLOUD=1`. [Configuration locale d’Ollama](https://docs.ollama.com/faq#how-do-i-disable-ollamas-cloud-features)

Le kit s’exécute sous le compte courant. Il range Ollama, les modèles et les journaux dans `donnees`. Il désactive l’enregistrement de l’historique du terminal avec `OLLAMA_NOHISTORY=1`. Ollama peut créer sa paire de clés dans `%USERPROFILE%\.ollama` si elle est absente.

Si une erreur survient, la fenêtre reste ouverte. Le journal du serveur se trouve dans `donnees\ollama.log`. En cas de fermeture forcée de la fenêtre, la prochaine relance récupère le serveur du kit. Pour retirer le kit, quittez avec `/bye` puis supprimez le dossier que vous avez extrait.

## Vérification

Les essais sous Windows 11 sur une RTX 4080 SUPER de bureau ont couvert la reprise des trois téléchargements, le refus d’un fichier dont le SHA-256 est incorrect et les réponses en texte et sur image. Ollama a affiché **100 % GPU** et **4,9 Go** pour le modèle avec un contexte de 8 192 jetons. La RTX 4080 Laptop de 12 Go est la configuration visée.
