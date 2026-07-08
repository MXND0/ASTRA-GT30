#!/system/bin/sh
# ══════════════════════════════════════════════════════════════════════
#  ASTRA-GT30 — uninstall.sh
#  Desinstalacion limpia — restaura todos los valores originales
#
#  Autor: CYBERxEV0
#  Version: 1.0.0
# ══════════════════════════════════════════════════════════════════════

ASTRA_DIR="/data/astra_gt30"
BACKUP_DIR="$ASTRA_DIR/backup"

restore_value() {
    local backup_file="$1"
    local target_path="$2"
    if [ -f "$backup_file" ] && [ -e "$target_path" ]; then
        cat "$backup_file" > "$target_path" 2>/dev/null
    fi
}

# ── Restaurar governors y frecuencias de CPU ─────────────────────────
restore_value "$BACKUP_DIR/cpu_p0_gov.bak" /sys/devices/system/cpu/cpufreq/policy0/scaling_governor
restore_value "$BACKUP_DIR/cpu_p1_gov.bak" /sys/devices/system/cpu/cpufreq/policy1/scaling_governor
restore_value "$BACKUP_DIR/cpu_p2_gov.bak" /sys/devices/system/cpu/cpufreq/policy2/scaling_governor
restore_value "$BACKUP_DIR/cpu_p0_max.bak" /sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq
restore_value "$BACKUP_DIR/cpu_p1_max.bak" /sys/devices/system/cpu/cpufreq/policy1/scaling_max_freq
restore_value "$BACKUP_DIR/cpu_p2_max.bak" /sys/devices/system/cpu/cpufreq/policy2/scaling_max_freq

# ── Restaurar parametros VM ───────────────────────────────────────────
restore_value "$BACKUP_DIR/vm_swappiness.bak"            /proc/sys/vm/swappiness
restore_value "$BACKUP_DIR/vm_dirty_ratio.bak"           /proc/sys/vm/dirty_ratio
restore_value "$BACKUP_DIR/vm_dirty_background_ratio.bak" /proc/sys/vm/dirty_background_ratio
restore_value "$BACKUP_DIR/vm_vfs_cache_pressure.bak"    /proc/sys/vm/vfs_cache_pressure

# ── Restaurar propiedades Dalvik ──────────────────────────────────────
if [ -f "$BACKUP_DIR/dalvik_heapstart.bak" ]; then
    setprop dalvik.vm.heapstartsize "$(cat "$BACKUP_DIR/dalvik_heapstart.bak")"
fi
if [ -f "$BACKUP_DIR/dalvik_heapgrowth.bak" ]; then
    setprop dalvik.vm.heapgrowthlimit "$(cat "$BACKUP_DIR/dalvik_heapgrowth.bak")"
fi
if [ -f "$BACKUP_DIR/dalvik_heapsize.bak" ]; then
    setprop dalvik.vm.heapsize "$(cat "$BACKUP_DIR/dalvik_heapsize.bak")"
fi

# ── Restaurar printk al nivel informativo normal ─────────────────────
echo "4 4 1 7" > /proc/sys/kernel/printk 2>/dev/null

# ── Restaurar animaciones del sistema ────────────────────────────────
settings put global window_animation_scale 1.0 2>/dev/null
settings put global transition_animation_scale 1.0 2>/dev/null
settings put global animator_duration_scale 1.0 2>/dev/null

# ── Restaurar modo gaming de Android ─────────────────────────────────
settings put global enable_game_mode 0 2>/dev/null

# ── Limpiar directorio de configuracion de ASTRA-GT30 ────────────────
rm -rf "$ASTRA_DIR"

# Log final
echo "[ASTRA-GT30] Desinstalado correctamente — $(date)" > /tmp/astra_uninstall.log
