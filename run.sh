#!/usr/bin/env bash
# Pipeline SPS : ClinVar, variants pathogènes MYH7 vs MYBPC3 (cardiomyopathies)
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
URL="${CLINVAR_URL:-https://ftp.ncbi.nlm.nih.gov/pub/clinvar/tab_delimited/variant_summary.txt.gz}"
NAME="variant_summary.txt.gz"
DATA_DIR="$SCRIPT_DIR/data"
OUT_DIR="$SCRIPT_DIR/results"
FORCE=0
TMP_DIR=""
LOG_FILE=""

usage() {
    cat <<USAGE
Usage : ./run.sh [-h] [-d DOSSIER] [-o DOSSIER] [-f]
  -h          affiche cette aide
  -d DOSSIER  dossier des données (défaut : data/)
  -o DOSSIER  dossier des résultats (défaut : results/)
  -f          force un nouveau téléchargement
USAGE
}

log() {
    local line
    line="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    if [[ -n "$LOG_FILE" ]]; then
        echo "$line" | tee -a "$LOG_FILE" >&2
    else
        echo "$line" >&2
    fi
}

# die CODE MESSAGE
die() {
    local code=$1
    shift
    log "ERREUR : $*"
    exit "$code"
}

check_file() {
    [[ -f "$1" ]] || die 2 "fichier introuvable : $1"
    [[ -r "$1" ]] || die 2 "fichier illisible : $1"
    [[ -s "$1" ]] || die 2 "fichier vide : $1"
}

cleanup() {
    if [[ -n "$TMP_DIR" && -d "$TMP_DIR" ]]; then
        rm -rf "$TMP_DIR"
    fi
}

download_data() {
    local raw="$DATA_DIR/raw/$NAME"
    if [[ -s "$raw" && $FORCE -eq 0 ]]; then
        log "Fichier déjà présent, pas de téléchargement"
        return
    fi
    log "Téléchargement de $URL"
    curl -fL --connect-timeout 20 --retry 3 -o "$TMP_DIR/$NAME" "$URL" \
        || die 3 "téléchargement impossible : $URL"
    gzip -t "$TMP_DIR/$NAME" || die 4 "archive gzip corrompue"

    # Somme MD5 publiée à côté du fichier, si elle existe
    if curl -fsL --connect-timeout 20 -o "$TMP_DIR/$NAME.md5" "$URL.md5"; then
        local expected actual
        expected=$(awk 'NR==1 {gsub(/\r/, ""); print tolower($1)}' "$TMP_DIR/$NAME.md5")
        if [[ "$expected" =~ ^[0-9a-f]{32}$ ]]; then
            actual=$(md5sum "$TMP_DIR/$NAME" | awk '{print tolower($1)}')
            [[ "$expected" == "$actual" ]] \
                || die 4 "somme MD5 différente de celle publiée (attendu=$expected, obtenu=$actual)"
            log "Somme MD5 publiée : OK"
        else
            log "Format MD5 inattendu, vérification MD5 ignorée"
        fi
    else
        log "Pas de somme MD5 publiée, vérification ignorée"
    fi

    if [[ -f "$raw" ]]; then
        chmod u+w "$raw"
    fi
    mv -f "$TMP_DIR/$NAME" "$raw"
    chmod 444 "$raw"
    (cd "$DATA_DIR" && sha256sum "raw/$NAME" > checksums.sha256)
    date '+%Y-%m-%d' > "$DATA_DIR/download_date.txt"
}

verify_checksum() {
    check_file "$DATA_DIR/raw/$NAME"
    check_file "$DATA_DIR/checksums.sha256"
    (cd "$DATA_DIR" && sha256sum -c --quiet checksums.sha256) \
        || die 4 "somme de contrôle SHA-256 incorrecte (relancer avec -f)"
    log "Somme SHA-256 : OK"
}

