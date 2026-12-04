#!/usr/bin/env python3
"""Télécharge DSW (DeepSeeWeb) et MDX2JSON depuis GitHub, sans git, pour l'installation dans le container (voir bootstrap-iris.sh).
Usage : dsw-fetch.py <dossier DSW> <dossier source MDX2JSON>
  - DSW dist/        -> <dossier DSW>                        (+ correctif worldMap, voir patch-dsw-worldmap.py)
  - MDX2JSON/MDX2JSON -> <dossier source MDX2JSON>/MDX2JSON  (le sous-dossier doit garder ce nom : le .inc en dépend)"""
import io, os, shutil, subprocess, sys, urllib.request, zipfile

dsw_dir, mdx_dir = sys.argv[1], sys.argv[2]


def fetch(repo):
    with urllib.request.urlopen(f"https://github.com/intersystems-community/{repo}/archive/HEAD.zip", timeout=120) as r:
        return zipfile.ZipFile(io.BytesIO(r.read()))


def extract(z, subdir, dest):
    """Extrait <racine>/<subdir>/* du zip dans dest."""
    root = z.namelist()[0].split("/")[0]
    prefix = f"{root}/{subdir}/"
    for m in z.namelist():
        if m.startswith(prefix) and not m.endswith("/"):
            target = os.path.join(dest, m[len(prefix):])
            os.makedirs(os.path.dirname(target), exist_ok=True)
            with z.open(m) as src, open(target, "wb") as out:
                shutil.copyfileobj(src, out)


shutil.rmtree(dsw_dir, ignore_errors=True)
shutil.rmtree(mdx_dir, ignore_errors=True)
extract(fetch("DeepSeeWeb"), "dist", dsw_dir)
extract(fetch("Cache-MDX2JSON"), "MDX2JSON", os.path.join(mdx_dir, "MDX2JSON"))
subprocess.run([sys.executable, "-B", os.path.join(os.path.dirname(os.path.abspath(__file__)), "patch-dsw-worldmap.py"),
                os.path.join(dsw_dir, "addons", "worldMap.js")], check=True)
print("DSW et MDX2JSON téléchargés")
