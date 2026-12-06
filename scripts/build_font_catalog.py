#!/usr/bin/env python3
"""google/fontsリポジトリのMETADATA.pb群からテキストツール用の
追加フリーフォントカタログ（JSON）を生成する。

出力: assets/font_catalog/font_catalog.json
（`設定 → フォント管理 → 追加フリーフォントを探す`で表示するカタログ。
仕様書15参照）

使い方:
    python3 scripts/build_font_catalog.py

- 対象: ofl/（SIL Open Font License）・apache/（Apache License 2.0）・
  ufl/（Ubuntu Font License）配下の全ファミリー
- 各ファミリーからweight:400・style:normalの静的ファイル（無ければ先頭の
  fontsブロック）を1つ選び、ダウンロード対象ファイルとする
- 日本語に対応するファミリー（METADATA.pbのsubsetsに"japanese"）は、
  ほかの太さの静的ファイル（style:normal）も1つずつの書体として載せる
  （IDは"dlfont_<ディレクトリ名>_<太さの名前>"。太さを選べない可変
  フォントは1つのまま）
- 日本語・韓国語・中国語に対応するかどうか（subsets）を"subsets"に残す
  （アプリの「日本語」などの絞り込みに使う）
- 公式のNoto Sans JP・Noto Serif JPの太さごとの静的ファイル
  （notofonts/noto-cjk、SIL OFL 1.1）も載せる。google/fonts以外の取得元は
  "licenseUrl"にライセンスの本文の場所を持つ
- google/fontsの全量ダウンロードを避けるため、`git clone --filter=
  blob:none --no-checkout`（ツリー構造のみ取得）→ 必要なMETADATA.pb
  のblobだけを`git fetch --stdin`で一括取得、という手順でネットワーク
  転送量を最小化している（フォント本体のバイナリは一切取得しない）。
- 生成後、各URL（とlicenseUrl）へHEADを送って200を返すことを確かめ、
  ファイルの大きさを"sizeBytes"に残す（アプリがダウンロードの前に大きさを
  出す）。200を返さない書体は載せない（`--no-verify`で省ける）。
"""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import quote

REPO_URL = "https://github.com/google/fonts.git"
LICENSE_DIRS = ["ofl", "apache", "ufl"]
LICENSE_NAMES = {
    "ofl": "SIL Open Font License 1.1",
    "apache": "Apache License 2.0",
    "ufl": "Ubuntu Font License 1.0",
}

# 除外するファミリー（アプリに常時同梱済みで重複するもの等）
EXCLUDE_FAMILIES = {
    "notoserifjp",
}

# 残す言語の対応（アプリの絞り込みに使うものだけ）
KEPT_SUBSETS = [
    "japanese",
    "korean",
    "chinese-simplified",
    "chinese-traditional",
    "chinese-hongkong",
]

WEIGHT_NAMES = {
    100: "thin",
    200: "extralight",
    300: "light",
    350: "demilight",
    400: "regular",
    500: "medium",
    600: "semibold",
    700: "bold",
    800: "extrabold",
    900: "black",
}

# google/fonts以外の取得元（公式の配布元にある静的ファイルだけ）。
NOTO_CJK = "https://raw.githubusercontent.com/notofonts/noto-cjk/main"
EXTRA_SOURCES = [
    {
        "family": "Noto Sans JP",
        "key": "notosansjp",
        "category": "SANS_SERIF",
        "dir": "Sans/SubsetOTF/JP",
        "license": "Sans/LICENSE",
        "weights": [
            ("Thin", "Thin", 100),
            ("Light", "Light", 300),
            ("DemiLight", "DemiLight", 350),
            ("Medium", "Medium", 500),
            ("Bold", "Bold", 700),
            ("Black", "Black", 900),
        ],
    },
    {
        "family": "Noto Serif JP",
        "key": "notoserifjp",
        "category": "SERIF",
        "dir": "Serif/SubsetOTF/JP",
        "license": "Serif/LICENSE",
        "weights": [
            ("ExtraLight", "ExtraLight", 200),
            ("Light", "Light", 300),
            ("Regular", "Regular", 400),
            ("Medium", "Medium", 500),
            ("SemiBold", "SemiBold", 600),
            ("Bold", "Bold", 700),
            ("Black", "Black", 900),
        ],
    },
]

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.dirname(SCRIPT_DIR)
OUTPUT_PATH = os.path.join(REPO_ROOT, "assets", "font_catalog", "font_catalog.json")


def run(cmd, cwd=None, input_bytes=None, check=True):
    proc = subprocess.run(cmd, cwd=cwd, input=input_bytes, capture_output=True)
    if check and proc.returncode != 0:
        raise RuntimeError(
            f"command failed: {cmd}\n{proc.stderr.decode(errors='replace')}"
        )
    return proc


