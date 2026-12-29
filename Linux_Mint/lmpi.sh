#!/bin/bash

# ==============================================================================
# SCRIPT DI POST-INSTALLAZIONE PER LINUX MINT
# Setup completo di utility, editor, C/C++, Java, Python, Lua, LaTeX, grafica,
# archivi e Git.
#
# Autore: Stefano Peris
# Github: https://github.com/Kernal77
# email:  stefanoperis.github@gmail.com
#
# Uso:    sudo ./lmpi.sh [opzioni]      (./lmpi.sh --help per l'elenco)
#
# L'installazione è automatica: dopo la password di sudo non fa domande.
#
# Lo script si può rilanciare senza problemi: ciò che è già installato viene
# saltato. Un pacchetto mancante o difettoso non blocca gli altri: viene
# segnalato nel riepilogo finale.
# ==============================================================================

set -uo pipefail

LOG_FILE="/var/log/lmpi.log"

# ==============================================================================
# ELENCO DEI PACCHETTI (modifica qui per aggiungere o togliere programmi)
# ==============================================================================

# --- Codec e multimedia -------------------------------------------------------
PKG_MULTIMEDIA=(
    mint-meta-codecs            # codec essenziali (MP3, MP4, DVD)
    vlc                         # lettore multimediale
)

# --- Utility di sistema e archivi ---------------------------------------------
PKG_SISTEMA=(
    gparted                     # editor grafico di partizioni
    htop btop                   # monitor di sistema da terminale
    synaptic                    # gestore pacchetti grafico
    unrar zip unzip             # archivi .rar e .zip (per i .7z vedi sotto)
    curl ca-certificates        # download sicuri (serve anche a Gradle)
)

# --- Produttività e grafica ---------------------------------------------------
PKG_GRAFICA=(
    flameshot                   # schermate con annotazioni
    gimp                        # fotoritocco
    inkscape                    # grafica vettoriale
    goxel                       # editor voxel 3D
)

# --- LaTeX (diversi GB) -------------------------------------------------------
PKG_LATEX=(
    texlive-full                # distribuzione LaTeX completa
    texstudio                   # IDE per LaTeX
)

# --- Controllo versione -------------------------------------------------------
PKG_GIT=(
    git tig                     # Git e interfaccia TUI per i commit
)

# --- Compilatori C/C++ --------------------------------------------------------
PKG_COMPILATORI=(
    build-essential             # gcc, g++, make e header della libc
    gcc-multilib g++-multilib   # compilazione a 32 bit (-m32)
    clang lld                   # compilatore e linker LLVM
    libc++-dev libc++abi-dev    # libreria standard C++ di LLVM (-stdlib=libc++)
    g++-mingw-w64-x86-64        # cross-compilatore per Windows a 64 bit
)

# --- Build system, debug e analisi del codice ---------------------------------
PKG_STRUMENTI_CPP=(
    cmake ninja-build meson pkg-config
    autoconf automake libtool
    bison flex nasm             # parser, lexer, assembler
    ccache                      # cache di compilazione
    gdb lldb valgrind strace    # debugging e analisi della memoria
    clang-format clang-tidy clangd cppcheck
    doxygen graphviz            # documentazione del codice
)

# --- Librerie C/C++: uso generale ---------------------------------------------
PKG_LIBRERIE_BASE=(
    libboost-all-dev            # Boost
    libfmt-dev libspdlog-dev    # formattazione e logging
    nlohmann-json3-dev          # JSON
    libyaml-cpp-dev libxml2-dev # YAML, XML
    libssl-dev                  # OpenSSL
    libcurl4-openssl-dev        # client HTTP
    libsqlite3-dev              # database SQLite
    zlib1g-dev libbz2-dev liblzma-dev libzstd-dev   # compressione
    libncurses-dev libreadline-dev                  # interfacce da terminale
    libffi-dev uuid-dev libuv1-dev                  # FFI, UUID, I/O asincrono
    libgtest-dev libgmock-dev catch2                # test
    libbenchmark-dev                                # benchmark
)

