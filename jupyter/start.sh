#!/bin/sh
# Lancé par iris-main (--after) une fois IRIS démarré.
# Démarre JupyterLab DANS le container IRIS, dans un venv persistant (/iris/venv) :
# les kernels y importent `iris` directement (Embedded Python "python-first"), sans iris.connect.
VENV=/iris/venv
LOG=/iris/jupyter.log

(
  # intersystems_pyprod doit être importable par IRIS (embedded Python) : on l'installe dans le volume
  if [ ! -d /iris/python/intersystems_pyprod ]; then
    echo "== installation de intersystems_pyprod dans /iris/python" >> "$LOG"
    python3 -m pip install -q --break-system-packages --target /iris/python intersystems_pyprod >> "$LOG" 2>&1 || \
      { python3 -m venv /iris/venv-tmp && /iris/venv-tmp/bin/pip install -q --target /iris/python intersystems_pyprod >> "$LOG" 2>&1; }
  fi

  # pandas dans l'Embedded Python d'IRIS (notebook todo-perf-direct-vs-embedded : pandas exécuté côté serveur)
  if [ ! -d /iris/python/pandas ]; then
    echo "== installation de pandas dans /iris/python" >> "$LOG"
    python3 -m pip install -q --break-system-packages --target /iris/python pandas >> "$LOG" 2>&1
  fi

  if [ ! -x "$VENV/bin/jupyter-lab" ]; then
    echo "== installation de JupyterLab dans $VENV" >> "$LOG"
    python3 -m venv "$VENV" && "$VENV/bin/pip" install -q jupyterlab ipykernel pandas >> "$LOG" 2>&1
  fi

  # matplotlib : graphiques des notebooks (ajouté après coup : volume existant)
  "$VENV/bin/python" -c "import matplotlib" 2>/dev/null || "$VENV/bin/pip" install -q matplotlib >> "$LOG" 2>&1

  # intersystems_pyprod aussi dans le venv (commande utilisée par scripts/bootstrap-iris.sh)
  [ -x "$VENV/bin/intersystems_pyprod" ] || PYTHONPATH= "$VENV/bin/pip" install -q intersystems_pyprod >> "$LOG" 2>&1

  # Déploiement de tout le contenu du dépôt (classes, flux, dashboards, DSW, tâches, cubes) : idempotent, en parallèle de JupyterLab
  sh /scripts/bootstrap-iris.sh >> /iris/bootstrap.log 2>&1 &

  # Environnement hérité par les kernels : connexion locale (mémoire partagée) à IRIS
  export PYTHONPATH=/usr/irissys/lib/python
  export IRISINSTALLDIR=/usr/irissys
  export IRISUSERNAME=_SYSTEM
  export IRISPASSWORD="${JUPYTER_IRIS_PASSWORD:-SYS}"
  export IRISNAMESPACE="${JUPYTER_IRIS_NAMESPACE:-TODO}"

  exec "$VENV/bin/jupyter-lab" --ip=0.0.0.0 --port=8889 --no-browser \
    --ServerApp.token="${JUPYTER_TOKEN:-todo}" --ServerApp.root_dir=/notebooks >> "$LOG" 2>&1
) &
exit 0
