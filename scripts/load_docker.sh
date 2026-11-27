#!/usr/bin/env bash
# ---------------------------------------------------------------------
# Carrega o projeto inteiro no Neo4j do docker-compose, via cypher-shell.
# Uso (na raiz do repositório, com o container rodando):
#     bash scripts/load_docker.sh
# No Windows, rode pelo Git Bash ou WSL.
# ---------------------------------------------------------------------
set -euo pipefail

CONTAINER="neo4j-musicas"
NEO4J_USER="neo4j"
NEO4J_PASS="${NEO4J_PASSWORD:-musicas123}"
PARAMS='{baseUrl: "file:///", userId: "u01"}'

shell() {
  docker exec -i "$CONTAINER" cypher-shell -u "$NEO4J_USER" -p "$NEO4J_PASS" "$@"
}

echo "Aguardando o Neo4j ficar pronto..."
for _ in $(seq 1 60); do
  if echo "RETURN 1;" | shell >/dev/null 2>&1; then break; fi
  sleep 2
done

for script in 01_constraints.cypher 02_load_data.cypher 03_similarity.cypher; do
  echo ">> Executando $script"
  shell -P "$PARAMS" -f "/cypher/$script"
done

echo
echo "Carga concluída. Abra http://localhost:7474, rode ':param userId => \"u01\"'"
echo "e depois as queries de cypher/04_business_queries.cypher."
