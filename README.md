# Activité pratique n° 5 · Sécurité des systèmes distribués

**Maroua El Barnaoui**

Le TP utilise Keycloak pour émettre les jetons d’un catalogue de clients et de produits. Angular ouvre la session avec OpenID Connect. Spring Cloud Gateway et les deux microservices valident les JWT. Les comptes USER consultent les listes. Les comptes ADMIN peuvent aussi ajouter et supprimer des entrées.

## Concepts clés

| Concept | Rôle dans le TP |
|---|---|
| OAuth 2.0 | Délègue l’autorisation au moyen d’un jeton d’accès. L’API exige ce jeton dans l’en-tête Authorization. |
| OpenID Connect (OIDC) | Ajoute l’identité à OAuth 2.0. Avec scope=openid, Keycloak renvoie un ID token destiné au client. L’endpoint UserInfo fournit le profil à partir d’un jeton d’accès valide. |
| Keycloak | Fournisseur d’identité et serveur d’autorisation. Le realm regroupe les utilisateurs, les clients, les rôles et les paramètres de session. |
| JWT | Format compact à trois segments pour l’en-tête, le contenu et la signature. Le décodage Base64URL affiche le contenu. Spring vérifie la signature et les claims de validation. |
| Password grant | Le client confidentiel transmet les identifiants du compte de démonstration à Keycloak et reçoit les jetons. Le TP l’utilise pour inspecter les échanges. |
| Refresh token | Le client présente le jeton de renouvellement à Keycloak et reçoit de nouveaux jetons tant que la session le permet. |
| Client credentials | Keycloak authentifie le client confidentiel et émet un jeton pour son compte de service. |
| Authorization Code + PKCE | Le navigateur passe par la page Keycloak. Angular échange le code avec le vérificateur PKCE associé au challenge S256. |
| Resource server | Reçoit le jeton d’accès, le valide et applique les règles d’autorisation de l’API. |

## Architecture

~~~mermaid
flowchart LR
    A["Angular · localhost:4200"] <-->|"OIDC · Authorization Code + PKCE S256"| K["Keycloak 19 · localhost:8080"]
    A -->|"HTTP + Authorization: Bearer"| G["Spring Cloud Gateway · localhost:8888"]
    G -->|"/customers + Bearer"| C["customer-service · localhost:8081"]
    G -->|"/products + Bearer"| I["inventory-service · localhost:8082"]
    G -.->|"Validation JWT · issuer et JWKS"| K
    C -.->|"Validation JWT · issuer et JWKS"| K
    I -.->|"Validation JWT · issuer et JWKS"| K
~~~

## Prérequis et versions

| Composant | Version utilisée ou détectée |
|---|---|
| Système | Windows 11 x64, PowerShell |
| Java | Microsoft OpenJDK 17.0.19 sélectionné via JAVA_HOME. Oracle JDK 21.0.2 est aussi installé. |
| Git | 2.45.1.windows.1 |
| Maven | 3.9.12 |
| Keycloak | 19.0.3, archive ZIP Quarkus |
| Spring | Spring Boot 3.5.15, Spring Cloud 2025.0.3 et Gateway 4.3.5 |
| Frontend | Node.js 24.15.0, npm 11.12.1, Angular et Angular CLI 21.2.10 |
| Bibliothèques Keycloak | keycloak-angular 21.0.0, keycloak-js 19.0.3 |
| Navigateur de test | Playwright 1.61.1, Chromium en 1440 × 900 avec une densité 2× |
| Docker | 29.8.0 détecté, facultatif pour ce TP |

