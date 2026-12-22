#!/usr/bin/env bash
# ==============================================================================
#  Instalador de Caelestia Dots para CachyOS (AM4 / AM5 / portátiles y torre)
#  Basado paso a paso en el tutorial de KaiGort:
#    https://www.youtube.com/watch?v=G65EzYASihk
#  + Fix de quickshell-git para CachyOS (evita conflicto con noctalia-qs)
#  + Zen Browser (Super+W), Bibata-Modern-Ice, menú Super+K estilo Omarchy,
#    luz azul permanente 4250K (hyprsunset), soporte NTFS y ajustes de Pantalla
#    estilo Windows (nwg-displays + Super+Shift+P + página nativa en Nexus).
# ==============================================================================

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NOCONFIRM=0
PACMAN_FLAGS=()
PARU_FLAGS=()

for arg in "$@"; do
    case "$arg" in
        --noconfirm)
            NOCONFIRM=1
            PACMAN_FLAGS+=(--noconfirm)
            PARU_FLAGS+=(--noconfirm)
            ;;
        -h|--help)
            echo "Uso: ./install.sh [--noconfirm]"
            echo "  --noconfirm   Acepta por defecto las confirmaciones del instalador"
            exit 0
            ;;
        *)
            echo "Opción desconocida: $arg (usa --help)"
            exit 1
            ;;
    esac
done

# Colores
C_RESET="\033[0m"
C_CYAN="\033[1;36m"
C_GREEN="\033[1;32m"
C_YELLOW="\033[1;33m"
C_RED="\033[1;31m"

step() { printf "\n${C_CYAN}==> %s${C_RESET}\n" "$1"; }
ok()   { printf "${C_GREEN}✔ %s${C_RESET}\n" "$1"; }
warn() { printf "${C_YELLOW}⚠ %s${C_RESET}\n" "$1"; }
err()  { printf "${C_RED}✖ %s${C_RESET}\n" "$1" >&2; }

if [[ "${EUID}" -eq 0 ]]; then
    err "No ejecutes este script con sudo ni como root."
    echo "   Ejecútalo como tu usuario normal: ./install.sh"
    echo "   (El propio script te pedirá la contraseña de sudo cuando haga falta.)"
    exit 1
fi

TMPDIR_WORK="$(mktemp -d)"
cleanup() { rm -rf "$TMPDIR_WORK"; }
trap cleanup EXIT

backup_if_exists() {
    local target="$1"
    if [[ -e "$target" && ! -L "$target" ]]; then
        local bak="${target}.$(date +%Y%m%d_%H%M%S).bak"
        cp -a "$target" "$bak"
        warn "Backup creado: $bak"
    fi
}

printf "${C_CYAN}"
cat << 'EOF'
  ╔══════════════════════════════════════════════════════════╗
  ║     Instalador Caelestia Dots para CachyOS (AM4/AM5)     ║
  ╚══════════════════════════════════════════════════════════╝
EOF
printf "${C_RESET}"

# ------------------------------------------------------------------------------
# Paso 1: Actualizar sistema y dependencias base (tutorial)
# ------------------------------------------------------------------------------
step "Paso 1/10: Actualizando el sistema e instalando git, curl y base-devel..."
sudo pacman -Syu --needed "${PACMAN_FLAGS[@]}" git curl base-devel

# ------------------------------------------------------------------------------
# Paso 2: Detección AM4 / AM5 (microcódigo AMD y drivers Vulkan/Mesa AMD)
# ------------------------------------------------------------------------------
step "Paso 2/10: Comprobando hardware (AM4/AM5, CPU y GPU)..."
if grep -qi "AuthenticAMD" /proc/cpuinfo; then
    ok "CPU AMD detectada (Ryzen AM4/AM5): asegurando amd-ucode..."
    sudo pacman -S --needed "${PACMAN_FLAGS[@]}" amd-ucode
fi

if command -v lspci >/dev/null 2>&1; then
    GPU_INFO="$(lspci | grep -iE 'VGA|3D|Display' || true)"
    echo "$GPU_INFO"
    if echo "$GPU_INFO" | grep -qiE 'AMD|ATI|Radeon'; then
        ok "GPU/iGPU AMD detectada: asegurando mesa, vulkan-radeon y libva-mesa-driver..."
        sudo pacman -S --needed "${PACMAN_FLAGS[@]}" mesa vulkan-radeon libva-mesa-driver
    fi
    if echo "$GPU_INFO" | grep -qi 'NVIDIA'; then
        ok "GPU NVIDIA detectada (se conservan tus drivers actuales sin modificarlos)."
    fi
