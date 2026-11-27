// =====================================================================
// 02_load_data.cypher — carga dos CSVs com LOAD CSV
// ---------------------------------------------------------------------
// ANTES DE RODAR, defina o parâmetro $baseUrl (pasta onde estão os CSVs):
//
//   Neo4j local / Docker (CSVs na pasta "import" do Neo4j):
//     :param baseUrl => 'file:///'
//
//   Neo4j AuraDB (nuvem não lê arquivos locais, só URLs públicas):
//     :param baseUrl => 'https://raw.githubusercontent.com/joaolopes45/recomendacao-musicas-neo4j/main/data/'
//
//   cypher-shell (via linha de comando):
//     cypher-shell -u neo4j -p SENHA -P '{baseUrl: "file:///"}' -f cypher/02_load_data.cypher
//
// Regras seguidas em todo o script:
//  - LOAD CSV lê TUDO como texto -> converter com toInteger(), date() etc.
//  - MERGE (e não CREATE) -> o script pode rodar várias vezes sem duplicar.
//  - Nas relações: primeiro MATCH dos dois nós, depois MERGE só da relação.
//    (MERGE do padrão inteiro criaria nós "fantasmas" duplicados.)
//  - A ordem importa: nós primeiro, relações depois.
// =====================================================================


// ---------------------------------------------------------------------
// 1) Gêneros
// ---------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM $baseUrl + 'genres.csv' AS row
MERGE (:Genre {name: trim(row.name)});


// ---------------------------------------------------------------------
// 2) Hierarquia de gêneros  (Genre)-[:SUBGENRE_OF]->(Genre)
//    A coluna "parents" pode ter vários pais separados por "|"
//    (ex.: Pop Rock -> Rock|Pop). Campo vazio chega como null.
// ---------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM $baseUrl + 'genres.csv' AS row
WITH row
WHERE row.parents IS NOT NULL AND trim(row.parents) <> ''
UNWIND split(row.parents, '|') AS parentName
MATCH (g:Genre {name: trim(row.name)})
MATCH (p:Genre {name: trim(parentName)})
MERGE (g)-[:SUBGENRE_OF]->(p);


// ---------------------------------------------------------------------
// 3) Artistas
// ---------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM $baseUrl + 'artists.csv' AS row
MERGE (a:Artist {artistId: row.artistId})
SET a.name    = row.name,
    a.country = row.country;


// ---------------------------------------------------------------------
// 4) Usuários
// ---------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM $baseUrl + 'users.csv' AS row
MERGE (u:User {userId: row.userId})
SET u.name       = row.name,
    u.city       = row.city,
    u.signupDate = date(row.signupDate);


// ---------------------------------------------------------------------
// 5) Músicas + (Song)-[:PERFORMED_BY]->(Artist) + (Song)-[:HAS_GENRE]->(Genre)
//    Uma música pode ter vários gêneros ("Funk Carioca|Pop").
// ---------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM $baseUrl + 'songs.csv' AS row
MATCH (a:Artist {artistId: row.artistId})
MERGE (s:Song {songId: row.songId})
SET s.title = row.title,
    s.year  = toInteger(row.year)
MERGE (s)-[:PERFORMED_BY]->(a)
WITH s, row
UNWIND split(row.genres, '|') AS genreName
MATCH (g:Genre {name: trim(genreName)})
MERGE (s)-[:HAS_GENRE]->(g);


// ---------------------------------------------------------------------
// 6) Escutas  (User)-[:LISTENED {playCount, lastPlayedAt}]->(Song)
//    Uma relação por par usuário-música, com o total de plays agregado.
// ---------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM $baseUrl + 'listens.csv' AS row
MATCH (u:User {userId: row.userId})
MATCH (s:Song {songId: row.songId})
MERGE (u)-[l:LISTENED]->(s)
SET l.playCount    = toInteger(row.playCount),
    l.lastPlayedAt = date(row.lastPlayedAt);


// ---------------------------------------------------------------------
// 7) Curtidas  (User)-[:LIKED {likedAt}]->(Song)
// ---------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM $baseUrl + 'likes.csv' AS row
MATCH (u:User {userId: row.userId})
MATCH (s:Song {songId: row.songId})
MERGE (u)-[r:LIKED]->(s)
SET r.likedAt = date(row.likedAt);


// ---------------------------------------------------------------------
// 8) Usuário segue artista  (User)-[:FOLLOWS {since}]->(Artist)
// ---------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM $baseUrl + 'follows_artists.csv' AS row
MATCH (u:User {userId: row.userId})
MATCH (a:Artist {artistId: row.artistId})
MERGE (u)-[f:FOLLOWS]->(a)
SET f.since = date(row.since);


// ---------------------------------------------------------------------
// 9) Usuário segue usuário  (User)-[:FOLLOWS {since}]->(User)
//    Mesmo tipo de relação, destino diferente (rede social).
// ---------------------------------------------------------------------
LOAD CSV WITH HEADERS FROM $baseUrl + 'follows_users.csv' AS row
MATCH (follower:User {userId: row.followerId})
MATCH (followed:User {userId: row.followedId})
MERGE (follower)-[f:FOLLOWS]->(followed)
SET f.since = date(row.since);


// ---------------------------------------------------------------------
// 10) Conferência: quantos nós e relações de cada tipo foram criados
//     Esperado com o dataset de exemplo:
//       Genre 16 | Artist 23 | Song 48 | User 15
//       SUBGENRE_OF 7 | PERFORMED_BY 48 | HAS_GENRE 57 | LISTENED 102
//       LIKED 52 | FOLLOWS 58 (33 para artistas + 25 entre usuários)
// ---------------------------------------------------------------------
MATCH (n)
RETURN 'nó' AS tipo, labels(n)[0] AS nome, count(*) AS total
UNION ALL
MATCH ()-[r]->()
RETURN 'relação' AS tipo, type(r) AS nome, count(*) AS total;
