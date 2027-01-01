#!/usr/bin/env bash
# Instalador de dotfiles (Material You / Expressive) - srluis2080
# Uso: ./install.sh [--sin-paquetes] [--sin-sddm] [-h]

set -Eeuo pipefail
trap 'echo -e "\n${ROJO:-}[ERROR] El script fallo en la linea $LINENO.${NC:-}" >&2' ERR

# ── Colores ────────────────────────────────────────────
VERDE='\033[0;32m'
AMARILLO='\033[1;33m'
AZUL='\033[0;34m'
ROJO='\033[0;31m'
NC='\033[0m'

info()  { echo -e "${AZUL}$*${NC}"; }
paso()  { echo -e "\n${AMARILLO}[$1/$TOTAL_PASOS] $2${NC}"; }
aviso() { echo -e "${AMARILLO}  ! $*${NC}"; }
ok()    { echo -e "${VERDE}$*${NC}"; }

TOTAL_PASOS=6
INSTALAR_PAQUETES=1
INSTALAR_SDDM=1

# ── Argumentos ─────────────────────────────────────────
for arg in "$@"; do
    case "$arg" in
        --sin-paquetes) INSTALAR_PAQUETES=0 ;;
        --sin-sddm)     INSTALAR_SDDM=0 ;;
        -h|--help)
            echo "Uso: $0 [--sin-paquetes] [--sin-sddm]"
            echo "  --sin-paquetes   Omite la instalacion de paquetes (solo copia configuraciones)"
            echo "  --sin-sddm       Omite la instalacion del tema de SDDM"
            exit 0
            ;;
        *) echo "Opcion desconocida: $arg" >&2; exit 1 ;;
    esac
done

# ── Comprobaciones previas ─────────────────────────────
if [ "$EUID" -eq 0 ]; then
    echo -e "${ROJO}No ejecutes este script como root (se usaria el HOME de root).${NC}" >&2
    exit 1
fi

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ ! -d "$DOTFILES_DIR/.config" ]; then
    echo -e "${ROJO}No encuentro la carpeta .config en $DOTFILES_DIR${NC}" >&2
    exit 1
fi

info "==================================================="
info "   Instalador Material You Dotfiles - srluis2080   "
info "==================================================="

# ── 1. Paquetes ────────────────────────────────────────
PAQUETES=(
    hyprland
    quickshell
    waybar
    matugen
    fuzzel
    kitty
    thunar
    btop
    cava
    fastfetch
    fish
    yazi
    # SDDM y modulos Qt6 para temas QML
    sddm
    qt6-5compat
    qt6-declarative
    qt6-svg
    # Utilidades y dependencias de Quickshell / scripts
    playerctl
    ddcutil
    grim
    slurp
    wl-clipboard
    libpulse          # pactl
    wireplumber       # wpctl
    bluez-utils       # bluetoothctl
    pavucontrol
    hyprsunset
    swww
    waypaper
    curl
    jq
    ttf-jetbrains-mono-nerd
    noto-fonts
)

instalar_paquetes() {
    if ! command -v pacman >/dev/null 2>&1; then
        aviso "pacman no encontrado: omito la instalacion de paquetes (solo para Arch/CachyOS)."
        return 0
    fi

    local oficiales=() aur=() p
    for p in "$@"; do
        if pacman -T "$p" >/dev/null 2>&1; then
            continue
        elif pacman -Si "$p" >/dev/null 2>&1; then
            oficiales+=("$p")
        else
            aur+=("$p")
        fi
    done

    if [ "${#oficiales[@]}" -gt 0 ]; then
        sudo pacman -S --needed --noconfirm "${oficiales[@]}"
    fi

    if [ "${#aur[@]}" -gt 0 ]; then
        local helper=""
        if command -v paru >/dev/null 2>&1; then helper="paru"
        elif command -v yay >/dev/null 2>&1; then helper="yay"
        fi

        if [ -n "$helper" ]; then
            echo "  Paquetes del AUR con $helper: ${aur[*]}"
            "$helper" -S --needed --noconfirm "${aur[@]}"
        else
            aviso "No estan en repos oficiales y no hay paru/yay: ${aur[*]}"
            aviso "Instalalos manualmente desde AUR (ej. quickshell-git o matugen-bin)."
        fi
    fi
}

if [ "$INSTALAR_PAQUETES" -eq 1 ]; then
    paso 1 "Instalando paquetes necesarios (Hyprland, Quickshell, Matugen, SDDM)..."
    instalar_paquetes "${PAQUETES[@]}"
else
    paso 1 "Instalacion de paquetes omitida (--sin-paquetes)"
fi

shopt -s nullglob dotglob

# ── 2. Respaldo ────────────────────────────────────────
BACKUP_DIR="$HOME/.config_backup_$(date +%Y%m%d_%H%M%S)"
paso 2 "Respaldando configuraciones existentes en: $BACKUP_DIR"
mkdir -p "$BACKUP_DIR"

