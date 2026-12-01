#!/bin/bash

# ==============================================================================
# SCRIPT DI POST-INSTALLAZIONE PER DEBIAN 13 (TRIXIE)
# Setup di utility, Python, Lua, LaTeX, SDL2/SDL3, Git, strumenti CLI
# e documentazione.
#
# Autore: Stefano Peris
# Github: https://github.com/RetroFloppy77
# email:  stefanoperis.github@gmail.com
#
# Modifiche rispetto all'originale:
#  - aggiunti nano, gparted, synaptic e la documentazione (-doc, man)
#  - aggiunti strumenti CLI di base, ricerca, sviluppo, diagnostica e sicurezza
#  - un pacchetto che fallisce NON interrompe piu' lo script: gli errori
#    vengono raccolti e mostrati in un riepilogo finale
#  - sudo -u sostituito da runuser (sudo viene installato dallo script)
# ==============================================================================

# Blocco di sicurezza: interrompe lo script in caso di errori imprevisti
set -e

export DEBIAN_FRONTEND=noninteractive

# Controllo privilegi di root
if [ "$EUID" -ne 0 ]; then
  echo "[-] Errore: Esegui questo script come root (su -c './lmpi-debian13.sh' oppure sudo ./lmpi-debian13.sh)"
  exit 1
fi

# Rilevamento automatico dell'utente reale (non root)
REAL_USER="${SUDO_USER:-$(logname 2>/dev/null || true)}"
if [ -z "$REAL_USER" ] || [ "$REAL_USER" = "root" ]; then
    REAL_USER=$(awk -F: '$3>=1000 && $3<65534 {print $1; exit}' /etc/passwd)
fi

if [ -z "$REAL_USER" ]; then
    echo "[-] Errore: impossibile determinare un utente non root."
    exit 1
fi

USER_HOME=$(getent passwd "$REAL_USER" | cut -d: -f6)

# Elenco delle installazioni fallite, mostrato nel riepilogo finale
FAILED=()

# Esegue un comando come utente reale, con la sua HOME
as_user() {
    runuser -u "$REAL_USER" -- env HOME="$USER_HOME" "$@"
}

# Installa uno o piu' pacchetti; in caso di errore lo registra e prosegue
apt_install() {
    if ! apt-get install -y "$@"; then
        echo "[!] Installazione fallita: $*"
        FAILED+=("$*")
    fi
}

# Installa i pacchetti indicati uno alla volta; se uno non esiste lo salta
install_optional() {
    for pkg in "$@"; do
        if apt-cache show "$pkg" >/dev/null 2>&1; then
            apt_install "$pkg"
        else
            echo "[!] Pacchetto non disponibile in questa release: $pkg (saltato)"
        fi
    done
}

# Installa il primo pacchetto disponibile tra le alternative indicate
install_first() {
    for pkg in "$@"; do
        if apt-cache show "$pkg" >/dev/null 2>&1; then
            echo "Installazione: $pkg..."
            apt_install "$pkg"
            return 0
        fi
    done
    echo "[!] Nessuna alternativa disponibile tra: $*"
    return 0
}

echo "=========================================================="
echo "Avvio post-installazione per l'utente: $REAL_USER"
echo "Aggiornamento dei repository del sistema..."
apt-get update && apt-get upgrade -y
echo "=========================================================="

# ------------------------------------------------------------------------------
# 1. BASE DI SISTEMA
# ------------------------------------------------------------------------------

echo "Installazione: Strumenti di base (sudo, curl, wget, rsync...)..."
# sudo: esecuzione di comandi come root (non presente di default su Debian).
# curl, wget: download da riga di comando.
# rsync: copia e sincronizzazione efficiente di file.
# bash-completion: autocompletamento avanzato in bash.
# ca-certificates: certificati radice per connessioni HTTPS.
apt_install sudo curl wget rsync bash-completion ca-certificates

