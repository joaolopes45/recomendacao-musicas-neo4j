// =====================================================================
// 04_business_queries.cypher — perguntas de negócio respondidas pelo grafo
// ---------------------------------------------------------------------
// Defina o usuário analisado antes de rodar (Neo4j Browser / Aura):
//     :param userId => 'u01'
// No cypher-shell:
//     cypher-shell ... -P '{userId: "u01"}' -f cypher/04_business_queries.cypher
//
// u01 = Ana Souza, fã de rock nacional e rock dos anos 90/2000.
// Troque por outro usuário (u02 ... u14) para ver como as respostas mudam.
//
// Convenções:
//  - NOT EXISTS { (u)-[:LISTENED]->(rec) } -> nunca recomendar o que a
//    pessoa já ouviu.
//  - Os ORDER BY têm critério de desempate (ex.: título) para o resultado
//    ser sempre o mesmo, o que facilita comparar com o README.
//  - Requer Neo4j 5.x ou 2025+ (subqueries COUNT { } / EXISTS { }).
// =====================================================================


// ---------------------------------------------------------------------
// Q1. PERFIL DE ESCUTA
// Pergunta: Quais gêneros o usuário mais ouve?
// Uso: entender o gosto do usuário e alimentar as recomendações.
// ---------------------------------------------------------------------
MATCH (u:User {userId: $userId})-[l:LISTENED]->(:Song)-[:HAS_GENRE]->(g:Genre)
RETURN g.name             AS genero,
       sum(l.playCount)   AS totalPlays,
       count(*)           AS musicas
ORDER BY totalPlays DESC, genero;


// ---------------------------------------------------------------------
// Q2. FILTRAGEM COLABORATIVA ("quem ouve o que você ouve também ouve...")
// Pergunta: Que músicas pessoas com gosto parecido ouvem e o usuário não?
// Como: 1) acha os 5 usuários com mais músicas em comum (vizinhos)
//       2) soma os plays dos vizinhos em cada música nova, ponderando
//          pelo tamanho da afinidade (emComum).
// ---------------------------------------------------------------------
MATCH (u:User {userId: $userId})-[:LISTENED]->(s:Song)<-[:LISTENED]-(outro:User)
WITH u, outro, count(s) AS emComum
ORDER BY emComum DESC, outro.name
LIMIT 5
MATCH (outro)-[l:LISTENED]->(rec:Song)
WHERE NOT EXISTS { (u)-[:LISTENED]->(rec) }
WITH rec, sum(emComum * l.playCount) AS score, collect(outro.name) AS ouvidaPor
MATCH (rec)-[:PERFORMED_BY]->(a:Artist)
RETURN rec.title AS musica, a.name AS artista, score, ouvidaPor
ORDER BY score DESC, musica
LIMIT 10;


// ---------------------------------------------------------------------
// Q3. USUÁRIOS COM GOSTO PARECIDO (similaridade de Jaccard)
// Pergunta: Quem são as "almas gêmeas musicais" do usuário?
// Jaccard = músicas em comum / músicas ouvidas por um OU pelo outro.
// Diferente de só contar músicas em comum, não favorece quem ouve muito.
// ---------------------------------------------------------------------
MATCH (u:User {userId: $userId})-[:LISTENED]->(s:Song)<-[:LISTENED]-(outro:User)
WITH u, outro, count(s) AS intersecao
WITH outro, intersecao,
     COUNT { (u)-[:LISTENED]->(:Song) }     AS totalU,
     COUNT { (outro)-[:LISTENED]->(:Song) } AS totalOutro
RETURN outro.name AS usuario,
       intersecao AS musicasEmComum,
       round(toFloat(intersecao) / (totalU + totalOutro - intersecao), 3) AS jaccard
ORDER BY jaccard DESC, usuario
LIMIT 5;


