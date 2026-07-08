#!/system/bin/sh
# ══════════════════════════════════════════════════════════════════════
#  ASTRA-GT30 — customize.sh
#  Script de instalacion — se ejecuta durante el flash en AxManager
#
#  Autor: CYBERxEV0
#  Version: 1.0.0
# ══════════════════════════════════════════════════════════════════════

# ── Banner de instalacion ──────────────────────────────────────────────
ui_print " "
ui_print "  ╔══════════════════════════════════════╗"
ui_print "  ║                                      ║"
ui_print "  ║   ██████╗  ASTRA-GT30               ║"
ui_print "  ║   ██╔══██╗ by CYBERxEV0             ║"
ui_print "  ║   ███████║ v1.2.1                   ║"
ui_print "  ║   ██╔══██║ Infinix GT 30 Pro        ║"
ui_print "  ║   ██║  ██║ MT6897 Optimized         ║"
ui_print "  ║   ╚═╝  ╚═╝                          ║"
ui_print "  ║                                      ║"
ui_print "  ╚══════════════════════════════════════╝"
ui_print " "
ui_print "  [*] Iniciando verificacion..."
ui_print " "

# ── Verificacion 1: Modelo del dispositivo ────────────────────────────
MODEL=$(getprop ro.product.model)
BOARD=$(getprop ro.board.platform | tr '[:upper:]' '[:lower:]')

ui_print "  [i] Dispositivo detectado: $MODEL"
ui_print "  [i] SoC: $BOARD"

# Verificar que es el dispositivo correcto
if ! echo "$BOARD" | grep -q "mt6897"; then
    ui_print " "
    ui_print "  [!] ERROR: Dispositivo incompatible"
    ui_print "  [!] Este modulo es exclusivo para:"
    ui_print "  [!]   Infinix GT 30 Pro (MT6897)"
    ui_print "  [!] Tu dispositivo: $MODEL ($BOARD)"
    ui_print " "
    abort "  [X] INSTALACION CANCELADA — Dispositivo no compatible"
fi

ui_print "  [✓] Dispositivo compatible: Infinix GT 30 Pro"

# ── Verificacion 2: Version de Android ───────────────────────────────
ANDROID_VER=$(getprop ro.build.version.sdk)
if [ "$ANDROID_VER" -lt 34 ] 2>/dev/null; then
    ui_print "  [!] ADVERTENCIA: Android SDK $ANDROID_VER detectado"
    ui_print "  [!] Se recomienda Android 14 (SDK 34) o superior"
else
    ui_print "  [✓] Android SDK $ANDROID_VER — Compatible"
fi

# ── Verificacion 3: RAM disponible ───────────────────────────────────
TOTAL_RAM=$(grep MemTotal /proc/meminfo | awk '{print $2}')
RAM_GB=$((TOTAL_RAM / 1024 / 1024))
ui_print "  [i] RAM detectada: ~${RAM_GB}GB"

if [ "$RAM_GB" -ge 10 ]; then
    ui_print "  [✓] Configuracion 12GB activada (heap optimizado)"
else
    ui_print "  [i] Configuracion estandar de RAM aplicada"
fi

ui_print " "
ui_print "  [*] Instalando archivos..."

# ── Detección Inteligente de Entorno ─────────────────────────────────
ENVIRONMENT="OTHER"
USE_SKIPMOUNT=false
ui_print "  [*] Detectando entorno de instalacion..."
if [ "$AXERON" = "true" ]; then
    ENVIRONMENT="AXERON"
    ui_print "  [i] Entorno: AxManager (Rootless)"
    USE_SKIPMOUNT=true
elif [ "$(id | grep -c root)" -gt 0 ]; then
    if [ -d "/data/adb/ksu" ]; then
        ENVIRONMENT="KSU"
        ui_print "  [i] Entorno: KernelSU"
        USE_SKIPMOUNT=true
    elif [ -d "/data/adb/ap" ]; then
        ENVIRONMENT="APATCH"
        ui_print "  [i] Entorno: APatch"
        USE_SKIPMOUNT=true
    else
        ENVIRONMENT="MAGISK"
        ui_print "  [i] Entorno: Magisk / Root estandar"
    fi
else
    ui_print "  [i] Entorno: Desconocido"
fi

if [ "$USE_SKIPMOUNT" = "true" ]; then
    touch "$MODPATH/skip_mount" 2>/dev/null
    ui_print "  [i] skip_mount creado para entorno systemless"
fi
ui_print " "

# ── Crear directorio de configuracion persistente ────────────────────
mkdir -p /data/astra_gt30
mkdir -p /data/astra_gt30/backup

# Establecer perfil por defecto: gaming
echo "gaming" > /data/astra_gt30/active_profile

# Dar permisos correctos a los scripts
set_perm "$MODPATH/service.sh"       root root 0755
set_perm "$MODPATH/post-fs-data.sh"  root root 0755
set_perm "$MODPATH/action.sh"        root root 0755
set_perm "$MODPATH/uninstall.sh"     root root 0755

# Dar permisos a la WebUI
set_perm_recursive "$MODPATH/webroot" root root 0755 0644

ui_print "  [✓] Scripts instalados correctamente"
ui_print "  [✓] WebUI disponible en AxManager"
ui_print "  [✓] Perfil inicial: GAMING"
ui_print " "
ui_print "  ═══════════════════════════════════════"
ui_print "  ASTRA-GT30 instalado exitosamente"
ui_print "  Reinicia el dispositivo para aplicar"
ui_print "  los cambios. La WebUI esta disponible"
ui_print "  desde el menu de Plugins en AxManager."
ui_print "  ═══════════════════════════════════════"
ui_print " "
