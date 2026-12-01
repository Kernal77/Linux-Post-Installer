#!/bin/bash

# ==============================================================================
# SCRIPT DI POST-INSTALLAZIONE PER DEBIAN 13 (TRIXIE) - SOLO CLI
# Setup di utility da terminale, Python, Lua, LaTeX, librerie SDL e Git.
#
# Autore: Stefano Peris
# Github: https://github.com/RetroFloppy77
# email:  stefanoperis.github@gmail.com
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

# Esegue un comando come utente reale, con la sua HOME
as_user() {
    runuser -u "$REAL_USER" -- env HOME="$USER_HOME" "$@"
}

# Installa i pacchetti indicati uno alla volta; se uno non esiste lo salta
install_optional() {
    for pkg in "$@"; do
        if apt-cache show "$pkg" >/dev/null 2>&1; then
            apt-get install -y "$pkg"
        else
            echo "[!] Pacchetto non disponibile in questa release: $pkg (saltato)"
        fi
    done
}

echo "=========================================================="
echo "Avvio post-installazione per l'utente: $REAL_USER"
echo "Aggiornamento dei repository del sistema..."
apt-get update && apt-get upgrade -y
echo "=========================================================="

# ------------------------------------------------------------------------------
# 1. MULTIMEDIA (CLI)
# ------------------------------------------------------------------------------

echo "Installazione: ffmpeg..."
# ffmpeg: Conversione e riproduzione da riga di comando di (quasi) ogni formato
# audio/video. Su Debian i codec sono gia' inclusi, non serve un meta-pacchetto.
apt-get install -y ffmpeg

# ------------------------------------------------------------------------------
# 2. UTILITY DI SISTEMA, MANUTENZIONE E ARCHIVI
# ------------------------------------------------------------------------------

echo "Installazione: htop e btop..."
# htop / btop: Monitor di sistema interattivi per il terminale.
apt-get install -y htop btop

echo "Installazione: Utility per archivi e compressione (7zip, unrar-free, zip, unzip)..."
# 7zip, unrar-free, zip, unzip: Strumenti per la gestione di file compressi
# (.zip, .rar, .7z) da riga di comando.
apt-get install -y 7zip unrar-free zip unzip

# ------------------------------------------------------------------------------
# 3. AMBIENTE LATEX COMPLETO (TEX LIVE)
# ------------------------------------------------------------------------------

echo "Installazione: TeX Live Full (LaTeX)..."
# texlive-full: La distribuzione LaTeX completa (richiede diversi GB).
apt-get install -y texlive-full

# ------------------------------------------------------------------------------
# 4. CONTROLLO VERSIONE (GIT)
# ------------------------------------------------------------------------------

echo "Installazione: Git e utility per il terminale..."
# git e tig: Controllo versione e interfaccia TUI per navigare tra i commit.
apt-get install -y git tig

# ------------------------------------------------------------------------------
# 5. SVILUPPO (PYTHON, LUA, SDL, EDITOR)
# ------------------------------------------------------------------------------

echo "Installazione: Strumenti di compilazione di sistema (build-essential)..."
# build-essential: Compilatori base (gcc, g++, make).
apt-get install -y build-essential

echo "Installazione: Librerie di sviluppo SDL2 (SDL2, image, mixer, ttf, gfx, net)..."
# libsdl2-dev e associate: Kit di sviluppo per videogiochi e applicazioni
# multimediali in C/C++ (solo librerie e header, nessuna GUI).
apt-get install -y libsdl2-dev libsdl2-image-dev libsdl2-mixer-dev libsdl2-ttf-dev libsdl2-gfx-dev libsdl2-net-dev

echo "Installazione: Librerie di sviluppo SDL3..."
# libsdl3-dev e associate: SDL3 e' disponibile in Debian 13. I pacchetti
# mancanti vengono saltati con un avviso invece di bloccare lo script.
install_optional libsdl3-dev libsdl3-image-dev libsdl3-ttf-dev

echo "Installazione: Pacchetti di sistema essenziali per Python 3..."
# python3-pip, venv, full, dev per la gestione completa di Python.
apt-get install -y python3-pip python3-venv python3-full python3-dev

echo "Installazione: Lua 5.4 e Luarocks..."
# lua5.4 e luarocks: Linguaggio di scripting e gestore di pacchetti Lua.
apt-get install -y lua5.4 luarocks

echo "Installazione: pipx..."
# pipx: Installazione ed esecuzione di app Python in ambienti isolati.
apt-get install -y pipx

# Esegue ensurepath come utente reale (non root)
echo "Configurazione di pipx per l'utente $REAL_USER..."
as_user pipx ensurepath

echo "Installazione: Neovim..."
# neovim: Editor da terminale moderno basato su Lua.
apt-get install -y neovim

# ------------------------------------------------------------------------------
# PULIZIA FINALE E CONFIGURAZIONE FACOLTATIVA DI GIT
# ------------------------------------------------------------------------------

echo "Esecuzione pulizia finale del sistema..."
apt-get autoremove -y && apt-get clean

echo "=========================================================="
echo "CONFIGURAZIONE OPZIONALE DI GIT"
echo "=========================================================="
read -p "Vuoi configurare adesso il tuo Nome e la tua Email globali per Git? (s/n): " scelta

if [[ "$scelta" =~ ^[Ss]$ ]]; then
    read -p "Inserisci il tuo Nome e Cognome (es. Mario Rossi): " git_name
    read -p "Inserisci la tua Email di Git (es. mario.rossi@email.com): " git_email

    # Configura Git per l'utente reale (salvando in ~/.gitconfig dell'utente)
    as_user git config --global user.name "$git_name"
    as_user git config --global user.email "$git_email"

    echo "Git configurato con successo per $REAL_USER!"
    echo "Nome: $(as_user git config --global user.name)"
    echo "Email: $(as_user git config --global user.email)"
else
    echo "Configurazione di Git saltata. Potrai farla manualmente in seguito."
fi

echo "=========================================================="
echo "Installazione completata con successo! Il tuo ambiente è pronto."
echo "=========================================================="
