## Connexion au serveur

### Jupyter : exécuter ce notebook dans le container EC2 (kernel Embedded Python)
Le serveur JupyterLab vit **dans** le container `iris-health-training-dev`. Son port n'est **pas ouvert sur Internet** : on y accède par un **tunnel SSH**, avec un jeton aléatoire.

1. **Démarrer Jupyter et le tunnel** (depuis le poste, dépôt `intersystems-iris-health-training`) :
   ```bash
   cd ../intersystems-iris-health-training && ./notebooks/start-embedded-jupyter-aws.sh
   ```
   Le script affiche les deux URL à utiliser (le jeton change à chaque démarrage) :

   | Usage | URL |
   |---|---|
   | **Navigateur (JupyterLab)** | `http://localhost:9100/lab?token=<jeton affiché par le script>` |
   | **VS Code** : *Select Kernel → Existing Jupyter Server…* | `http://localhost:9100/?token=<jeton affiché par le script>` → *Python 3 (ipykernel)* |

   Pour la prod, le script prend `prod` en argument (port **9600**) ; l'arrêt se fait avec `./notebooks/start-embedded-jupyter-aws.sh stop dev`.
2. **Préparer le container** (une fois) : charger la classe de test et installer matplotlib dans le volume durable :
   ```bash
   scp -i <clé> src/Todo/Stress/Load.cls ubuntu@@@H@@:/tmp/
   ssh -i <clé> ubuntu@@@H@@ 'docker cp /tmp/Load.cls iris-health-training-dev:/tmp/'
   printf 'do $system.OBJ.Load("/tmp/Load.cls","ck")\nhalt\n' | \
     ssh -i <clé> ubuntu@@@H@@ 'docker exec -i iris-health-training-dev iris session iris -U USER'
   ssh -i <clé> ubuntu@@@H@@ 'docker exec -u irisowner iris-health-training-dev sh -c \
     "cd /tmp && /usr/irissys/bin/irispython -m pip install -q --target /databases/mgr/python matplotlib"'
   ```
   Le kernel s'exécute dans IRIS (`import iris` sans connexion ni mot de passe) ; le namespace par défaut est celui de l'instance, vérifiez qu'il s'agit de `USER` (sinon `iris.system.Process.SetNamespace("USER")` en première cellule).
3. **Sans Jupyter** : `scripts/stress-ec2.sh` fait tout automatiquement (copie, exécution, nettoyage) et régénère ce notebook avec ses graphiques.

> Le jeton Jupyter est un secret : ne le collez pas dans un notebook ni dans git. Chaque kernel consomme une unité de licence IRIS.

### Portail de gestion IRIS (pour observer la charge pendant le test)
| Accès | URL / commande |
|---|---|
| **Portail de gestion (dev)** | `http://@@H@@/iris-health-training-dev/csp/sys/UtilHome.csp` (port 80) |
| Même portail en HTTPS (derrière Keycloak) | `https://@@H@@/iris-health-training-dev/csp/sys/UtilHome.csp` |
| Shell sur le serveur | `ssh -i <clé IRIS-Health-TRAINING.pem> ubuntu@@@H@@` |
| Terminal IRIS (namespace USER) | `docker exec -it iris-health-training-dev iris session iris -U USER` |

À regarder pendant l'exécution : *System Operation → Processes* (processus `Todo.Stress.Load.Burn` / `Mixed`) et *System Operation → System Dashboard*.
