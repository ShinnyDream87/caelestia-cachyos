# Caelestia Dots para CachyOS (AM4 / AM5)

Instalador automático de **Caelestia Dots + Hyprland** sobre **CachyOS**, basado paso a paso en el tutorial de KaiGort ([Instalar cachyOS con caelestia dots NUEVO METODO](https://www.youtube.com/watch?v=G65EzYASihk)), con toda mi configuración personal añadida y preparado para funcionar tanto en **PCs de torre AM4/AM5** como en **portátiles**.

## Instalación rápida

Desde una instalación limpia de CachyOS (como tu usuario normal, **sin `sudo`**):

```bash
git clone https://github.com/TU_USUARIO/caelestia-cachyos.git
cd caelestia-cachyos
chmod +x install.sh
./install.sh
```

*(Opcional: `./install.sh --noconfirm` para aceptar por defecto las confirmaciones.)*

Al terminar, reinicia con `reboot` y selecciona la sesión **Hyprland** en SDDM.

## Actualización (sin volver a clonar)

Una vez instalado, no hace falta volver a hacer `git clone`. Para recibir nuevos cambios del repo, actualizar Caelestia, refrescar `nwg-displays` y reaplicar la página **Pantalla** en Nexus:

```bash
./update.sh
# o desde cualquier carpeta:
~/.local/bin/caelestia-cachyos-update
```

Opciones útiles:
- `./update.sh --configs-only`: solo hace `git pull` y sincroniza scripts, configs y Nexus en segundos (sin actualizar paquetes).
- `./update.sh --keep-user-config`: actualiza paquetes, scripts y el fix de Quickshell sin sobrescribir tus cambios propios en `~/.config/caelestia/`.
- `./update.sh --noconfirm`: acepta por defecto las confirmaciones de `paru` y `caelestia update`.

## Compatibilidad AM4 / AM5

- **CPU AMD (AM4 / AM5):** comprueba e instala `amd-ucode` si no está presente.
- **GPU AMD (Radeon / iGPU Ryzen):** comprueba e instala `mesa`, `vulkan-radeon` y `libva-mesa-driver`.
- **GPU NVIDIA:** respeta tus drivers existentes sin tocarlos.
- **Monitores en `shell.json`:** `gpuType` en modo `"Auto"` (funciona en AMD, iGPU Ryzen y NVIDIA).
- **Pantallas:** no fija resoluciones ni nombres de monitor; Hyprland autodetecta tus `DP-*` / `HDMI-*` / `eDP-*` y puedes configurarlos en **Ajustes → Pantalla**, con **`Super + Shift + P`** o en **`nwg-displays`**.
- **Sin rutas fijas:** todo usa `$HOME`, así que funciona con cualquier nombre de usuario.

## Qué incluye además del tutorial

| Función | Atajo / Ubicación | Detalles |
|---|---|---|
| **Fix CachyOS `quickshell-git`** | Automático | Instala `aur/quickshell-git` en vez de `cachyos/noctalia-qs` (y mantiene compatibilidad `Env` en `shell.qml`) |
| **Navegador Zen** | `Super + W` | Configurado en `~/.config/caelestia/hypr-vars.lua` |
| **Menú de atajos (estilo Omarchy)** | `Super + K` | Menú buscable en `fuzzel` que lee tus atajos reales (mueve `showall` de Caelestia a `Super + Alt + K`) |
| **Filtro de luz azul permanente** | `Super + Alt + N` | `hyprsunset -t 4250` en autoarranque + interruptor rápido con notificación |
| **Ajustes de Pantalla (estilo Windows)** | `Super + Shift + P` / Ajustes → Pantalla | Página nativa en Caelestia Nexus + `nwg-displays` instalado en `~/.local` + persistencia en Lua para Hyprland 0.57+ |
| **Cursor** | Automático | `Bibata-Modern-Ice` (`v2.0.7`) en Hyprland, GTK (`gsettings`) y fallback Xcursor |
| **Teclado y sistema** | Automático | Distribución `es`, soporte `ntfs-3g`, `paru`, `sddm` |

## Estructura del repositorio

```text
.
├── install.sh                         # Instalador principal (10 pasos)
├── update.sh                          # Actualizador (git pull + caelestia update + Nexus)
├── bin/
│   ├── caelestia-keybinds             # Menú buscable de atajos (Super + K)
│   ├── toggle-bluelight               # Interruptor hyprsunset 4250K (Super + Alt + N)
│   ├── apply-hypr-monitors            # Aplica monitors.conf con hyprctl eval (Lua)
│   └── caelestia-display-mode         # Menú rápido de proyección (Super + Shift + P)
├── config/
│   ├── caelestia/
│   │   ├── hypr-vars.lua              # Zen Browser, Bibata-Modern-Ice, atajos
│   │   ├── hypr-user.lua              # Autoarranque, kb_layout es, monitors.conf, binds
│   │   └── shell.json                 # Config de Caelestia con gpuType: Auto
│   └── icons-default/index.theme      # Fallback Xcursor a Bibata-Modern-Ice
└── quickshell/
    ├── DisplayPage.qml                # Página nativa "Pantalla" para Nexus
    └── setup-quickshell-override.py   # Patcher compatible con caelestia-shell 2.5 y 2.6+
```

## Créditos

- Tutorial base: [KaiGort](https://www.youtube.com/watch?v=G65EzYASihk)
- [caelestia-dots](https://github.com/caelestia-dots)
- [nwg-displays](https://github.com/nwg-piotr/nwg-displays) (MIT)
- [Bibata Cursor](https://github.com/ful1e5/Bibata_Cursor) (GPL-3.0)