fi

# ------------------------------------------------------------------------------
# Paso 3: Instalar paru (tutorial: git clone aur.archlinux.org/paru.git)
# ------------------------------------------------------------------------------
step "Paso 3/10: Comprobando paru (AUR helper)..."
if ! command -v paru >/dev/null 2>&1; then
    if sudo pacman -S --needed "${PACMAN_FLAGS[@]}" paru 2>/dev/null; then
        ok "paru instalado desde los repositorios de CachyOS."
    else
        warn "Compilando paru desde el AUR (como en el tutorial)..."
        git clone --depth 1 https://aur.archlinux.org/paru.git "$TMPDIR_WORK/paru"
        (cd "$TMPDIR_WORK/paru" && makepkg -si "${PACMAN_FLAGS[@]}")
        ok "paru compilado e instalado."
    fi
else
    ok "paru ya está instalado."
fi

# ------------------------------------------------------------------------------
# Paso 4: Hyprland, SDDM, portales, fuentes y utilidades (tutorial + extras)
# ------------------------------------------------------------------------------
step "Paso 4/10: Instalando Hyprland, SDDM, portales, fuentes y utilidades..."
sudo pacman -S --needed "${PACMAN_FLAGS[@]}" \
    hyprland waybar kitty sddm \
    xdg-desktop-portal-hyprland xdg-desktop-portal-gtk \
    ttf-jetbrains-mono-nerd \
    hyprsunset ntfs-3g \
    python python-gobject gtk3 gtk-layer-shell fuzzel wl-clipboard libnotify

# Habilitar SDDM de forma segura (sin reiniciar la sesión actual)
if [[ ! -e /etc/systemd/system/display-manager.service ]]; then
    sudo systemctl enable sddm.service
    ok "SDDM habilitado como gestor de inicio de sesión."
else
    CURRENT_DM="$(basename "$(readlink -f /etc/systemd/system/display-manager.service)")"
    if [[ "$CURRENT_DM" == "sddm.service" ]]; then
        ok "SDDM ya estaba habilitado."
    elif [[ "$NOCONFIRM" -eq 1 ]]; then
        warn "Ya tienes '$CURRENT_DM' habilitado. No se fuerza el cambio en modo --noconfirm."
    else
        read -r -p "Ya tienes '$CURRENT_DM' habilitado. ¿Reemplazarlo por sddm.service? [s/N]: " REPLY
        if [[ "$REPLY" =~ ^[sSyY]$ ]]; then
            sudo systemctl enable --force sddm.service
            ok "SDDM habilitado (reemplazó a $CURRENT_DM)."
        else
            warn "Se mantiene $CURRENT_DM."
        fi
    fi
fi

# ------------------------------------------------------------------------------
# Paso 5: Instalar quickshell-git REAL del AUR (evita conflicto noctalia-qs)
# ------------------------------------------------------------------------------
step "Paso 5/10: Instalando quickshell-git desde el AUR (fix para CachyOS)..."
if pacman -Q noctalia-qs >/dev/null 2>&1; then
    warn "Se ha detectado 'noctalia-qs' (fork de CachyOS que rompe caelestia-shell 2.6+)."
    warn "Si paru pregunta por eliminar 'noctalia-qs' por conflicto, responde Sí (s/y)."
fi
paru -Sa --needed "${PARU_FLAGS[@]}" quickshell-git

# ------------------------------------------------------------------------------
# Paso 6: Instalar caelestia-cli, zen-browser-bin y ejecutar caelestia install
# ------------------------------------------------------------------------------
step "Paso 6/10: Instalando caelestia-cli, Zen Browser y Caelestia Dots..."
paru -S --needed "${PARU_FLAGS[@]}" caelestia-cli zen-browser-bin

CAELESTIA_INSTALL_ARGS=(
    --aur-helper paru
    --enable-components zen,vscodium,nvim,uwsm
)
if [[ "$NOCONFIRM" -eq 1 ]]; then
    CAELESTIA_INSTALL_ARGS+=(--noconfirm)