// ---------------------------------------------------------------------
// Q4. RECOMENDAÇÃO POR CONTEÚDO (gêneros favoritos)
// Pergunta: Que músicas dos 3 gêneros favoritos o usuário ainda não ouviu?
// Útil quando o usuário tem poucos "vizinhos" (filtragem colaborativa fraca).
// ---------------------------------------------------------------------
MATCH (u:User {userId: $userId})-[l:LISTENED]->(:Song)-[:HAS_GENRE]->(g:Genre)
WITH u, g, sum(l.playCount) AS afinidade
ORDER BY afinidade DESC, g.name
LIMIT 3
MATCH (g)<-[:HAS_GENRE]-(rec:Song)
WHERE NOT EXISTS { (u)-[:LISTENED]->(rec) }
WITH rec, collect(g.name) AS generos, sum(afinidade) AS afinidadeGenero
MATCH (rec)-[:PERFORMED_BY]->(a:Artist)
RETURN rec.title AS musica, a.name AS artista, generos, afinidadeGenero,
       COUNT { (rec)<-[:LISTENED]-(:User) } AS ouvintes
ORDER BY afinidadeGenero DESC, ouvintes DESC, musica
LIMIT 10;


// ---------------------------------------------------------------------
// Q5. NOVIDADES DE ARTISTAS SEGUIDOS
// Pergunta: Quais músicas dos artistas que o usuário segue ele ainda não ouviu?
// Uso: notificação "Saiu/tem música nova de quem você segue".
// ---------------------------------------------------------------------
MATCH (u:User {userId: $userId})-[f:FOLLOWS]->(a:Artist)<-[:PERFORMED_BY]-(rec:Song)
WHERE NOT EXISTS { (u)-[:LISTENED]->(rec) }
RETURN a.name AS artista, rec.title AS musica, f.since AS segueDesde,
       COUNT { (rec)<-[:LISTENED]-(:User) } AS ouvintes
ORDER BY ouvintes DESC, musica;


// ---------------------------------------------------------------------
// Q6. RECOMENDAÇÃO SOCIAL
// Pergunta: O que as pessoas que o usuário segue curtiram e ele não ouviu?
// ---------------------------------------------------------------------
MATCH (u:User {userId: $userId})-[:FOLLOWS]->(amigo:User)-[c:LIKED]->(rec:Song)
WHERE NOT EXISTS { (u)-[:LISTENED]->(rec) }
WITH rec, collect(amigo.name) AS curtidaPor, max(c.likedAt) AS curtidaMaisRecente
MATCH (rec)-[:PERFORMED_BY]->(a:Artist)
RETURN rec.title AS musica, a.name AS artista,
       size(curtidaPor) AS qtdAmigos, curtidaPor, curtidaMaisRecente
ORDER BY qtdAmigos DESC, curtidaMaisRecente DESC, musica
LIMIT 10;


// ---------------------------------------------------------------------
// Q7. RECOMENDAÇÃO HÍBRIDA E EXPLICÁVEL  (a query "principal")
// Pergunta: Quais as 10 melhores sugestões combinando todos os sinais,
//           e POR QUE cada uma foi sugerida?
//
// Sinais (cada um é uma contagem de caminhos no grafo):
//   colaborativo  : caminhos u -> música <- outro usuário -> rec
//   conteudo      : caminhos u -> música -> gênero <- rec
//   artistaSeguido: u segue o artista de rec
//   social        : quantas pessoas que u segue curtiram rec
// Pesos (ajustáveis): 1.0 colaborativo, 0.5 conteúdo, 3 artista, 2 social.
// As colunas de sinais servem de explicação ("porque você segue Pitty").
//
// Obs.: aqui avaliamos todas as músicas do catálogo (ok para 48 músicas).
// Num catálogo grande, comece pelos candidatos vizinhos (como na Q2).
// ---------------------------------------------------------------------
MATCH (u:User {userId: $userId})
MATCH (rec:Song)
WHERE NOT EXISTS { (u)-[:LISTENED]->(rec) }
WITH u, rec,
     COUNT { (u)-[:LISTENED]->(:Song)<-[:LISTENED]-(:User)-[:LISTENED]->(rec) } AS colaborativo,
     COUNT { (u)-[:LISTENED]->(:Song)-[:HAS_GENRE]->(:Genre)<-[:HAS_GENRE]-(rec) } AS conteudo,
     EXISTS { (u)-[:FOLLOWS]->(:Artist)<-[:PERFORMED_BY]-(rec) }                     AS artistaSeguido,
     COUNT { (u)-[:FOLLOWS]->(:User)-[:LIKED]->(rec) }                               AS social