# --- Librerie C/C++: calcolo numerico -----------------------------------------
PKG_LIBRERIE_CALCOLO=(
    libeigen3-dev               # algebra lineare
    libopenblas-dev liblapack-dev
    libgsl-dev libfftw3-dev     # GNU Scientific Library, FFT
    libgmp-dev libmpfr-dev      # precisione arbitraria
    libtbb-dev                  # parallelismo
)

# --- Librerie C/C++: grafica, audio e giochi ----------------------------------
PKG_LIBRERIE_GRAFICA=(
    libgl-dev libglu1-mesa-dev  # OpenGL
    libglfw3-dev libglew-dev libglm-dev
    libvulkan-dev vulkan-tools  # Vulkan
    libpng-dev libjpeg-dev libfreetype-dev
    libopenal-dev               # audio 3D
    libsfml-dev                 # SFML
    libgtk-3-dev                # GTK 3
)

# --- SDL2 e SDL3 --------------------------------------------------------------
# libjack-jackd2-dev evita che SDL2_mixer sostituisca la libreria audio JACK
# già presente nel sistema con una versione incompatibile.
PKG_SDL2=(
    libjack-jackd2-dev
    libsdl2-dev libsdl2-image-dev libsdl2-mixer-dev
    libsdl2-ttf-dev libsdl2-gfx-dev libsdl2-net-dev
)
# SDL3 è presente solo nelle basi Ubuntu più recenti: se manca, viene saltata.
PKG_SDL3=(
    libsdl3-dev libsdl3-image-dev libsdl3-ttf-dev
)

# --- Java (Gradle viene installato a parte, vedi installa_gradle) -------------
PKG_JAVA=(
    openjdk-25-jdk              # JDK completo
    openjdk-25-source           # sorgenti, utili negli IDE
)

# --- Python, Lua ed editor ----------------------------------------------------
PKG_PYTHON=(
    python3-pip python3-venv python3-full python3-dev
    python3-pytest python3-tk
    pipx                        # app Python in ambienti isolati
)
PKG_LUA=( lua5.4 luarocks )
PKG_EDITOR=( neovim vim micro )

# --- Strumenti Python installati con pipx per l'utente ------------------------
PIPX_TOOLS=( ruff mypy )

# --- App Flatpak da Flathub ---------------------------------------------------
FLATPAK_APPS=(
    com.vscodium.codium                     # VSCodium
    com.jgraph.drawio.desktop               # Draw.io
    com.github.libresprite.LibreSprite      # LibreSprite
)

# --- Archivi .7z: il nome del pacchetto cambia con la versione di Mint --------
PKG_7ZIP=( p7zip-full 7zip )    # si installa il primo disponibile

# --- GCC recente, affiancato a quello predefinito: il primo disponibile -------
GCC_VERSIONI=( 15 14 13 12 )

# ==============================================================================
# FUNZIONI DI SUPPORTO
# ==============================================================================

PROBLEMI=()     # installazioni fallite
SALTATI=()      # pacchetti assenti dai repository

info()   { printf '[*] %s\n' "$*"; }
ok()     { printf '[+] %s\n' "$*"; }
avviso() { printf '[!] %s\n' "$*"; }
errore() { printf '[-] Errore: %s\n' "$*" >&2; exit 1; }

titolo() {
    printf '\n==========================================================\n'
    printf '%s\n' "$*"
    printf '==========================================================\n'
}

mostra_aiuto() {
    cat <<'EOF'
Uso: sudo ./lmpi.sh [opzioni]

  --no-latex      non installa TeX Live e TeXstudio (risparmia diversi GB)
  --no-flatpak    non installa le app Flatpak
  --simula        mostra cosa verrebbe installato, senza modificare i programmi
  -h, --help      mostra questo aiuto
EOF
}

# apt-get è pensato per gli script (a differenza di apt). Se un altro programma
# sta usando APT, ad esempio il Gestore aggiornamenti, aspetta fino a 5 minuti.
# L'input da /dev/null evita che un pacchetto resti in attesa di un tasto.
apt_get() {
    DEBIAN_FRONTEND=noninteractive apt-get -y \
        -o Acquire::Retries=3 \
        -o DPkg::Lock::Timeout=300 \
        -o Dpkg::Options::=--force-confdef \
        -o Dpkg::Options::=--force-confold \
        "$@" </dev/null
}