fi

caelestia install "${CAELESTIA_INSTALL_ARGS[@]}"

# Respaldo fiel al tutorial si faltara ~/.config/hypr/hyprland.lua
if [[ ! -f "$HOME/.config/hypr/hyprland.lua" ]]; then
    warn "No se detectó ~/.config/hypr/hyprland.lua; aplicando respaldo del tutorial..."
    git clone --depth 1 https://github.com/caelestia-dots/caelestia.git "$TMPDIR_WORK/caelestia"
    mkdir -p "$HOME/.config/hypr"
    cp -r "$TMPDIR_WORK/caelestia/hypr/." "$HOME/.config/hypr/"
    ok "Configuración base de Hyprland copiada a ~/.config/hypr/."
fi

# ------------------------------------------------------------------------------
# Paso 7: Instalar cursor Bibata-Modern-Ice (v2.0.7 oficial)
# ------------------------------------------------------------------------------
step "Paso 7/10: Instalando cursor Bibata-Modern-Ice (v2.0.7)..."
mkdir -p "$HOME/.local/share/icons/default"
curl -fsSL -L "https://github.com/ful1e5/Bibata_Cursor/releases/download/v2.0.7/Bibata-Modern-Ice.tar.xz" \
    | tar -xJ -C "$HOME/.local/share/icons"
cp "$REPO_DIR/config/icons-default/index.theme" "$HOME/.local/share/icons/default/index.theme"
gsettings set org.gnome.desktop.interface cursor-theme 'Bibata-Modern-Ice' 2>/dev/null || true
gsettings set org.gnome.desktop.interface cursor-size 24 2>/dev/null || true
ok "Cursor Bibata-Modern-Ice instalado en ~/.local/share/icons/."

# ------------------------------------------------------------------------------
# Paso 8: Instalar nwg-displays (desde GitHub en ~/.local, sin sudo)
# ------------------------------------------------------------------------------
step "Paso 8/10: Instalando nwg-displays (ajustes visuales de pantalla)..."
rm -rf "$HOME/.local/lib/nwg-displays"
git clone --depth 1 https://github.com/nwg-piotr/nwg-displays.git "$TMPDIR_WORK/nwg-displays"
mkdir -p \
    "$HOME/.local/lib/nwg-displays" \
    "$HOME/.local/bin" \
    "$HOME/.local/share/applications" \
    "$HOME/.local/share/icons/hicolor/scalable/apps"

cp -r "$TMPDIR_WORK/nwg-displays/nwg_displays" "$HOME/.local/lib/nwg-displays/"
cp "$TMPDIR_WORK/nwg-displays/nwg-displays.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/nwg-displays.svg"

cat > "$HOME/.local/bin/nwg-displays" << 'EOF'
#!/usr/bin/env bash
export PYTHONPATH="$HOME/.local/lib/nwg-displays${PYTHONPATH:+:$PYTHONPATH}"
exec python3 -m nwg_displays.main "$@"
EOF
chmod +x "$HOME/.local/bin/nwg-displays"

cat > "$HOME/.local/share/applications/nwg-displays.desktop" << EOF
[Desktop Entry]
Type=Application
Name=Pantallas (nwg-displays)
GenericName=Configuración de pantallas
Comment=Configura resolución, Hz, posición y escala de pantallas como en Windows
Exec=${HOME}/.local/bin/nwg-displays
Icon=nwg-displays
Terminal=false
Categories=Settings;DesktopSettings;GTK;
Keywords=display;monitor;screen;hdmi;pantalla;resolucion;
EOF
ok "nwg-displays instalado en ~/.local/."

# ------------------------------------------------------------------------------
# Paso 9: Scripts propios, configuración de usuario y página Pantalla en Nexus
# ------------------------------------------------------------------------------
step "Paso 9/10: Aplicando scripts y configuración personalizada de Caelestia..."
mkdir -p "$HOME/.local/bin" "$HOME/.config/caelestia" "$HOME/.config/hypr"

