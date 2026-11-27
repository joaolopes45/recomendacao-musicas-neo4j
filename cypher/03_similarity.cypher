// =====================================================================
// 03_similarity.cypher — materializa (Song)-[:SIMILAR_TO]->(Song)
// ---------------------------------------------------------------------
// Ideia: "quem ouviu X também ouviu Y". Duas músicas são parecidas quando
// têm muitos ouvintes em comum. Usamos o índice de Jaccard:
//
//                  |ouvintes(X) ∩ ouvintes(Y)|
//   jaccard(X,Y) = ---------------------------
//                  |ouvintes(X) ∪ ouvintes(Y)|
//
// Por que materializar? Calcular isso a cada pedido de recomendação é
// caro (caminho de 2 saltos passando por todos os ouvintes). Gravando o
// resultado como relação, a recomendação vira uma leitura de 1 salto.
// Em produção, este script rodaria em lote (ex.: toda madrugada).
//
// Filtros usados (ajuste conforme o tamanho do dataset):
//   - pelo menos 2 ouvintes em comum (evita "coincidência" de 1 pessoa)
//   - jaccard >= 0.4
// Com o dataset de exemplo, são criadas 59 relações SIMILAR_TO.
// =====================================================================

// 1) Remove o cálculo anterior (o script pode ser executado de novo)
MATCH ()-[r:SIMILAR_TO]->()
DELETE r;

// 2) Calcula e grava a similaridade entre pares de músicas
MATCH (s1:Song)<-[:LISTENED]-(:User)-[:LISTENED]->(s2:Song)
WHERE s1.songId < s2.songId              // cada par uma vez só (A-B, não B-A)
WITH s1, s2, count(*) AS emComum
WHERE emComum >= 2
WITH s1, s2, emComum,
     COUNT { (s1)<-[:LISTENED]-(:User) } AS ouvintes1,
     COUNT { (s2)<-[:LISTENED]-(:User) } AS ouvintes2
WITH s1, s2, emComum,
     toFloat(emComum) / (ouvintes1 + ouvintes2 - emComum) AS jaccard
WHERE jaccard >= 0.4
MERGE (s1)-[r:SIMILAR_TO]->(s2)
SET r.jaccard         = round(jaccard, 3),
    r.commonListeners = emComum;

// 3) Conferência
MATCH ()-[r:SIMILAR_TO]->()
RETURN count(r) AS relacoesSimilarTo,
       round(avg(r.jaccard), 3) AS jaccardMedio;