def clone_treeless(workdir):
    run(
        [
            "git",
            "clone",
            "--filter=blob:none",
            "--no-checkout",
            "--depth",
            "1",
            REPO_URL,
            workdir,
        ]
    )
    run(["git", "config", "gc.auto", "0"], cwd=workdir)


def list_metadata_paths(workdir):
    """ls-tree -r（ローカルのみ・ネットワーク不要）でMETADATA.pbのpath→shaを得る。"""
    proc = run(["git", "ls-tree", "-r", "HEAD", "--"] + LICENSE_DIRS, cwd=workdir)
    mapping = {}
    for line in proc.stdout.decode("utf-8").splitlines():
        if not line.endswith("METADATA.pb"):
            continue
        meta, path = line.split("\t", 1)
        sha = meta.split()[2]
        mapping[path] = sha
    return mapping


def batch_fetch(workdir, shas):
    """必要なblobだけを1回のfetchでまとめて取得する
    （checkout単位で自動的に行われる逐次フェッチより大幅に高速）。"""
    input_data = ("\n".join(shas) + "\n").encode("utf-8")
    run(
        [
            "git",
            "-c",
            "fetch.negotiationAlgorithm=noop",
            "fetch",
            "origin",
            "--no-tags",
            "--no-write-fetch-head",
            "--recurse-submodules=no",
            "--filter=blob:none",
            "--stdin",
        ],
        cwd=workdir,
        input_bytes=input_data,
    )


def batch_read_blobs(workdir, sha_list):
    input_data = ("\n".join(sha_list) + "\n").encode("utf-8")
    proc = run(["git", "cat-file", "--batch"], cwd=workdir, input_bytes=input_data)
    out = proc.stdout
    result = {}
    pos = 0
    for sha in sha_list:
        nl = out.index(b"\n", pos)
        header = out[pos:nl].decode("utf-8").split()
        assert header[0] == sha, f"sha mismatch: {header[0]} != {sha}"
        size = int(header[2])
        content_start = nl + 1
        result[sha] = out[content_start : content_start + size].decode(
            "utf-8", errors="replace"
        )
        pos = content_start + size + 1
    return result


def parse_metadata(text):
    name_m = re.search(r'^name:\s*"([^"]*)"', text, re.MULTILINE)
    category_m = re.search(r'^category:\s*"([^"]*)"', text, re.MULTILINE)
    name = name_m.group(1) if name_m else None
    category = category_m.group(1) if category_m else "SANS_SERIF"
    subsets = re.findall(r'^subsets:\s*"([^"]*)"', text, re.MULTILINE)

    blocks = re.findall(r"fonts\s*\{([^}]*)\}", text, re.DOTALL)
    entries = []
    for b in blocks:
        style_m = re.search(r'style:\s*"([^"]*)"', b)
        weight_m = re.search(r"weight:\s*(\d+)", b)
        filename_m = re.search(r'filename:\s*"([^"]*)"', b)
        full_name_m = re.search(r'full_name:\s*"([^"]*)"', b)
        if not filename_m:
            continue
        entries.append(
            {
                "style": style_m.group(1) if style_m else "normal",
                "weight": int(weight_m.group(1)) if weight_m else 400,
                "filename": filename_m.group(1),
                "full_name": full_name_m.group(1) if full_name_m else None,
            }
        )
    if not entries:
        return None

    chosen = next(
        (e for e in entries if e["weight"] == 400 and e["style"] == "normal"),
        entries[0],
    )
    # ほかの太さ（日本語に対応するファミリーだけ使う）。可変フォント
    # （ファイル名に軸の"["がある）は太さを選べないので載せない。
    others = [
        e
        for e in entries
        if e is not chosen
        and e["style"] == "normal"
        and "[" not in e["filename"]
        and e["weight"] in WEIGHT_NAMES
        and e["weight"] != chosen["weight"]
    ]
    return {
        "name": name,
        "category": category,
        "filename": chosen["filename"],
        "subsets": [s for s in KEPT_SUBSETS if s in subsets],
        "weights": others,
    }


def weight_label(weight):
    return {
        100: "Thin",
        200: "ExtraLight",
        300: "Light",
        350: "DemiLight",
        500: "Medium",
        600: "SemiBold",
        700: "Bold",
        800: "ExtraBold",
        900: "Black",
    }.get(weight, str(weight))


