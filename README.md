# La recette de papi : escape game géographique

Projet web ING2 (Géodata Paris), fait à partir du [webaz-docker-starter-kit](https://github.com/iamvdo/webaz-docker-starter-kit).

Le patron d'un pub irlandais cherche la recette de bière de son arrière-grand-père. L'enquête part de Dublin, passe par Berlin, Bruxelles, Strasbourg et Haguenau, et se termine à Paris.

Le joueur clique sur les objets de la carte, les ramasse dans son inventaire, s'en sert pour débloquer d'autres objets et trouve des codes. Une case « Tricher » affiche une heatmap des objets. Les 10 meilleurs scores sont affichés sur l'accueil.

## Installation

Il faut Docker Desktop lancé.

```bash
git clone https://github.com/Melkingane/StartKit_ProjetWEB.git
cd StartKit_ProjetWEB
docker compose up -d
```

Au premier démarrage, PostgreSQL exécute `db/init.sql` (tables et scénario).

Pour GeoServer, copier le dossier `workspaces` exporté puis redémarrer :

```bash
docker compose cp ./geoserver-workspaces/. geoserver:/opt/geoserver/data_dir/workspaces/
docker compose restart geoserver
```

| Service | Adresse | Identifiants |
|---|---|---|
| Jeu | http://localhost:1234 | |
| API | http://localhost:1234/api/objets | |
| pgAdmin | http://localhost:5050 | admin@admin.com / admin (serveur : host `db`, postgres / postgres) |
| GeoServer | http://localhost:8080/geoserver | admin / geoserver |

Fichiers rendus :
- `db/init.sql` : création des tables et données du scénario
- `db/backup.sql` : export de la base avec `pg_dump --inserts`
- `geoserver-workspaces/` : export du dossier `workspaces` de GeoServer

## Organisation du code

| Fichier | Rôle |
|---|---|
| `db/init.sql` | Tables et scénario |
| `apache-php/src/index.php` | Routes de l'API et page d'accueil |
| `apache-php/src/views/jeu.php` | Page du jeu (carte, panneau, fenêtre d'accueil) |
| `apache-php/src/js/jeu.js` | Application Vue.js et carte Leaflet |
| `apache-php/src/css/style.css` | Style |

## Base de données

On a fait une table par classe du modèle : `objet` pour les attributs communs, et une table pour chaque sous-classe qui a ses propres attributs, liée à `objet` par l'id.

| Table | Classe | Colonnes |
|---|---|---|
| `objet` | `Objet` | `nom`, `geom`, `zoom_min`, icône, `depart`, `type`, `final`, `message` |
| `objet_code` | `ObjetCode` | `code` |
| `objet_bloque` | `ObjetBloqueParObjet` et `ObjetBloqueParCode` | `indice`, `id_libere`, `id_debloquant` ou `code` |
| `score` | | `pseudo`, `points` |

Choix :
- La position est un `geometry(Point, 4326)`, en WGS84 comme Leaflet et GeoServer.
- L'icône est stockée en 5 colonnes (`icone_url`, `icone_largeur`, `icone_hauteur`, `ancre_x`, `ancre_y`), qui correspondent aux options de `L.icon`.
- `ObjetRecuperable` n'a pas d'attribut propre, donc pas de table : `type = 'recuperable'` suffit.
- Les deux objets bloqués partagent une seule table, car `ObjetBloqueParCode` hérite de `ObjetBloqueParObjet` (même indice, même objet libéré). Un objet bloqué par objet remplit `id_debloquant`, un objet bloqué par code remplit `code`.
- `idBloque` est remplacé par deux colonnes : `id_libere` (l'objet qui apparaît) et `id_debloquant` (l'objet à utiliser).
- `type` indique la sous-classe ; le client s'en sert pour savoir quoi faire au clic.
- On a ajouté `final` (l'objet qui termine la partie) et `message` (le texte affiché au clic). Le scénario est donc entièrement dans la base, le code ne contient aucun objet en dur.

## API

| Route | Rôle |
|---|---|
| `GET api/objets` | Objets de départ (`depart = true`) |
| `GET api/objets/N` | Objet d'id N (404 s'il n'existe pas) |
| `GET api/scores` | 10 meilleurs scores |
| `POST api/scores` | Enregistre `{ "pseudo": "...", "points": 1234 }` |

Choix :
- La connexion PDO est déclarée une fois avec `Flight::register` et réutilisée avec `Flight::db()`.
- Une seule requête avec `LEFT JOIN objet_code` et `LEFT JOIN objet_bloque` ; les champs qui ne concernent pas l'objet valent `null`.
- `objet_code.code` et `objet_bloque.code` ont le même nom, le second est renommé `code_attendu`.
- La géométrie est renvoyée en deux nombres `lon` et `lat` (`ST_X`, `ST_Y`), utilisables directement dans `L.marker([objet.lat, objet.lon])`.
- PDO renvoie déjà les entiers et booléens avec le bon type. `lon` et `lat` arrivent en texte, ils sont convertis en `float` dans `typerObjet`. Les codes restent des chaînes pour garder un éventuel 0 au début.
- Les requêtes avec paramètre sont préparées (`prepare`, `execute`).

## Interface (Vue.js et Leaflet)

On a pris Leaflet plutôt qu'OpenLayers : il a été vu en cours, il est plus simple, `L.icon` correspond à l'icône du modèle et `L.tileLayer.wms` suffit pour la heatmap. Les fonctions en plus d'OpenLayers ne servent pas ici. Fond de carte OpenStreetMap.

Vue.js (Options API, par CDN) gère le panneau : message, formulaire de code, inventaire, score, fenêtre d'accueil. La carte est créée dans `mounted`. Elle n'est pas dans `data()` car elle n'a pas besoin d'être réactive.

Actions (commentées dans `js/jeu.js`) :

| Action | Méthode |
|---|---|
| Chargement des objets de départ et du Hall of fame | `mounted` |
| Création d'un marqueur | `ajouterObjet` |
| Affichage selon le zoom | `majVisibilite` |
| Clic sur un objet selon son type | `cliquerObjet` |
| Récupérable : va dans l'inventaire | `cliquerObjet` |
| Code : affiche le code | `cliquerObjet` |
| Bloqué par objet sans le bon objet : appel API pour le nom de l'objet attendu, et indice | `cliquerObjet` |
| Bloqué par code : appel API, puis formulaire | `cliquerObjet` |
| Vérification du code | `verifierCode` |
| Déblocage : l'objet libéré est demandé à l'API et ajouté | `debloquer` |
| Sélection dans l'inventaire | `selectionner` |
| Case « Tricher » | `basculerTriche` |
| Fin de partie et score | `terminer` |
| Envoi du score | `enregistrerScore` |

Les objets de l'inventaire ne sont pas consommés : la lettre de papi sert deux fois.

## GeoServer

- Espace de travail `escape`, entrepôt `postgis` (hôte `db`), couche `escape:objet`.
- Style `heatmap` (`geoserver-workspaces/escape/styles/heatmap.sld`) : le style HeatMap de la consigne avec un rayon de 40 pixels pour être visible à l'échelle de l'Europe, et les couleurs du site.
- Dans le jeu, la couche WMS est ajoutée quand on coche « Tricher » et retirée quand on décoche. Elle montre tous les objets, même ceux pas encore débloqués.

## Score

```
score = 10000 - secondes de jeu - 100 par mauvais code - 1000 si on a triché (minimum 0)
```

Le chrono démarre quand on clique sur Jouer. La triche compte dès que la case a été cochée une fois. À la fin, le joueur entre son pseudo et le score est envoyé avec `POST api/scores`.

## Solutions

Coordonnées en latitude, longitude. Le zoom est le zoom minimal pour voir l'objet.

| Étape | Lieu | Position | Zoom | Action | Résultat |
|---|---|---|---|---|---|
| 1 | Pub à Dublin (Temple Bar) | 53.34550, -6.26430 | 4 | Récupérer la lettre de papi | Lettre dans l'inventaire |
| 2 | Contact à Berlin | 52.52190, 13.41320 | 11 | Récupérer la carte de visite du cousin | Carte dans l'inventaire |
| 3 | Cousin à Bruxelles | 50.84670, 4.35170 | 12 | Sélectionner « Contact à Berlin », cliquer le cousin | L'homme sous la cathédrale apparaît |
| 4 | Homme sous la cathédrale (Strasbourg) | 48.58180, 7.75090 | 12 | Code **1984** (Orwell) | Le carton d'invitation apparaît |
| 5 | Carton d'invitation (Strasbourg) | 48.58200, 7.75110 | 12 | Le récupérer | Carton dans l'inventaire |
| 6 | Fête du houblon (Haguenau) | 48.81427, 7.78949 | 14 | Sélectionner « Carton d'invitation », cliquer la fête | Le billet du voleur apparaît |
| 7 | Billet du voleur (Haguenau) | 48.81447, 7.78969 | 14 | Le récupérer | Billet dans l'inventaire |
| 8 | Le voleur (gare Marne-la-Vallée Chessy) | 48.86980, 2.78260 | 14 | Sélectionner « Billet du voleur », cliquer le voleur | La carte chiffrée apparaît |
| 9 | Carte chiffrée (gare de Chessy) | 48.87000, 2.78280 | 14 | La récupérer | Carte dans l'inventaire |
| 10 | École Géodata Paris (Champs-sur-Marne) | 48.84100, 2.58730 | 15 | Sélectionner « Carte chiffrée », cliquer l'école | Le point du Marais apparaît |
| 11 | Point dans le Marais (Paris) | 48.85560, 2.36550 | 15 | Lire le code **1516** | |
| 12 | Tour Eiffel | 48.85840, 2.29450 | 15 | Sélectionner « Pub à Dublin (lettre de papi) », cliquer la tour | Le coffre de papi apparaît à Dublin |
| 13 | Coffre de papi (pub à Dublin) | 53.34560, -6.26420 | 8 | Code **1516** | Le Viaduc Café apparaît |
| 14 | Viaduc Café (Paris 12e) | 48.84700, 2.37300 | 14 | Cliquer : fin de partie | Score et pseudo |

Objets visibles au départ : 1, 2, 3, 6, 8, 10 et 12.

## Crédits

- Fond de carte : © contributeurs [OpenStreetMap](https://www.openstreetmap.org/copyright)
- Icônes : [Twemoji](https://github.com/jdecked/twemoji), licence CC-BY 4.0
- Leaflet, Vue.js, FlightPHP
