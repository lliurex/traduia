#!/bin/bash
#
# Instalador offline de TraduIA.
#
# Realiza únicamente el bootstrap desde el repositorio local (paquetes
# zero-lliurex-traduia y zero-lliurex-piper-tts-server) y delega el resto
# del flujo en traduia-config --text install --source <este directorio>.
# No pregunta modo/Piper/origen: las preguntas restantes las hace
# traduia-config en modo texto, o se omiten con --yes usando sus defaults.
#
# Uso:
#   sudo ./install-offline.sh [--client|--server]
#                             [--piper|--no-piper]
#                             [--optimization yes|no]
#                             [--yes] [--help]
#
# COHERENCIA:
# - El origen local se pasa siempre como --source; nunca se pregunta.
# - Las opciones se reenvían a traduia-config; no duplicar aquí sus
#   defaults ni su lógica de preguntas.
# - Documentación relacionada: docs/readme.md,
#   docs/howto-export-models.md y
#   docs/zero-installers-conds-piper-traduia.md.
set -uo pipefail

umask 022

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd -P)"
CODENAME="$(. /etc/os-release 2>/dev/null; echo "${VERSION_CODENAME:-}")"
DEBS_DIR="$SCRIPT_DIR/debs/$CODENAME"
LIST_FILE="$SCRIPT_DIR/debs-$CODENAME.txt"
PACKAGES_FILE="$DEBS_DIR/Packages"
BOOTSTRAP_PACKAGES=(zero-lliurex-traduia zero-lliurex-piper-tts-server)

MODE=""
PIPER=""
OPTIMIZATION=""
ASSUME_YES=false

usage() {
    cat <<EOF
Uso: sudo $0 [opciones]

Instala los paquetes base de TraduIA desde el repositorio offline de este
directorio y delega la configuración en traduia-config en modo texto.

Opciones:
  --client              TraduIA cliente (modo Client)
  --server              TraduIA servidor (modo Server)
  --piper               Instalar Piper TTS y todas las voces
  --no-piper            No instalar Piper TTS
  --optimization yes|no Optimización de modelos (yes=CT2, no=Marian)
  --yes                 Usar los defaults de traduia-config sin preguntar
  --help, -h            Esta ayuda

El origen es siempre este directorio; no se pregunta.
EOF
}

die() {
    echo "[ERROR] $*" >&2
    exit 1
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --client|--server)
            new_mode="${1#--}"
            if [ -n "$MODE" ] && [ "$MODE" != "$new_mode" ]; then
                die "Opciones --client y --server incompatibles."
            fi
            MODE="$new_mode"
            ;;
        --piper)
            if [ "$PIPER" = "no" ]; then
                die "Opciones --piper y --no-piper incompatibles."
            fi
            PIPER="yes"
            ;;
        --no-piper)
            if [ "$PIPER" = "yes" ]; then
                die "Opciones --piper y --no-piper incompatibles."
            fi
            PIPER="no"
            ;;
        --optimization)
            if [ "$#" -lt 2 ]; then
                die "La opción --optimization requiere yes o no."
            fi
            OPTIMIZATION="$2"
            shift
            ;;
        --optimization=*)
            OPTIMIZATION="${1#*=}"
            ;;
        --yes)
            ASSUME_YES=true
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            echo "[ERROR] Opción desconocida: $1" >&2
            usage
            exit 1
            ;;
    esac
    shift
done

case "${OPTIMIZATION:-}" in
    ""|yes|no) ;;
    *) die "Valor inválido para --optimization: $OPTIMIZATION (use yes o no)." ;;
esac

if $ASSUME_YES && [ -z "$MODE" ]; then
    die "Con --yes es necesario indicar --client o --server (el modo no tiene default)."
fi

[ "$(id -u)" -eq 0 ] || die "Este instalador debe ejecutarse como root (sudo)."

case "$CODENAME" in
    jammy|noble) ;;
    *) die "Distribución no soportada: ${CODENAME:-desconocida}" ;;
esac

if [ ! -d "$DEBS_DIR" ]; then
    die "No existe el repositorio de paquetes: $DEBS_DIR"
fi
if [ ! -r "$PACKAGES_FILE" ]; then
    die "No existe el índice apt del repositorio: $PACKAGES_FILE"
fi

# Lista de paquetes distribuidos para los pins del entorno apt temporal.
LIST_PKGS=()
if [ -r "$LIST_FILE" ]; then
    while IFS= read -r line; do
        line="${line%%#*}"
        line="$(echo "$line" | tr -d '[:space:]')"
        [ -n "$line" ] && LIST_PKGS+=("$line")
    done < "$LIST_FILE"
fi

# Entorno apt temporal: no modifica /etc/apt, /var/lib/apt/lists ni
# /var/cache/apt. Se mantienen las fuentes del sistema para resolver
# dependencias y los pins a 500 para los paquetes distribuidos.
TMP_APT="$(mktemp -d "${TMPDIR:-/tmp}/traduia-offline.XXXXXX")" || die "No se pudo crear el entorno temporal."
cleanup() {
    rm -rf -- "$TMP_APT"
}
trap cleanup EXIT