def extra_source_entries():
    entries = []
    for source in EXTRA_SOURCES:
        prefix = source["family"].replace(" ", "")
        for suffix, label, weight in source["weights"]:
            filename = f"{prefix}-{suffix}.otf"
            entries.append(
                {
                    "id": f"dlfont_{source['key']}_otf_{WEIGHT_NAMES[weight]}",
                    "displayName": f"{source['family']} {label}",
                    "fileName": filename,
                    "sourceUrl": f"{NOTO_CJK}/{source['dir']}/{quote(filename)}",
                    "category": source["category"],
                    "license": LICENSE_NAMES["ofl"],
                    "licenseUrl": f"{NOTO_CJK}/{source['license']}",
                    "subsets": ["japanese"],
                }
            )
    return entries


def head(url):
    request = urllib.request.Request(url, method="HEAD")
    for _ in range(3):
        try:
            with urllib.request.urlopen(request, timeout=60) as response:
                return response.status, int(response.headers.get("content-length", 0))
        except urllib.error.HTTPError as error:
            if error.code == 404:
                return 404, 0
        except (urllib.error.URLError, TimeoutError, OSError) as error:
            print(f"  retry {url}: {error}", file=sys.stderr)
    return None, 0


def verify(catalog):
    """各URL（とlicenseUrl）を確かめ、大きさを残す。届かない書体は外す。"""
    urls = sorted(
        {e["sourceUrl"] for e in catalog}
        | {e["licenseUrl"] for e in catalog if "licenseUrl" in e}
    )
    with ThreadPoolExecutor(max_workers=16) as pool:
        results = dict(zip(urls, pool.map(head, urls)))
    kept, dropped = [], []
    for entry in catalog:
        status, size = results[entry["sourceUrl"]]
        license_ok = "licenseUrl" not in entry or results[entry["licenseUrl"]][0] == 200
        if status == 200 and size > 0 and license_ok:
            entry["sizeBytes"] = size
            kept.append(entry)
        else:
            dropped.append((entry["id"], status))
    return kept, dropped


def main():
    workdir = tempfile.mkdtemp(prefix="google-fonts-")
    try:
        print(f"Cloning {REPO_URL} (treeless) into {workdir} ...")
        clone_treeless(workdir)

        path_sha = list_metadata_paths(workdir)
        print(f"Found {len(path_sha)} METADATA.pb files")

        print("Batch-fetching METADATA.pb blobs ...")
        batch_fetch(workdir, list(path_sha.values()))

        paths = sorted(path_sha.keys())
        blob_contents = batch_read_blobs(workdir, [path_sha[p] for p in paths])

        catalog = []
        skipped = []
        for path in paths:
            license_dir, family_dir, _ = path.split("/")
            if family_dir in EXCLUDE_FAMILIES:
                continue
            text = blob_contents[path_sha[path]]
            parsed = parse_metadata(text)
            if parsed is None or not parsed["name"]:
                skipped.append(path)
                continue
            base_url = (
                f"https://raw.githubusercontent.com/google/fonts/main/"
                f"{license_dir}/{family_dir}/"
            )
            entry = {
                "id": f"dlfont_{family_dir}",
                "displayName": parsed["name"],
                "fileName": parsed["filename"],
                "sourceUrl": base_url + quote(parsed["filename"]),
                "category": parsed["category"],
                "license": LICENSE_NAMES[license_dir],
            }
            if parsed["subsets"]:
                entry["subsets"] = parsed["subsets"]
            catalog.append(entry)
            if "japanese" not in parsed["subsets"]:
                continue
            for weight in parsed["weights"]:
                catalog.append(
                    {
                        **entry,
                        "id": f"dlfont_{family_dir}_{WEIGHT_NAMES[weight['weight']]}",
                        "displayName": weight["full_name"]
                        or f"{parsed['name']} {weight_label(weight['weight'])}",
                        "fileName": weight["filename"],
                        "sourceUrl": base_url + quote(weight["filename"]),
                    }
                )

        catalog.extend(extra_source_entries())

        catalog.sort(key=lambda e: e["displayName"])
        print(f"Catalog entries: {len(catalog)}, skipped: {len(skipped)}")
        if skipped:
            print("Skipped paths (first 10):", skipped[:10])
        if "--no-verify" not in sys.argv:
            catalog, dropped = verify(catalog)
            print(f"Verified {len(catalog)} entries, dropped {len(dropped)}")
            for entry_id, status in dropped:
                print(f"  dropped {entry_id}: {status}")

        os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
        with open(OUTPUT_PATH, "w", encoding="utf-8") as f:
            json.dump(catalog, f, ensure_ascii=False, separators=(",", ":"))
        print(f"Wrote {OUTPUT_PATH}")

        from collections import Counter

        print("Category counts:", dict(Counter(e["category"] for e in catalog)))
    finally:
        shutil.rmtree(workdir, ignore_errors=True)


if __name__ == "__main__":
    main()