Les ports 8080, 8081, 8082, 8888 et 4200 étaient libres au départ. Spring Cloud 2025.0.3 est publié sur la base de Spring Boot 3.5.15. Angular 21 accepte Node 24, et keycloak-angular 21 déclare la prise en charge de keycloak-js 19. Le choix de keycloak-js 19.0.3 aligne le client JavaScript sur la version du serveur. [Spring Cloud 2025.0.3](https://spring.io/blog/2026/06/11/spring-cloud-2025-0-3-aka-northfields-has-been-released/) · [Compatibilité Angular](https://angular.dev/reference/versions) · [Compatibilité keycloak-angular](https://github.com/mauriciovigolo/keycloak-angular#versions)

## Structure du dépôt

~~~text
.
├── README.md
├── .gitignore
├── docs/img/
├── part1-keycloak/
│   ├── README.md
│   ├── realm-export/tp5-realm.json
│   ├── postman/
│   └── scripts/
└── part2-microservices/
    ├── customer-service/
    ├── inventory-service/
    ├── gateway/
    ├── angular-app/
    └── Test-Api.ps1
~~~

## Étape 1 · Installer et démarrer Keycloak

L’archive GitHub de Keycloak 19.0.3 a été téléchargée et extraite hors du dépôt. Le serveur de développement est accessible sur 127.0.0.1:8080. Les variables KEYCLOAK_ADMIN et KEYCLOAK_ADMIN_PASSWORD servent à créer le compte de gestion lors du premier démarrage. [Archive officielle](https://github.com/keycloak/keycloak/releases/tag/19.0.3) · [Commandes Windows](part1-keycloak/README.md#télécharger-et-démarrer)

~~~powershell
& "$runtime\keycloak-19.0.3\bin\kc.bat" start-dev --http-host 127.0.0.1 --http-port 8080
~~~

![Console d’administration Keycloak après connexion](docs/img/01_keycloak_demarrage.png)

## Étape 2 · Configurer le realm, les clients et les rôles

Le script [Initialize-Realm.ps1](part1-keycloak/scripts/Initialize-Realm.ps1) utilise l’API d’administration de Keycloak. Il crée tp5-realm, le client confidentiel tp5-client et les comptes de démonstration. Standard flow, Direct access grants et Service accounts sont activés. Keycloak génère le secret du client.

~~~powershell
$admin = Get-Credential -Message 'Administrateur local de Keycloak'
.\part1-keycloak\scripts\Initialize-Realm.ps1 -AdminCredential $admin
.\part1-keycloak\scripts\Export-Realm.ps1 -AdminCredential $admin
~~~

Le compte user1 reçoit USER. Le compte admin1 reçoit USER et ADMIN. [L’export du realm](part1-keycloak/realm-export/tp5-realm.json) est produit à partir de l’API d’export partiel et des affectations de rôles lues dans Keycloak. Les secrets du client et les clés de signature sont retirés. Les seuls mots de passe présents sont ceux des comptes de démonstration.

![Realm tp5-realm dans la console Keycloak](docs/img/02_realm_tp5.png)

![Configuration du client confidentiel tp5-client](docs/img/03_client_tp5_client.png)

![Affectation du rôle USER à user1](docs/img/04_utilisateurs_roles.png)

![Affectation des rôles USER et ADMIN à admin1](docs/img/04b_admin1_roles.png)

## Étape 3 · Observer les flux OAuth2 et les JWT

Les requêtes POST utilisent le type application/x-www-form-urlencoded sur l’endpoint /realms/tp5-realm/protocol/openid-connect/token. Les premières captures de cette étape reproduisent les sorties réelles de PowerShell dans Chromium. Les captures Postman figurent plus bas. Le secret client et les chaînes JWT sont masqués. [Collection et étapes pour rejouer les requêtes](part1-keycloak/README.md#rejouer-les-requêtes-dans-postman)

~~~powershell
.\part1-keycloak\scripts\Test-TokenFlows.ps1 -AdminCredential $admin
.\part1-keycloak\scripts\Test-Lifespans.ps1 -AdminCredential $admin -WithGateway
~~~

Les password grants de user1 et admin1 ont renvoyé un jeton d’accès, un jeton de renouvellement et un ID token avec scope=openid. Dans l’ID token de user1, l’audience est tp5-client et le type est ID. UserInfo a répondu 200 et renvoyé le même sub que le jeton d’accès. Le jeton d’accès porte l’audience tp5-api utilisée par Spring.

![Password grants de user1 et admin1 et appel OIDC UserInfo](docs/img/05_password_grant.png)

Le script Read-Tp5Jwt transforme les deux premiers segments Base64URL en JSON. Les valeurs qui suivent proviennent des jetons de user1.

| Claim ou champ | Jeton d’accès | Jeton de renouvellement |
|---|---|---|
| En-tête alg / typ / kid | RS256 / JWT / identifiant de la clé | HS256 / JWT / identifiant de la clé |
| iss / sub | URL du realm / identifiant interne de user1 | Mêmes valeurs |
| aud | Tableau contenant tp5-api et account | URL du realm |
| azp | tp5-client | tp5-client |
| typ dans le payload | Bearer | Refresh |
| iat et exp | Émission et expiration, séparées de 300 s au départ | Émission et expiration, séparées de 1 800 s au départ |
| jti | Identifiant du jeton d’accès | Identifiant distinct pour le refresh token |
| session_state / sid | Identifiants de la session | Même session |
| scope | openid email profile | openid email profile |
| preferred_username | user1 | Absent |
| realm_access.roles | USER et rôles standards du realm | Absent |
| resource_access | Rôles du client account | Absent |

![En-tête et contenu décodés du jeton d’accès](docs/img/06_jwt_access_token_decode.png)

![En-tête et contenu décodés du refresh token](docs/img/07_jwt_refresh_token_decode.png)

Le refresh grant a conservé le sujet et émis deux nouveaux jti. Le client credentials grant a retourné un jeton Bearer avec preferred_username=service-account-tp5-client et les rôles standards du realm. La réponse n’incluait pas de refresh token.

![Nouveaux identifiants obtenus par le refresh grant](docs/img/08_refresh_token_grant.png)

![Identité et rôles du compte de service](docs/img/09_client_credentials.png)

### Expiration et renouvellement

| Réglage évalué | Jeton d’accès, exp − iat | Jeton de renouvellement, exp − iat |
|---|---:|---:|
| Réglages initiaux du realm | 300 s | 1 800 s |
| Realm à 60 s avec SSO Session Idle/Max à 120/600 s | 60 s | 120 s |
| Surcharge Access Token Lifespan du client à 12 s | 12 s | 120 s |

Le test a attendu le dépassement de exp. UserInfo et la gateway ont rejeté le jeton expiré avec HTTP 401. Le refresh token a permis d’obtenir un nouveau jeton qui a rétabli l’accès à UserInfo. Le script a restauré la durée d’accès de 300 s et les limites SSO Idle/Max de 1 800/36 000 s. La capture de la console montre les réglages du realm.

![Durées des jetons dans les paramètres du realm Keycloak](docs/img/10_token_lifespan_settings.png)

![Délais SSO Idle et Max dans les paramètres du realm](docs/img/10b_sso_session_settings.png)

![Durées mesurées, rejet du jeton expiré et renouvellement](docs/img/11_token_expiration_test.png)

### Vérification dans Postman

Dans Postman 12.39.5 en mode local, la requête de découverte OIDC a lancé le script de test. Celui-ci a envoyé les requêtes à Keycloak via `pm.sendRequest`, puis affiché les réponses dans Visualizer avec les valeurs confidentielles masquées. Les sept assertions ont réussi, dont celle sur le password grant supplémentaire qui a fourni le jeton du test d’expiration.

Le statut `200 OK` en haut du panneau Postman correspond à la requête de découverte. Chaque carte affiche le statut de sa propre requête. La durée d’accès était réglée à 12 secondes pendant le scénario. UserInfo a répondu `200` puis `401` pour le même jeton. Le réglage initial du client a été rétabli ensuite.

![Postman · Password grant avec user1](docs/img/05a_postman_password_user1.png)

![Postman · Password grant avec admin1](docs/img/05b_postman_password_admin1.png)

![Postman · Renouvellement du jeton de user1](docs/img/08_postman_refresh_token_grant.png)

![Postman · Jeton du compte de service avec client credentials](docs/img/09_postman_client_credentials.png)

![Postman · UserInfo avec le jeton valide, HTTP 200](docs/img/11a_postman_userinfo_actif.png)

![Postman · UserInfo avec le même jeton expiré, HTTP 401](docs/img/11b_postman_userinfo_expire.png)

## Étape 4 · Ajouter le client Angular

tp5-angular est un client public avec Standard flow et PKCE S256. Keycloak autorise les redirections vers http://localhost:4200/* et l’origine Web http://localhost:4200. Le mapper d’audience ajoute tp5-api aux jetons d’accès émis pour tp5-angular et tp5-client. Les comptes et rôles de la partie 1 restent ceux du catalogue.

~~~powershell
.\part1-keycloak\scripts\Initialize-Realm.ps1 -AdminCredential $admin -IncludeAngular
.\part1-keycloak\scripts\Export-Realm.ps1 -AdminCredential $admin
~~~

## Étape 5 · Sécuriser les deux microservices

customer-service expose /customers sur 8081. inventory-service expose /products sur 8082. Spring Data JPA et H2 en mémoire stockent les entités. Un CommandLineRunner charge les données de démonstration à chaque démarrage. Chaque service configure spring-boot-starter-oauth2-resource-server et utilise son propre SecurityFilterChain. [Configuration de customer-service](part2-microservices/customer-service/src/main/java/ma/tp5/customer/SecurityConfiguration.java) · [Configuration de inventory-service](part2-microservices/inventory-service/src/main/java/ma/tp5/inventory/SecurityConfiguration.java)

~~~java
return roles.stream()
        .filter(role -> "USER".equals(role) || "ADMIN".equals(role))
        .<GrantedAuthority>map(role -> new SimpleGrantedAuthority("ROLE_" + role))
        .toList();
~~~

Le JwtAuthenticationConverter prélève les rôles dans realm_access.roles. Les deux API sont stateless, acceptent les requêtes CORS depuis Angular et désactivent CSRF pour les appels qui présentent le jeton Bearer. GET exige USER ou ADMIN. POST et DELETE exigent ADMIN. Chaque décodeur vérifie la signature avec les JWKS du realm, l’issuer, les contraintes temporelles, l’audience tp5-api et le type Bearer.

Les six tests des deux suites @WebMvcTest ont réussi. Chaque suite vérifie 401 sans jeton, 403 pour USER sur POST et 200 pour ADMIN sur GET. Les tests passent par la chaîne Spring et le convertisseur de rôles. Le décodeur est simulé dans ces suites. Les appels HTTP du test d’intégration utilisent les vrais jetons Keycloak.

## Étape 6 · Protéger la gateway

La gateway utilise Spring Cloud Gateway WebFlux. Deux routes statiques suffisent pour les services aux adresses fixes.

~~~yaml
routes:
  - id: customer-service
    uri: http://localhost:8081
    predicates:
      - Path=/customers,/customers/**
  - id: inventory-service
    uri: http://localhost:8082
    predicates:
      - Path=/products,/products/**
~~~

La gateway valide le JWT et transmet Authorization aux services, qui vérifient à leur tour l’accès. Elle autorise les requêtes CORS depuis Angular et déduplique l’en-tête de réponse Access-Control-Allow-Origin lorsque le service le renvoie aussi.

~~~powershell
.\part2-microservices\Test-Api.ps1 -AdminCredential $admin
~~~

| Cas via la gateway | GET | POST | DELETE |
|---|---:|---:|---:|
| Sans jeton | 401 | | |
| user1 | 200 | 403 | 403 |
| admin1 | 200 | 201 | 204 |
| Jeton d’accès expiré sur /customers | 401 | | |

La matrice a été rejouée sur les deux ressources. Les requêtes directes sans jeton et en écriture avec USER ont également été rejetées par les services.

![Appels réels à la gateway et aux services Spring](docs/img/12_api_401_403_200.png)

## Étape 7 · Connecter Angular à Keycloak

Angular initialise keycloak-angular au démarrage.

~~~typescript
provideKeycloak({
  config: { url: 'http://localhost:8080', realm: 'tp5-realm', clientId: 'tp5-angular' },
  initOptions: { onLoad: 'check-sso', pkceMethod: 'S256', checkLoginIframe: false },
})
~~~

Le garde redirige les utilisateurs anonymes vers Keycloak et vérifie USER ou ADMIN sur les deux listes. L’intercepteur rafraîchit le jeton au besoin et ajoute Authorization uniquement aux requêtes vers localhost:8888. La barre de navigation affiche preferred_username. Les actions d’ajout et de suppression sont affichées pour ADMIN.

Playwright a vérifié le challenge PKCE S256, le retour de la page de connexion vers /customers et l’affichage de l’identifiant. Pour user1, les deux listes étaient accessibles sans actions d’administration. Pour admin1, le scénario a créé et supprimé un client et un produit. Après la déconnexion, les deux parcours ont à nouveau exigé la connexion sur une page protégée.

![Page de connexion Keycloak ouverte par le garde Angular](docs/img/13_angular_login_keycloak.png)

![Catalogue ouvert par user1](docs/img/14_angular_user.png)

![Catalogue ouvert par admin1, avec les actions d’administration](docs/img/15_angular_admin.png)

## Comment lancer le projet

1. **Keycloak.** Suivez les [commandes d’installation](part1-keycloak/README.md#télécharger-et-démarrer), puis exécutez Initialize-Realm.ps1 avec -IncludeAngular. La console répond sur [localhost:8080/admin](http://localhost:8080/admin/).
2. **Microservices.** Depuis la racine du dépôt, sélectionnez le JDK 17. Construisez les trois modules, puis exécutez chaque JAR dans un terminal séparé.

   ~~~powershell
   $env:JAVA_HOME = 'C:\chemin\vers\jdk-17'
   $env:Path = "$env:JAVA_HOME\bin;$env:Path"

   mvn.cmd -f part2-microservices/customer-service/pom.xml clean package
   mvn.cmd -f part2-microservices/inventory-service/pom.xml clean package
   mvn.cmd -f part2-microservices/gateway/pom.xml clean package

   java -jar part2-microservices/customer-service/target/customer-service-1.0.0.jar     # 8081
   java -jar part2-microservices/inventory-service/target/inventory-service-1.0.0.jar  # 8082
   ~~~

3. **Gateway.** Après le démarrage des microservices, lancez la gateway dans un autre terminal.

   ~~~powershell
   java -jar part2-microservices/gateway/target/gateway-1.0.0.jar                      # 8888
   ~~~

4. **Angular.** Depuis le dossier part2-microservices/angular-app, installez les dépendances verrouillées, construisez et démarrez sur [localhost:4200](http://localhost:4200/).

   ~~~powershell
   npm.cmd ci
   npm.cmd run build
   npm.cmd start
   ~~~

5. **Validation.** Avec tous les processus actifs, rejouez les scripts PowerShell présentés plus haut. Depuis le dossier Angular, lancez ensuite les commandes ci-dessous.

   ~~~powershell
   node node_modules/playwright/cli.js install chromium --only-shell
   npm.cmd run test:e2e
   node e2e/render-http.mjs

   $admin = Get-Credential -Message 'Compte administrateur local de Keycloak'
   $env:TP5_CONSOLE_USER = $admin.UserName
   $env:TP5_CONSOLE_PASSWORD = $admin.GetNetworkCredential().Password
   try {
       node e2e/capture-keycloak.mjs
   } finally {
       Remove-Item Env:TP5_CONSOLE_USER, Env:TP5_CONSOLE_PASSWORD
   }
   ~~~

| Compte de démonstration | Mot de passe | Rôles |
|---|---|---|
| user1 | Tp5-User1-demo! | USER |
| admin1 | Tp5-Admin1-demo! | USER et ADMIN |

**Ne pas utiliser en production.** Ces mots de passe servent uniquement aux comptes de test.

## Limites

Keycloak 19 est ancien et le mode start-dev est destiné à un environnement local. Les clients et les mots de passe fournis sont réservés au développement. Le password grant manipule directement le mot de passe et sert à l’exercice. Le flux du navigateur utilise PKCE. H2 garde les données du catalogue en mémoire et les réinitialise au redémarrage. Le build Angular émet deux avertissements CommonJS pour les dépendances de keycloak-js 19.0.3.
