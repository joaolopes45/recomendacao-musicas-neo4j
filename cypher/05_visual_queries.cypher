// =====================================================================
// 05_visual_queries.cypher — queries para gerar os PRINTS do README
// ---------------------------------------------------------------------
// Estas queries retornam CAMINHOS (p = ...), então o Neo4j Browser /
// Query mostra o resultado como grafo (aba "Graph"). Rode uma por vez,
// organize os nós arrastando, e salve o print em docs/prints/ com o nome
// indicado em cada bloco (veja docs/prints/README.md).
//
// Dica visual: no Browser, clique no label (ex.: User) no topo do painel
// para escolher cor, tamanho e a propriedade exibida (name / title).
// =====================================================================


// V1 -> docs/prints/01-schema.png
// Esquema real do banco (labels e tipos de relação)
CALL db.schema.visualization();


// V2 -> docs/prints/02-perfil-ana.png
// Tudo que a Ana (u01) faz no grafo: escuta, curte e segue
MATCH p = (u:User {userId: 'u01'})-[:LISTENED|LIKED|FOLLOWS]->()
RETURN p;


// V3 -> docs/prints/03-por-que-pais-e-filhos.png
// Explicação visual da recomendação nº 1 da Ana (Q7):
// caminhos colaborativos (gente que ouve o mesmo), artista seguido e social
MATCH (u:User {userId: 'u01'}), (rec:Song {title: 'Pais e Filhos'})
OPTIONAL MATCH colab  = (u)-[:LISTENED]->(:Song)<-[:LISTENED]-(:User)-[:LISTENED]->(rec)
OPTIONAL MATCH artista = (u)-[:FOLLOWS]->(:Artist)<-[:PERFORMED_BY]-(rec)
OPTIONAL MATCH social = (u)-[:FOLLOWS]->(:User)-[:LIKED]->(rec)
RETURN colab, artista, social;


// V4 -> docs/prints/04-hierarquia-generos.png
// Árvore de gêneros (Pop Rock tem dois pais: Rock e Pop)
MATCH p = (:Genre)-[:SUBGENRE_OF]->(:Genre)
RETURN p;


// V5 -> docs/prints/05-rede-social.png
// Quem segue quem entre os usuários
MATCH p = (:User)-[:FOLLOWS]->(:User)
RETURN p;


// V6 -> docs/prints/06-similaridade.png
// Rede de músicas parecidas (rode o 03_similarity antes).
// Aparecem "ilhas" por estilo: rock nacional, MPB, sertanejo, rap...
MATCH p = (:Song)-[:SIMILAR_TO]->(:Song)
RETURN p;


// V7 -> docs/prints/07-cold-start-paula.png
// Por onde a Paula (u15, sem escutas) se conecta ao resto do grafo
MATCH p = (u:User {userId: 'u15'})-[:FOLLOWS]->()-[:LIKED|PERFORMED_BY]-(:Song)
RETURN p;
