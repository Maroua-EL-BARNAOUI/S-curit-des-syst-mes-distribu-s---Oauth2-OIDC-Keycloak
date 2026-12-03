# Partie 1 · Keycloak 19 sous Windows

Le TP utilise la distribution Quarkus [Keycloak 19.0.3](https://github.com/keycloak/keycloak/releases/tag/19.0.3). Placez l’archive ZIP et son dossier décompressé hors du dépôt. Les commandes suivantes se lancent depuis la racine du dépôt dans PowerShell.

## Télécharger et démarrer

Remplacez le chemin de $env:JAVA_HOME par celui de votre JDK 17. Pour la session Windows du TP, c’est Microsoft OpenJDK 17.0.19.

~~~powershell
$env:JAVA_HOME = 'C:\chemin\vers\jdk-17'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
java -version

$runtime = Join-Path $env:LOCALAPPDATA 'TP5\runtime'
New-Item -ItemType Directory -Force $runtime | Out-Null
$archive = Join-Path $runtime 'keycloak-19.0.3.zip'
curl.exe --fail --location --output $archive https://github.com/keycloak/keycloak/releases/download/19.0.3/keycloak-19.0.3.zip
if ($LASTEXITCODE -ne 0) { throw 'Téléchargement Keycloak impossible.' }
tar.exe -xf $archive -C $runtime
if ($LASTEXITCODE -ne 0) { throw 'Extraction Keycloak impossible.' }

$admin = Get-Credential -Message 'Créer le compte administrateur local de Keycloak'
$env:KEYCLOAK_ADMIN = $admin.UserName
$env:KEYCLOAK_ADMIN_PASSWORD = $admin.GetNetworkCredential().Password
try {
    & "$runtime\keycloak-19.0.3\bin\kc.bat" start-dev --http-host 127.0.0.1 --http-port 8080
} finally {
    Remove-Item Env:KEYCLOAK_ADMIN_PASSWORD, Env:KEYCLOAK_ADMIN
}
~~~

Le premier démarrage crée l’administrateur dans le realm master. Ouvrez [la console Keycloak](http://localhost:8080/admin/) et connectez-vous avec le compte choisi. Gardez le premier terminal ouvert tant que le serveur doit tourner.

## Configurer ou importer tp5-realm

Dans un autre terminal PowerShell, depuis la racine du dépôt, utilisez les mêmes identifiants de console. La commande peut être rejouée pour ajouter le client Angular en passant -IncludeAngular.

~~~powershell
$admin = Get-Credential -Message 'Compte administrateur local de Keycloak'
.\part1-keycloak\scripts\Initialize-Realm.ps1 -AdminCredential $admin -IncludeAngular
~~~

Sur une distribution neuve, le fichier realm-export/tp5-realm.json peut aussi être copié dans data/import à l’intérieur du dossier de Keycloak et importé avec kc.bat start-dev --http-host 127.0.0.1 --http-port 8080 --import-realm. Keycloak ignore le fichier si le realm existe déjà. Le fichier provient de l’API partial-export, complétée avec les comptes et rôles lus via l’API d’administration. Les clés du realm et les secrets clients en ont été retirés. Si nécessaire, ouvrez Clients → tp5-client → Credentials et utilisez Regenerate pour obtenir un secret local.

L’export final a été réimporté avec kc.bat import dans une base H2 indépendante de la base du TP.

| Compte de développement | Mot de passe | Rôles applicatifs |
|---|---|---|
| user1 | Tp5-User1-demo! | USER |
| admin1 | Tp5-Admin1-demo! | USER et ADMIN |

**Ne pas utiliser en production.** Ces identifiants sont réservés au TP. Le compte admin1 est un administrateur fonctionnel du catalogue. Le compte administrateur du realm master sert à gérer Keycloak.

## Rejouer les requêtes PowerShell

~~~powershell
.\part1-keycloak\scripts\Test-TokenFlows.ps1 -AdminCredential $admin
.\part1-keycloak\scripts\Test-Lifespans.ps1 -AdminCredential $admin
.\part1-keycloak\scripts\Export-Realm.ps1 -AdminCredential $admin
~~~

Avec la gateway démarrée, ajoutez -WithGateway à Test-Lifespans.ps1 pour vérifier aussi HTTP 401 sur /customers. Les scripts écrivent la sortie de validation dans .evidence, ignoré par Git. Le script Test-Lifespans.ps1 mesure les durées, teste le rejet après expiration et restaure les réglages initiaux.

Pour lire localement le header et le payload d’un JWT sans envoyer le jeton à un service externe, chargez le script commun et transmettez-lui un jeton conservé dans une variable de session.

~~~powershell
. .\part1-keycloak\scripts\Tp5.ps1
Read-Tp5Jwt $accessToken | ConvertTo-Json -Depth 12
~~~

## Rejouer les requêtes dans Postman

Le rapport contient les six captures prises dans le client Postman local. Pour rejouer les requêtes individuellement dans un espace de travail Postman, importez [la collection](postman/TP5-Keycloak.postman_collection.json) et [l’environnement local](postman/TP5-Keycloak-local.postman_environment.json), puis sélectionnez l’environnement « TP5 Keycloak — local ». Renseignez clientSecret avec le secret du client local dans la colonne des valeurs locales. Les scripts de Postman placent le jeton d’accès et le jeton de renouvellement de user1 dans userAccessToken et refreshToken. Masquez le secret, les mots de passe et les JWT bruts avant d’enregistrer d’autres captures. Le nom de la requête, grant_type et le statut HTTP doivent rester visibles.

| Ordre | Requête dans la collection | Résultat attendu | Capture dans docs/img |
|---|---|---|---|
| 1 | 01 · Password — user1 | 200, access_token, refresh_token et id_token | 05a_postman_password_user1.png |
| 2 | 02 · Password — admin1 | 200, access_token, refresh_token et id_token | 05b_postman_password_admin1.png |
| 3 | 03 · Refresh — user1 | 200, nouveaux jetons pour user1 | 08_postman_refresh_token_grant.png |
| 4 | 04 · Client credentials | 200, access_token du compte de service | 09_postman_client_credentials.png |
| 5 | 05 · UserInfo — user1 | 200, profil de user1 | 11a_postman_userinfo_actif.png |
| 6 | 05 · UserInfo — user1 après expiration | 401, puis renouveler avec 03 · Refresh — user1 | 11b_postman_userinfo_expire.png |

Pour refaire rapidement les deux captures UserInfo, notez les valeurs initiales dans la console avant de mettre Access Token Lifespan à 12 secondes dans les paramètres avancés du client. Relancez 01 · Password — user1, exécutez UserInfo immédiatement, puis exécutez la même requête après 12 secondes. Rejouez la requête de renouvellement et rétablissez les réglages initiaux ensuite.
