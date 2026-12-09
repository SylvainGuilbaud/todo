"""Exécute les cellules de code d'un notebook dans irispython (Embedded Python), sans Jupyter.

Pour chaque cellule : stdout capturé et figures matplotlib (PNG) ; le résultat est écrit en JSON :
  {"cells": {"<index>": [<sorties nbformat>]}, "error": null | "..."}
Usage (dans le container IRIS) : irispython stress_run_notebook.py notebook.ipynb resultats.json [NAMESPACE]
"""
import sys, json, io, base64, traceback, contextlib
import os
sys.path.insert(0, "/usr/irissys/lib/python")
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "pylib"))   # irispython ignore PYTHONPATH
import iris

nb_path, out_path = sys.argv[1], sys.argv[2]
ns_name = sys.argv[3] if len(sys.argv) > 3 else "USER"
iris.system.Process.SetNamespace(ns_name)

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

figs = []
def _show(*a, **k):
    for n in plt.get_fignums():
        buf = io.BytesIO(); plt.figure(n).savefig(buf, format="png", bbox_inches="tight")
        figs.append(base64.b64encode(buf.getvalue()).decode())
    plt.close("all")
plt.show = _show

nb = json.load(open(nb_path))
env, result, error = {"__name__": "__main__"}, {}, None
for i, c in enumerate(nb["cells"]):
    if c["cell_type"] != "code":
        continue
    out, figs[:] = io.StringIO(), []
    try:
        with contextlib.redirect_stdout(out):
            exec(compile("".join(c["source"]), f"cell-{i}", "exec"), env)
    except Exception:
        error = f"cellule {i} :\n" + traceback.format_exc()
    outputs = []
    if out.getvalue():
        outputs.append({"output_type": "stream", "name": "stdout", "text": out.getvalue().splitlines(True)})
    for png in figs:
        outputs.append({"output_type": "display_data", "data": {"image/png": png, "text/plain": ["<Figure>"]}, "metadata": {}})
    if error:
        outputs.append({"output_type": "stream", "name": "stderr", "text": error.splitlines(True)})
    result[str(i)] = outputs
    print(f"cellule {i} terminée", flush=True)
    if error:
        break
json.dump({"cells": result, "error": error}, open(out_path, "w"))
sys.exit(1 if error else 0)
