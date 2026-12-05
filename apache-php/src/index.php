<?php

declare(strict_types=1);

require_once 'flight/Flight.php';

// Connexion à la base, réutilisée avec Flight::db()
Flight::register('db', PDO::class, ['pgsql:host=db;port=5432;dbname=mydb', 'postgres', 'postgres', [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
]]);

// Objet + champs de sa sous-classe. objet_bloque.code est renommé code_attendu (même nom que objet_code.code)
const SQL_OBJETS = "
    SELECT o.id, o.nom, o.type,
           ST_X(o.geom) AS lon, ST_Y(o.geom) AS lat,
           o.zoom_min, o.icone_url, o.icone_largeur, o.icone_hauteur, o.ancre_x, o.ancre_y,
           o.depart, o.final, o.message,
           c.code,
           b.indice, b.id_libere, b.id_debloquant, b.code AS code_attendu
    FROM objet o
    LEFT JOIN objet_code c ON c.id_objet = o.id
    LEFT JOIN objet_bloque b ON b.id_objet = o.id
";

// lon et lat arrivent en texte, on les convertit en nombres
function typerObjet(array $objet): array {
    $objet['lon'] = (float) $objet['lon'];
    $objet['lat'] = (float) $objet['lat'];
    return $objet;
}

// GET api/objets : objets de départ
Flight::route('GET /api/objets', function () {
    $objets = Flight::db()->query(SQL_OBJETS . ' WHERE o.depart ORDER BY o.id')->fetchAll();
    Flight::json(array_map('typerObjet', $objets));
});

// GET api/objets/N : un objet
Flight::route('GET /api/objets/@id:[0-9]+', function (string $id) {
    $requete = Flight::db()->prepare(SQL_OBJETS . ' WHERE o.id = ?');
    $requete->execute([(int) $id]);
    $objet = $requete->fetch();
    if ($objet === false) {
        Flight::json(['erreur' => 'Objet introuvable'], 404);
        return;
    }
    Flight::json(typerObjet($objet));
});

// POST api/scores : enregistre un score
Flight::route('POST /api/scores', function () {
    $donnees = Flight::request()->data;
    $requete = Flight::db()->prepare('INSERT INTO score (pseudo, points) VALUES (?, ?) RETURNING id, pseudo, points');
    $requete->execute([$donnees->pseudo, $donnees->points]);
    Flight::json($requete->fetch(), 201);
});

// GET api/scores : 10 meilleurs scores
Flight::route('GET /api/scores', function () {
    $scores = Flight::db()->query('SELECT pseudo, points FROM score ORDER BY points DESC, id LIMIT 10')->fetchAll();
    Flight::json($scores);
});

// Accueil : le jeu
Flight::route('/', function() {
    Flight::render('jeu');
});

Flight::start();

?>