"""
Gera o dataset de exemplo (CSVs em ../data) do sistema de recomendação de músicas.

- Catálogo (artistas, músicas e gêneros): faixas reais, usadas apenas como exemplo.
- Usuários e interações (escutas, curtidas, follows): FICTÍCIOS, criados com
  "perfis de gosto" para que as recomendações façam sentido.

Os números (playCount, datas) são sorteados com semente fixa (SEED), então
rodar o script de novo gera exatamente os mesmos arquivos.

Uso:
    python scripts/generate_dataset.py
"""

import csv
import random
from datetime import date, timedelta
from pathlib import Path

SEED = 42
DATA_DIR = Path(__file__).resolve().parent.parent / "data"
TODAY = date(2026, 11, 25)  # "hoje" fixo, para o dataset ser reproduzível

# --------------------------------------------------------------------------
# Catálogo
# --------------------------------------------------------------------------

# name -> lista de gêneros-pai ("|" no CSV). Pop Rock tem dois pais de propósito.
GENRES = {
    "Rock": [],
    "Rock Nacional": ["Rock"],
    "Grunge": ["Rock"],
    "Nu Metal": ["Rock"],
    "Indie Rock": ["Rock"],
    "Pop Rock": ["Rock", "Pop"],
    "Pop": [],
    "MPB": [],
    "Soul": [],
    "R&B": [],
    "Sertanejo": [],
    "Funk Carioca": [],
    "Reggaeton": [],
    "Rap": [],
    "Trap": ["Rap"],
    "Eletrônica": [],
}

ARTISTS = [
    ("a01", "Legião Urbana", "BR"),
    ("a02", "Charlie Brown Jr.", "BR"),
    ("a03", "Pitty", "BR"),
    ("a04", "Tim Maia", "BR"),
    ("a05", "Djavan", "BR"),
    ("a06", "Gilberto Gil", "BR"),
    ("a07", "Caetano Veloso", "BR"),
    ("a08", "Marília Mendonça", "BR"),
    ("a09", "Jorge & Mateus", "BR"),
    ("a10", "Gusttavo Lima", "BR"),
    ("a11", "Anitta", "BR"),
    ("a12", "MC Fioti", "BR"),
    ("a13", "Racionais MC's", "BR"),
    ("a14", "Emicida", "BR"),
    ("a15", "Matuê", "BR"),
    ("a16", "Queen", "GB"),
    ("a17", "Nirvana", "US"),
    ("a18", "Linkin Park", "US"),
    ("a19", "Coldplay", "GB"),
    ("a20", "Arctic Monkeys", "GB"),
    ("a21", "The Weeknd", "CA"),
    ("a22", "Dua Lipa", "GB"),
    ("a23", "Daft Punk", "FR"),
]

