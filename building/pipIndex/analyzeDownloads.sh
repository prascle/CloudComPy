#!/bin/sh
# =====================================================================
# CloudComPy - analyse des telechargements dans les logs d'acces OVH
#
# Extrait les requetes GET reussies (statut 2xx) sur les fichiers servis
# sous /phocadownload/ (wheels, archives legacy), avec pour chacune :
#   - la date et l'heure
#   - l'adresse IP du client
#   - le nom du fichier
#   - le type de client : "pip" (install par l index pip ou PyPI-like)
#     ou "autre" (navigateur, telechargement manuel)
#   - pour pip : la version de Python et la plateforme du client,
#     extraites du User-Agent JSON envoye par pip
#
# Les logs bruts sont disponibles dans la console OVHcloud :
#   Web Cloud > Hebergements web > onglet "Logs" > "Voir les logs".
#
# Usage :
#   sh analyzeDownloads.sh <log> [<log> ...] > telechargements.csv
#
# Les arguments sont des fichiers de log (fichiers .gz acceptes).
# Le CSV va sur stdout, le comptage par fichier sur stderr :
#   sh analyzeDownloads.sh *.log > telechargements.csv 2>comptage.txt
# =====================================================================

if [ $# -eq 0 ]; then
    echo "Usage: sh $0 <log OVH>... (fichiers bruts ou .gz)" >&2
    echo "  CSV sur stdout, comptage par fichier sur stderr" >&2
    exit 1
fi

for f in "$@"; do
    case "$f" in
        *.gz) zcat "$f" ;;
        *)    cat "$f" ;;
    esac
done | awk '
BEGIN {
    print "date;heure;ip;fichier;type;python;plateforme;statut"
}
{
    line = $0
    ip = $1
    date = ""
    heure = ""
    if (match(line, /\[[0-9][0-9]\/[A-Za-z][a-z][a-z]\/[0-9][0-9][0-9][0-9]:[0-9][0-9]:[0-9][0-9]/)) {
        brut = substr(line, RSTART + 1, RLENGTH - 1)
        split(brut, champs, ":")
        date = champs[1]
        heure = champs[2] ":" champs[3]
    }
    if (match(line, /"GET \/phocadownload\/[^"]*"/)) {
        chemin = substr(line, RSTART + 5, RLENGTH - 6)
        sub(/ HTTP.*$/, "", chemin)
        apres = substr(line, RSTART + RLENGTH)
        statut = substr(apres, 2, 3)
        if (statut >= 200 && statut < 300) {
            fichier = chemin
            if (match(fichier, /\/[^\/]*$/)) {
                fichier = substr(fichier, RSTART + 1, RLENGTH - 1)
            }
            type = "autre"
            python = ""
            plateforme = ""
            if (match(line, /"pip\/[0-9][^"]*"/)) {
                type = "pip"
                if (match(line, /"python_version":"[^"]*"/)) {
                    python = substr(line, RSTART + 18, RLENGTH - 19)
                }
                if (match(line, /"sys_platform":"[^"]*"/)) {
                    plateforme = substr(line, RSTART + 16, RLENGTH - 17)
                }
                if (plateforme == "" && match(line, /"os":"[^"]*"/)) {
                    plateforme = substr(line, RSTART + 6, RLENGTH - 7)
                }
            }
            print date ";" heure ";" ip ";" fichier ";" type ";" python ";" plateforme ";" statut
            compteur[fichier] = compteur[fichier] + 1
        }
    }
}
END {
    print "" > "/dev/stderr"
    print "Comptage par fichier (telechargements reussis) :" > "/dev/stderr"
    for (f in compteur) {
        print compteur[f] " " f > "/dev/stderr"
    }
}
'