# ------------------------------------------------------------------------------
# 2. UTILITY DI SISTEMA, MANUTENZIONE E ARCHIVI
# ------------------------------------------------------------------------------

echo "Installazione: GParted..."
# gparted: Editor grafico di partizioni per dischi, SSD e chiavette USB.
apt_install gparted

echo "Installazione: Synaptic..."
# synaptic: Il gestore pacchetti grafico avanzato di Debian.
apt_install synaptic

echo "Installazione: htop e btop..."
# htop / btop: Monitor di sistema interattivi per il terminale.
apt_install htop btop

echo "Installazione: Utility per archivi e compressione..."
# 7zip: su Debian 13 p7zip-full e' solo un pacchetto transitorio che installa
# 7zip, quindi si installa direttamente 7zip (comando 7z).
# unrar e' nel repository non-free: se non abilitato si ripiega su
# unrar-free (main).
apt_install 7zip zip unzip
install_first unrar unrar-free

# ------------------------------------------------------------------------------
# 3. EDITOR DI TESTO
# ------------------------------------------------------------------------------

echo "Installazione: nano..."
# nano: Editor da terminale semplice e immediato.
apt_install nano

echo "Installazione: Neovim..."
# neovim: Editor da terminale moderno basato su Lua.
apt_install neovim

# ------------------------------------------------------------------------------
# 4. RICERCA, NAVIGAZIONE E TERMINALE
# ------------------------------------------------------------------------------

echo "Installazione: Strumenti di ricerca e navigazione..."
# ripgrep (rg): ricerca veloce nel contenuto dei file.
# fd-find (fdfind): alternativa moderna a find.
# fzf: ricerca fuzzy interattiva (file, cronologia, ecc.).
# tree: mostra la struttura delle directory ad albero.
# ncdu: analisi interattiva dell'uso del disco.
# bat (batcat): cat con evidenziazione della sintassi.
# eza: alternativa moderna a ls.
apt_install ripgrep fd-find fzf tree ncdu
install_optional bat eza

echo "Installazione: Strumenti per il terminale..."
# tmux: multiplexer di terminale (sessioni persistenti, pannelli).
# jq: elaborazione e formattazione di JSON da riga di comando.
# mc: file manager testuale a due pannelli.
# fastfetch: informazioni di sistema (successore di neofetch).
apt_install tmux jq mc
install_optional fastfetch

# Su Debian bat e fd-find installano i binari come "batcat" e "fdfind":
# si creano i collegamenti "bat" e "fd" nella ~/.local/bin dell'utente.
echo "Creazione collegamenti bat e fd per l'utente $REAL_USER..."
as_user mkdir -p "$USER_HOME/.local/bin"
if [ -x /usr/bin/batcat ]; then
    as_user ln -sf /usr/bin/batcat "$USER_HOME/.local/bin/bat"
fi
if [ -x /usr/bin/fdfind ]; then
    as_user ln -sf /usr/bin/fdfind "$USER_HOME/.local/bin/fd"
fi

# ------------------------------------------------------------------------------
# 5. AMBIENTE LATEX COMPLETO (TEX LIVE) E DOCUMENTI
# ------------------------------------------------------------------------------

echo "Installazione: TeX Live Full (LaTeX, documentazione inclusa)..."
# texlive-full: La distribuzione LaTeX completa, con tutti i pacchetti di
# documentazione (richiede diversi GB).
apt_install texlive-full

echo "Installazione: pandoc, ImageMagick e yt-dlp..."
# pandoc: conversione tra formati di documento (Markdown, LaTeX, PDF, DOCX...).
# imagemagick: conversione e modifica di immagini da riga di comando.
# yt-dlp: download di video e audio da molti siti.
apt_install pandoc imagemagick
install_optional yt-dlp

# ------------------------------------------------------------------------------
# 6. CONTROLLO VERSIONE (GIT)
# ------------------------------------------------------------------------------

