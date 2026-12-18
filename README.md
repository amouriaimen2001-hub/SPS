# SPS : variants pathogènes de MYH7 et MYBPC3 dans les cardiomyopathies

Question : la proportion de variants pathogènes dans ClinVar diffère-t-elle entre MYH7 et MYBPC3 ?

## Prérequis
Linux avec `bash`, `curl`, `gzip`, `tar`, `awk`, `coreutils` (`sha256sum`, `md5sum`, `sort`, `uniq`, `cut`), Python 3.10 ou plus avec le module `venv`
(Ubuntu/Debian : `sudo apt install curl python3 python3-venv`).
Accès internet (NCBI ClinVar FTP et PyPI).

## Installation et lancement
    git clone <ADRESSE_DU_DEPOT> sps
    cd sps
    ./run.sh

Aucune autre étape : le script crée `.venv` et installe les dépendances.

## Options
| Option | Rôle |
|---|---|
| `-h` | aide |
| `-d DOSSIER` | dossier des données (défaut : `data/`) |
| `-o DOSSIER` | dossier des résultats (défaut : `results/`) |
| `-f` | force un nouveau téléchargement |

Utilitaire optionnel de nettoyage : `./reset.sh` (`-k` pour conserver `data/raw/`).

## Arborescence
    run.sh             point d'entrée unique
    reset.sh           utilitaire optionnel de remise à zéro
    scripts/           analyze.py (statistiques, figure) et test_analyze.py
    cron/sps.cron      tâche planifiée mensuelle
    data/raw/          fichier ClinVar téléchargé, en lecture seule (chmod 444)
    data/clean/        variants retenus (variants_cardio.tsv)
    results/           résultats (counts.tsv, stats.json, figure_01.png) et archive/
    logs/              un journal horodaté par exécution

## Fichiers produits
- `data/checksums.sha256`, `data/download_date.txt`
- `data/clean/variants_cardio.tsv`
- `results/counts.tsv`, `results/stats.json`, `results/figure_01.png`
- `results/archive/results_AAAA-MM-JJ_HH-MM-SS.tar.gz`
- `logs/run_AAAA-MM-JJ_HH-MM-SS.log`

## Règles de filtrage
1. Gène exactement `MYH7` ou `MYBPC3` (`GeneSymbol`).
2. Assemblage `GRCh38` (`Assembly`, évite le double comptage GRCh37/GRCh38).
3. Phénotype contenant « cardiomyopathy » (`PhenotypeList`, casse ignorée).
4. Classe `pathogenic` si `ClinicalSignificance` vaut exactement `Pathogenic`, `Likely pathogenic` ou `Pathogenic/Likely pathogenic` ; sinon `other`. Déduplication par `AlleleID`.

## Cron
`cron/sps.cron` contient la ligne `0 3 1 * *`. Les cinq champs sont : minute (`0`), heure (`3`), jour du mois (`1`), mois (`*`, tous), jour de la semaine (`*`, tous).
Installation facultative : `crontab -e`, puis copier la ligne en adaptant `/chemin/sps`.

## Codes de sortie
0 succès, 1 usage ou outil manquant, 2 fichier manquant/illisible/vide, 3 téléchargement,
4 intégrité (gzip/MD5/SHA-256), 5 filtre vide, 6 tests, venv ou analyse, 130/143 interruption.

## Répartition du travail
- Moussa : partie shell (`run.sh`, `reset.sh`, téléchargement, vérification d'intégrité, filtrage par pipes, archivage, journaux, gestion d'erreurs et `trap`).
- Amine : partie Python, packaging et documentation (`scripts/analyze.py`, `scripts/test_analyze.py`, `requirements.txt`, `cron/sps.cron`, `README.md`, `SOURCES.md`).