# Vero se il pacchetto è installabile dai repository attivi. Il nome va
# confrontato per intero: apt-cache leggerebbe "g++-15" come espressione regolare.
disponibile() {
    local candidato
    candidato=$(LC_ALL=C apt-cache policy "$1" 2>/dev/null | awk -v nome="$1:" '
        $0 == nome {trovato = 1; next}
        /^[^ ]/ {trovato = 0}
        trovato && /Candidate:/ {print $2; exit}')
    [[ -n "$candidato" && "$candidato" != "(none)" ]]
}

# Stampa la prima versione disponibile. Uso: prima_versione MODELLO VERSIONI...
# dove %s nel modello è il numero di versione.
prima_versione() {
    local modello=$1 v
    shift
    for v in "$@"; do
        if disponibile "${modello/\%s/$v}"; then
            printf '%s' "$v"
            return 0
        fi
    done
    return 1
}

# installa "Descrizione" pacchetto...
# Prova l'intero gruppo; se fallisce, riprova un pacchetto alla volta.
# --no-remove impedisce di rimuovere programmi già presenti per risolvere conflitti.
installa() {
    local descrizione=$1 p
    local -a presenti=()
    shift

    titolo "$descrizione"
    for p in "$@"; do
        if disponibile "$p"; then
            presenti+=("$p")
        else
            avviso "$p non è nei repository attivi: lo salto."
            SALTATI+=("$p")
        fi
    done
    (( ${#presenti[@]} )) || return 0

    if (( SIMULA )); then
        info "Pacchetti: ${presenti[*]}"
        if ! apt_get -s --no-remove install "${presenti[@]}" >/dev/null; then
            PROBLEMI+=("$descrizione (conflitto tra pacchetti)")
        fi
        return 0
    fi

    if apt_get --no-remove install "${presenti[@]}"; then
        ok "$descrizione: fatto."
        return 0
    fi

    avviso "Installazione in gruppo non riuscita: riprovo un pacchetto alla volta."
    for p in "${presenti[@]}"; do
        apt_get --no-remove install "$p" || PROBLEMI+=("$p")
    done
}

# Esegue un comando come utente reale, dalla sua home.
come_utente() {
    ( cd "$HOME_UTENTE" && sudo -u "$REAL_USER" -H "$@" )
}

# ==============================================================================
# GRADLE
# ==============================================================================

# Il pacchetto "gradle" di Ubuntu è fermo alla 4.4.1 (2017) e non funziona con i
# JDK moderni: si installa quindi l'ultima versione ufficiale in /opt/gradle,
# verificandone il checksum SHA-256.
installa_gradle() (
    set -e
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT

    curl -fsSL --retry 3 -o "$tmp/versione.json" https://services.gradle.org/versions/current
    dati=$(python3 -c '
import json, sys
d = json.load(open(sys.argv[1]))
print(d["version"], d["downloadUrl"], d["checksum"])' "$tmp/versione.json")
    read -r versione url sha256 <<< "$dati"

    # La versione finisce in un percorso: accetta solo caratteri previsti.
    [[ "$versione" =~ ^[0-9]+(\.[0-9]+)+$ ]]
    [[ "$url" == https://* ]]

    destinazione="/opt/gradle/gradle-$versione"
    if [[ -x "$destinazione/bin/gradle" ]]; then
        ok "Gradle $versione è già installato."
    else
        info "Scarico Gradle $versione..."
        curl -fsSL --retry 3 -o "$tmp/gradle.zip" "$url"
        echo "$sha256  $tmp/gradle.zip" | sha256sum -c --quiet -
        mkdir -p /opt/gradle
        unzip -q "$tmp/gradle.zip" -d "$tmp"
        rm -rf "$destinazione"
        mv "$tmp/gradle-$versione" "$destinazione"
        ok "Gradle $versione installato in $destinazione."
    fi
    ln -sfn "$destinazione/bin/gradle" /usr/local/bin/gradle
)

# ==============================================================================
# FASI DELL'INSTALLAZIONE
# ==============================================================================

aggiorna_sistema() {
    titolo "Aggiornamento del sistema"
    if (( ! SIMULA )); then
        # Completa eventuali installazioni interrotte in precedenza.
        DEBIAN_FRONTEND=noninteractive dpkg --configure -a --force-confdef --force-confold </dev/null
        apt_get --fix-broken install
    fi
    apt_get update || errore "aggiornamento dei repository non riuscito. Controlla la connessione e le sorgenti software."
    (( SIMULA )) && return 0
    apt_get upgrade || PROBLEMI+=("aggiornamento dei pacchetti (apt-get upgrade)")
}

installa_sistema() {
    local p
    local -a sette_zip=()
    for p in "${PKG_7ZIP[@]}"; do
        if disponibile "$p"; then sette_zip=("$p"); break; fi
    done
    installa "Utility di sistema e archivi" "${PKG_SISTEMA[@]}" "${sette_zip[@]}"
}

# Imposta JAVA_HOME per tutti gli utenti, seguendo il JDK predefinito.
configura_java_home() {
    cat > /etc/profile.d/java-home.sh <<'EOF'
# Creato da lmpi.sh
if [ -x /usr/bin/javac ]; then
    JAVA_HOME=$(dirname "$(dirname "$(readlink -f /usr/bin/javac)")")
    export JAVA_HOME
fi
EOF
    chmod 644 /etc/profile.d/java-home.sh
}

installa_java() {
    installa "Java: OpenJDK 25" "${PKG_JAVA[@]}"
    if (( ! SIMULA )); then
        configura_java_home || PROBLEMI+=("JAVA_HOME")
    fi

    titolo "Gradle"
    if (( SIMULA )); then
        info "Ultima versione ufficiale da services.gradle.org, in /opt/gradle"
        return 0
    fi
    installa_gradle
    # Controllo separato: dentro un "if" o "||" bash ignorerebbe il set -e.
    # shellcheck disable=SC2181
    if (( $? != 0 )); then
        avviso "Installazione di Gradle non riuscita."
        PROBLEMI+=("Gradle")
    fi
}

installa_cpp() {
    local v
    local -a gcc_recente=()
    if v=$(prima_versione 'g++-%s' "${GCC_VERSIONI[@]}"); then
        gcc_recente=("gcc-$v" "g++-$v")
    fi
    installa "Compilatori C/C++" "${PKG_COMPILATORI[@]}" "${gcc_recente[@]}"
    installa "Strumenti di sviluppo C/C++" "${PKG_STRUMENTI_CPP[@]}"
    installa "Librerie C/C++: uso generale" "${PKG_LIBRERIE_BASE[@]}"
    installa "Librerie C/C++: calcolo numerico" "${PKG_LIBRERIE_CALCOLO[@]}"
    installa "Librerie C/C++: grafica, audio e giochi" "${PKG_LIBRERIE_GRAFICA[@]}"
    installa "Librerie SDL2" "${PKG_SDL2[@]}"
    installa "Librerie SDL3" "${PKG_SDL3[@]}"
}

installa_python() {
    local t
    installa "Python 3 e pipx" "${PKG_PYTHON[@]}"
    if (( SIMULA )); then
        info "Con pipx: ${PIPX_TOOLS[*]}"
        return 0
    fi
    come_utente pipx ensurepath || PROBLEMI+=("pipx ensurepath")
    for t in "${PIPX_TOOLS[@]}"; do
        come_utente pipx install "$t" || PROBLEMI+=("$t (pipx)")
    done
}

installa_flatpak() {
    local app
    if ! command -v flatpak >/dev/null; then
        installa "Flatpak" flatpak
    fi
    titolo "App Flatpak"
    if (( SIMULA )); then
        info "Da Flathub: ${FLATPAK_APPS[*]}"
        return 0
    fi
    if ! flatpak remote-add --system --if-not-exists flathub \
            https://dl.flathub.org/repo/flathub.flatpakrepo; then
        PROBLEMI+=("repository Flathub")
        return 0
    fi
    for app in "${FLATPAK_APPS[@]}"; do
        flatpak install --system --noninteractive -y flathub "$app" \
            || PROBLEMI+=("$app (Flatpak)")
    done
}

riepilogo() {
    titolo "Riepilogo"
    if (( ${#SALTATI[@]} )); then
        avviso "Non disponibili su questa versione di Mint: ${SALTATI[*]}"
    fi
    if (( ${#PROBLEMI[@]} )); then
        avviso "Non riusciti:"
        printf '      - %s\n' "${PROBLEMI[@]}"
    fi

    if (( SIMULA )); then
        info "Simulazione terminata: nessun programma è stato installato."
    elif (( ${#PROBLEMI[@]} )); then
        info "Dettagli in $LOG_FILE. Puoi rilanciare lo script per riprovare."
    else
        ok "Installazione completata. Il tuo ambiente è pronto."
        info "Esci e rientra nella sessione per avere JAVA_HOME, ruff e mypy."
    fi
    if [[ -f /var/run/reboot-required ]]; then
        avviso "È necessario riavviare il computer per completare gli aggiornamenti."
    fi
    (( ${#PROBLEMI[@]} == 0 ))
}

esegui() {
    info "Post-installazione per l'utente $REAL_USER, $(date '+%d/%m/%Y %H:%M')"

    aggiorna_sistema
    installa "Codec e multimedia" "${PKG_MULTIMEDIA[@]}"
    installa_sistema
    installa "Produttività e grafica" "${PKG_GRAFICA[@]}"
    installa "Git" "${PKG_GIT[@]}"
    installa_cpp
    installa_python
    installa_java
    installa "Lua" "${PKG_LUA[@]}"
    installa "Editor da terminale" "${PKG_EDITOR[@]}"
    if (( CON_LATEX )); then installa "LaTeX (richiede tempo)" "${PKG_LATEX[@]}"; fi
    if (( CON_FLATPAK )); then installa_flatpak; fi

    if (( ! SIMULA )); then
        titolo "Pulizia finale"
        apt_get autoremove || PROBLEMI+=("apt-get autoremove")
        apt_get clean
    fi

    riepilogo
}

# ==============================================================================
# AVVIO
# ==============================================================================

CON_LATEX=1
CON_FLATPAK=1
SIMULA=0

while (( $# )); do
    case "$1" in
        --no-latex)   CON_LATEX=0 ;;
        --no-flatpak) CON_FLATPAK=0 ;;
        --simula)     SIMULA=1 ;;
        -h|--help)    mostra_aiuto; exit 0 ;;
        *)            mostra_aiuto >&2; errore "opzione sconosciuta: $1" ;;
    esac
    shift
done

(( EUID == 0 )) || errore "esegui questo script con i privilegi di root (sudo ./lmpi.sh)"

# Utente reale che ha avviato sudo: è lui a ricevere gli strumenti pipx.
REAL_USER="${SUDO_USER:-$(logname 2>/dev/null)}"
if [[ -z "$REAL_USER" || "$REAL_USER" == root ]]; then
    errore "non riesco a capire per quale utente lavorare. Avvia lo script con sudo dal tuo utente normale."
fi
HOME_UTENTE=$(getent passwd "$REAL_USER" | cut -d: -f6)
[[ -d "$HOME_UTENTE" ]] || errore "la home dell'utente $REAL_USER non esiste."

if ! grep -qs '^ID=linuxmint' /etc/os-release; then
    avviso "Questo sistema non sembra Linux Mint: alcuni pacchetti potrebbero mancare."
fi

# Spazio su disco: meglio fermarsi subito che a metà installazione.
spazio_minimo=12
if (( CON_LATEX )); then spazio_minimo=20; fi
spazio_libero=$(( $(df --output=avail -k / | tail -n 1) / 1024 / 1024 ))
if (( ! SIMULA && spazio_libero < spazio_minimo )); then
    errore "servono almeno $spazio_minimo GB liberi, ce ne sono $spazio_libero. Libera spazio o usa --no-latex / --no-flatpak."
fi

esegui 2>&1 | tee -a "$LOG_FILE"
exit "${PIPESTATUS[0]}"