WITH rec, colaborativo, conteudo, artistaSeguido, social,
       1.0 * colaborativo
     + 0.5 * conteudo
     + CASE WHEN artistaSeguido THEN 3.0 ELSE 0.0 END
     + 2.0 * social AS score
WHERE score > 0
MATCH (rec)-[:PERFORMED_BY]->(a:Artist)
RETURN rec.title AS musica, a.name AS artista, score,
       colaborativo, conteudo, artistaSeguido, social
ORDER BY score DESC, musica
LIMIT 10;


// ---------------------------------------------------------------------
// Q8. DESCOBERTA POR GÊNEROS VIZINHOS (hierarquia de gêneros)
// Pergunta: Partindo do gênero favorito, que gêneros "irmãos" (mesmo
//           gênero-pai) o usuário pode explorar?
// Ex.: Rock Nacional -> (pai: Rock) -> Grunge, Indie Rock, Nu Metal...
// Tira o usuário da "bolha" sem pular para algo totalmente diferente.
// ---------------------------------------------------------------------
MATCH (u:User {userId: $userId})-[l:LISTENED]->(:Song)-[:HAS_GENRE]->(g:Genre)
WITH u, g, sum(l.playCount) AS afinidade
ORDER BY afinidade DESC, g.name
LIMIT 1
MATCH (g)-[:SUBGENRE_OF]->(familia:Genre)<-[:SUBGENRE_OF]-(vizinho:Genre)<-[:HAS_GENRE]-(rec:Song)
WHERE NOT EXISTS { (u)-[:LISTENED]->(rec) }
MATCH (rec)-[:PERFORMED_BY]->(a:Artist)
RETURN g.name AS generoFavorito, familia.name AS familia, vizinho.name AS generoVizinho,
       rec.title AS musica, a.name AS artista,
       COUNT { (rec)<-[:LISTENED]-(:User) } AS ouvintes
ORDER BY ouvintes DESC, musica;


// ---------------------------------------------------------------------
// Q9. ARTISTAS PARA SEGUIR
// Pergunta: Quais artistas o usuário ouve bastante mas ainda não segue?
// Uso: botão "Seguir" sugerido na tela do artista.
// ---------------------------------------------------------------------
MATCH (u:User {userId: $userId})-[l:LISTENED]->(:Song)-[:PERFORMED_BY]->(a:Artist)
WHERE NOT EXISTS { (u)-[:FOLLOWS]->(a) }
RETURN a.name AS artista, sum(l.playCount) AS plays, count(*) AS musicasOuvidas
ORDER BY plays DESC, artista
LIMIT 5;


// ---------------------------------------------------------------------
// Q10. TOP DA PLATAFORMA (popularidade geral)
// Pergunta: Quais músicas mais pessoas ouvem? (base para o "cold start")
// ---------------------------------------------------------------------
MATCH (s:Song)<-[l:LISTENED]-(:User)
WITH s, count(l) AS ouvintes, sum(l.playCount) AS plays
MATCH (s)-[:PERFORMED_BY]->(a:Artist)
RETURN s.title AS musica, a.name AS artista, ouvintes,
       COUNT { (s)<-[:LIKED]-(:User) } AS curtidas, plays
ORDER BY ouvintes DESC, curtidas DESC, plays DESC, musica
LIMIT 10;