mkdir -p "$TMP_APT/etc/apt/sources.list.d" \
         "$TMP_APT/etc/apt/preferences.d" \
         "$TMP_APT/lists/partial" \
         "$TMP_APT/cache/archives/partial" \
         "$TMP_APT/log"

cp -a /etc/apt/sources.list "$TMP_APT/etc/apt/sources.list" 2>/dev/null || :
if [ -d /etc/apt/sources.list.d ]; then
    cp -a /etc/apt/sources.list.d/. "$TMP_APT/etc/apt/sources.list.d/" 2>/dev/null || :
fi
if [ -f /etc/apt/preferences ]; then
    cp -a /etc/apt/preferences "$TMP_APT/etc/apt/preferences" 2>/dev/null || :
fi
if [ -d /etc/apt/preferences.d ]; then
    cp -a /etc/apt/preferences.d/. "$TMP_APT/etc/apt/preferences.d/" 2>/dev/null || :
fi
printf 'deb [trusted=yes] file:%s ./\n' "$DEBS_DIR" \
    > "$TMP_APT/etc/apt/sources.list.d/99-traduia-offline.list"

pin_pkgs=("${LIST_PKGS[@]}")
if [ "${#pin_pkgs[@]}" -eq 0 ]; then
    pin_pkgs=("${BOOTSTRAP_PACKAGES[@]}")
fi
: > "$TMP_APT/etc/apt/preferences.d/99-traduia-highest"
for pkg in "${pin_pkgs[@]}"; do
    [ -n "$pkg" ] || continue
    printf 'Package: %s\nPin: version *\nPin-Priority: 500\n\n' "$pkg" \
        >> "$TMP_APT/etc/apt/preferences.d/99-traduia-highest"
done

APT_OPTS=(
    -o "Dir::Etc=$TMP_APT/etc/apt"
    -o "Dir::Etc::sourcelist=$TMP_APT/etc/apt/sources.list"
    -o "Dir::Etc::sourceparts=$TMP_APT/etc/apt/sources.list.d"
    -o "Dir::Etc::trusted=/etc/apt/trusted.gpg"
    -o "Dir::Etc::trustedparts=/etc/apt/trusted.gpg.d"
    -o "Dir::Etc::main=/etc/apt/apt.conf"
    -o "Dir::Etc::parts=/etc/apt/apt.conf.d"
    -o "Dir::Etc::preferences=$TMP_APT/etc/apt/preferences"
    -o "Dir::Etc::preferencesparts=$TMP_APT/etc/apt/preferences.d"
    -o "Dir::State::lists=$TMP_APT/lists"
    -o "Dir::Cache=$TMP_APT/cache"
    -o "Dir::Log=$TMP_APT/log"
    -o "APT::Get::List-Cleanup=0"
    -o "Acquire::http::Timeout=5"
    -o "Acquire::https::Timeout=5"
    -o "Acquire::Retries=0"
    -o "Acquire::Languages=none"
)

echo "[INFO] Actualizando índices apt temporales..."
apt-get "${APT_OPTS[@]}" update || true

echo "[INFO] Instalando paquetes base de TraduIA..."
DEBIAN_FRONTEND=noninteractive \
    apt-get "${APT_OPTS[@]}" install -y --reinstall --allow-downgrades "${BOOTSTRAP_PACKAGES[@]}"
rc=$?
if [ "$rc" -ne 0 ]; then
    echo "[ERROR] La instalación de los paquetes base falló (código $rc)." >&2
    echo "[ERROR] Revisa los mensajes anteriores. No se ha modificado /etc/apt." >&2
    exit "$rc"
fi

# Override interno para tests (por defecto, el binario instalado).
TRADUIA_CONFIG_BIN="${TRADUIA_CONFIG_BIN:-/usr/sbin/traduia-config}"
if [ ! -x "$TRADUIA_CONFIG_BIN" ]; then
    die "traduia-config no está disponible tras el bootstrap."
fi

TRADUIA_ARGS=(--text install --source "$SCRIPT_DIR")
if [ -n "$MODE" ]; then
    if [ "$MODE" = "server" ]; then
        TRADUIA_ARGS+=(--mode Server)
    else
        TRADUIA_ARGS+=(--mode Client)
    fi
fi
if [ -n "$PIPER" ]; then
    if [ "$PIPER" = "yes" ]; then
        TRADUIA_ARGS+=(--piper)
    else
        TRADUIA_ARGS+=(--no-piper)
    fi
fi
if [ -n "$OPTIMIZATION" ]; then
    TRADUIA_ARGS+=(--optimization "$OPTIMIZATION")
fi
if $ASSUME_YES; then
    TRADUIA_ARGS+=(--yes)
fi

echo "[INFO] Delegando la instalación en traduia-config..."
"$TRADUIA_CONFIG_BIN" "${TRADUIA_ARGS[@]}"
exit $?
