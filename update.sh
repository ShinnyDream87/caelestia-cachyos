#!/usr/bin/env bash
# ==============================================================================
#  Actualizador de Caelestia Dots para CachyOS (sin volver a hacer git clone)
#  - Hace git pull de este repositorio (y se re-ejecuta si update.sh cambió)
#  - Ejecuta `caelestia update`, revisa quickshell-git y actualiza nwg-displays
#  - Sincroniza scripts, configs (solo con backup si cambiaron) y Nexus
#  - Recarga Hyprland y Caelestia en vivo
# ==============================================================================

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NOCONFIRM=0
CONFIGS_ONLY=0
KEEP_USER_CONFIG=0
POST_PULL=0
ORIG_ARGS=("$@")
CAELESTIA_FLAGS=()
PARU_FLAGS=()

for arg in "$@"; do
    case "$arg" in
        --noconfirm)
            NOCONFIRM=1
            CAELESTIA_FLAGS+=(--noconfirm)
            PARU_FLAGS+=(--noconfirm)
            ;;
        --configs-only)
            CONFIGS_ONLY=1
            ;;
        --keep-user-config)
            KEEP_USER_CONFIG=1
            ;;
        --post-pull)
            POST_PULL=1
            ;;
        -h|--help)
            echo "Uso: ./update.sh [opciones]"
            echo "  --configs-only      Solo actualiza el repo y sincroniza scripts/configs/Nexus (rápido)"
            echo "  --keep-user-config  Actualiza paquetes, scripts y Nexus sin pisar tus configs en ~/.config/caelestia"
            echo "  --noconfirm         Acepta por defecto las confirmaciones de paru y caelestia update"
            exit 0
            ;;
        *)
            echo "Opción desconocida: $arg (usa --help)"
            exit 1
            ;;
    esac
done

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
    echo "   Ejecútalo como tu usuario normal: ./update.sh"
    exit 1
fi

TMPDIR_WORK="$(mktemp -d)"
cleanup() { rm -rf "$TMPDIR_WORK"; }
trap cleanup EXIT

# ------------------------------------------------------------------------------
# Fase 1: Actualizar este repositorio con git pull
# ------------------------------------------------------------------------------
if [[ "$POST_PULL" -eq 0 ]]; then
    step "Fase 1/4: Actualizando este repositorio (git pull)..."
    if [[ -d "$REPO_DIR/.git" ]] && git -C "$REPO_DIR" remote get-url origin >/dev/null 2>&1; then
        OLD_SELF_HASH="$(sha256sum "$REPO_DIR/update.sh" | awk '{print $1}')"
        STASHED=0
        if [[ -n "$(git -C "$REPO_DIR" status --porcelain)" ]]; then
            warn "Tienes cambios locales sin confirmar; guardándolos temporalmente en git stash..."
            git -C "$REPO_DIR" stash push -u -m "auto-stash before update.sh"
            STASHED=1
        fi

        if git -C "$REPO_DIR" pull --ff-only; then
            ok "Repositorio actualizado correctamente."
        else
            err "No se pudo hacer git pull --ff-only. Revisa el estado en $REPO_DIR."
            [[ "$STASHED" -eq 1 ]] && (git -C "$REPO_DIR" stash pop || warn "Revisa conflictos en git stash.")
            exit 1
        fi

        if [[ "$STASHED" -eq 1 ]]; then
            git -C "$REPO_DIR" stash pop || warn "Hubo conflictos al recuperar tus cambios; revisa 'git stash list'."
        fi

        NEW_SELF_HASH="$(sha256sum "$REPO_DIR/update.sh" | awk '{print $1}')"
        if [[ "$OLD_SELF_HASH" != "$NEW_SELF_HASH" ]]; then
            warn "update.sh se actualizó; reiniciando con la nueva versión..."
            exec "$REPO_DIR/update.sh" --post-pull "${ORIG_ARGS[@]}"
        fi
    else
        warn "No hay remoto 'origin' configurado aún; se omite git pull."
    fi
fi

