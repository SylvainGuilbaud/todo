#!/usr/bin/env python3
"""Corrige l'addon worldMap de DSW (fichier addons/worldMap.js, passé en argument) :
  1. il lit les noms de pays dans les libellés de lignes quand le pivot n'a qu'une colonne (la mesure), au lieu d'exiger des paires
     [nom, valeur] : la carte et un tableau peuvent alors partager le même pivot, sans colonne de noms en double ;
  2. la légende de couleurs n'est plus bloquée à 0 (valeurs négatives : records de froid, températures min).
Idempotent."""
import sys

path = sys.argv[1]
src = open(path, encoding="utf-8").read()
if "TODO-PATCH" in src:
    print("worldMap.js : déjà corrigé")
    sys.exit(0)

old_loop = """        for (let i = 0; i < data.Data.length; i += 2) {
            d.push({ key: data.Data[i], value: data.Data[i + 1] });
        }"""
new_loop = """        /* TODO-PATCH : pivot à une colonne -> noms de pays pris dans les libellés de lignes */
        if (data.Cols && data.Cols[0] && data.Cols[0].tuples.length === 1 && data.Cols[1]) {
            for (let i = 0; i < data.Cols[1].tuples.length; i++) {
                d.push({ key: data.Cols[1].tuples[i].caption, value: data.Data[i] });
            }
        }
        else {
            for (let i = 0; i < data.Data.length; i += 2) {
                d.push({ key: data.Data[i], value: data.Data[i + 1] });
            }
        }"""
old_axis = """            colorAxis: {
                min: 0,
"""
if old_loop not in src or old_axis not in src:
    sys.exit("worldMap.js : structure inattendue, correctif non appliqué")
src = src.replace(old_loop, new_loop).replace(old_axis, "            colorAxis: {\n")
open(path, "w", encoding="utf-8").write(src)
print("worldMap.js : corrigé")
