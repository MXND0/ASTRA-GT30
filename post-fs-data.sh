#!/system/bin/sh
# ══════════════════════════════════════════════════════════════════════
#  ASTRA-GT30 — post-fs-data.sh
#  Tweaks tempranos — se ejecuta ANTES de que Android arranque
#  (sistema de archivos montado, servicios de Android aun no iniciados)
#
#  Autor: CYBERxEV0
#  Version: 1.0.0
# ══════════════════════════════════════════════════════════════════════

# ── Verificacion de dispositivo ────────────────────────────────────────
BOARD=$(getprop ro.board.platform | tr '[:upper:]' '[:lower:]')
if ! echo "$BOARD" | grep -q "mt6897"; then
    exit 0
fi

# ── Directorio de configuracion ────────────────────────────────────────
ASTRA_DIR="/data/astra_gt30"
BACKUP_DIR="$ASTRA_DIR/backup"
mkdir -p "$BACKUP_DIR"

write_safe() {
    local path="$1"
    local value="$2"
    if [ -e "$path" ]; then
        echo "$value" > "$path" 2>/dev/null
    fi
}

# ══════════════════════════════════════════════════════════════════════
#  BACKUP DE VALORES ORIGINALES DEL KERNEL
#  Guardamos los valores actuales antes de modificarlos
#  para poder restaurarlos con uninstall.sh
# ══════════════════════════════════════════════════════════════════════

# Solo hacer backup si es la primera vez (no sobreescribir backups)
if [ ! -f "$BACKUP_DIR/vm_swappiness.bak" ]; then
    # Backup de parametros VM
    cat /proc/sys/vm/swappiness > "$BACKUP_DIR/vm_swappiness.bak" 2>/dev/null
    cat /proc/sys/vm/dirty_ratio > "$BACKUP_DIR/vm_dirty_ratio.bak" 2>/dev/null
    cat /proc/sys/vm/dirty_background_ratio > "$BACKUP_DIR/vm_dirty_background_ratio.bak" 2>/dev/null
    cat /proc/sys/vm/vfs_cache_pressure > "$BACKUP_DIR/vm_vfs_cache_pressure.bak" 2>/dev/null

    # Backup de governors de CPU (los 3 clusters del MT6897)
    cat /sys/devices/system/cpu/cpufreq/policy0/scaling_governor > "$BACKUP_DIR/cpu_p0_gov.bak" 2>/dev/null
    cat /sys/devices/system/cpu/cpufreq/policy1/scaling_governor > "$BACKUP_DIR/cpu_p1_gov.bak" 2>/dev/null
    cat /sys/devices/system/cpu/cpufreq/policy2/scaling_governor > "$BACKUP_DIR/cpu_p2_gov.bak" 2>/dev/null

    # Backup de frecuencias maximas
    cat /sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq > "$BACKUP_DIR/cpu_p0_max.bak" 2>/dev/null
    cat /sys/devices/system/cpu/cpufreq/policy1/scaling_max_freq > "$BACKUP_DIR/cpu_p1_max.bak" 2>/dev/null
    cat /sys/devices/system/cpu/cpufreq/policy2/scaling_max_freq > "$BACKUP_DIR/cpu_p2_max.bak" 2>/dev/null

    # Backup de propiedades Dalvik
    getprop dalvik.vm.heapstartsize > "$BACKUP_DIR/dalvik_heapstart.bak" 2>/dev/null
    getprop dalvik.vm.heapgrowthlimit > "$BACKUP_DIR/dalvik_heapgrowth.bak" 2>/dev/null
    getprop dalvik.vm.heapsize > "$BACKUP_DIR/dalvik_heapsize.bak" 2>/dev/null
fi

# ══════════════════════════════════════════════════════════════════════
#  OPTIMIZACIONES TEMPRANAS DE DALVIK VM
#  Para 12GB RAM — heap generoso para evitar GC frecuente
# ══════════════════════════════════════════════════════════════════════

setprop dalvik.vm.heapstartsize 32m
setprop dalvik.vm.heapgrowthlimit 512m
setprop dalvik.vm.heapsize 1024m
setprop dalvik.vm.heapminfree 8m
setprop dalvik.vm.heapmaxfree 16m
setprop dalvik.vm.heaptargetutilization 0.75

# ══════════════════════════════════════════════════════════════════════
#  PROPIEDADES DE SURFACEFLINGER — configuracion temprana
#  Estas propiedades deben estar antes del arranque de SurfaceFlinger
# ══════════════════════════════════════════════════════════════════════

# Habilitar Vulkan renderer
setprop debug.renderengine.backend "threaded"

# Desactivar transacciones de tracing de SurfaceFlinger
setprop debug.sf.enable_transaction_tracing 0

# Skia tracing — desactivado para produccion
setprop debug.hwui.skia_atrace_enabled 0

# Optimizar para AMOLED (evitar over-draw)
setprop debug.egl.swapinterval 1

# ══════════════════════════════════════════════════════════════════════
#  PROPIEDADES TEMPRANAS DEL SISTEMA
# ══════════════════════════════════════════════════════════════════════

# Reducir verbosidad del kernel en produccion
write_safe /proc/sys/kernel/printk "3 3 1 7"

# Reducir uso de CPU por panic handlers
setprop debug.sf.latch_unsignaled 0

# Ext4 journal en modo writeback para mejor I/O (si aplica)
# Nota: tune2fs requiere que la particion este desmontada, lo hacemos aqui
# Si no es posible, se omite silenciosamente
tune2fs -o journal_data_writeback /dev/block/bootdevice/by-name/userdata 2>/dev/null || true