# (songId, título, ano, artistId, gêneros)
SONGS = [
    ("s01", "Tempo Perdido", 1986, "a01", ["Rock Nacional"]),
    ("s02", "Eduardo e Mônica", 1986, "a01", ["Rock Nacional"]),
    ("s03", "Pais e Filhos", 1989, "a01", ["Rock Nacional"]),
    ("s04", "Só os Loucos Sabem", 2009, "a02", ["Rock Nacional"]),
    ("s05", "Zóio de Lula", 1999, "a02", ["Rock Nacional"]),
    ("s06", "Equalize", 2003, "a03", ["Rock Nacional"]),
    ("s07", "Me Adora", 2009, "a03", ["Rock Nacional"]),
    ("s08", "Gostava Tanto de Você", 1973, "a04", ["Soul", "MPB"]),
    ("s09", "Azul da Cor do Mar", 1970, "a04", ["Soul", "MPB"]),
    ("s10", "Oceano", 1989, "a05", ["MPB"]),
    ("s11", "Flor de Lis", 1976, "a05", ["MPB"]),
    ("s12", "Drão", 1982, "a06", ["MPB"]),
    ("s13", "Andar com Fé", 1982, "a06", ["MPB"]),
    ("s14", "Aquele Abraço", 1969, "a06", ["MPB"]),
    ("s15", "O Leãozinho", 1977, "a07", ["MPB"]),
    ("s16", "Você é Linda", 1983, "a07", ["MPB"]),
    ("s17", "Infiel", 2016, "a08", ["Sertanejo"]),
    ("s18", "Todo Mundo Vai Sofrer", 2019, "a08", ["Sertanejo"]),
    ("s19", "Os Anjos Cantam", 2015, "a09", ["Sertanejo"]),
    ("s20", "Balada", 2011, "a10", ["Sertanejo"]),
    ("s21", "Show das Poderosas", 2013, "a11", ["Funk Carioca", "Pop"]),
    ("s22", "Vai Malandra", 2017, "a11", ["Funk Carioca", "Pop"]),
    ("s23", "Envolver", 2021, "a11", ["Pop", "Reggaeton"]),
    ("s24", "Bum Bum Tam Tam", 2017, "a12", ["Funk Carioca"]),
    ("s25", "Diário de um Detento", 1997, "a13", ["Rap"]),
    ("s26", "Negro Drama", 2002, "a13", ["Rap"]),
    ("s27", "Vida Loka, Parte II", 2002, "a13", ["Rap"]),
    ("s28", "AmarElo", 2019, "a14", ["Rap"]),
    ("s29", "Levanta e Anda", 2013, "a14", ["Rap"]),
    ("s30", "Passarinhos", 2015, "a14", ["Rap", "MPB"]),
    ("s31", "Kenny G", 2020, "a15", ["Trap"]),
    ("s32", "Máquina do Tempo", 2020, "a15", ["Trap"]),
    ("s33", "Bohemian Rhapsody", 1975, "a16", ["Rock"]),
    ("s34", "Another One Bites the Dust", 1980, "a16", ["Rock"]),
    ("s35", "Smells Like Teen Spirit", 1991, "a17", ["Grunge"]),
    ("s36", "Come as You Are", 1991, "a17", ["Grunge"]),
    ("s37", "In the End", 2000, "a18", ["Nu Metal"]),
    ("s38", "Numb", 2003, "a18", ["Nu Metal"]),
    ("s39", "Yellow", 2000, "a19", ["Pop Rock"]),
    ("s40", "Viva la Vida", 2008, "a19", ["Pop Rock"]),
    ("s41", "Do I Wanna Know?", 2013, "a20", ["Indie Rock"]),
    ("s42", "505", 2007, "a20", ["Indie Rock"]),
    ("s43", "Blinding Lights", 2019, "a21", ["Pop", "R&B"]),
    ("s44", "Starboy", 2016, "a21", ["Pop", "R&B"]),
    ("s45", "Levitating", 2020, "a22", ["Pop"]),
    ("s46", "Don't Start Now", 2019, "a22", ["Pop"]),
    ("s47", "Get Lucky", 2013, "a23", ["Eletrônica", "Pop"]),
    ("s48", "One More Time", 2000, "a23", ["Eletrônica"]),
]

# --------------------------------------------------------------------------
# Usuários fictícios e seus "perfis de gosto"
# listens: músicas em ordem de preferência (as primeiras recebem mais plays)
# --------------------------------------------------------------------------
USERS = [
    # userId, nome, cidade, escutas, artistas seguidos, usuários seguidos
    ("u01", "Ana Souza", "Brasília",
     ["s01", "s06", "s02", "s04", "s35", "s33", "s37"], ["a01", "a03"], ["u02", "u05", "u14"]),
    ("u02", "Bruno Lima", "São Paulo",
     ["s03", "s01", "s07", "s04", "s05", "s02", "s06", "s41", "s39"], ["a01", "a02", "a20"], ["u01", "u08"]),
    ("u03", "Carla Mendes", "Rio de Janeiro",
     ["s10", "s12", "s08", "s15", "s09", "s11", "s13", "s16", "s30"], ["a05", "a06", "a07"], ["u14", "u11"]),
    ("u04", "Diego Rocha", "Belo Horizonte",
     ["s17", "s19", "s18", "s20", "s23", "s21"], ["a08", "a09"], ["u10"]),
    ("u05", "Eduarda Alves", "Recife",
     ["s41", "s36", "s42", "s35", "s33", "s34", "s39", "s40", "s03"], ["a20", "a17", "a16"], ["u01", "u13"]),
    ("u06", "Felipe Costa", "Salvador",
     ["s28", "s26", "s25", "s30", "s27", "s29", "s13", "s14"], ["a13", "a14"], ["u12", "u03"]),
    ("u07", "Gabriela Nunes", "Curitiba",
     ["s45", "s43", "s46", "s47", "s44", "s23", "s21"], ["a21", "a22"], ["u09", "u13"]),
    ("u08", "Henrique Dias", "Porto Alegre",
     ["s38", "s37", "s35", "s36", "s07", "s33", "s06", "s04", "s05"], ["a18", "a17", "a03"], ["u02"]),
    ("u09", "Isabela Martins", "Fortaleza",
     ["s22", "s24", "s21", "s23", "s45", "s31", "s43"], ["a11", "a12"], ["u07"]),
    ("u10", "João Pereira", "Goiânia",
     ["s20", "s17", "s18", "s19", "s22"], ["a08", "a10"], ["u04"]),
    ("u11", "Larissa Freitas", "Manaus",
     ["s39", "s15", "s40", "s10", "s45", "s16", "s47"], ["a07", "a19"], ["u03", "u07"]),
    ("u12", "Marcos Vieira", "Florianópolis",
     ["s31", "s32", "s26", "s25", "s28", "s24"], ["a15", "a13"], ["u06"]),
    ("u13", "Natália Ribeiro", "Belém",
     ["s47", "s48", "s41", "s43", "s42", "s46"], ["a23", "a20"], ["u05", "u07"]),
    ("u14", "Otávio Barros", "Natal",
     ["s08", "s03", "s10", "s01", "s09", "s02", "s12"], ["a01", "a04"], ["u01", "u03"]),
    # u15: usuária recém-cadastrada, sem nenhuma escuta -> caso de "cold start"
    ("u15", "Paula Teixeira", "Campinas",
     [], ["a19"], ["u11"]),
]


