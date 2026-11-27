// =====================================================================
// 01_constraints.cypher — constraints de unicidade e índices
// ---------------------------------------------------------------------
// Rode ANTES da carga. Motivos:
//  1. Unicidade: impede nós duplicados (ex.: dois :User com userId 'u01')
//     se o script de carga for executado mais de uma vez.
//  2. Desempenho: cada constraint de unicidade cria um índice. O MERGE e
//     o MATCH por ID deixam de varrer todos os nós (NodeByLabelScan) e
//     passam a usar busca no índice (NodeUniqueIndexSeek).
//
// Constraints de unicidade funcionam na Community Edition e no Aura Free.
// (Constraints de existência de propriedade exigem a Enterprise.)
// =====================================================================

CREATE CONSTRAINT user_id IF NOT EXISTS
FOR (u:User) REQUIRE u.userId IS UNIQUE;

CREATE CONSTRAINT artist_id IF NOT EXISTS
FOR (a:Artist) REQUIRE a.artistId IS UNIQUE;

CREATE CONSTRAINT song_id IF NOT EXISTS
FOR (s:Song) REQUIRE s.songId IS UNIQUE;

CREATE CONSTRAINT genre_name IF NOT EXISTS
FOR (g:Genre) REQUIRE g.name IS UNIQUE;

// Índices para buscas por texto feitas nas queries de negócio
CREATE INDEX song_title IF NOT EXISTS
FOR (s:Song) ON (s.title);

CREATE INDEX artist_name IF NOT EXISTS
FOR (a:Artist) ON (a.name);

// Conferir o que foi criado:
SHOW CONSTRAINTS;
