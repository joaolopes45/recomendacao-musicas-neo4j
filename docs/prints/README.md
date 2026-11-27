# Prints das evidências visuais

Salve aqui os prints com **exatamente estes nomes**: o README principal já aponta para eles.
As queries de grafo estão em [`cypher/05_visual_queries.cypher`](../../cypher/05_visual_queries.cypher) e as de tabela em [`cypher/04_business_queries.cypher`](../../cypher/04_business_queries.cypher).

| Arquivo | Query | O que deve aparecer |
|---|---|---|
| `01-schema.png` | V1 `CALL db.schema.visualization()` | Os 4 labels e os 7 tipos de relação |
| `02-perfil-ana.png` | V2 | Ana (u01) no centro, ligada às músicas, artistas e pessoas que segue |
| `03-por-que-pais-e-filhos.png` | V3 | Os caminhos que explicam a recomendação nº 1 da Ana |
| `04-hierarquia-generos.png` | V4 | Árvore de gêneros (Pop Rock com dois pais) |
| `05-rede-social.png` | V5 | Quem segue quem entre os usuários |
| `06-similaridade.png` | V6 | "Ilhas" de músicas parecidas (rock, MPB, sertanejo, rap...) |
| `07-cold-start-paula.png` | V7 | Por onde a Paula (u15, sem escutas) se conecta ao grafo |
| `08-q7-recomendacao-hibrida.png` | Q7 (aba **Table**) | Top 10 da Ana com as colunas de explicação |
| `09-q11-cold-start.png` | Q11 (aba **Table**) | Recomendações para a Paula |

## Dicas para prints bonitos

- No Neo4j Browser, clique no label no topo do resultado (ex.: `User`) para mudar **cor**, **tamanho** e a **legenda** (use `name` para User/Artist e `title` para Song).
- Arraste os nós para separar os grupos antes do print. Zoom de ~80% costuma caber bem.
- Prefira o tema claro e corte só a área do grafo (Win + Shift + S no Windows).
- Para algo mais "apresentável", o **Neo4j Explore/Bloom** (no Aura) permite agrupar por label e aplicar estilos por propriedade.