def rand_date(rng: random.Random, start: date, end: date) -> date:
    """Data aleatória entre start e end (inclusive)."""
    if end <= start:
        return start
    return start + timedelta(days=rng.randint(0, (end - start).days))


def write_csv(name: str, header: list[str], rows: list[list]) -> None:
    # UTF-8 SEM BOM: o BOM do Excel quebra o nome da primeira coluna no LOAD CSV
    path = DATA_DIR / name
    with path.open("w", encoding="utf-8", newline="") as f:
        writer = csv.writer(f, lineterminator="\n")
        writer.writerow(header)
        writer.writerows(rows)
    print(f"  {name:<22} {len(rows):>4} linhas")


def main() -> None:
    rng = random.Random(SEED)
    DATA_DIR.mkdir(parents=True, exist_ok=True)

    # ---- catálogo ----
    write_csv("genres.csv", ["name", "parents"],
              [[g, "|".join(p)] for g, p in GENRES.items()])
    write_csv("artists.csv", ["artistId", "name", "country"],
              [list(a) for a in ARTISTS])
    write_csv("songs.csv", ["songId", "title", "year", "artistId", "genres"],
              [[sid, t, y, aid, "|".join(gs)] for sid, t, y, aid, gs in SONGS])

    # ---- usuários ----
    signup = {}
    user_rows = []
    for uid, name, city, *_ in USERS:
        if uid == "u15":
            d = date(2026, 11, 20)  # acabou de se cadastrar
        else:
            d = rand_date(rng, date(2023, 1, 1), date(2026, 3, 31))
        signup[uid] = d
        user_rows.append([uid, name, city, d.isoformat()])
    write_csv("users.csv", ["userId", "name", "city", "signupDate"], user_rows)

    # ---- escutas e curtidas ----
    listens, likes = [], []
    for uid, _, _, songs, _, _ in USERS:
        n = len(songs)
        plays = []
        for rank, sid in enumerate(songs):
            # quanto mais no início da lista, mais o usuário ouve aquela faixa
            if rank < 3:
                pc = rng.randint(25, 60)
            elif rank < 6:
                pc = rng.randint(8, 30)
            else:
                pc = rng.randint(1, 12)
            last = rand_date(rng, max(signup[uid], date(2026, 6, 1)), TODAY)
            listens.append([uid, sid, pc, last.isoformat()])
            plays.append((pc, sid, last))

        # curte as ~40% mais ouvidas + uma chance pequena para as demais
        plays_sorted = sorted(plays, key=lambda x: -x[0])
        top_n = max(1, round(n * 0.4)) if n else 0
        for i, (pc, sid, last) in enumerate(plays_sorted):
            if i < top_n or rng.random() < 0.15:
                liked_at = rand_date(rng, signup[uid], last)
                likes.append([uid, sid, liked_at.isoformat()])

    listens.sort(key=lambda r: (r[0], r[1]))
    likes.sort(key=lambda r: (r[0], r[1]))
    write_csv("listens.csv", ["userId", "songId", "playCount", "lastPlayedAt"], listens)
    write_csv("likes.csv", ["userId", "songId", "likedAt"], likes)

    # ---- follows ----
    fa, fu = [], []
    for uid, _, _, _, artists, followed_users in USERS:
        for aid in artists:
            fa.append([uid, aid, rand_date(rng, signup[uid], TODAY).isoformat()])
        for other in followed_users:
            start = max(signup[uid], signup[other])
            fu.append([uid, other, rand_date(rng, start, TODAY).isoformat()])
    write_csv("follows_artists.csv", ["userId", "artistId", "since"], fa)
    write_csv("follows_users.csv", ["followerId", "followedId", "since"], fu)


if __name__ == "__main__":
    print(f"Gerando dataset em {DATA_DIR} (seed={SEED})")
    main()
    print("Pronto.")