// ---------------------------------------------------------------------
// Q11. COLD START — usuária nova, sem nenhuma escuta (u15, Paula)
// Pergunta: O que recomendar para quem acabou de chegar?
// Como: usa o pouco que existe — artistas que ela segue (e os gêneros
//       deles + gêneros-pai) e o que as pessoas que ela segue curtiram.
//       Sem nenhum sinal, cai na popularidade geral (lista vazia de
//       gêneros -> todas as músicas entram).
// (userId fixo de propósito: esta query é sobre o caso u15)
// ---------------------------------------------------------------------
MATCH (u:User {userId: 'u15'})
OPTIONAL MATCH (u)-[:FOLLOWS]->(:Artist)<-[:PERFORMED_BY]-(:Song)-[:HAS_GENRE]->(g:Genre)
OPTIONAL MATCH (g)-[:SUBGENRE_OF*0..1]->(gAmplo:Genre)
WITH u, collect(DISTINCT gAmplo) AS generosDeInteresse
MATCH (rec:Song)
WHERE NOT EXISTS { (u)-[:LISTENED]->(rec) }
  AND ( size(generosDeInteresse) = 0
        OR EXISTS { MATCH (rec)-[:HAS_GENRE]->(:Genre)-[:SUBGENRE_OF*0..1]->(x:Genre)
                    WHERE x IN generosDeInteresse } )
WITH u, rec,
     COUNT { (rec)<-[:LISTENED]-(:User) } + 2 * COUNT { (rec)<-[:LIKED]-(:User) } AS popularidade,
     COUNT { (u)-[:FOLLOWS]->(:User)-[:LIKED]->(rec) }                            AS curtidaPorQuemSigo
MATCH (rec)-[:PERFORMED_BY]->(a:Artist)
RETURN rec.title AS musica, a.name AS artista, popularidade, curtidaPorQuemSigo,
       popularidade + 5 * curtidaPorQuemSigo AS score
ORDER BY score DESC, musica
LIMIT 10;


// ---------------------------------------------------------------------
// Q12. "QUEM OUVIU X TAMBÉM OUVIU" (usa SIMILAR_TO do 03_similarity)
// Pergunta: Quais músicas são parecidas com "Tempo Perdido"?
// Uso: seção "Faixas parecidas" na página de uma música.
// ---------------------------------------------------------------------
MATCH (s:Song {title: 'Tempo Perdido'})-[r:SIMILAR_TO]-(outra:Song)-[:PERFORMED_BY]->(a:Artist)
RETURN outra.title AS musica, a.name AS artista,
       r.jaccard AS similaridade, r.commonListeners AS ouvintesEmComum
ORDER BY similaridade DESC, musica;


// ---------------------------------------------------------------------
// Q13. RECOMENDAÇÃO A PARTIR DAS CURTIDAS (item-item, via SIMILAR_TO)
// Pergunta: Com base no que o usuário curtiu, o que mais ele vai gostar?
// Rápida: só 1 salto a partir das curtidas, porque a similaridade já
// foi calculada antes.
// ---------------------------------------------------------------------
MATCH (u:User {userId: $userId})-[:LIKED]->(base:Song)-[r:SIMILAR_TO]-(rec:Song)
WHERE NOT EXISTS { (u)-[:LISTENED]->(rec) }
WITH rec, sum(r.jaccard) AS score, collect(base.title) AS porqueVoceCurtiu
MATCH (rec)-[:PERFORMED_BY]->(a:Artist)
RETURN rec.title AS musica, a.name AS artista,
       round(score, 3) AS score, porqueVoceCurtiu
ORDER BY score DESC, musica
LIMIT 10;


// ---------------------------------------------------------------------
// Q14. USUÁRIOS ECLÉTICOS
// Pergunta: Quem ouve mais "famílias" de gêneros diferentes?
// Uso: público ideal para testar playlists que misturam estilos.
// (subgênero conta como a família do gênero-pai: Grunge -> Rock)
// ---------------------------------------------------------------------
MATCH (u:User)-[:LISTENED]->(:Song)-[:HAS_GENRE]->(g:Genre)
OPTIONAL MATCH (g)-[:SUBGENRE_OF]->(pai:Genre)
WITH u, collect(DISTINCT coalesce(pai.name, g.name)) AS familias
RETURN u.name AS usuario, size(familias) AS qtdFamilias, familias
ORDER BY qtdFamilias DESC, usuario
LIMIT 5;