echo "Installazione: Git e utility per il terminale..."
# git e tig: Controllo versione e interfaccia TUI per navigare tra i commit.
# git-lfs: gestione di file di grandi dimensioni in Git.
apt_install git tig git-lfs

# ------------------------------------------------------------------------------
# 7. SVILUPPO (C/C++, SDL2, SDL3, PYTHON, LUA)
# ------------------------------------------------------------------------------

echo "Installazione: Strumenti di compilazione di sistema (build-essential)..."
# build-essential: Compilatori base (gcc, g++, make).
apt_install build-essential

echo "Installazione: Strumenti di build e debug (cmake, gdb, valgrind, clang)..."
# cmake, ninja-build, pkg-config: sistemi di build e ricerca delle librerie.
# gdb: debugger | valgrind: analisi di memoria e leak.
# clang: compilatore alternativo | clangd: language server per C/C++.
apt_install cmake ninja-build pkg-config gdb valgrind clang
install_optional clangd

echo "Installazione: Qualita' del codice (shellcheck, luajit)..."
# shellcheck: analisi statica degli script bash.
# luajit: interprete Lua con compilatore JIT.
apt_install shellcheck
install_optional luajit

echo "Installazione: Librerie di sviluppo SDL2 (SDL2, image, mixer, ttf, gfx, net)..."
# libsdl2-dev e associate: Kit di sviluppo per videogiochi e applicazioni
# multimediali ad alte prestazioni in C/C++.
apt_install libsdl2-dev libsdl2-image-dev libsdl2-mixer-dev libsdl2-ttf-dev libsdl2-gfx-dev libsdl2-net-dev

echo "Installazione: Librerie di sviluppo SDL3..."
# libsdl3-dev, image e ttf sono in Debian 13; mixer e net potrebbero mancare:
# i pacchetti non presenti vengono saltati con un avviso.
install_optional libsdl3-dev libsdl3-image-dev libsdl3-ttf-dev libsdl3-mixer-dev libsdl3-net-dev

echo "Installazione: Pacchetti di sistema essenziali per Python 3..."
# python3-pip, venv, full, dev per la gestione completa di Python.
apt_install python3-pip python3-venv python3-full python3-dev

echo "Installazione: pipx..."
# pipx: Installazione ed esecuzione di app Python in ambienti isolati.
apt_install pipx

# Esegue ensurepath come utente reale (non root)
echo "Configurazione di pipx per l'utente $REAL_USER..."
if ! as_user pipx ensurepath; then
    echo "[!] pipx ensurepath non riuscito: eseguilo a mano come utente $REAL_USER."
    FAILED+=("pipx ensurepath")
fi

echo "Installazione: Lua 5.4 e Luarocks..."
# lua5.4 e luarocks: Linguaggio di scripting e gestore di pacchetti Lua.
# liblua5.4-dev: header per compilare moduli e integrare Lua in C.
apt_install lua5.4 liblua5.4-dev luarocks

# ------------------------------------------------------------------------------
# 8. DIAGNOSTICA E RETE
# ------------------------------------------------------------------------------

echo "Installazione: Strumenti di diagnostica e rete..."
# lsof: elenco dei file aperti dai processi.
# strace: traccia delle chiamate di sistema di un programma.
# bind9-dnsutils (dnsutils): dig e nslookup per interrogare i DNS.
# net-tools: ifconfig, netstat e altri strumenti di rete classici.
# lm-sensors: lettura di temperature e ventole.
# smartmontools: controllo dello stato di salute dei dischi (S.M.A.R.T.).
# openssh-client: client SSH.
apt_install lsof strace net-tools lm-sensors smartmontools openssh-client
install_first bind9-dnsutils dnsutils

# ------------------------------------------------------------------------------
# 9. SICUREZZA
# ------------------------------------------------------------------------------

