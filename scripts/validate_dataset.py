"""
Valida os CSVs de ../data ANTES de rodar o LOAD CSV no Neo4j.

Por quê? No Cypher, um `MATCH` que não encontra o nó simplesmente descarta a
linha, sem erro nenhum. Se um songId estiver digitado errado em listens.csv,
a escuta some em silêncio. Este script pega esse tipo de problema antes.

Checagens:
  - arquivo em UTF-8 e sem BOM
  - cabeçalhos esperados
  - IDs únicos e chaves estrangeiras válidas
  - números inteiros e datas no formato ISO (AAAA-MM-DD)
  - consistência: curtida sem escuta, datas antes do cadastro, auto-follow

Uso:
    python scripts/validate_dataset.py
Retorna código 1 se encontrar erros (útil em CI).
"""

import csv
import sys
from datetime import date
from pathlib import Path

DATA_DIR = Path(__file__).resolve().parent.parent / "data"

EXPECTED_HEADERS = {
    "genres.csv": ["name", "parents"],
    "artists.csv": ["artistId", "name", "country"],
    "songs.csv": ["songId", "title", "year", "artistId", "genres"],
    "users.csv": ["userId", "name", "city", "signupDate"],
    "listens.csv": ["userId", "songId", "playCount", "lastPlayedAt"],
    "likes.csv": ["userId", "songId", "likedAt"],
    "follows_artists.csv": ["userId", "artistId", "since"],
    "follows_users.csv": ["followerId", "followedId", "since"],
}

errors: list[str] = []
warnings: list[str] = []


def load(name: str) -> list[dict]:
    raw = (DATA_DIR / name).read_bytes()
    if raw.startswith(b"\xef\xbb\xbf"):
        errors.append(f"{name}: começa com BOM (salve como 'UTF-8' sem BOM)")
    try:
        text = raw.decode("utf-8")
    except UnicodeDecodeError as exc:
        errors.append(f"{name}: não está em UTF-8 ({exc})")
        return []
    rows = list(csv.DictReader(text.splitlines()))
    header = list(rows[0].keys()) if rows else []
    if header != EXPECTED_HEADERS[name]:
        errors.append(f"{name}: cabeçalho {header} != esperado {EXPECTED_HEADERS[name]}")
    return rows


def unique(name: str, rows: list[dict], key) -> set:
    seen, dup = set(), set()
    for r in rows:
        k = key(r)
        (dup if k in seen else seen).add(k)
    if dup:
        errors.append(f"{name}: chaves duplicadas {sorted(dup)[:5]}")
    return seen


def iso(name: str, value: str) -> date | None:
    try:
        return date.fromisoformat(value)
    except (TypeError, ValueError):
        errors.append(f"{name}: data inválida '{value}' (use AAAA-MM-DD)")
        return None


def main() -> int:
    t = {name: load(name) for name in EXPECTED_HEADERS}

    genres = unique("genres.csv", t["genres.csv"], lambda r: r["name"])
    artists = unique("artists.csv", t["artists.csv"], lambda r: r["artistId"])
    songs = unique("songs.csv", t["songs.csv"], lambda r: r["songId"])
    users = unique("users.csv", t["users.csv"], lambda r: r["userId"])
    signup = {r["userId"]: iso("users.csv", r["signupDate"]) for r in t["users.csv"]}

    for r in t["genres.csv"]:
        for p in filter(None, r["parents"].split("|")):
            if p not in genres:
                errors.append(f"genres.csv: pai '{p}' de '{r['name']}' não existe")

    for r in t["songs.csv"]:
        if r["artistId"] not in artists:
            errors.append(f"songs.csv: {r['songId']} aponta para artista inexistente {r['artistId']}")
        if not r["year"].isdigit():
            errors.append(f"songs.csv: ano inválido em {r['songId']}: '{r['year']}'")
        for g in r["genres"].split("|"):
            if g.strip() not in genres:
                errors.append(f"songs.csv: gênero '{g}' de {r['songId']} não existe em genres.csv")

    listened = {}
    unique("listens.csv", t["listens.csv"], lambda r: (r["userId"], r["songId"]))
    for r in t["listens.csv"]:
        if r["userId"] not in users or r["songId"] not in songs:
            errors.append(f"listens.csv: FK inválida {r['userId']} -> {r['songId']}")
        if not r["playCount"].isdigit() or int(r["playCount"]) < 1:
            errors.append(f"listens.csv: playCount inválido '{r['playCount']}'")
        d = iso("listens.csv", r["lastPlayedAt"])
        listened[(r["userId"], r["songId"])] = d
        if d and signup.get(r["userId"]) and d < signup[r["userId"]]:
            errors.append(f"listens.csv: {r['userId']} ouviu antes de se cadastrar")

    unique("likes.csv", t["likes.csv"], lambda r: (r["userId"], r["songId"]))
    for r in t["likes.csv"]:
        if r["userId"] not in users or r["songId"] not in songs:
            errors.append(f"likes.csv: FK inválida {r['userId']} -> {r['songId']}")
        d = iso("likes.csv", r["likedAt"])
        if (r["userId"], r["songId"]) not in listened:
            warnings.append(f"likes.csv: {r['userId']} curtiu {r['songId']} sem ter ouvido")
        elif d and listened[(r["userId"], r["songId"])] and d > listened[(r["userId"], r["songId"])]:
            warnings.append(f"likes.csv: curtida de {r['userId']}/{r['songId']} depois da última escuta")

    unique("follows_artists.csv", t["follows_artists.csv"], lambda r: (r["userId"], r["artistId"]))
    for r in t["follows_artists.csv"]:
        if r["userId"] not in users or r["artistId"] not in artists:
            errors.append(f"follows_artists.csv: FK inválida {r['userId']} -> {r['artistId']}")
        iso("follows_artists.csv", r["since"])

    unique("follows_users.csv", t["follows_users.csv"], lambda r: (r["followerId"], r["followedId"]))
    for r in t["follows_users.csv"]:
        if r["followerId"] not in users or r["followedId"] not in users:
            errors.append(f"follows_users.csv: FK inválida {r['followerId']} -> {r['followedId']}")
        if r["followerId"] == r["followedId"]:
            errors.append(f"follows_users.csv: {r['followerId']} segue a si mesmo")
        iso("follows_users.csv", r["since"])

    print("Resumo do dataset")
    for name, rows in t.items():
        print(f"  {name:<22} {len(rows):>4} linhas")
    for w in warnings:
        print(f"AVISO: {w}")
    for e in errors:
        print(f"ERRO:  {e}")
    print("OK: nenhum erro encontrado." if not errors else f"{len(errors)} erro(s).")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
