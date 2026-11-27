# 🎵 Recomendação de Músicas com Grafos (Neo4j)

![Neo4j](https://img.shields.io/badge/Neo4j-5.x%20%7C%202025%2B-018BFF?logo=neo4j&logoColor=white)
![Cypher](https://img.shields.io/badge/Cypher-queries%20comentadas-008CC1)
![Docker](https://img.shields.io/badge/Docker-compose-2496ED?logo=docker&logoColor=white)
![Python](https://img.shields.io/badge/Python-3.10%2B-3776AB?logo=python&logoColor=white)

Sistema de recomendação de músicas que usa um **banco de dados em grafo** para encontrar padrões de escuta e sugerir novas faixas, combinando **filtragem colaborativa**, **conteúdo (gêneros)**, **artistas seguidos** e **rede social**, com uma explicação do *porquê* de cada sugestão.

Projeto desenvolvido para o desafio de projeto de **Banco de Dados em Grafos (Neo4j)** da [DIO](https://www.dio.me/).

---

## 📑 Sumário

1. [Contexto do problema](#1-contexto-do-problema)
2. [Por que grafos?](#2-por-que-grafos)
3. [Modelo do grafo](#3-modelo-do-grafo)
4. [Dataset](#4-dataset)
5. [Como executar](#5-como-executar)
6. [Perguntas de negócio](#6-perguntas-de-negócio)
7. [Evidências visuais](#7-evidências-visuais)
8. [Dificuldades e soluções (troubleshooting)](#8-dificuldades-e-soluções-troubleshooting)
9. [Melhorias futuras](#9-melhorias-futuras)
10. [Estrutura do repositório](#10-estrutura-do-repositório)

---

## 1. Contexto do problema

Uma plataforma de streaming quer aumentar o engajamento sugerindo músicas que o usuário **ainda não ouviu**, mas que **provavelmente vai gostar**. Os dados disponíveis são:

- **quem ouviu o quê** e quantas vezes (sinal implícito);
- **quem curtiu o quê** (sinal explícito);
- **quem segue quais artistas** e **quais outros usuários**;
- o **catálogo**: músicas, artistas e gêneros (com subgêneros).

O sistema precisa:

- representar **usuários, músicas, artistas e gêneros** como nós;
- representar **interações (escutar, curtir, seguir)** como relações com propriedades;
- gerar **recomendações personalizadas** com consultas **Cypher**, explicando o motivo de cada sugestão;
- lidar com o **usuário novo** (sem histórico), o famoso *cold start*.

## 2. Por que grafos?

Recomendação é, no fundo, uma pergunta sobre **conexões**: *"pessoas que ouvem o que você ouve também ouvem…"*. Isso é um caminho de 3 saltos:

```
(você) -[ouviu]-> (música) <-[ouviu]- (outra pessoa) -[ouviu]-> (música nova)
```

**No modelo relacional**, cada salto vira um `JOIN` da tabela de escutas com ela mesma:

```sql
SELECT l3.song_id, COUNT(*) AS score
FROM listens l1
JOIN listens l2 ON l2.song_id = l1.song_id AND l2.user_id <> l1.user_id
JOIN listens l3 ON l3.user_id = l2.user_id
LEFT JOIN listens mine ON mine.user_id = l1.user_id AND mine.song_id = l3.song_id
WHERE l1.user_id = 'u01' AND mine.song_id IS NULL
GROUP BY l3.song_id
ORDER BY score DESC;
```

**Em Cypher**, a query tem o mesmo formato da frase:

```cypher
MATCH (u:User {userId: 'u01'})-[:LISTENED]->(:Song)<-[:LISTENED]-(:User)-[:LISTENED]->(rec:Song)
WHERE NOT EXISTS { (u)-[:LISTENED]->(rec) }
RETURN rec.title, count(*) AS score
ORDER BY score DESC;
```

Outros motivos da escolha:

| Motivo | Na prática, neste projeto |
|---|---|
| **Travessia barata** | O Neo4j guarda as relações como ponteiros entre os nós (*index-free adjacency*). Seguir um relacionamento não exige procurar em índice de tabela; o custo depende da vizinhança visitada, não do tamanho total da base. |
| **Explicabilidade** | O caminho encontrado **é** a explicação: "recomendada porque Bruno e Henrique, que ouvem o mesmo que você, ouvem muito esta faixa". |
| **Hierarquias e recursão** | `(:Genre)-[:SUBGENRE_OF]->(:Genre)` permite navegar "Rock Nacional → Rock → Grunge" sem CTEs recursivas. |
| **Esquema flexível** | `SIMILAR_TO` e `FOLLOWS` entre usuários foram adicionados depois, sem migração de tabelas. |
| **Dados heterogêneos** | Usuários, músicas, artistas e gêneros convivem no mesmo modelo, e uma única query cruza todos os sinais (Q7). |

## 3. Modelo do grafo

![Modelo do grafo](docs/modelo-grafo.png)

> O esquema "oficial" gerado pelo próprio Neo4j (`CALL db.schema.visualization()`) está na seção [Evidências visuais](#7-evidências-visuais).

### Nós (labels)

| Label | Propriedades | Observação |
|---|---|---|
| `:User` | `userId` (único), `name`, `city`, `signupDate` (date) | Usuários da plataforma (fictícios) |
| `:Song` | `songId` (único), `title` (índice), `year` (int) | Faixas do catálogo |
| `:Artist` | `artistId` (único), `name` (índice), `country` | Artista/banda |
| `:Genre` | `name` (único) | Gênero musical; pode ter gênero-pai |

### Relações

| Relação | Propriedades | Significado |
|---|---|---|
| `(:User)-[:LISTENED]->(:Song)` | `playCount` (int), `lastPlayedAt` (date) | **Escutar**: sinal implícito, agregado por par usuário-música |
| `(:User)-[:LIKED]->(:Song)` | `likedAt` (date) | **Curtir**: sinal explícito |
| `(:User)-[:FOLLOWS]->(:Artist)` | `since` (date) | **Seguir** um artista |
| `(:User)-[:FOLLOWS]->(:User)` | `since` (date) | **Seguir** outra pessoa (rede social) |
| `(:Song)-[:PERFORMED_BY]->(:Artist)` | | Quem interpreta a faixa |
| `(:Song)-[:HAS_GENRE]->(:Genre)` | | Uma música pode ter vários gêneros |
| `(:Genre)-[:SUBGENRE_OF]->(:Genre)` | | Hierarquia (ex.: Grunge → Rock; Pop Rock → Rock **e** Pop) |
| `(:Song)-[:SIMILAR_TO]->(:Song)` | `jaccard` (float), `commonListeners` (int) | **Derivada**: calculada a partir das escutas ([`03_similarity.cypher`](cypher/03_similarity.cypher)) |

### Decisões de modelagem (e trade-offs)

1. **`LISTENED` agregado** (uma relação por usuário-música, com `playCount`) em vez de uma relação por evento de escuta. As queries ficam simples e o grafo fica menor; em troca, perde-se o histórico fino. Para análises temporais (ex.: "o que ela ouve à noite?"), o caminho seria modelar a escuta como nó `:Listen` ou agrupar por período.
2. **Gênero como nó, não como propriedade.** Permite hierarquia, múltiplos gêneros por música e travessias como "gêneros vizinhos" (Q8).
3. **`FOLLOWS` com dois destinos** (`:Artist` e `:User`). O verbo é o mesmo; o label do destino diferencia. Nas queries, o padrão `(u)-[:FOLLOWS]->(:User)` filtra só pessoas.
4. **`LIKED` separado de `LISTENED`.** Curtir é uma escolha consciente e pesa mais do que escutar; por isso a Q7 e a Q11 dão peso maior às curtidas.
5. **Similaridade materializada** (`SIMILAR_TO`). Calcular "quem ouviu X também ouviu Y" a cada pedido é caro; gravando como relação, a recomendação item-item (Q13) vira uma leitura de 1 salto. O custo é manter o cálculo atualizado (rodar o script em lote).
6. **IDs de negócio** (`userId`, `songId`…) com constraint de unicidade, em vez do ID interno do Neo4j (`elementId`), que não é estável entre bancos e não deve ser usado como chave.

## 4. Dataset

Amostra pequena, pensada para ser **legível** e gerar recomendações que fazem sentido:

- **Catálogo real**: 48 faixas de 23 artistas (rock nacional, MPB, sertanejo, funk, rap, pop, rock internacional…), em 16 gêneros.
- **Usuários e interações fictícios**: 15 usuários com "perfis de gosto" (fã de rock, de MPB, de rap…), incluindo **usuários "ponte"** entre estilos e **1 usuária nova sem escutas** (u15, para o *cold start*).

| Arquivo | Linhas | Colunas |
|---|---:|---|
| [`data/users.csv`](data/users.csv) | 15 | `userId, name, city, signupDate` |
| [`data/artists.csv`](data/artists.csv) | 23 | `artistId, name, country` |
| [`data/genres.csv`](data/genres.csv) | 16 | `name, parents` (pais separados por `\|`) |
| [`data/songs.csv`](data/songs.csv) | 48 | `songId, title, year, artistId, genres` (gêneros separados por `\|`) |
| [`data/listens.csv`](data/listens.csv) | 102 | `userId, songId, playCount, lastPlayedAt` |
| [`data/likes.csv`](data/likes.csv) | 52 | `userId, songId, likedAt` |
| [`data/follows_artists.csv`](data/follows_artists.csv) | 33 | `userId, artistId, since` |
| [`data/follows_users.csv`](data/follows_users.csv) | 25 | `followerId, followedId, since` |

Scripts de apoio (Python, só biblioteca padrão):

```bash
python scripts/generate_dataset.py   # recria os CSVs (semente fixa: sempre o mesmo resultado)
python scripts/validate_dataset.py   # checa encoding, IDs, chaves estrangeiras e datas ANTES da carga
```

## 5. Como executar

Scripts Cypher, **nesta ordem**:

| # | Arquivo | O que faz |
|---|---|---|
| 0 | [`cypher/00_reset.cypher`](cypher/00_reset.cypher) | (opcional) apaga tudo para recomeçar |
| 1 | [`cypher/01_constraints.cypher`](cypher/01_constraints.cypher) | Constraints de unicidade e índices |
| 2 | [`cypher/02_load_data.cypher`](cypher/02_load_data.cypher) | Carga dos CSVs com `LOAD CSV` (comentada passo a passo) |
| 3 | [`cypher/03_similarity.cypher`](cypher/03_similarity.cypher) | Calcula e grava `SIMILAR_TO` |
| 4 | [`cypher/04_business_queries.cypher`](cypher/04_business_queries.cypher) | As 14 perguntas de negócio |
| 5 | [`cypher/05_visual_queries.cypher`](cypher/05_visual_queries.cypher) | Queries para os prints em modo grafo |

> No Neo4j Browser, para colar um arquivo inteiro de uma vez, deixe ativada a opção **"Enable multi statement query editor"** (Settings). Ou rode bloco a bloco.

### Opção A — Neo4j AuraDB Free (nuvem, sem instalar nada)

1. Crie uma instância gratuita em [console.neo4j.io](https://console.neo4j.io) e **guarde a senha** (ela só aparece uma vez).
2. Suba este repositório para o seu GitHub como **público** (o Aura só lê CSV por URL pública).
3. Abra a instância na ferramenta **Query** (ou Neo4j Browser) e defina de onde vêm os CSVs:
   ```
   :param baseUrl => 'https://raw.githubusercontent.com/joaolopes45/recomendacao-musicas-neo4j/main/data/'
   ```
4. Rode o conteúdo de `01_constraints`, `02_load_data` e `03_similarity`.
5. Escolha o usuário e rode as queries de negócio:
   ```
   :param userId => 'u01'
   ```

### Opção B — Docker (local)

Pré-requisito: Docker Desktop (ou Docker Engine + Compose).

```bash
git clone https://github.com/joaolopes45/recomendacao-musicas-neo4j.git
cd recomendacao-musicas-neo4j
docker compose up -d                 # sobe o Neo4j com ./data montado como pasta de import
bash scripts/load_docker.sh          # roda 01, 02 e 03 via cypher-shell (Windows: Git Bash/WSL)
```

Depois, abra **http://localhost:7474** (usuário `neo4j`, senha `musicas123`), rode `:param userId => 'u01'` e as queries do `04`.

Prefere fazer tudo pelo Browser? Pule o `load_docker.sh`, rode `:param baseUrl => 'file:///'` e cole os scripts 01, 02 e 03.

**Conferência da carga** (última query do `02_load_data`): 16 `Genre`, 23 `Artist`, 48 `Song`, 15 `User`; 7 `SUBGENRE_OF`, 48 `PERFORMED_BY`, 57 `HAS_GENRE`, 102 `LISTENED`, 52 `LIKED`, 58 `FOLLOWS`. O `03_similarity` cria 59 `SIMILAR_TO`.

## 6. Perguntas de negócio

Todas em [`cypher/04_business_queries.cypher`](cypher/04_business_queries.cypher), com comentários explicando a lógica.

| # | Pergunta de negócio | Técnica |
|---|---|---|
| Q1 | Quais gêneros o usuário mais ouve? | Agregação no caminho usuário → música → gênero |
| Q2 | Que músicas pessoas com gosto parecido ouvem e ele não? | Filtragem colaborativa (vizinhos + plays) |
| Q3 | Quem são as "almas gêmeas musicais" do usuário? | Similaridade de Jaccard entre usuários |
| Q4 | Que músicas dos gêneros favoritos ele ainda não ouviu? | Recomendação por conteúdo |
| Q5 | O que tem dos artistas que ele segue e ele não ouviu? | Travessia `FOLLOWS` → `PERFORMED_BY` |
| Q6 | O que quem ele segue curtiu? | Recomendação social |
| **Q7** | **Quais as 10 melhores sugestões, e por quê?** | **Híbrida com score ponderado e explicação** |
| Q8 | Que gêneros "vizinhos" ele pode explorar? | Hierarquia `SUBGENRE_OF` (sair da bolha) |
| Q9 | Que artistas ele ouve muito e ainda não segue? | Sugestão de "Seguir" |
| Q10 | Quais as músicas mais populares da plataforma? | Ranking global |
| Q11 | O que recomendar para quem acabou de chegar? | *Cold start* (artistas seguidos + social + popularidade) |
| Q12 | Quais faixas são parecidas com "Tempo Perdido"? | Item-item via `SIMILAR_TO` |
| Q13 | Com base nas curtidas, o que mais ele vai gostar? | Item-item a partir das curtidas |
| Q14 | Quem são os usuários mais ecléticos? | Famílias de gêneros distintas por usuário |

### Destaque: recomendação híbrida (Q7) para a Ana (u01)

A Ana ouve Legião Urbana, Charlie Brown Jr., Pitty, Queen, Nirvana e Linkin Park, e segue Legião e Pitty. Resultado esperado com o dataset de exemplo (top 5):

| musica | artista | score | colaborativo | conteudo | artistaSeguido | social |
|---|---|---:|---:|---:|:---:|---:|
| Pais e Filhos | Legião Urbana | 17.0 | 8 | 4 | true | 2 |
| Me Adora | Pitty | 16.0 | 9 | 4 | true | 1 |
| Zóio de Lula | Charlie Brown Jr. | 11.0 | 9 | 4 | false | 0 |
| Come as You Are | Nirvana | 9.5 | 7 | 1 | false | 1 |
| Do I Wanna Know? | Arctic Monkeys | 8.0 | 6 | 0 | false | 1 |

Cada coluna de sinal vira uma frase para o usuário: *"Pais e Filhos: porque você segue Legião Urbana e 2 pessoas que você segue curtiram"*.

**Insight (Q2 × Q7):** na filtragem colaborativa pura (Q2), *Numb* (Linkin Park) aparece em **2º lugar**, só porque o vizinho mais parecido com a Ana a ouve muitas vezes. Na híbrida, ela cai para **7º**, já que nenhum outro sinal a sustenta. Combinar sinais reduz o viés de um único usuário "barulhento".

### Outros resultados esperados

**Q3: almas gêmeas da Ana (Jaccard)**

| usuario | musicasEmComum | jaccard |
|---|---:|---:|
| Henrique Dias | 5 | 0.455 |
| Bruno Lima | 4 | 0.333 |
| Otávio Barros | 2 | 0.167 |
| Eduarda Alves | 2 | 0.143 |

**Q11: cold start da Paula (u15).** Ela não ouviu nada; só segue Coldplay e a Larissa. A query usa os gêneros de Coldplay (Pop Rock e os pais Rock/Pop) e o que a Larissa curtiu:

| musica | artista | popularidade | curtidaPorQuemSigo | score |
|---|---|---:|---:|---:|
| Viva la Vida | Coldplay | 6 | 1 | 11 |
| Yellow | Coldplay | 5 | 1 | 10 |
| Do I Wanna Know? | Arctic Monkeys | 7 | 0 | 7 |

**Q12: parecidas com "Tempo Perdido"**: *Eduardo e Mônica* (jaccard 1.0: exatamente os mesmos ouvintes), seguida de *Equalize*, *Pais e Filhos* e *Só os Loucos Sabem* (0.5).

## 7. Evidências visuais

> 📸 **Em atualização:** os prints do Neo4j Browser serão adicionados em `docs/prints/`, gerados com as queries de [`cypher/05_visual_queries.cypher`](cypher/05_visual_queries.cypher) (roteiro em [`docs/prints/README.md`](docs/prints/README.md)). Enquanto isso, o modelo está na [seção 3](#3-modelo-do-grafo) e os resultados esperados na [seção 6](#6-perguntas-de-negócio).

<!-- Ao adicionar os prints em docs/prints/, apague a nota acima e esta linha de comentário (e o fechamento no fim do bloco).

**Esquema real do banco** (`CALL db.schema.visualization()`)

![Esquema](docs/prints/01-schema.png)

**Perfil da Ana (u01)**: o que ela ouve, curte e segue

![Perfil da Ana](docs/prints/02-perfil-ana.png)

**Por que "Pais e Filhos" foi recomendada**: os caminhos colaborativo, de artista e social

![Explicação da recomendação](docs/prints/03-por-que-pais-e-filhos.png)

**Hierarquia de gêneros**

![Hierarquia de gêneros](docs/prints/04-hierarquia-generos.png)

**Rede de similaridade entre músicas** (`SIMILAR_TO`): os estilos formam "ilhas"

![Similaridade](docs/prints/06-similaridade.png)

**Resultado da recomendação híbrida (Q7)**

![Q7](docs/prints/08-q7-recomendacao-hibrida.png)

-->

## 8. Dificuldades e soluções (troubleshooting)

| Problema | Causa | Solução |
|---|---|---|
| `Couldn't load the external resource at: file:///users.csv` | O CSV não está na pasta de *import* que o Neo4j enxerga. | No Docker, o `docker-compose.yml` monta `./data` em `/import`. Confira com `docker exec neo4j-musicas ls /import`. |
| No Aura: `configuration property 'dbms.security.allow_csv_import_from_file_urls' is false` | O AuraDB não lê arquivos locais (`file:///`). | Usar URL pública: `$baseUrl` apontando para o *raw* do GitHub (repositório público). |
| `Expected parameter(s): baseUrl` | Esqueci de definir o parâmetro antes da carga. | `:param baseUrl => '...'` antes de rodar o `02_load_data`. |
| Ordenação errada (`"9"` aparecia acima de `"10"`) e datas sem funcionar | O `LOAD CSV` lê **tudo como texto**. | Converter na carga: `toInteger(row.playCount)`, `date(row.lastPlayedAt)`. |
| Nós duplicados depois de rodar a carga duas vezes | `CREATE` sempre cria. | `MERGE` + constraints de unicidade (`01_constraints`). Agora a carga é **idempotente**. |
| `MERGE (u:User {...})-[:LISTENED]->(s:Song {...})` criando usuários "fantasmas" | `MERGE` do padrão inteiro cria **todos** os elementos se o padrão completo não existir. | Primeiro `MATCH` dos dois nós, depois `MERGE` só da relação. |
| `Cannot merge the following node because of null property value for 'userId'` | `row.userId` veio `null`: coluna com nome diferente (maiúscula, espaço) ou CSV salvo pelo Excel com **BOM**, que pode "grudar" um caractere invisível no nome da 1ª coluna. | Conferir o cabeçalho com `LOAD CSV WITH HEADERS ... RETURN row LIMIT 1` e salvar como "UTF-8" (sem BOM). O `validate_dataset.py` detecta os dois casos. |
| Acentos quebrados (`MÃ´nica`) | Arquivo salvo em ANSI/Latin-1. | Salvar em UTF-8 (o `LOAD CSV` espera UTF-8). |
| Linhas "sumindo" sem nenhum erro | Um `MATCH` que não encontra o nó (ID digitado errado) **descarta a linha em silêncio**. | Validar chaves estrangeiras antes (`validate_dataset.py`) e conferir as contagens no final da carga. |
| Gêneros sem pai (campo `parents` vazio) | Campo vazio chega como `null` (ou `''`). A linha acaba descartada sem aviso, o que funciona "por acaso" e é frágil. | Filtro explícito antes do `UNWIND`: `WHERE row.parents IS NOT NULL AND trim(row.parents) <> ''`. |
| `A query with 'CALL { ... } IN TRANSACTIONS' can only be executed in an implicit transaction` | No Neo4j Browser, cargas em lote precisam de transação implícita. | Começar a query com `:auto`. (Não foi preciso aqui: o dataset é pequeno.) |
| Recomendação trazendo música que o usuário já ouviu | Faltava o filtro. | `WHERE NOT EXISTS { (u)-[:LISTENED]->(rec) }` em todas as recomendações. |
| Um único vizinho "barulhento" dominando a filtragem colaborativa | Contar plays favorece quem ouve muito (caso *Numb*). | Jaccard (Q3) para medir afinidade e score híbrido (Q7) combinando sinais. |
| Usuária nova sem nenhuma recomendação | Sem escutas, não há caminho colaborativo (*cold start*). | Q11 usa artistas seguidos, gêneros-pai e curtidas de quem ela segue, com popularidade como fallback. |
| Container do Neo4j não sobe | Senha em `NEO4J_AUTH` com menos de 8 caracteres. | Usar senha com 8+ caracteres. |
| Mudei o CSV e o banco continua com dados antigos | O volume Docker persiste o banco. | Rodar `00_reset.cypher` ou `docker compose down -v`. |

## 9. Melhorias futuras

- **Graph Data Science (GDS):** *Node Similarity* e embeddings (*FastRP*) no lugar do Jaccard manual; *Louvain* para descobrir comunidades de gosto.
- **Peso por recência:** usar `lastPlayedAt` para dar mais peso ao que o usuário ouve agora.
- **Sinais negativos:** registrar músicas puladas (*skips*) e penalizá-las no score.
- **Avaliação offline:** separar parte das escutas como teste e medir *precision@k* para calibrar os pesos da Q7.
- **API de recomendação:** expor a Q7 em um endpoint (ex.: Node.js ou FastAPI com o driver oficial do Neo4j) e consumir num front-end.
- **Dataset maior:** importar dados públicos de escuta (ex.: Last.fm) para testar desempenho com `CALL { } IN TRANSACTIONS`.

## 10. Estrutura do repositório

```
.
├── README.md
├── docker-compose.yml          # Neo4j local com ./data montado como import
├── data/                       # dataset de exemplo (CSV, UTF-8)
├── cypher/
│   ├── 00_reset.cypher
│   ├── 01_constraints.cypher
│   ├── 02_load_data.cypher     # LOAD CSV comentado
│   ├── 03_similarity.cypher    # SIMILAR_TO (Jaccard)
│   ├── 04_business_queries.cypher
│   └── 05_visual_queries.cypher
├── scripts/
│   ├── generate_dataset.py     # gera os CSVs (reproduzível)
│   ├── validate_dataset.py     # valida os CSVs antes da carga
│   └── load_docker.sh          # carga automática via cypher-shell
└── docs/
    ├── modelo-grafo.png / .svg # diagrama do modelo
    └── prints/                 # evidências visuais
```

## 📚 Referências

- [Neo4j Graph Examples (repositórios oficiais)](https://github.com/neo4j-graph-examples)
- [Cypher Manual: LOAD CSV](https://neo4j.com/docs/cypher-manual/current/clauses/load-csv/)
- [Cypher Manual: CALL subqueries in transactions](https://neo4j.com/docs/cypher-manual/current/subqueries/subqueries-in-transactions/)
- [Neo4j Operations Manual: Docker](https://neo4j.com/docs/operations-manual/current/docker/)

---

Feito por [@joaolopes45](https://github.com/joaolopes45) · [LinkedIn](https://www.linkedin.com/in/joaolopes45)