NOMBRES=()
for ruta in "$DOTFILES_DIR"/.config/*; do
    nombre="$(basename "$ruta")"
    NOMBRES+=("$nombre")
    if [ -e "$HOME/.config/$nombre" ]; then
        cp -a "$HOME/.config/$nombre" "$BACKUP_DIR/"
    fi
done

rmdir "$BACKUP_DIR" 2>/dev/null && BACKUP_DIR="" || true

# ── 3. Configuraciones y Temas GTK ─────────────────────
paso 3 "Copiando configuraciones (~/.config) y temas GTK (~/.themes)..."
mkdir -p "$HOME/.config"
cp -rf --preserve=mode "$DOTFILES_DIR/.config/." "$HOME/.config/"

for nombre in "${NOMBRES[@]}"; do
    if [ -d "$HOME/.config/$nombre" ]; then
        find "$HOME/.config/$nombre" -type f -name '*.sh' -exec chmod +x {} +
    fi
done

if [ -d "$DOTFILES_DIR/.themes" ]; then
    mkdir -p "$HOME/.themes"
    cp -rf --preserve=mode "$DOTFILES_DIR/.themes/." "$HOME/.themes/"
    echo "  Temas GTK 3/4 instalados en ~/.themes."
fi

# ── 4. Scripts personales ──────────────────────────────
paso 4 "Instalando scripts personales en ~/.local/bin..."
SCRIPTS_SRC=""
for cand in "$DOTFILES_DIR/scripts" "$DOTFILES_DIR/Scrips"; do
    if [ -d "$cand" ]; then
        SCRIPTS_SRC="$cand"
        break
    fi
done

if [ -n "$SCRIPTS_SRC" ]; then
    mkdir -p "$HOME/.local/bin"
    while IFS= read -r -d '' f; do
        rel="${f#"$SCRIPTS_SRC/"}"
        install -Dm755 "$f" "$HOME/.local/bin/$rel"
    done < <(find "$SCRIPTS_SRC" -type f -print0)
    echo "  Scripts instalados desde $(basename "$SCRIPTS_SRC")."
else
    echo "  (no hay carpeta de scripts, omitido)"
fi

# ── 5. Fuentes ─────────────────────────────────────────
paso 5 "Instalando fuentes personalizadas..."
FUENTES_COPIADAS=0
for origen in "$DOTFILES_DIR/fonts" "$DOTFILES_DIR/.config/fonts"; do
    if [ -d "$origen" ]; then
        mkdir -p "$HOME/.local/share/fonts/dotfiles"
        cp -rf --preserve=mode "$origen/." "$HOME/.local/share/fonts/dotfiles/"
        FUENTES_COPIADAS=1
    fi
done

if [ "$FUENTES_COPIADAS" -eq 1 ]; then
    if command -v fc-cache >/dev/null 2>&1; then
        fc-cache -f >/dev/null 2>&1
        echo "  Cache de fuentes actualizada."
    fi
else
    echo "  (no hay carpeta fonts, omitido)"
fi

# ── 6. Tema SDDM Material You ──────────────────────────
if [ "$INSTALAR_SDDM" -eq 1 ]; then
    paso 6 "Instalando y activando tema SDDM Material You (requiere sudo)..."
    SDDM_SRC="$DOTFILES_DIR/sddm/material-you"
    if [ -d "$SDDM_SRC" ]; then
        sudo mkdir -p /usr/share/sddm/themes/material-you
        sudo cp -rf --preserve=mode "$SDDM_SRC/." /usr/share/sddm/themes/material-you/
        sudo mkdir -p /etc/sddm.conf.d
        printf "[Theme]\nCurrent=material-you\n" | sudo tee /etc/sddm.conf.d/theme.conf >/dev/null
        ok "  Tema 'material-you' aplicado en /etc/sddm.conf.d/theme.conf."
    else
        aviso "No se encontro $SDDM_SRC, omitiendo tema SDDM."
    fi
else
    paso 6 "Instalacion de SDDM omitida (--sin-sddm)"
fi

# ── Avisos finales ─────────────────────────────────────
echo
ok "Instalacion completada."
if [ -n "$BACKUP_DIR" ]; then
    ok "Tu configuracion anterior se guardo en: $BACKUP_DIR"
fi

case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) aviso "~/.local/bin no esta en tu PATH. En fish: fish_add_path ~/.local/bin" ;;
esac

if command -v locale >/dev/null 2>&1 && ! locale -a 2>/dev/null | grep -qi '^es_ES'; then
    aviso "No esta generado el locale es_ES (los widgets muestran la fecha en ingles)."
    aviso "Descomenta 'es_ES.UTF-8 UTF-8' en /etc/locale.gen y ejecuta: sudo locale-gen"
fi

if command -v systemctl >/dev/null 2>&1; then
    if ! systemctl is-enabled bluetooth.service >/dev/null 2>&1; then
        aviso "El servicio de Bluetooth no esta activo: sudo systemctl enable --now bluetooth"
    fi
    if [ "$INSTALAR_SDDM" -eq 1 ] && ! systemctl is-enabled sddm.service >/dev/null 2>&1; then
        aviso "SDDM no esta habilitado como gestor de sesion: sudo systemctl enable sddm"
    fi
fi

info "Reinicia tu sesion (o ejecuta matugen con tu wallpaper) para aplicar todos los cambios." 