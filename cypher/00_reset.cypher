// =====================================================================
// 00_reset.cypher — apaga TODOS os dados do banco (use com cuidado!)
// ---------------------------------------------------------------------
// Útil para recomeçar a carga do zero durante os testes.
// As constraints e índices NÃO são apagados (o 01_constraints usa
// IF NOT EXISTS, então pode rodar de novo sem problema).
//
// Para bancos grandes (milhões de nós), apagar tudo de uma vez estoura
// memória. Nesse caso use lotes — e, no Neo4j Browser, comece com :auto
//   :auto MATCH (n) CALL (n) { DETACH DELETE n } IN TRANSACTIONS OF 10000 ROWS
// =====================================================================

MATCH (n)
DETACH DELETE n;