cp "$REPO_DIR"/bin/* "$HOME/.local/bin/"
chmod +x \
    "$HOME/.local/bin/caelestia-keybinds" \
    "$HOME/.local/bin/toggle-bluelight" \
    "$HOME/.local/bin/apply-hypr-monitors" \
    "$HOME/.local/bin/caelestia-display-mode"

for cfg in hypr-user.lua hypr-vars.lua shell.json; do
    backup_if_exists "$HOME/.config/caelestia/$cfg"
    cp "$REPO_DIR/config/caelestia/$cfg" "$HOME/.config/caelestia/$cfg"
done

# Crear monitors.conf vacío/comentado solo si no existe (AM4/AM5 autodetecta monitores)
if [[ ! -f "$HOME/.config/hypr/monitors.conf" ]]; then
    cat > "$HOME/.config/hypr/monitors.conf" << 'EOF'
# Gestionado por nwg-displays / caelestia-display-mode (Super + Shift + P)
# Si se deja vacío, Hyprland autodetecta tus pantallas con la resolución/Hz óptimos.
EOF
    ok "Creado ~/.config/hypr/monitors.conf limpio (autodetección)."
else
    ok "Se conserva tu ~/.config/hypr/monitors.conf existente."
fi

python3 "$REPO_DIR/quickshell/setup-quickshell-override.py" "$REPO_DIR/quickshell/DisplayPage.qml"

# Guardar ruta del repo y crear lanzador global de actualización
mkdir -p "$HOME/.config/caelestia-cachyos"
printf '%s\n' "$REPO_DIR" > "$HOME/.config/caelestia-cachyos/repo_path"
cat > "$HOME/.local/bin/caelestia-cachyos-update" << 'EOF'
#!/usr/bin/env bash
set -euo pipefail
REPO_PATH_FILE="$HOME/.config/caelestia-cachyos/repo_path"
if [[ ! -f "$REPO_PATH_FILE" ]]; then
    echo "No se encontró $REPO_PATH_FILE. Ejecuta ./update.sh desde la carpeta del repositorio." >&2
    exit 1
fi
exec "$(cat "$REPO_PATH_FILE")/update.sh" "$@"
EOF
chmod +x "$HOME/.local/bin/caelestia-cachyos-update"
ok "Creado actualizador ~/.local/bin/caelestia-cachyos-update."

# ------------------------------------------------------------------------------
# Paso 10: Activación en vivo (si ya estás dentro de Hyprland) y resumen
# ------------------------------------------------------------------------------
step "Paso 10/10: Finalizando..."
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    hyprctl reload >/dev/null 2>&1 || true
    hyprctl setcursor Bibata-Modern-Ice 24 >/dev/null 2>&1 || true
    if ! pgrep -x hyprsunset >/dev/null 2>&1; then
        nohup hyprsunset -t 4250 >/dev/null 2>&1 &
        disown || true
    fi
    caelestia shell -r -d >/dev/null 2>&1 || caelestia shell -d >/dev/null 2>&1 || true
    ok "Cambios aplicados en vivo en tu sesión actual de Hyprland."
else
    ok "Instalación completada. Reinicia el equipo y elige la sesión 'Hyprland' en SDDM."
fi

printf "\n${C_GREEN}¡Todo listo! Resumen de tus atajos y mejoras:${C_RESET}\n"
echo "  • Super (pulsar)      → Lanzador de apps"
echo "  • Super + W           → Zen Browser"
echo "  • Super + T           → Terminal (foot)"
echo "  • Super + K           → Menú buscable de atajos (estilo Omarchy)"
echo "  • Super + Alt + K     → Mostrar todos los paneles de Caelestia"
echo "  • Super + Alt + N     → Activar / desactivar filtro de luz azul (4250K)"
echo "  • Super + Shift + P   → Modo de pantalla / proyectar (estilo Win+P)"
echo "  • Ajustes → Pantalla  → Página nativa en Nexus + nwg-displays visual"
echo "  • Cursor              → Bibata-Modern-Ice (tamaño 24)"
echo "  • Teclado             → Distribución española (es)"
echo "  • GPU                 → Auto (compatible con AMD Radeon AM4/AM5, Ryzen iGPU y NVIDIA)"
echo "  • NTFS                → Soporte ntfs-3g instalado"
echo "  • Actualizar todo     → ./update.sh (o ~/.local/bin/caelestia-cachyos-update)"
echo ""
if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    echo "Siguiente paso: ejecuta 'reboot' para arrancar en Hyprland + Caelestia."
fi