filter_variants() {
    local raw="$DATA_DIR/raw/$NAME"
    local out="$TMP_DIR/variants_cardio.tsv"
    printf 'gene\tclass\n' > "$out"

    # Les colonnes sont repérées par leur nom dans l'en-tête
    gzip -cd "$raw" \
        | awk -F '\t' '
            NR == 1 {
                sub(/^#/, "", $1)
                for (i = 1; i <= NF; i++) col[$i] = i
                n = split("AlleleID GeneSymbol ClinicalSignificance Assembly PhenotypeList", need, " ")
                for (i = 1; i <= n; i++)
                    if (!(need[i] in col)) {
                        print "colonne absente : " need[i] > "/dev/stderr"
                        exit 1
                    }
                next
            }
            {
                gene = $(col["GeneSymbol"])
                if (gene != "MYH7" && gene != "MYBPC3") next
                if ($(col["Assembly"]) != "GRCh38") next
                if (tolower($(col["PhenotypeList"])) !~ /cardiomyopathy/) next
                sig = $(col["ClinicalSignificance"])
                class = "other"
                if (sig == "Pathogenic" || sig == "Likely pathogenic" || sig == "Pathogenic/Likely pathogenic")
                    class = "pathogenic"
                print $(col["AlleleID"]) "\t" gene "\t" class
            }' \
        | LC_ALL=C sort -u \
        | cut -f 2,3 >> "$out"

    [[ $(wc -l < "$out") -gt 1 ]] || die 5 "aucun variant retenu par le filtre"
    mv -f "$out" "$DATA_DIR/clean/variants_cardio.tsv"

    # Comptage par gène et par classe avec des pipes
    tail -n +2 "$DATA_DIR/clean/variants_cardio.tsv" \
        | LC_ALL=C sort \
        | uniq -c \
        | awk 'BEGIN { print "gene\tclass\tcount" } { print $2 "\t" $3 "\t" $1 }' \
        > "$OUT_DIR/counts.tsv"
}

setup_env() {
    local venv="$SCRIPT_DIR/.venv"
    if [[ ! -f "$venv/.ready" ]]; then
        python3 -m venv --help > /dev/null 2>&1 \
            || die 1 "module python3-venv manquant (installer python3-venv)"
        log "Création de l'environnement Python"
        if ! python3 -m venv "$venv"; then
            rm -rf "$venv"
            die 6 "échec de création de l'environnement virtuel .venv"
        fi
        if ! "$venv/bin/pip" install --quiet -r "$SCRIPT_DIR/requirements.txt"; then
            rm -rf "$venv"
            die 6 "échec d'installation des dépendances Python"
        fi
        touch "$venv/.ready"
    fi
    PYTHON="$venv/bin/python"
}

run_analysis() {
    check_file "$DATA_DIR/clean/variants_cardio.tsv"
    log "Tests automatiques"
    PYTHONPATH="$SCRIPT_DIR/scripts${PYTHONPATH:+:$PYTHONPATH}" \
        "$PYTHON" -m pytest -q -p no:cacheprovider "$SCRIPT_DIR/scripts" \
        || die 6 "les tests ont échoué"
    log "Analyse statistique"
    "$PYTHON" "$SCRIPT_DIR/scripts/analyze.py" \
        --input "$DATA_DIR/clean/variants_cardio.tsv" --outdir "$OUT_DIR" \
        || die 6 "l'analyse Python a échoué"
}

archive_results() {
    local archive
    archive="$OUT_DIR/archive/results_$(date '+%Y-%m-%d_%H-%M-%S').tar.gz"
    tar czf "$archive" -C "$OUT_DIR" counts.tsv stats.json figure_01.png
    log "Archive : $archive"
}

main() {
    local opt
    while getopts ":hd:o:f" opt; do
        case "$opt" in
            h) usage; exit 0 ;;
            d) DATA_DIR="$OPTARG" ;;
            o) OUT_DIR="$OPTARG" ;;
            f) FORCE=1 ;;
            :) usage >&2; die 1 "l'option -$OPTARG attend un argument" ;;
            *) usage >&2; die 1 "option inconnue : -$OPTARG" ;;
        esac
    done
    shift $((OPTIND - 1))
    [[ $# -eq 0 ]] || { usage >&2; die 1 "arguments inattendus : $*"; }

    mkdir -p "$DATA_DIR/raw" "$DATA_DIR/clean" "$OUT_DIR/archive" "$SCRIPT_DIR/logs"
    LOG_FILE="$SCRIPT_DIR/logs/run_$(date '+%Y-%m-%d_%H-%M-%S').log"

    local tool
    for tool in curl gzip tar awk sha256sum md5sum python3; do
        command -v "$tool" > /dev/null || die 1 "outil manquant : $tool"
    done

    TMP_DIR=$(mktemp -d "$DATA_DIR/tmp.XXXXXX")

    download_data
    verify_checksum
    filter_variants
    setup_env
    run_analysis
    archive_results
    log "Terminé"
}

trap cleanup EXIT
trap 'die 130 "interrompu (INT)"' INT
trap 'die 143 "interrompu (TERM)"' TERM
trap 'log "ERREUR : échec à la ligne $LINENO : $BASH_COMMAND"' ERR

main "$@"
