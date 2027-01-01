# Hyprland Dotfiles v2

|-Material You / Material Expressive-|

Configuración personal de **Hyprland** para **Arch Linux / CachyOS**, centrada en **Quickshell** (con `NotificationServer` nativo sin `swaync`), **Waybar** y sincronización dinámica de colores con **Matugen**.

---

## Novedades actuales
- **Notificaciones y control en Quickshell (`NotificationCenter.qml`):** control exclusivo de `org.freedesktop.Notifications` (sin `swaync`), popups flotantes con badges en galleta y barra de vida de 5 s, toggle de *Do not Disturb*, volumen asimétrico y reproductor MPRIS con onda dinámica.
- **Sincronización con Matugen:** lectura de `theme.conf` (`FileView` + `parseThemeConf`) para alinear paneles, bordes y acentos, más estado JSON en `$XDG_RUNTIME_DIR/qs-notif-state.json` para Waybar.
- **Estética Expressive:** widgets, dashboard y cajón lateral unificados bajo una misma identidad visual.

---

## Capturas de pantalla

### Widgets de Quickshell - Panel - Reloj - Clima
<img width="896" height="1200" alt="Collage-widgets" src="./Screenshots/Collage-widgets.png" />

### Barra de estado
<img width="896" height="1200" alt="Waybar" src="./Screenshots/Waybar.png" />

### Centro de control y notificaciones (Quickshell)
<img width="419" height="735" alt="NotificationCenter" src="./Screenshots/NotificationCenter.png" />

### Launcher de apps (Fuzzel)
<img width="1600" height="900" alt="Fuzzel" src="./Screenshots/Fuzzel.png" />

### Pantalla de bloqueo (Quickshell)
<img width="1600" height="900" alt="Lockscreen" src="./Screenshots/LockScreen.png" />

### Power Menu (Quickshell)
<img width="1600" height="900" alt="Powermenu" src="./Screenshots/PowerMenu.png" />

### SDDM (Quickshell)
<img width="1600" height="900" alt="SDDM" src="./Screenshots/Sddm.png" />

---

## Componentes y Aplicaciones

| Aplicación | Función | Ruta en el repositorio |
| :--- | :--- | :--- |
| **Hyprland** | Compositor Wayland | `.config/hypr/` |
| **Quickshell** | Centro de control, popups, MPRIS y widgets | `.config/quickshell/` |
| **Waybar** | Barra de estado principal | `.config/waybar/` |
| **Fuzzel** | Lanzador de aplicaciones | `.config/fuzzel/` |
| **Kitty** | Emulador de terminal | `.config/kitty/` |
| **Fish** | Shell interactiva | `.config/fish/` |
| **Fastfetch** | Información del sistema en terminal | `.config/fastfetch/` |
| **Btop** | Monitor de recursos del sistema | `.config/btop/` |
| **Cava** | Visualizador de audio en terminal | `.config/cava/` |
| **Thunar & Yazi** | Gestores de archivos (gráfico y terminal) | `.config/Thunar/`, `.config/yazi/` |
| **GTK & Fuentes** | Temas GTK 3/4 y tipografías | `.config/gtk-3.0/`, `.config/gtk-4.0/`, `.config/fonts/` |

---

## Estructura del Repositorio

```text
Hyprland-dotfiles-v2/
├── .config/
│   ├── Thunar/
│   ├── btop/
│   ├── cava/
│   ├── fastfetch/
│   ├── fish/
│   ├── fonts/
│   ├── fuzzel/
│   ├── gtk-3.0/
│   ├── gtk-4.0/
│   ├── hypr/
│   ├── kitty/
│   ├── quickshell/
│   ├── waybar/
│   └── yazi/
├── scripts/          # Scripts personales (se instalan en ~/.local/bin)
└── install.sh        # Script de instalación automática y respaldo


## Instalación

	git clone [https://github.com/srluis2080-netizen/Hyprland-dotfiles-v2](https://github.com/srluis2080-netizen/Hyprland-dotfiles-v2)
cp -r Hyprland-dotfiles-v2/.config/* ~/.config/
