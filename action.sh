#!/system/bin/sh
# ══════════════════════════════════════════════════════════════════════
#  ASTRA-GT30 — action.sh
#  Accion bajo demanda — ejecutado al presionar el boton de Accion
#  en AxManager, o desde la WebUI
#
#  Autor: CYBERxEV0
#  Version: 1.0.0
# ══════════════════════════════════════════════════════════════════════

ASTRA_DIR="/data/astra_gt30"
LOG_FILE="$ASTRA_DIR/action.log"
PROFILE_FILE="$ASTRA_DIR/active_profile"

write_safe() {
    [ -e "$1" ] && echo "$2" > "$1" 2>/dev/null
}

log_action() {
    echo "[ACTION] $(date '+%H:%M:%S') — $1" >> "$LOG_FILE"
}

log_action "=== Accion manual iniciada ==="

# ══════════════════════════════════════════════════════════════════════
#  PASO 1 — LIMPIEZA PROFUNDA DE RAM
#  Mas agresiva que el drop_caches normal
# ══════════════════════════════════════════════════════════════════════

# Sincronizar datos pendientes al disco
sync

# Limpiar caches: pagecache, dentries e inodes (echo 3)
sysctl -w vm.drop_caches=3 2>/dev/null

# Compactar memoria para reducir fragmentacion
write_safe /proc/sys/vm/compact_memory 1

log_action "RAM limpiada y compactada"

# ══════════════════════════════════════════════════════════════════════
#  PASO 2 — TRIM DEL ALMACENAMIENTO UFS 4.0
#  Libera bloques no usados del almacenamiento para mejor rendimiento
# ══════════════════════════════════════════════════════════════════════

# fstrim en las particiones principales
fstrim -v /data 2>/dev/null
fstrim -v /cache 2>/dev/null
fstrim -v /system 2>/dev/null

log_action "TRIM completado en particiones principales"

# ══════════════════════════════════════════════════════════════════════
#  PASO 3 — KILL DE PROCESOS PESADOS EN BACKGROUND
#  Detecta los procesos no esenciales que mas CPU consumen
#  (excluye procesos del sistema y del propio AxManager)
# ══════════════════════════════════════════════════════════════════════

# Lista de procesos del sistema que NO deben eliminarse
WHITELIST="system|root|shell|zygote|surfaceflinger|mediaserver|inputflinger|init|logd|servicemanager|vold|lmkd|oom|axeron|astra"

# Obtener los top procesos de CPU no esenciales (via top)
# Los matamos si usan mas del 5% de CPU y no estan en whitelist
top -b -n 1 -d 1 2>/dev/null | awk 'NR>7 {print $1, $10}' | while read PID CPU; do
    # Convertir CPU a numero entero
    CPU_INT=$(echo "$CPU" | cut -d'.' -f1)
    if [ "${CPU_INT:-0}" -gt 5 ] 2>/dev/null; then
        PROC_NAME=$(cat /proc/$PID/cmdline 2>/dev/null | tr '\0' ' ' | cut -d' ' -f1)
        if [ -n "$PROC_NAME" ]; then
            if ! echo "$PROC_NAME" | grep -qE "$WHITELIST"; then
                kill -9 "$PID" 2>/dev/null
                log_action "Proceso eliminado: $PROC_NAME (PID:$PID, CPU:$CPU%)"
            fi
        fi
    fi
done

# ══════════════════════════════════════════════════════════════════════
#  PASO 4 — RE-APLICAR PERFIL ACTIVO
#  En caso de que el sistema haya restablecido algun valor
# ══════════════════════════════════════════════════════════════════════

ACTIVE_PROFILE="gaming"
[ -f "$PROFILE_FILE" ] && ACTIVE_PROFILE=$(cat "$PROFILE_FILE")

# Re-aplicar el perfil de CPU
case "$ACTIVE_PROFILE" in
    "eco")
        write_safe /sys/devices/system/cpu/cpufreq/policy0/scaling_governor powersave
        write_safe /sys/devices/system/cpu/cpufreq/policy1/scaling_governor powersave
        write_safe /sys/devices/system/cpu/cpufreq/policy2/scaling_governor powersave
        ;;
    "balance")
        write_safe /sys/devices/system/cpu/cpufreq/policy0/scaling_governor schedutil
        write_safe /sys/devices/system/cpu/cpufreq/policy1/scaling_governor schedutil
        write_safe /sys/devices/system/cpu/cpufreq/policy2/scaling_governor schedutil
        ;;
    "gaming"|"max")
        write_safe /sys/devices/system/cpu/cpufreq/policy0/scaling_governor schedutil
        write_safe /sys/devices/system/cpu/cpufreq/policy1/scaling_governor schedutil
        write_safe /sys/devices/system/cpu/cpufreq/policy2/scaling_governor schedutil
        write_safe /sys/devices/system/cpu/cpufreq/policy2/scaling_max_freq 3350000
        ;;
esac

# Re-aplicar swappiness y red
sysctl -w vm.swappiness=40 2>/dev/null
sysctl -w net.core.rmem_max=16777216 2>/dev/null

log_action "Perfil '$ACTIVE_PROFILE' re-aplicado"

# ══════════════════════════════════════════════════════════════════════
#  PASO 5 — REPORTE DE ESTADO
#  Guardar estado actual para que la WebUI lo lea
# ══════════════════════════════════════════════════════════════════════

STATUS_FILE="$ASTRA_DIR/last_action_status"
{
    echo "timestamp=$(date '+%Y-%m-%d %H:%M:%S')"
    echo "profile=$ACTIVE_PROFILE"
    echo "swappiness=$(cat /proc/sys/vm/swappiness 2>/dev/null)"
    echo "cpu_p0_gov=$(cat /sys/devices/system/cpu/cpufreq/policy0/scaling_governor 2>/dev/null)"
    echo "cpu_p1_gov=$(cat /sys/devices/system/cpu/cpufreq/policy1/scaling_governor 2>/dev/null)"
    echo "cpu_p2_gov=$(cat /sys/devices/system/cpu/cpufreq/policy2/scaling_governor 2>/dev/null)"
    echo "cpu_p0_freq=$(cat /sys/devices/system/cpu/cpufreq/policy0/scaling_cur_freq 2>/dev/null)"
    echo "cpu_p1_freq=$(cat /sys/devices/system/cpu/cpufreq/policy1/scaling_cur_freq 2>/dev/null)"
    echo "cpu_p2_freq=$(cat /sys/devices/system/cpu/cpufreq/policy2/scaling_cur_freq 2>/dev/null)"
} > "$STATUS_FILE"

log_action "=== Accion completada exitosamente ==="