echo "Installazione: Sicurezza (ufw, unattended-upgrades)..."
# ufw: firewall semplice. Viene solo installato, NON attivato: per attivarlo
# (dopo aver consentito SSH se serve) usa "sudo ufw enable".
# unattended-upgrades: installa automaticamente gli aggiornamenti di sicurezza.
apt_install ufw unattended-upgrades

# ------------------------------------------------------------------------------
# 10. DOCUMENTAZIONE (MAN PAGE E PACCHETTI -DOC)
# ------------------------------------------------------------------------------

echo "Installazione: Man page e strumenti di consultazione..."
# man-db, manpages, manpages-dev: pagine di manuale di sistema e delle API C.
# manpages-posix(-dev): manuale POSIX (nel repository non-free, saltato se assente).
apt_install man-db manpages manpages-dev info
install_optional manpages-posix manpages-posix-dev

echo "Installazione: Documentazione degli strumenti di sviluppo..."
# I pacchetti -doc disponibili vengono installati, gli altri saltati.
# git-doc: guida Git | python3-doc: documentazione Python | lua5.4-doc: manuale Lua
# libsdl2-doc, libsdl3-doc, libsdl3-image-doc, libsdl3-ttf-doc: riferimento API SDL
# gcc-doc, make-doc, glibc-doc, libstdc++-14-doc: toolchain C/C++ e libreria C
install_optional git-doc python3-doc lua5.4-doc \
                 libsdl2-doc libsdl3-doc libsdl3-image-doc libsdl3-ttf-doc \
                 gcc-doc make-doc glibc-doc libstdc++-14-doc

# ------------------------------------------------------------------------------
# PULIZIA FINALE E CONFIGURAZIONE FACOLTATIVA DI GIT
# ------------------------------------------------------------------------------

echo "Esecuzione pulizia finale del sistema..."
apt-get autoremove -y && apt-get clean

echo "=========================================================="
echo "CONFIGURAZIONE OPZIONALE DI GIT"
echo "=========================================================="
# Se non c'e' un terminale interattivo (es. stdin chiuso) si salta la domanda.
scelta="n"
read -r -p "Vuoi configurare adesso il tuo Nome e la tua Email globali per Git? (s/n): " scelta || scelta="n"

if [[ "$scelta" =~ ^[Ss]$ ]]; then
    git_name=""
    git_email=""
    read -r -p "Inserisci il tuo Nome e Cognome (es. Mario Rossi): " git_name || true
    read -r -p "Inserisci la tua Email di Git (es. mario.rossi@email.com): " git_email || true

    if [ -n "$git_name" ] && [ -n "$git_email" ]; then
        # Configura Git per l'utente reale (salvando in ~/.gitconfig dell'utente)
        as_user git config --global user.name "$git_name"
        as_user git config --global user.email "$git_email"

        echo "Git configurato con successo per $REAL_USER!"
        echo "Nome: $(as_user git config --global user.name)"
        echo "Email: $(as_user git config --global user.email)"
    else
        echo "Nome o email vuoti: configurazione di Git saltata."
    fi
else
    echo "Configurazione di Git saltata. Potrai farla manualmente in seguito."
fi

# ------------------------------------------------------------------------------
# RIEPILOGO FINALE
# ------------------------------------------------------------------------------

echo "=========================================================="
if [ "${#FAILED[@]}" -gt 0 ]; then
    echo "Installazione terminata, ma queste operazioni sono fallite:"
    for item in "${FAILED[@]}"; do
        echo "  - $item"
    done
    echo "Puoi rilanciare lo script: i pacchetti gia' installati vengono ignorati."
else
    echo "Installazione completata con successo! Il tuo ambiente è pronto."
fi
echo "Per usare sudo, aggiungi il tuo utente al gruppo: usermod -aG sudo $REAL_USER"
echo "(poi riavvia la sessione). Per i sensori esegui 'sudo sensors-detect'."
echo "=========================================================="
