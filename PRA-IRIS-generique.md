# Plan de reprise d'activité (PRA) pour InterSystems IRIS — guide générique

*Guide indépendant de tout projet : il s'applique à une instance InterSystems IRIS / IRIS for Health, quel que soit son
déploiement (serveur, machine virtuelle, conteneur, cloud). Les liens renvoient à la documentation InterSystems IRIS for Health.
Les valeurs chiffrées (durées, fréquences) sont des exemples à remplacer par vos propres objectifs.*

---

## Sommaire

- [1. Objectifs et vocabulaire](#1-objectifs-et-vocabulaire)
- [2. Démarche en six étapes](#2-démarche-en-six-étapes)
- [3. Scénarios de sinistre et réponses](#3-scénarios-de-sinistre-et-réponses)
- [4. Les briques d'IRIS pour le PRA](#4-les-briques-diris-pour-le-pra)
- [5. Choisir l'architecture](#5-choisir-larchitecture)
- [6. Rediriger les utilisateurs et les applications](#6-rediriger-les-utilisateurs-et-les-applications)
- [7. Éléments à protéger (inventaire type)](#7-éléments-à-protéger-inventaire-type)
- [8. Procédures (modèles de *runbooks*)](#8-procédures-modèles-de-runbooks)
- [9. Tests et exercices](#9-tests-et-exercices)
- [10. Supervision et alertes](#10-supervision-et-alertes)
- [11. Gouvernance](#11-gouvernance)
- [12. Check-list de mise en œuvre](#12-check-list-de-mise-en-œuvre)
- [13. Documentation InterSystems IRIS for Health](#13-documentation-intersystems-iris-for-health)
- [Annexe — fiche de synthèse à compléter](#annexe--fiche-de-synthèse-à-compléter)

## 1. Objectifs et vocabulaire

| Terme | Définition | Question à se poser |
|---|---|---|
| **PCA** (plan de continuité d'activité) | ensemble des moyens qui maintiennent le service pendant une perturbation | « Comment le service continue-t-il ? » |
| **PRA** (plan de reprise d'activité, *Disaster Recovery*) | procédures qui rétablissent le service après un sinistre majeur | « Comment repart-on, et avec quelles données ? » |
| **Haute disponibilité** (HA) | bascule automatique en cas de panne d'un composant, sans perte de données | « Que se passe-t-il si un serveur tombe ? » |
| **RPO** (*Recovery Point Objective*) / **PDMA** (*Perte de Données Maximale Admissible*) | perte de données maximale acceptable, en durée | « Jusqu'à quel instant doit-on pouvoir revenir ? » |
| **RTO** (*Recovery Time Objective*) | durée maximale d'indisponibilité acceptable | « En combien de temps doit-on être reparti ? » |
| **MTPD** (*Maximum Tolerable Period of Disruption*) / **DMIA** (*Durée Maximale d'Interruption Admissible*) | durée maximale d'interruption admissible avant un dommage grave ou irréversible pour l'organisation (deux noms, l'un anglais, l'autre français, pour la même notion) | borne supérieure du RTO : le RTO doit toujours être inférieur au MTPD / DMIA |

Ces notions se lisent sur une même courbe : le **niveau de service** (en ordonnée) en fonction du **temps** (en abscisse), autour de l'incident :

![RPO, RTO et MTPD / DMIA sur une échelle de temps](docs/pra/00-rpo-rto-mtpd.svg)

- **RPO / PDMA** : de l'incident vers le passé, jusqu'au dernier point de reprise ; c'est la fenêtre de données perdues.
- **RTO** : de l'incident vers l'avenir, jusqu'au rétablissement d'un service au moins dégradé ; c'est la durée d'indisponibilité visée.
- **MTPD / DMIA** : de l'incident, la limite au-delà de laquelle l'interruption cause un dommage grave ; le RTO doit rester en deçà.

**La haute disponibilité protège d'une panne ; le PRA protège d'un sinistre** (perte d'un site, corruption, cyberattaque,
erreur humaine). L'un ne remplace pas l'autre, et **aucun des deux ne remplace la sauvegarde** : une corruption logique ou une
suppression se réplique instantanément sur un miroir.

## 2. Démarche en six étapes

1. **Cartographier** les applications, les données et leurs dépendances (bases, journaux, configuration, certificats, interfaces entrantes et sortantes).
2. **Classer** chaque service par criticité et **fixer RPO / RTO** par service, avec les métiers.
3. **Identifier les scénarios de sinistre** ([§ 3](#3-scénarios-de-sinistre-et-réponses)) et la solution qui répond à chacun.
4. **Choisir l'architecture** ([§ 5](#5-choisir-larchitecture)) : sauvegardes, journaux, mirroring, site secondaire.
5. **Documenter les procédures** ([§ 8](#8-procédures-modèles-de-runbooks)) et les rendre exécutables par quelqu'un qui n'a pas conçu le système.
6. **Tester, mesurer, améliorer** ([§ 9](#9-tests-et-exercices)) : un PRA non testé n'est pas un PRA.

## 3. Scénarios de sinistre et réponses

| Scénario | Exemple | Réponse principale |
|---|---|---|
| Panne d'un serveur | matériel, système d'exploitation | haute disponibilité (mirroring failover) ou restauration |
| Corruption logique ou erreur humaine | suppression de données, mauvaise migration | **sauvegarde + journaux** (retour à un instant donné) ; le mirroring ne protège pas |
| Corruption de stockage | volume défectueux | **contrôle d'intégrité régulier des bases ([`^Integrity`](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_integrity#GCDI_integrity_verify))** pour la détecter tôt ; restauration depuis une sauvegarde **antérieure à la corruption** ; protection par *Write Image Journaling* |
| Perte d'un site | incendie, inondation, coupure électrique prolongée | membre de reprise distant (DR asynchrone) ou restauration hors site |
| Cyberattaque (chiffrement, destruction) | rançongiciel | sauvegardes **immuables et déconnectées** ; reconstruction sur un environnement sain |
| Panne du fournisseur cloud ou d'une région | indisponibilité de zone | architecture multi-zones / multi-régions |
| Perte de l'accès ou de l'équipe | indisponibilité des administrateurs | procédures écrites, accès de secours, rôles suppléants |

**Corruption de stockage : le piège des sauvegardes.** Si le stockage des bases est corrompu, les sauvegardes réalisées
ensuite le sont très probablement aussi : on sauvegarde alors des bases déjà abîmées, et les anciennes générations finissent
par être purgées par la rotation. Il faut donc **détecter la corruption avant qu'elle ne contamine les sauvegardes** :

- exécuter régulièrement le **contrôle d'intégrité des bases** d'IRIS (Portail de gestion, tâche planifiée [`%SYS.Task.IntegrityCheck`](https://docs.intersystems.com/irisforhealthlatest/csp/documatic/%25CSP.Documatic.cls?LIBRARY=%25SYS&PRIVATE=1&CLASSNAME=%25SYS.Task.IntegrityCheck), ou `do ^Integrity` dans l'espace de noms `%SYS` : c'est l'utilitaire décrit par la [documentation](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_integrity#GCDI_integrity_verify) ; `^INTEGRIT`, cité dans le menu de reprise au démarrage, valide aussi la structure des bases), au minimum à chaque cycle de sauvegarde ;
- **ne pas faire tourner la rotation à l'aveugle** : conserver des générations assez anciennes pour remonter à un état antérieur à la corruption (quotidiennes, hebdomadaires, mensuelles) ;
- **idéalement, exécuter le contrôle sur un instantané ou une copie de sauvegarde montée sur une instance isolée** : un contrôle sur une base en production en cours d'écriture peut signaler de faux positifs (à réévaluer par un administrateur), et une sauvegarde validée valide de fait les bases de production à l'instant de la sauvegarde ;
- alerter sur toute anomalie du contrôle, et suspendre la purge des sauvegardes et des journaux tant que l'anomalie n'est pas analysée ;
- vérifier l'intégrité des bases **restaurées** lors des tests de restauration ([§ 9](#9-tests-et-exercices)).

<div style="page-break-before: always; break-before: page;"></div>

## 4. Les briques d'IRIS pour le PRA

**Pré-requis : une installation cible où chaque type de fichier IRIS a son propre volume.** Sauvegarde, journalisation,
mirroring et restauration reposent sur cette séparation : sans elle, une seule panne de stockage emporte les bases, leurs
journaux et le WIJ à la fois. Configuration type (les chemins et lettres de lecteur sont des exemples) :

| Contenu | Linux | Windows | Lu dans `iris.cpf` |
|---|---|---|---|
| Bases de données (`IRIS.DAT`) | `/data` | `D:\data` | section `[Databases]` |
| Journaux transactionnels | `/journal` et `/journal2` | `E:\journal` et `F:\journal2` | `[Journal]` : `CurrentDirectory`, `AlternateDirectory` |
| Journal structurel (WIJ) | `/WIJ` | `G:\WIJ` | `[config]` : `wijdir` |
| Fichier de configuration | `/usr/irissys/iris.cpf` | `C:\IRIS\iris.cpf` | fichier situé dans le répertoire d'installation (`iris.cpf`) |

- **Un volume (ou un périphérique) par ligne du tableau**, distincts les uns des autres (sous Windows, des lettres de lecteur différentes ne suffisent pas : elles doivent correspondre à des **disques ou LUN physiquement distincts**, pas à des partitions d'un même disque) : les deux répertoires de journaux
  ne partagent ni le même volume entre eux, ni celui des bases ou du WIJ ([§ 4.1](#41-journalisation-journaling),
  [§ 4.2](#42-write-image-journaling-wij)).
- **Dimensionner chaque volume selon son usage** : les bases croissent avec les données, les journaux avec le volume
  d'écritures et la durée de rétention, le WIJ (par défaut `IRIS.WIJ` dans le répertoire `mgr`) se trouve sur le chemin des écritures des bases (écrit en premier, puis les bases) et doit, selon la documentation, être dans une **partition différente de celle des bases**.
- **Le fichier `iris.cpf` est le point de départ de la reconstruction** : il décrit les chemins des bases, des journaux et
  du WIJ. Il doit être sauvegardé avec le reste ([§ 7](#7-éléments-à-protéger-inventaire-type)) et, à la restauration,
  les volumes doivent être recréés **aux mêmes chemins** (ou le fichier adapté en conséquence).
- **Vérifier la correspondance** entre ce tableau et la configuration réelle (`[Databases]`, `[Journal]`, `[config]`) avant
  de mettre en place sauvegardes et mirroring.

### 4.1 Journalisation (*journaling*)

IRIS consigne chaque modification des bases journalisées dans des **fichiers journaux**. Après la restauration d'une
sauvegarde, on **rejoue les journaux** pour retrouver l'état au plus près de l'incident. Le journal est donc la base d'un RPO
inférieur à la fréquence de sauvegarde.

- **Configurer deux répertoires de journaux : un répertoire primaire (*primary*) et un répertoire alternatif (*alternate*).** IRIS écrit dans le primaire ; il bascule sur l'alternatif si le primaire devient inutilisable (disque plein, volume en erreur…), ce qui évite l'arrêt des écritures. InterSystems recommande de placer **le primaire et l'alternatif sur des périphériques de stockage distincts l'un de l'autre, et distincts de ceux des bases et du WIJ** : une même panne ne doit pas emporter à la fois les bases et leurs journaux, ni les deux répertoires de journaux. À l'installation, un seul répertoire (`<installation>/mgr/journal`) sert de primaire **et** d'alternatif : la documentation recommande de préparer des stockages distincts et de reconfigurer ces deux réglages dès que possible. Des LUN distincts d'un même SAN sont admis, mais plus la séparation est forte (jeux de disques physiques distincts), mieux c'est.
- Autres points de configuration : sur Linux, respecter les [recommandations du système de fichiers](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal_special#GCDI_journal_unix_recommendations) (options de montage) pour les deux répertoires ; adapter l'analyse antivirus pour les répertoires des journaux (primaire **et** alternatif), des bases et du WIJ : les fichiers modifiés très souvent (bases, journaux) favorisent les faux positifs et les analyses fréquentes dégradent les performances ; une exclusion permanente augmente en contrepartie le risque, à arbitrer selon votre analyse de risques ([documentation](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GSA_thirdparty)).
- Copier ou archiver les journaux **hors du serveur** : la documentation cite le mirroring (copie en continu vers un membre DR asynchrone), la réplication au niveau disque et l'archivage des journaux (*journal archiving*, voir ci-dessous). Les sauvegarder **avec** les bases.
- Tester la bascule vers le répertoire alternatif (`Switch Journal Directories`) lors des exercices ([§ 9](#9-tests-et-exercices)).
- Surveiller l'espace disque et régler l'option **Freeze on error** : si IRIS ne peut plus écrire ni dans le répertoire primaire ni dans l'alternatif, `Yes` **gèle le système** (indisponible, mais aucune donnée perdue), tandis que `No` le laisse disponible en **désactivant la journalisation** (au prix de l'intégrité et de la récupérabilité). La documentation conseille d'envisager `Yes`.
- **Ne purger un journal que s'il a été fermé avant la dernière sauvegarde validée** : régler en conséquence le nombre de jours et de sauvegardes réussies avant purge (par défaut 2 sauvegardes ; enregistrer chaque sauvegarde dans l'historique, `Backup.General.ExternalSetHistory()`, déclenche la purge selon ce réglage).
- Activer la **compression des journaux** (`CompressFiles`, activée par défaut sur une nouvelle installation) et envisager l'**archivage des journaux** (copie vers une cible d'archivage à chaque fermeture de fichier).
- Journaliser les bases qui contiennent des données à conserver ; les bases temporaires ne le sont pas.

Documentation : [Journaling Best Practices](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal_config#GCDI_journal_config_bestpract) ·
[Configuring Journal Settings](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal_config#GCDI_journal_config_settings) (répertoires primaire et secondaire) ·
[Switch Journal Directories](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal_tasks#GCDI_journal_switch_directory) ·
[Importance of Journal Restore](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_backup#GCDI_backup_journals).

#### Archivage des journaux hors site (architecture 3)

L'archivage copie automatiquement chaque fichier de journal vers un emplacement d'archivage **une fois le fichier fermé**
(et compressé, si la compression est activée). Le fichier en cours d'écriture n'est donc **jamais** copié : ce n'est pas une
réplication continue. Un journal se ferme quand il atteint la taille maximale (`FileSizeLimit`, 1024 Mo par défaut), après
une sauvegarde réussie, quand le répertoire de journaux devient indisponible (bascule vers l'alternatif), après une
modification des réglages de journalisation, ou sur **bascule manuelle** (Portail de gestion, *Opérations système >
Journals > Switch Journal*, ou `do ^JRNSWTCH`). Pour réduire le RPO, il faut donc fermer les journaux plus souvent
(bascule planifiée, taille maximale réduite) ; sur un système peu actif, un journal peut rester ouvert très longtemps.

Déploiement :

1. **Créer une cible d'archivage** (Portail de gestion, *Administration système > Configuration > Configuration système >
   Archive Targets*, ou `do ^ARCHIVE` dans `%SYS`, option « Manage archive targets ») :
   - **AWS S3** (`s3://bucket/dossier/`) : exige l'AWS CLI accessible depuis l'environnement d'IRIS, conteneurs compris ;
   - **Azure blobs** : exige l'Azure CLI ; les comptes système qui exécutent l'archivage doivent pouvoir accéder à sa configuration ;
   - **rsync ou robocopy** (site sur site) : `serveur:/repertoire/` sous Linux, `\\serveur\partage\repertoire\` ou `lecteur:\repertoire\` sous Windows ; la cible doit être **hors du site principal**.
   La cible est enregistrée dans la section `[Archives]` de `iris.cpf` (`Nom=Type,Emplacement`).
2. **Activer l'archivage** : page *Journal Settings*, section « Archive journal files », liste « To Archive Target » (soit `ArchiveName=<nom de la cible>` dans la section `[Journal]`).
3. **Régler la purge locale** : avec `PurgeArchived=1`, le journal local est purgé après archivage et une fois ses transactions terminées (les réglages `BackupsBeforePurge` et `DaysBeforePurge` sont alors ignorés). Sinon, la règle habituelle s'applique (ne purger que ce qui est antérieur à la dernière sauvegarde validée).
4. **Gérer la rétention de l'archive** : une fois copiés, les fichiers ne sont plus gérés par IRIS ; la purge de l'emplacement d'archivage est à la charge de l'administrateur (à intégrer à la politique de sauvegarde).
5. **Planifier la fermeture des journaux** si le RPO visé est plus court que la durée de remplissage d'un journal (voir ci-dessus).
6. **Tester la récupération** : `do ^ARCHIVE` (option « Retrieve an archived file »), puis un rejeu des journaux sur une restauration de test ([§ 9](#9-tests-et-exercices)). Surveiller aussi les échecs de copie vers la cible.

Documentation : [Journal Archiving](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal#GCDI_archiving) et [Configuring Journal Archive Targets](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal_config#GCDI_journal_config_archive) ; paramètre [`[Archives]`](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=RACS_archives_n) (et `ArchiveName`) dans la *Configuration Parameter File Reference*.

### 4.2 Write Image Journaling (WIJ)

Mécanisme interne qui protège les bases contre une **écriture partielle** lors d'un arrêt brutal (coupure, arrêt forcé). Au
redémarrage, IRIS restaure l'intégrité des bases à partir du WIJ puis rejoue les journaux. Il ne dispense pas de sauvegarde.

### 4.3 Sauvegarde

**Ces sauvegardes s'exécutent sans interruption d'IRIS** : l'instance reste démarrée, il n'y a ni arrêt ni redémarrage, et
la documentation parle de sauvegardes « sans interruption pour les utilisateurs pour la plupart des systèmes » (*zero
downtime*). Le gel (`iris freeze`) ne suspend que les **écritures physiques sur les bases** :

- le **journal continue d'être écrit normalement** pendant le gel ; en cas de plantage, IRIS récupère les données depuis le journal au redémarrage ;
- le gel **bascule aussi le fichier journal** et y inscrit un repère de sauvegarde ;
- les mises à jour des utilisateurs sont **tenues en mémoire** : il faut un **cache de bases suffisant** pour absorber les écritures pendant toute la durée du gel ;
- le **délai maximal de gel** (paramètre `timeout`, 600 secondes par défaut) est une sécurité : une fois écoulé, IRIS met en pause **toutes** les opérations, pas seulement les écritures, jusqu'au dégel (`iris thaw`) ;
- sur le **membre primaire d'un miroir**, le gel ne doit pas dépasser ce délai, sous peine de provoquer une bascule vers le secours et d'interrompre la sauvegarde en cours.

Il faut donc **réduire au minimum la durée du gel** (instantané ou copie rapide ; compression et transfert **après** le dégel).
Voir [Backup Strategies](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_backup#GCDI_backup_methods).

| Méthode | Principe | Quand l'utiliser |
|---|---|---|
| **Sauvegarde externe** (*external backup*) | on **gèle** les écritures (`iris freeze <instance>`), on copie ou on prend un instantané du stockage, on **dégèle** (`iris thaw <instance>`) | cas général ; s'intègre aux instantanés SAN / VM / cloud |
| **Sauvegarde en ligne** (*online backup utilities*) | utilitaires IRIS qui copient les blocs des bases en plusieurs passes ; les écritures physiques sont suspendues brièvement à chaque passe et pendant toute la dernière, **les utilisateurs continuent de travailler** (mises à jour en mémoire). Sauvegarde **uniquement les bases** (pas les journaux ni la configuration) ; la sortie est un fichier séquentiel **non chiffré** même pour des bases chiffrées | bases de taille modérée, pas d'outil de stockage ; la documentation précise qu'une sauvegarde externe convient en général mieux |
| **Instantané de stockage / VM** | copie cohérente fournie par l'infrastructure, **toujours encadrée par le gel d'IRIS** : `iris freeze <instance>` → instantané / copie → `iris thaw <instance>` (obligatoire, sinon la copie n'est pas cohérente) ; sous Windows, le service VSS déclenche automatiquement le gel et le dégel, et sous VMware l'option *Quiesce guest file system* est nécessaire pour qu'un instantané appelle le gel | grosses bases, à combiner avec le gel d'IRIS |

Dans tous les cas : sauvegarder **bases, journaux, fichier de configuration (`iris.cpf`), certificats et secrets** ; vérifier
l'archive après la copie ; conserver plusieurs générations ; **stocker une copie hors site** ; tester la restauration.
Exécuter aussi le **contrôle d'intégrité ([`^Integrity`](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_integrity#GCDI_integrity_verify))** : une sauvegarde de bases corrompues est inutilisable (voir [§ 3](#3-scénarios-de-sinistre-et-réponses)).

### 4.4 Mirroring

Le **mirroring** recopie en continu les journaux d'une instance (primaire) vers d'autres membres :

| Membre | Rôle | Bascule |
|---|---|---|
| **Failover** (primaire + secours, même site, liaison synchrone) | haute disponibilité, RPO ≈ 0 | automatique |
| **DR asynchrone** (site distant) | reprise après perte du site, RPO de quelques secondes ou minutes | **manuelle** (promotion) |
| **Reporting asynchrone** (lecture seule ou lecture-écriture) | reporting, fouille de données ; **ne peut pas être promu** membre failover | aucune (ne participe pas à la bascule) |

```text
         Site principal                                   Site de reprise
 +--------------------------------------+            +-------------------------+
 | primaire <-- synchrone --> secours   |  journaux  | membre DR asynchrone    |
 | (bascule automatique)                | ---------> | (promotion manuelle)    |
 +--------------------------------------+            +-------------------------+
```

Points d'attention :
- vérifier la **disponibilité du mirroring dans votre édition et votre licence** avant de dimensionner l'architecture ;
- un **arbitre** (*arbiter*, sans être un mécanisme de quorum) aide chaque membre failover à décider d'une bascule automatique quand il perd le contact avec l'autre ; il est relié aux deux membres par un **réseau distinct du réseau du miroir** (côté « externe » du réseau), pour qu'une défaillance du réseau utilisé par le miroir n'isole pas les membres de l'arbitre en plus de les isoler l'un de l'autre ; il doit être aussi séparé des deux membres que ceux-ci le sont entre eux : dans le même centre de données si les deux membres y sont (sur un rack et un réseau distincts), **dans un troisième emplacement** s'ils sont dans des centres de données différents. Ne pas l'héberger sur un membre DR asynchrone (une promotion le placerait sur un membre failover) ;
- le **miroir réplique aussi les erreurs** (suppression, corruption logique) : il ne remplace jamais la sauvegarde ;
- prévoir la **redirection des clients** après bascule ([§ 6](#6-rediriger-les-utilisateurs-et-les-applications)) ;
- utiliser **TLS** entre les membres du miroir.

### 4.5 Interopérabilité (productions)

Si vous exploitez des productions d'interopérabilité (HL7, FHIR, flux fichiers…), prévoir :
- la **cohérence des messages en file** après reprise : certains messages peuvent être rejoués ou perdus selon le RPO ;
- des **récepteurs idempotents** (un message reçu deux fois ne doit pas produire deux effets) ;
- la reconfiguration des **adaptateurs** qui dépendent d'une adresse (ports d'écoute, serveurs distants, listes d'autorisation) ;
- le **démarrage automatique** de la production sur le membre promu.

## 5. Choisir l'architecture

| N° | Architecture | RPO | RTO | Protège de | Niveau de sécurité |
|---|---|---|---|---|---|
| [1](#schema-1) | Sauvegarde quotidienne sur place | ≤ 24 h | heures | erreur logique (avec journaux) | ★☆☆☆☆ |
| [2](#schema-2) | + copie hors site | ≤ 24 h | heures | perte du site | ★★☆☆☆ |
| [3](#schema-3) | + journaux archivés hors site (à chaque fermeture de fichier) | de minutes à heures, selon la fréquence de fermeture des journaux | heures | perte du site, jusqu'au dernier journal archivé | ★★★☆☆ |
| [4](#schema-4) | Mirroring failover (HA) | ≈ 0 | secondes à minutes | panne de serveur | ★★★★★ |
| [5](#schema-5) | + DR asynchrone distant | secondes à minutes | minutes (promotion manuelle) | perte du site | ★★★★★ |

*Le niveau de sécurité est une échelle indicative de 1 à 5 étoiles : elle croît avec le nombre de scénarios du [§ 3](#3-scénarios-de-sinistre-et-réponses) couverts et
avec la faiblesse du RPO. Elle ne remplace pas votre propre analyse de risques.*

*Contrainte d'infrastructure du mirroring failover (architectures 4 et 5) : les deux membres failover doivent être reliés par un **réseau à haut débit et faible latence** (en pratique le même site ou des sites très proches). Le primaire attend l'acquittement du secours actif avant de considérer les données comme durables : une liaison lente ou instable pénalise directement les temps de réponse du primaire. La documentation ne fixe pas de limite stricte de latence mais recommande **moins de 3 ms** pour l'interopérabilité (la latence devient critique pour les validations de transaction synchrones et la synchronisation du journal). Seul le membre DR asynchrone se place sur un site distant, où la latence compte beaucoup moins ([Mirroring Architecture and Planning](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror_set), § « Network Latency Considerations »).*

**RPO = 0 : conditions et limites.** Seul un secours **synchrone** (membre failover) permet de ne perdre aucune donnée
validée, **tant que le secours est *actif*** (synchronisé) : si le secours n'acquitte pas dans le délai de qualité de service, le primaire révoque son statut actif et entre en « état de trouble » (pause de l'application) avant de reprendre ; le membre DR asynchrone, lui, peut avoir quelques enregistrements de journal de retard et perdre les dernières secondes en cas de perte brutale du site principal.
Le RPO de 0 ne couvre **pas** les erreurs logiques (suppression, corruption) : elles sont répliquées instantanément, d'où
la nécessité de sauvegardes et de journaux pour un retour à un instant précis ([§ 8.3](#83-corruption-logique-ou-erreur-humaine-retour-à-un-instant-donné)) et d'une procédure de réinjection
des données saisies entre cet instant et l'incident.

**Règle pratique** : combiner toujours (1) **mirroring** pour la disponibilité et la perte de site, (2) **sauvegardes
immuables hors site + journaux** pour les erreurs logiques et la cyberattaque.

### Schémas des architectures

Le numéro de chaque schéma correspond à la colonne « N° » du tableau ci-dessus (cliquable).

Légende : bleu = instance IRIS, orange = sauvegardes, vert = membre de reprise (DR), gris = arbitre ; trait plein = synchrone ou copie, trait pointillé = asynchrone ou en continu.

<a id="schema-1"></a>**1. Sauvegarde quotidienne sur place** : protège des erreurs logiques (avec les journaux), pas de la perte du site.

![Sauvegarde quotidienne sur place](docs/pra/01-sauvegarde-sur-place.svg)

<a id="schema-2"></a>**2. + copie hors site** : les sauvegardes survivent à la perte du site principal.

![Sauvegarde et copie hors site](docs/pra/02-copie-hors-site.svg)

<a id="schema-3"></a>**3. + journaux archivés hors site** : chaque journal est copié vers l'archive **une fois fermé** (taille maximale atteinte, sauvegarde, bascule manuelle ou planifiée) ; on peut rejouer les écritures jusqu'au dernier journal archivé. Le fichier de journal en cours n'est pas encore copié : plus on ferme les journaux souvent, plus le RPO est faible ([§ 4.1](#41-journalisation-journaling)).

![Sauvegardes et journaux copiés hors site](docs/pra/03-journaux-hors-site.svg)

<a id="schema-4"></a>**4. Mirroring failover (haute disponibilité)** : le secours reçoit chaque écriture par le **réseau du miroir** ; la bascule est automatique ; l'arbitre est relié aux deux membres par un **réseau distinct du réseau du miroir** : si le lien du miroir tombe, les membres gardent le contact avec l'arbitre, ce qui lui permet d'éclairer la décision de bascule.

![Mirroring failover](docs/pra/04-mirroring-failover.svg)

<a id="schema-5"></a>**5. + membre DR asynchrone distant** : copie asynchrone sur un autre site, promotion manuelle après un sinistre du site principal.

![Mirroring failover avec membre DR asynchrone](docs/pra/05-mirroring-dr-asynchrone.svg)

## 6. Rediriger les utilisateurs et les applications

Après une bascule, les clients doivent atteindre le nouveau primaire sans reconfiguration manuelle :

- **adresse virtuelle (VIP)** ou **équilibreur de charge** qui suit le primaire (sonde de santé) ;
- **DNS** à durée de vie courte, mis à jour par l'équipe ou automatiquement ;
- **passerelle web** configurée avec les membres du miroir ;
- **clients applicatifs** (JDBC, Python, passerelles) qui utilisent le nom ou l'adresse du miroir, pas celle d'un serveur ;
- **flux entrants** (partenaires, interfaces) : prévoir qui prévenir et quelles adresses changer.

## 7. Éléments à protéger (inventaire type)

| Élément | À sauvegarder / répliquer | Remarque |
|---|---|---|
| Bases de données | oui | sauvegarde cohérente (gel ou instantané) |
| Journaux | oui, **hors serveur** | condition d'un RPO faible |
| Configuration (`iris.cpf`, ressources, utilisateurs, applications web) | oui | exporter aussi la configuration de sécurité |
| Certificats, clés, secrets | oui, **séparément et chiffrés** | indispensables au redémarrage |
| Code applicatif | dépôt de sources + sauvegarde | reconstruction possible depuis les sources |
| Configuration de la passerelle web, du proxy, du DNS | oui | souvent oubliée |
| Documentation, procédures, coordonnées | oui, **accessibles hors du système sinistré** | un PRA stocké sur le serveur sinistré ne sert à rien |

## 8. Procédures (modèles de *runbooks*)

### 8.1 Panne d'un serveur avec mirroring failover
1. Constater la bascule automatique (alertes, journal des messages).
2. Vérifier que le nouveau primaire sert les applications et que les productions sont démarrées.
3. Diagnostiquer l'ancien primaire ; le rattacher au miroir comme secours une fois réparé.

### 8.2 Perte du site principal avec membre DR
1. **Décider** (autorité désignée) que le site principal ne reviendra pas dans le RTO.
2. Promouvoir le membre DR en primaire, en suivant la procédure documentée.
3. Rediriger les clients ([§ 6](#6-rediriger-les-utilisateurs-et-les-applications)).
4. Vérifier les applications, les files d'interopérabilité et la cohérence des données récentes.
5. Au retour du site principal, **le reconstruire comme nouveau membre** plutôt que le remettre en service tel quel (risque de divergence).

### 8.3 Corruption logique ou erreur humaine (retour à un instant donné)
1. **Arrêter les écritures** pour éviter d'aggraver la situation.
2. Identifier l'instant précis de l'incident.
3. Restaurer la dernière sauvegarde saine **sur un environnement distinct** si possible.
4. Rejouer les journaux **jusqu'à l'instant précédant l'incident**.
5. Valider les données, puis reprendre le service ou réinjecter les données corrigées.

### 8.4 Reconstruction complète sur un nouveau site
1. Préparer l'infrastructure (serveurs, stockage, réseau, licences).
2. Installer la **même version d'IRIS** (ou compatible) et restaurer configuration, secrets et certificats.
3. Restaurer bases et journaux, puis rejouer les journaux.
4. Démarrer l'instance, contrôler le journal des messages, démarrer les productions.
5. Rediriger les clients, communiquer la reprise.

### 8.5 Cyberattaque
1. **Isoler** les systèmes (réseau, comptes) avant toute restauration.
2. Préserver les preuves (copies, journaux) pour l'enquête.
3. Restaurer depuis une sauvegarde **antérieure à la compromission**, sur un environnement sain.
4. Renouveler secrets, certificats et mots de passe.
5. Ne pas rattacher au miroir un membre potentiellement compromis.

## 9. Tests et exercices

| Test | Fréquence suggérée | Critère de réussite |
|---|---|---|
| Vérification d'intégrité d'une sauvegarde | à chaque sauvegarde | archive lisible, taille cohérente |
| Restauration d'une sauvegarde sur un environnement de test | mensuelle | bases ouvertes, données lisibles, **contrôle d'intégrité (`^Integrity`) sans erreur** |
| Restauration + rejeu de journaux à un instant donné | trimestrielle | état conforme à l'instant visé |
| Bascule de failover | semestrielle | bascule sans intervention, RTO mesuré |
| Promotion du membre DR et redirection des clients | annuelle | service rétabli, **RTO réel** comparé à l'objectif |
| Exercice complet (sinistre simulé, équipes réelles) | annuelle | procédures suffisantes, écarts consignés |

Après chaque test : consigner **date, durée réelle (RPO / RTO constatés), écarts, actions correctives**, et mettre le PRA à jour.

## 10. Supervision et alertes

- **Retard de réplication** du mirroring (volume de journaux non appliqués) ;
- **état des membres** du miroir et de l'arbitre ;
- **espace disque** des bases et des journaux ;
- **âge de la dernière sauvegarde réussie** (alerte si dépassement de la fréquence prévue) ;
- **échecs de sauvegarde** ou de copie hors site ;
- **expiration** des certificats et des licences.

## 11. Gouvernance

| Rôle | Responsabilité |
|---|---|
| Responsable du PRA | tient le document à jour, organise les tests |
| Décideur de bascule | déclenche le PRA (évite l'attente et les décisions contradictoires) |
| Équipe technique | exécute les procédures |
| Responsable communication | informe utilisateurs, partenaires, direction |

Réviser le PRA **après chaque changement majeur** (version d'IRIS, architecture, périmètre) et au moins une fois par an.

## 12. Check-list de mise en œuvre

- [ ] RPO / RTO définis et validés par les métiers, par service
- [ ] Scénarios de sinistre analysés ([§ 3](#3-scénarios-de-sinistre-et-réponses))
- [ ] Journalisation active, **répertoires de journaux primaire et alternatif** sur des stockages distincts entre eux et des bases, journaux copiés hors serveur
- [ ] Sauvegarde automatique, vérifiée, avec copie **hors site** et générations multiples
- [ ] **Contrôle d'intégrité des bases (`^Integrity`)** planifié, alertes en place, rotation des sauvegardes qui ne purge pas les générations saines
- [ ] Sauvegarde **immuable ou déconnectée** pour le scénario cyberattaque
- [ ] Mirroring (failover et/ou DR) configuré si le RPO / RTO l'exige ; arbitre sur un site tiers ; TLS actif
- [ ] Redirection des clients testée (VIP, DNS, passerelle)
- [ ] Secrets, certificats et configuration sauvegardés séparément
- [ ] Procédures écrites, accessibles hors du système sinistré
- [ ] Supervision et alertes en place ([§ 10](#10-supervision-et-alertes))
- [ ] Tests planifiés et résultats consignés ([§ 9](#9-tests-et-exercices))
- [ ] Rôles et coordonnées d'urgence à jour

## 13. Documentation InterSystems IRIS for Health

**Haute disponibilité**
- [InterSystems High Availability Solutions](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=ADCHA)
- [Mirroring and High Availability](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=PAGE_high_availability)
- [Failover Strategies for High Availability](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_failover)

**Mirroring**
- [Mirroring Overview](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror)
- [Mirror Components](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror_set#GHA_mirror_set_components)
- [Disaster Recovery Procedures](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror_set_member_change#GHA_mirror_set_member_change_DR)
- [Redirecting Application Connections Following Failover or Disaster Recovery](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror_set#GHA_mirror_set_failprocess_app)
- [Mirroring in a Cloud Environment](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GHA_mirror_set#GHA_mirror_set_cloud)
- [About Mirroring and TLS](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=ROARS_tls_mirroring#ROARS_tls_mirroring_about)

**Sauvegarde, restauration, journalisation**
- [Backup and Restore](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_backup)
- [Journaling Overview](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal)
- [Journaling Best Practices](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal_config#GCDI_journal_config_bestpract) (répertoires primaire et alternatif)
- [Configuring Journal Settings](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal_config#GCDI_journal_config_settings)
- [Journal Archiving](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal#GCDI_archiving) et [Configuring Journal Archive Targets](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal_config#GCDI_journal_config_archive) (cibles AWS S3, Azure, rsync / robocopy)
- [Write Image Journaling](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_wij)
- [Protecting Database Integrity](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_journal#GCDI_journal_integrity)
- [Verifying Structural Integrity](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GCDI_integrity#GCDI_integrity_verify) (contrôle d'intégrité : Portail de gestion, `do ^Integrity`, tâche planifiée)
- [`%SYS.Task.IntegrityCheck`](https://docs.intersystems.com/irisforhealthlatest/csp/documatic/%25CSP.Documatic.cls?LIBRARY=%25SYS&PRIVATE=1&CLASSNAME=%25SYS.Task.IntegrityCheck) (tâche planifiée de contrôle d'intégrité)

**Cas particulier**
- [Disaster Recovery of Mirrored Sharded Clusters](https://docs.intersystems.com/irisforhealthlatest/csp/docbook/Doc.View.cls?KEY=GSCALE_sharding_reference#GSCALE_sharding_reference_backup_dr)

---

## Annexe — fiche de synthèse à compléter

| Rubrique | À renseigner |
|---|---|
| Services couverts | |
| RPO / RTO par service | |
| Architecture retenue (sauvegarde, journaux, mirroring, sites) | |
| Fréquence et lieu des sauvegardes (dont hors site et immuables) | |
| Durée de rétention | |
| Procédure de bascule (lien) et décideur | |
| Moyen de redirection des clients | |
| Contacts d'urgence (équipe, éditeur, hébergeur) | |
| Date du dernier test et RTO / RPO constatés | |
| Prochaine révision | |
