# SPS : variants pathogènes de MYH7 et MYBPC3 dans les cardiomyopathies

Question : la proportion de variants pathogènes dans ClinVar diffère-t-elle entre MYH7 et MYBPC3 ?

## Prérequis
Linux avec bash, curl, gzip, tar, awk, coreutils, Python 3.11 ou plus avec le module venv
(Ubuntu/Debian : `sudo apt install curl python3 python3-venv`).
Accès internet (ClinVar et PyPI).

## Installation et lancement
    git clone <ADRESSE_DU_DEPOT> sps
    cd sps
    ./run.sh

Aucune autre étape : le script crée `.venv` et installe les dépendances.

## Options
| Option | Rôle |
|---|---|
| `-h` | aide |
| `-d DOSSIER` | dossier des données (défaut `data/`) |
| `-o DOSSIER` | dossier des résultats (défaut `results/`) |
| `-f` | force un nouveau téléchargement |

## Arborescence
    run.sh             point d'entrée unique
    scripts/           analyze.py (statistiques, figure) et ses tests
    cron/sps.cron      tâche planifiée
    data/raw/          fichier ClinVar téléchargé, en lecture seule
    data/clean/        variants retenus (gene, class)
    results/           résultats et archive/
    logs/              un journal horodaté par exécution

## Fichiers produits
- `data/checksums.sha256`, `data/download_date.txt`
- `data/clean/variants_cardio.tsv`
- `results/counts.tsv`, `results/stats.json`, `results/figure_01.png`
- `results/archive/results_AAAA-MM-JJ_HH-MM-SS.tar.gz`

## Règles de filtrage
1. Gène exactement `MYH7` ou `MYBPC3`.
2. Assemblage `GRCh38`.
3. Phénotype contenant « cardiomyopathy » (casse ignorée).
4. `pathogenic` si la signification vaut exactement `Pathogenic`, `Likely pathogenic`
   ou `Pathogenic/Likely pathogenic` ; sinon `other`.

## Cron
`cron/sps.cron` contient la ligne `0 3 1 * *`. Les cinq champs sont : minute (0), heure (3),
jour du mois (1), mois (tous), jour de la semaine (tous).
Installation facultative : `crontab -e`, puis copier la ligne.

## Codes de sortie
0 succès, 1 usage ou outil manquant, 2 fichier manquant ou vide, 3 téléchargement,
4 intégrité, 5 filtre vide, 6 tests ou analyse, 130/143 interruption.

## Répartition du travail
- Moussa : à compléter
- Amine : à compléter