# ------------------------------------------------------------------------------
# Fase 2: Actualizar Caelestia, quickshell-git y nwg-displays
# ------------------------------------------------------------------------------
if [[ "$CONFIGS_ONLY" -eq 0 ]]; then
    step "Fase 2/4: Actualizando Caelestia Dots, quickshell-git y nwg-displays..."
    if command -v caelestia >/dev/null 2>&1; then
        caelestia update --aur-helper paru "${CAELESTIA_FLAGS[@]}"
        ok "caelestia update completado."
    else
        warn "No se encontró 'caelestia'; ejecuta ./install.sh primero."
    fi

    if pacman -Q noctalia-qs >/dev/null 2>&1; then
        warn "Se detectó 'noctalia-qs'. Intentando instalar aur/quickshell-git..."
        paru -Sa --needed "${PARU_FLAGS[@]}" quickshell-git || \
            warn "No se sustituyó noctalia-qs; se reaplicará el parche Env de Quickshell igualmente."
    fi

    rm -rf "$TMPDIR_WORK/nwg-displays"
    if git clone --depth 1 https://github.com/nwg-piotr/nwg-displays.git "$TMPDIR_WORK/nwg-displays"; then
        mkdir -p "$HOME/.local/lib/nwg-displays" "$HOME/.local/share/icons/hicolor/scalable/apps"
        rm -rf "$HOME/.local/lib/nwg-displays/nwg_displays"
        cp -r "$TMPDIR_WORK/nwg-displays/nwg_displays" "$HOME/.local/lib/nwg-displays/"
        cp "$TMPDIR_WORK/nwg-displays/nwg-displays.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/nwg-displays.svg"
        ok "nwg-displays actualizado."
    else
        warn "No se pudo actualizar nwg-displays desde GitHub (se mantiene la versión actual)."
    fi
else
    step "Fase 2/4: Modo --configs-only (omitiendo actualización de paquetes)."
fi

# ------------------------------------------------------------------------------
# Fase 3: Sincronizar scripts, configs y override de Quickshell/Nexus
# ------------------------------------------------------------------------------
step "Fase 3/4: Sincronizando scripts, configs y página Pantalla en Nexus..."
mkdir -p "$HOME/.local/bin" "$HOME/.config/caelestia" "$HOME/.config/caelestia-cachyos"

cp "$REPO_DIR"/bin/* "$HOME/.local/bin/"
chmod +x \
    "$HOME/.local/bin/caelestia-keybinds" \
    "$HOME/.local/bin/toggle-bluelight" \
    "$HOME/.local/bin/apply-hypr-monitors" \
    "$HOME/.local/bin/caelestia-display-mode"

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

if [[ "$KEEP_USER_CONFIG" -eq 0 ]]; then
    for cfg in hypr-user.lua hypr-vars.lua shell.json; do
        src="$REPO_DIR/config/caelestia/$cfg"
        dst="$HOME/.config/caelestia/$cfg"
        if [[ -e "$dst" ]]; then
            if cmp -s "$src" "$dst"; then
                ok "$cfg ya está actualizado."
                continue
            fi
            bak="${dst}.$(date +%Y%m%d_%H%M%S).bak"
            cp -a "$dst" "$bak"
            warn "Backup creado: $bak"
        fi
        cp "$src" "$dst"
        ok "Actualizado $cfg."
    done
else
    warn "Modo --keep-user-config: se conservan tus archivos en ~/.config/caelestia/."
fi

python3 "$REPO_DIR/quickshell/setup-quickshell-override.py" "$REPO_DIR/quickshell/DisplayPage.qml"

# ------------------------------------------------------------------------------
# Fase 4: Recargar Hyprland y Caelestia en vivo
# ------------------------------------------------------------------------------
step "Fase 4/4: Recargando escritorio..."
if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    hyprctl reload >/dev/null 2>&1 || true
    caelestia shell -r -d >/dev/null 2>&1 || caelestia shell -d >/dev/null 2>&1 || true
    ok "Hyprland y Caelestia recargados en vivo."
else
    ok "Actualización completada. Inicia sesión en Hyprland para ver los cambios."
fi

printf "\n${C_GREEN}¡Actualización lista!${C_RESET}\n"
echo "  • Puedes lanzar esta actualización desde cualquier carpeta con:"
echo "    ~/.local/bin/caelestia-cachyos-update"
