# Plan de reprise d'activité (PRA) d'IRIS — état des lieux et cible

*Document fondé sur la configuration du projet ([docker-compose.yml](docker-compose.yml), [iris-merge.cpf](iris-merge.cpf),
[scripts/backup-iris.sh](scripts/backup-iris.sh), [scripts/restore-iris.sh](scripts/restore-iris.sh)) et sur la documentation
InterSystems IRIS for Health. Les parties « Cible » décrivent ce qu'il faut mettre en place : elles ne sont pas déjà en
production dans ce dépôt.*

## 1. Vocabulaire

| Terme | Sens | Question posée |
|---|---|---|
| **PRA** (*Disaster Recovery*, DR) | reprendre le service après la perte d'un site ou d'un serveur | « En combien de temps repart-on, sur quelles données ? » |
| **RPO** (*Recovery Point Objective*) | perte de données tolérée, exprimée en durée | « Jusqu'à quand peut-on revenir ? » |
| **RTO** (*Recovery Time Objective*) | durée d'indisponibilité tolérée | « Combien de temps le service peut-il être arrêté ? » |
| **Haute disponibilité** (HA) | basculer automatiquement en cas de panne d'un serveur, sans perte | complète le PRA, ne le remplace pas |

Sans objectifs RPO / RTO chiffrés, on ne peut pas choisir entre sauvegarde, mirroring ou les deux : **commencez par les fixer**.

## 2. Ce qui existe aujourd'hui dans le projet

| Élément | Où | Détail |
|---|---|---|
| Données persistantes | volume Docker `iris-data` ([docker-compose.yml](docker-compose.yml)) | bases `TODO_DATA` / `TODO_CODE` (`/iris/databases`), instance (`/iris/data`) |
| Journaux | `/iris/data/mgr/journal/` (`iris.cpf` : `CurrentDirectory` = `AlternateDirectory`) | dans **le même volume** que les bases |
| Sauvegarde | [scripts/backup-iris.sh](scripts/backup-iris.sh), exécutée sur l'hôte | gel (`iris freeze`) → copie du volume → dégel (`iris thaw`) → compression `zstd` → vérification → rotation (14 jours) |
| Restauration | [scripts/restore-iris.sh](scripts/restore-iris.sh) | extraction dans un répertoire, ou remplacement du contenu du volume (container arrêté) |
| Reconstruction applicative | [scripts/bootstrap-iris.sh](scripts/bootstrap-iris.sh), [up.sh](up.sh) | réimporte classes, productions, cubes et métriques dans un IRIS neuf |
| Surveillance | [monitoring/](monitoring/) (Prometheus, Grafana, Loki) | voir [README-METRICS.md](README-METRICS.md) |

### 2.1 Fonctionnement de la sauvegarde

```text
 hôte                                   container todo-iris
 ─────                                  ───────────────────
 backup-iris.sh ──► iris freeze  ─────► écritures suspendues (lectures et journal continuent)
                └─► cp -a volume iris-data → volume temporaire        (seule phase « gelée »)
                └─► iris thaw    ─────► écritures reprises             (garanti même en cas d'échec : trap)
                └─► tar | zstd → backups/iris-data-AAAAMMJJ-HHMMSS.tar.zst
                └─► vérification de l'archive, rotation (BACKUP_KEEP_DAYS)
```

Planification quotidienne conseillée (hôte) : `0 2 * * * /chemin/todo/scripts/backup-iris.sh`.

### 2.2 Ce que cela garantit… et ce que cela ne garantit pas

