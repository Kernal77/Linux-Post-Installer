#!/bin/bash

# ==============================================================================
# SCRIPT DI POST-INSTALLAZIONE PER DEBIAN 13 (TRIXIE)
# Setup di utility, Python, Lua, LaTeX, SDL2/SDL3, raylib, Git e documentazione.
#
# Autore: Stefano Peris
# Github: https://github.com/RetroFloppy77
# email:  stefanoperis.github@gmail.com
#
# Modifiche rispetto all'originale:
#  - aggiunti nano, raylib, gparted, synaptic e la documentazione (-doc, man)
#  - pacchetti non disponibili in Debian 13 vengono saltati o sostituiti
#    con l'equivalente (es. unrar -> unrar-free, p7zip-full -> 7zip)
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

# Installa il primo pacchetto disponibile tra le alternative indicate
install_first() {
    for pkg in "$@"; do
        if apt-cache show "$pkg" >/dev/null 2>&1; then
            echo "Installazione: $pkg..."
            apt-get install -y "$pkg"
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
# 1. UTILITY DI SISTEMA, MANUTENZIONE E ARCHIVI
# ------------------------------------------------------------------------------

echo "Installazione: GParted..."
# gparted: Editor grafico di partizioni per dischi, SSD e chiavette USB.
apt-get install -y gparted

echo "Installazione: Synaptic..."
# synaptic: Il gestore pacchetti grafico avanzato di Debian.
apt-get install -y synaptic

echo "Installazione: htop e btop..."
# htop / btop: Monitor di sistema interattivi per il terminale.
apt-get install -y htop btop

echo "Installazione: Utility per archivi e compressione..."
# p7zip-full, unrar, zip, unzip: gestione di file compressi (.zip, .rar, .7z).
# Su Debian 13 p7zip-full puo' essere sostituito da 7zip, mentre unrar e' nel
# repository non-free: se non abilitato si ripiega su unrar-free (main).
install_first p7zip-full 7zip
install_first unrar unrar-free
apt-get install -y zip unzip

# ------------------------------------------------------------------------------
# 2. EDITOR DI TESTO
# ------------------------------------------------------------------------------

echo "Installazione: nano..."
# nano: Editor da terminale semplice e immediato.
apt-get install -y nano

echo "Installazione: Neovim..."
# neovim: Editor da terminale moderno basato su Lua.
apt-get install -y neovim

# ------------------------------------------------------------------------------
# 3. AMBIENTE LATEX COMPLETO (TEX LIVE)
# ------------------------------------------------------------------------------

echo "Installazione: TeX Live Full (LaTeX, documentazione inclusa)..."
# texlive-full: La distribuzione LaTeX completa, con tutti i pacchetti di
# documentazione (richiede diversi GB).
apt-get install -y texlive-full

# ------------------------------------------------------------------------------
# 4. CONTROLLO VERSIONE (GIT)
# ------------------------------------------------------------------------------

echo "Installazione: Git e utility per il terminale..."
# git e tig: Controllo versione e interfaccia TUI per navigare tra i commit.
apt-get install -y git tig

# ------------------------------------------------------------------------------
# 5. SVILUPPO (C/C++, SDL2, SDL3, RAYLIB, PYTHON, LUA)
# ------------------------------------------------------------------------------

echo "Installazione: Strumenti di compilazione di sistema (build-essential)..."
# build-essential: Compilatori base (gcc, g++, make).
apt-get install -y build-essential

echo "Installazione: Librerie di sviluppo SDL2 (SDL2, image, mixer, ttf, gfx, net)..."
# libsdl2-dev e associate: Kit di sviluppo per videogiochi e applicazioni
# multimediali ad alte prestazioni in C/C++.
apt-get install -y libsdl2-dev libsdl2-image-dev libsdl2-mixer-dev libsdl2-ttf-dev libsdl2-gfx-dev libsdl2-net-dev

echo "Installazione: Librerie di sviluppo SDL3..."
# libsdl3-dev e associate: i pacchetti non presenti vengono saltati con un
# avviso invece di bloccare lo script.
install_optional libsdl3-dev libsdl3-image-dev libsdl3-ttf-dev libsdl3-mixer-dev libsdl3-net-dev

echo "Installazione: raylib..."
# raylib: Libreria C semplice per programmare videogiochi e grafica 2D/3D.
# Il nome del pacchetto di sviluppo puo' variare: si prova in ordine.
install_first libraylib-dev raylib-dev
install_optional raylib-doc libraylib-doc

echo "Installazione: Pacchetti di sistema essenziali per Python 3..."
# python3-pip, venv, full, dev per la gestione completa di Python.
apt-get install -y python3-pip python3-venv python3-full python3-dev

echo "Installazione: pipx..."
# pipx: Installazione ed esecuzione di app Python in ambienti isolati.
apt-get install -y pipx

# Esegue ensurepath come utente reale (non root)
echo "Configurazione di pipx per l'utente $REAL_USER..."
as_user pipx ensurepath

echo "Installazione: Lua 5.4 e Luarocks..."
# lua5.4 e luarocks: Linguaggio di scripting e gestore di pacchetti Lua.
# liblua5.4-dev: header per compilare moduli e integrare Lua in C.
apt-get install -y lua5.4 liblua5.4-dev luarocks

# ------------------------------------------------------------------------------
# 6. DOCUMENTAZIONE (MAN PAGE E PACCHETTI -DOC)
# ------------------------------------------------------------------------------

echo "Installazione: Man page e strumenti di consultazione..."
# man-db, manpages, manpages-dev: pagine di manuale di sistema e delle API C.
# manpages-posix(-dev): manuale POSIX (nel repository non-free, saltato se assente).
apt-get install -y man-db manpages manpages-dev info
install_optional manpages-posix manpages-posix-dev

echo "Installazione: Documentazione degli strumenti di sviluppo..."
# I pacchetti -doc disponibili vengono installati, gli altri saltati.
# git-doc: guida Git | python3-doc: documentazione Python | lua5.4-doc: manuale Lua
# libsdl2-doc / libsdl3-doc: riferimento API SDL
# gcc-doc, make-doc, glibc-doc, libstdc++-14-doc: toolchain C/C++ e libreria C
install_optional git-doc python3-doc lua5.4-doc \
                 libsdl2-doc libsdl3-doc \
                 gcc-doc make-doc glibc-doc libstdc++-14-doc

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