- **RPO ≈ fréquence de sauvegarde** (jusqu'à 24 h avec une sauvegarde quotidienne) : les journaux postérieurs à la
  sauvegarde sont dans le volume, donc **perdus avec lui** si le volume ou l'hôte disparaît.
- **RTO = temps de restauration + redémarrage** : à mesurer (voir § 6), il croît avec la taille des bases.
- **Même machine** : par défaut, les archives sont écrites dans `./backups` sur l'hôte qui porte déjà IRIS. Une panne de
  l'hôte emporte les données **et** les sauvegardes.
- **Aucune bascule automatique** : tout est manuel.

Ces limites définissent les actions du § 3.

## 3. Cible : ce qu'il faut ajouter

### 3.1 Sauvegardes hors site (priorité 1, sans changement d'IRIS)

1. Copier chaque archive de `BACKUP_DIR` vers un stockage **externe** à l'hôte (objet S3, NAS, autre site), chiffré.
2. Conserver plusieurs générations (ex. 7 quotidiennes, 4 hebdomadaires, 12 mensuelles) et **tester** régulièrement leur restauration.
3. Surveiller la sauvegarde : alerte si la dernière archive a plus de 26 h (métrique ou contrôle externe, voir [README-METRICS.md](README-METRICS.md)).

### 3.2 Sauvegarde des journaux hors site (priorité 2, réduit le RPO)

Les journaux permettent de rejouer les écritures **après** la dernière sauvegarde. Les copier en continu hors de l'hôte
ramène le RPO de « 24 h » à « quelques minutes » : voir [Journaling Overview](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal)
(répertoires de journaux, purge, archivage). Placer les journaux sur un **disque distinct** de celui des bases est la recommandation de référence.

### 3.3 Mirroring avec membre de reprise asynchrone (priorité 3, RPO proche de 0)

Le *mirroring* d'IRIS recopie en continu les journaux d'une instance principale vers une ou plusieurs autres :

| Membre | Rôle |
|---|---|
| **Failover primaire / secours** (2 membres, même site) | bascule **automatique**, sans perte (haute disponibilité) |
| **DR asynchrone** (site distant) | copie asynchrone ; **promotion manuelle** en cas de sinistre du site principal |
| **Lecture seule asynchrone** | consultation / reporting ; ne participe pas à la bascule |

```text
        Site A                                        Site B (distant)
+--------------------------------+             +--------------------------+
| primaire <-- synchrone --> secours |  journaux |  membre DR asynchrone    |
|        (bascule automatique)   | ----------> |  (promotion manuelle)    |
+--------------------------------+             +--------------------------+
```

> **À vérifier avant de s'engager** : le projet utilise l'image `iris-community` ([docker-compose.yml](docker-compose.yml)).
> Le mirroring relève des éditions sous licence ; vérifiez dans votre contrat InterSystems et dans la documentation
> ci-dessous qu'il est disponible pour l'édition cible avant de le planifier.

### 3.4 Rediriger les applications après une bascule

Après un *failover* ou une promotion DR, les clients doivent trouver le nouveau primaire : adresse virtuelle (VIP), DNS, ou
passerelle web qui suit le membre actif. Ici, [webgateway/](webgateway/) et le serveur nginx jouent ce rôle côté web ; les
connexions Python / JDBC (port `41972`) devront viser la même adresse.
Voir [Redirecting Application Connections Following Failover or Disaster Recovery](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror_set#GHA_mirror_set_failprocess_app).

### 3.5 Comparatif

| Solution | RPO | RTO | Automatique | Coût / complexité |
|---|---|---|---|---|
| Sauvegarde quotidienne locale (**actuel**) | ≤ 24 h | heures | non | faible |
| + sauvegarde hors site | ≤ 24 h | heures | non | faible |
| + journaux hors site | minutes | heures | non | moyen |
| Mirroring failover (HA) | ≈ 0 | secondes à minutes | oui | élevé |
| + membre DR asynchrone | secondes à minutes | minutes (promotion manuelle) | non | élevé |

## 4. Procédures de reprise (runbooks)

### 4.1 Panne logicielle ou corruption logique (même hôte)

1. Identifier l'archive la plus récente saine : `ls -lt backups/`.
2. Vérifier son contenu sans toucher à IRIS : `scripts/restore-iris.sh backups/iris-data-AAAAMMJJ-HHMMSS.tar.zst`
   (extrait dans `backups/restore-…`).
3. Arrêter proprement IRIS : `docker compose stop iris` (un arrêt propre évite la récupération au redémarrage ; voir aussi
   `docker stop` avec un délai suffisant).
4. Remplacer le volume : `scripts/restore-iris.sh backups/<archive> --volume` (confirmation demandée).
5. Redémarrer : `docker compose start iris`. IRIS rejoue le journal au démarrage.
6. Contrôler : `docker logs todo-iris`, `messages.log` dans Grafana/Loki (<http://localhost:43100>), productions démarrées,
   dernières lignes de `Meteo.Temperature` / `Meteo.Observation`.

### 4.2 Perte de l'hôte (reconstruction sur une autre machine)

1. Installer Docker et récupérer le dépôt : `git clone https://github.com/SylvainGuilbaud/todo.git`.
2. Récupérer la dernière archive **hors site** (§ 3.1) dans `backups/`.
3. Créer le volume et les droits : `./up.sh` (profil `init`), puis arrêter IRIS : `docker compose stop iris`.
4. Restaurer dans le volume : `scripts/restore-iris.sh <archive> --volume --yes`.
5. Démarrer : `docker compose up -d`. [scripts/bootstrap-iris.sh](scripts/bootstrap-iris.sh) rejoue les étapes manquantes (idempotent ; `BOOTSTRAP_FORCE=1` pour tout recharger).
6. Rejouer les journaux hors site s'ils existent (§ 3.2) et repointer les clients (§ 3.4).

### 4.3 Sinistre du site principal avec mirroring DR (cible)

1. Constater que le primaire et le secours sont indisponibles et qu'ils ne reviendront pas à temps.
2. Sur le membre DR : le promouvoir en primaire (Portail de gestion, *Système > Configuration > Miroirs*), en suivant [Disaster Recovery Procedures](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror_set_member_change#GHA_mirror_set_member_change_DR).
3. Basculer l'adresse (VIP / DNS) vers le membre promu (§ 3.4).
4. Vérifier les productions d'interopérabilité (démarrage automatique, files d'attente) et les applications.
5. Une fois le site principal rétabli, le reconstruire comme **nouveau membre** du miroir plutôt que de le remettre tel quel
   (risque de divergence).

## 5. Points d'attention propres à ce projet

- **Interopérabilité** : à la reprise, les messages en file ou en cours dans `TodoMeteo` suivent les bases restaurées. Les
  collectes (températures toutes les heures, observations chaque jour) sont idempotentes sur les tables `Meteo.*` mais une
  fenêtre de données manquantes reste possible entre la dernière sauvegarde et le sinistre : elle se comble au passage suivant des flux.
- **Cubes temps réel** : les faits des cubes sont tenus par triggers ([Meteo.CubeSync](src/Meteo/CubeSync.cls)) ; après une
  restauration partielle, reconstruire les cubes (`scripts/build-cubes.sh`).
- **Global temporaire des métriques** : `^IRIS.Temp.MeteoMetrics` (IRISTEMP) n'est pas sauvegardée et se repeuple en une minute ([README-METRICS.md](README-METRICS.md)).
- **Secrets** : conserver hors dépôt, mais sauvegardés, les mots de passe et certificats ([iris-merge.cpf](iris-merge.cpf) en désactive l'expiration pour `_SYSTEM`).
- **Arrêt propre** : toujours arrêter IRIS proprement avant `docker stop`, sinon la récupération du WIJ rallonge le redémarrage.

## 6. Tester le PRA

Un PRA non testé n'est pas un PRA. À planifier, au minimum :

| Test | Fréquence | Critère de réussite |
|---|---|---|
| Restauration d'une archive dans un répertoire (`restore-iris.sh ARCHIVE`) | mensuelle | archive lisible, bases présentes |
| Restauration complète sur une machine vierge (§ 4.2) | semestrielle | service rétabli ; **durée = RTO réel** |
| Comparaison des données restaurées avec la production (comptages `Meteo.*`) | à chaque test | écart cohérent avec le RPO annoncé |
| Bascule DR (§ 4.3), si mirroring | annuelle | promotion réussie, clients reconnectés |

Consigner pour chaque test : date, durée, écarts, actions correctives.

## 7. Documentation InterSystems IRIS for Health

**Haute disponibilité**
- [InterSystems High Availability Solutions](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=ADCHA)
- [Mirroring and High Availability](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=PAGE_high_availability)
- [Failover Strategies for High Availability](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_failover)

**Mirroring (cœur du PRA)**
- [Mirroring Overview](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror)
- [Mirror Components](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror_set#GHA_mirror_set_components)
- [Disaster Recovery Procedures](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror_set_member_change#GHA_mirror_set_member_change_DR)
- [Redirecting Application Connections Following Failover or Disaster Recovery](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror_set#GHA_mirror_set_failprocess_app)
- [Mirroring in a Cloud Environment](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror_set#GHA_mirror_set_cloud)

**Sauvegarde, restauration, journalisation**
- [Backup and Restore](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_backup) (sauvegarde externe, utilitaires en ligne)
- [Journaling Overview](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal)
- [Write Image Journaling](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_wij)

**Cas particulier**
- [Disaster Recovery of Mirrored Sharded Clusters](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GSCALE_sharding_reference#GSCALE_sharding_reference_backup_dr)
