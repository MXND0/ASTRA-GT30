#!/system/bin/sh
# ══════════════════════════════════════════════════════════════════════
#  ASTRA-GT30 — service.sh
#  Motor principal de optimizacion — se ejecuta en cada arranque
#
#  Dispositivo : Infinix GT 30 Pro (X6873)
#  SoC         : MediaTek Dimensity 8350 Ultimate (MT6897)
#  CPU         : 1x A715 @3.35GHz | 3x A715 @3.20GHz | 4x A510 @2.20GHz
#  GPU         : ARM Mali-G615 MC6 @1.4GHz
#  RAM         : 12GB LPDDR5X
#  Pantalla    : 6.78" AMOLED 1.5K 144Hz
#
#  Autor       : CYBERxEV0
#  Version     : 1.2.1
# ══════════════════════════════════════════════════════════════════════

# ── Esperar a que el sistema arranque completamente ────────────────────
until [ "$(getprop sys.boot_completed)" = "1" ]; do
    sleep 2
done
# Un poco mas de espera para que los servicios del sistema esten listos
sleep 5

# ── Verificacion de dispositivo ────────────────────────────────────────
# Solo aplicamos tweaks si es el dispositivo correcto
BOARD=$(getprop ro.board.platform | tr '[:upper:]' '[:lower:]')
MODEL=$(getprop ro.product.model)

if ! echo "$BOARD" | grep -q "mt6897"; then
    # No es el Infinix GT 30 Pro con MT6897, salir sin hacer nada
    exit 0
fi

# ── Directorio de configuracion persistente ────────────────────────────
ASTRA_DIR="/data/astra_gt30"
PROFILE_FILE="$ASTRA_DIR/active_profile"
mkdir -p "$ASTRA_DIR"

# ── Funcion auxiliar: escribir en sysfs de forma segura ───────────────
# Verifica que el archivo existe antes de escribir
write_safe() {
    local path="$1"
    local value="$2"
    if [ -e "$path" ]; then
        echo "$value" > "$path" 2>/dev/null
    fi
}

# ── Funcion auxiliar: log ─────────────────────────────────────────────
log_astra() {
    echo "[ASTRA-GT30] $1" >> "$ASTRA_DIR/astra.log" 2>/dev/null
}

log_astra "=== Boot iniciado: $(date) ==="
log_astra "Dispositivo: $MODEL | SoC: $BOARD"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 1 — KERNEL SCHEDULER
#  Optimiza como el kernel distribuye los procesos entre los cores
# ══════════════════════════════════════════════════════════════════════

# Granularidad minima de scheduling (ns) — reduce cambios de contexto
write_safe /proc/sys/kernel/sched_min_granularity_ns 3000000

# Granularidad de wakeup — balance entre latencia y eficiencia
write_safe /proc/sys/kernel/sched_wakeup_granularity_ns 500000

# Latencia maxima del scheduler
write_safe /proc/sys/kernel/sched_latency_ns 10000000

# Migracion entre CPUs — activada para aprovechar los 3 clusters
write_safe /proc/sys/kernel/sched_migration_cost_ns 500000

# Reducir overload de perf events del kernel
write_safe /proc/sys/kernel/perf_cpu_time_max_percent 5

log_astra "Scheduler del kernel configurado"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 2 — PERFILES DE CPU (MT6897 — 3 politicas)
#  policy0: 4x A510 LITTLE/Efficiency (hasta 2.20 GHz)
#  policy4: 3x A715 MID/Performance   (hasta 3.20 GHz)
#  policy7: 1x A715 PRIME/Big         (hasta 3.35 GHz)
# ══════════════════════════════════════════════════════════════════════

# Leer el perfil activo (guardado por la WebUI o action.sh)
ACTIVE_PROFILE="gaming"
if [ -f "$PROFILE_FILE" ]; then
    ACTIVE_PROFILE=$(cat "$PROFILE_FILE" 2>/dev/null)
fi

apply_cpu_profile() {
    local profile="$1"

    # Detectar automaticamente las rutas del kernel MT6897
    # El Dimensity 8350 usa policy0=LITTLE, policy4=MID, policy7=PRIME
    # (NO policy0/1/2 como otros SoCs)
    POL_LITTLE="/sys/devices/system/cpu/cpufreq/policy0/"
    POL_MID="/sys/devices/system/cpu/cpufreq/policy4/"
    POL_PRIME="/sys/devices/system/cpu/cpufreq/policy7/"

    # Fallback: si policy4/7 no existen, usar deteccion por related_cpus
    if [ ! -d "$POL_MID" ]; then
        for pol in /sys/devices/system/cpu/cpufreq/policy*/; do
            RCPUS=$(cat "${pol}related_cpus" 2>/dev/null)
            case "$RCPUS" in
                *7*) POL_PRIME="$pol" ;;
                *4*|*5*|*6*) POL_MID="$pol" ;;
                *) POL_LITTLE="$pol" ;;
            esac
        done
    fi

    case "$profile" in

        # ── Perfil: Ahorro de bateria ─────────────────────────────────
        "eco")
            write_safe "${POL_LITTLE}scaling_governor" powersave
            write_safe "${POL_MID}scaling_governor"    powersave
            write_safe "${POL_PRIME}scaling_governor"  powersave
            write_safe "${POL_LITTLE}scaling_max_freq" 1200000  # 1.2 GHz
            write_safe "${POL_MID}scaling_max_freq"    1600000  # 1.6 GHz
            write_safe "${POL_PRIME}scaling_max_freq"  1600000  # 1.6 GHz
            write_safe "${POL_LITTLE}scaling_min_freq" 576000
            write_safe "${POL_MID}scaling_min_freq"    576000
            write_safe "${POL_PRIME}scaling_min_freq"  576000
            log_astra "Perfil ECO aplicado"
            ;;

        # ── Perfil: Balance (uso diario) ──────────────────────────────
        "balance")
            write_safe "${POL_LITTLE}scaling_governor" schedutil
            write_safe "${POL_MID}scaling_governor"    schedutil
            write_safe "${POL_PRIME}scaling_governor"  schedutil
            write_safe "${POL_LITTLE}scaling_max_freq" 2000000  # 2.0 GHz
            write_safe "${POL_MID}scaling_max_freq"    2600000  # 2.6 GHz
            write_safe "${POL_PRIME}scaling_max_freq"  2800000  # 2.8 GHz
            write_safe "${POL_LITTLE}scaling_min_freq" 576000
            write_safe "${POL_MID}scaling_min_freq"    768000
            write_safe "${POL_PRIME}scaling_min_freq"  768000
            log_astra "Perfil BALANCE aplicado"
            ;;

        # ── Perfil: Gaming (gaming + diario, DEFAULT) ─────────────────
        "gaming")
            write_safe "${POL_LITTLE}scaling_governor" schedutil
            write_safe "${POL_MID}scaling_governor"    schedutil
            write_safe "${POL_PRIME}scaling_governor"  schedutil
            write_safe "${POL_LITTLE}scaling_max_freq" 2200000  # 2.2 GHz (max)
            write_safe "${POL_MID}scaling_max_freq"    3200000  # 3.2 GHz (max)
            write_safe "${POL_PRIME}scaling_max_freq"  3350000  # 3.35 GHz (max)
            write_safe "${POL_LITTLE}scaling_min_freq" 1000000  # 1.0 GHz
            write_safe "${POL_MID}scaling_min_freq"    1209600  # 1.2 GHz (valor exacto del kernel)
            write_safe "${POL_PRIME}scaling_min_freq"  1686000  # 1.68 GHz (valor exacto del kernel)
            log_astra "Perfil GAMING aplicado"
            ;;

        # ── Perfil: Maximo rendimiento ────────────────────────────────
        "max")
            write_safe "${POL_LITTLE}scaling_governor" performance
            write_safe "${POL_MID}scaling_governor"    performance
            write_safe "${POL_PRIME}scaling_governor"  performance
            write_safe "${POL_LITTLE}scaling_max_freq" 2200000  # 2.2 GHz
            write_safe "${POL_MID}scaling_max_freq"    3200000  # 3.2 GHz
            write_safe "${POL_PRIME}scaling_max_freq"  3350000  # 3.35 GHz
            write_safe "${POL_LITTLE}scaling_min_freq" 1600000  # 1.6 GHz
            write_safe "${POL_MID}scaling_min_freq"    2000000  # 2.0 GHz
            write_safe "${POL_PRIME}scaling_min_freq"  2000000  # 2.0 GHz
            log_astra "Perfil MAX aplicado"
            ;;
    esac
}

# Aplicar el perfil activo
apply_cpu_profile "$ACTIVE_PROFILE"

# Guardar perfil para la WebUI
echo "$ACTIVE_PROFILE" > "$PROFILE_FILE"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 3 — GPU: Mali-G615 MC6
#  Optimizar el devfreq governor de la GPU
# ══════════════════════════════════════════════════════════════════════

# Buscar el nodo devfreq de la GPU Mali (la ruta varia por kernel)
GPU_DEVFREQ=$(find /sys/class/devfreq -name "*mali*" -o -name "*gpu*" 2>/dev/null | head -1)

if [ -n "$GPU_DEVFREQ" ]; then
    # Usar simple_ondemand para balance gaming/bateria
    write_safe "$GPU_DEVFREQ/governor" simple_ondemand
    # Reducir el polling interval para respuesta mas rapida
    write_safe "$GPU_DEVFREQ/polling_interval" 100
    log_astra "GPU devfreq configurado: $GPU_DEVFREQ"
else
    log_astra "GPU devfreq: nodo no encontrado, omitiendo"
fi

# ══════════════════════════════════════════════════════════════════════
#  SECCION 4 — MEMORIA RAM (12GB LPDDR5X)
#  Optimizado para 12GB de RAM con uso gaming + diario
# ══════════════════════════════════════════════════════════════════════

# swappiness: reducir uso de swap, preferir RAM fisica (12GB disponibles)
write_safe /proc/sys/vm/swappiness 40

# dirty_ratio: porcentaje de RAM que puede tener datos sucios antes de escribir
write_safe /proc/sys/vm/dirty_ratio 20

# dirty_background_ratio: cuando empieza el flushing en background
write_safe /proc/sys/vm/dirty_background_ratio 5

# vfs_cache_pressure: reducir presion sobre el cache del sistema de archivos
# Valor bajo = mas cache = mejor rendimiento en apps y juegos
write_safe /proc/sys/vm/vfs_cache_pressure 50

# overcommit: permitir que los procesos pidan mas memoria de la disponible
write_safe /proc/sys/vm/overcommit_memory 1
write_safe /proc/sys/vm/overcommit_ratio 80

# min_free_kbytes: minimo de RAM libre que mantiene el kernel
# Para 12GB: ~128MB como minimo libre
write_safe /proc/sys/vm/min_free_kbytes 131072

# Compaction para reducir fragmentacion de memoria en sesiones largas
write_safe /proc/sys/vm/compaction_proactiveness 20

# extra_free_kbytes — espacio adicional para picos de demanda
write_safe /proc/sys/vm/extra_free_kbytes 65536

log_astra "RAM/VM configurada para 12GB LPDDR5X"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 4 — DISPLAY: AMOLED 144Hz
#  Metodo correcto para Infinix GT 30 Pro / XOS 15-16
# ══════════════════════════════════════════════════════════════════════

# Calcular duraciones de frame para 144Hz (igual que AIMI)
FPS=144
FRAME_NS=$((1000000000 / FPS))
APP_DUR=$((FRAME_NS * 95 / 100))
SF_DUR=$((FRAME_NS * 85 / 100))
APP_PHASE=$((-APP_DUR))
SF_PHASE=$((-SF_DUR))

# SurfaceFlinger frame pacing (calculado dinamicamente)
setprop debug.sf.early.app.duration         "$APP_DUR"
setprop debug.sf.earlyGl.app.duration       "$APP_DUR"
setprop debug.sf.high_fps.early.app.duration   "$APP_DUR"
setprop debug.sf.high_fps.earlyGl.app.duration "$APP_DUR"
setprop debug.sf.high_fps.late.app.duration    "$APP_DUR"
setprop debug.sf.late.app.duration          "$APP_DUR"

setprop debug.sf.early.sf.duration          "$SF_DUR"
setprop debug.sf.earlyGl.sf.duration        "$SF_DUR"
setprop debug.sf.high_fps.early.sf.duration    "$SF_DUR"
setprop debug.sf.high_fps.earlyGl.sf.duration  "$SF_DUR"
setprop debug.sf.high_fps.late.sf.duration     "$SF_DUR"
setprop debug.sf.late.sf.duration           "$SF_DUR"

# Phase offsets
setprop debug.sf.early_app_phase_offset_ns  "$APP_PHASE"
setprop debug.sf.earlyGl_app_phase_offset_ns "$APP_PHASE"
setprop debug.sf.late_app_phase_offset_ns   "$APP_PHASE"
setprop debug.sf.high_fps.early_app_phase_offset_ns "$APP_PHASE"
setprop debug.sf.high_fps.earlyGl_app_phase_offset_ns "$APP_PHASE"
setprop debug.sf.high_fps.late_app_phase_offset_ns "$APP_PHASE"

setprop debug.sf.early_phase_offset_ns      "$SF_PHASE"
setprop debug.sf.earlyGl_phase_offset_ns    "$SF_PHASE"
setprop debug.sf.late_phase_offset_ns       "$SF_PHASE"
setprop debug.sf.high_fps.early_phase_offset_ns "$SF_PHASE"
setprop debug.sf.high_fps.earlyGl_phase_offset_ns "$SF_PHASE"
setprop debug.sf.high_fps.late_phase_offset_ns "$SF_PHASE"

# Forzar 144Hz en XOS (Infinix) — se necesitan TODOS estos comandos
cmd display set-match-content-frame-rate-pref 2 2>/dev/null
settings put --user 0 secure match_content_frame_rate 2 2>/dev/null
settings put system min_refresh_rate      144 2>/dev/null
settings put system peak_refresh_rate     144 2>/dev/null
settings put system preferred_refresh_rate 144 2>/dev/null
settings put system min_render_frame_rate  144 2>/dev/null
settings put system peak_render_frame_rate 144 2>/dev/null
settings put system tran_refresh_mode     144 2>/dev/null  # Clave para Infinix XOS
settings put --user 0 global itel_game_refresh_mode 144 2>/dev/null
settings put --user 0 global infinix_game_network_boost 1 2>/dev/null

log_astra "Pantalla: 144Hz configurado (XOS + SurfaceFlinger)"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 4B — StarSpeed Engine + EARA Scheduler (MediaTek exclusivo)
#  Motores de rendimiento nativos del Dimensity 8350
# ══════════════════════════════════════════════════════════════════════

# StarSpeed Game Turbo — exclusivo Dimensity 8350, mejora FPS estables
setprop vendor.mtk.starspeed.enable          1
setprop persist.vendor.mtk.eara.ea_support   1  # Energy-Aware Resource Allocation
setprop vendor.mtk.eara.debounce_ns          500000
setprop vendor.perf.iop_task.affinity_setting 1

# Modo gaming termico MTK (eleva umbrales, NO los desactiva)
setprop vendor.mtk.thermal.gaming_mode       1
setprop persist.vendor.mtk.tmo.gaming        1

# Skia Vulkan para Mali-G615 (mejor render en juegos 3D)
setprop debug.renderengine.backend           skiavk
setprop debug.hwui.use_gpu_pixel_format      1
setprop persist.graphics.vulkan.disable_for_apps 0

# GPU Mali-G615: power policy coarse_demand y frecuencia minima
GPU_POWER="/sys/class/misc/mali0/device/power_policy"
GPU_MIN_FREQ="/sys/class/misc/mali0/device/devfreq/devfreq0/min_freq"
write_safe "$GPU_POWER"    coarse_demand
write_safe "$GPU_MIN_FREQ" 450000000       # 450 MHz minimo para evitar cold-starts

log_astra "StarSpeed Engine + EARA + Mali-G615 configurados"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 4C — XBOOST-AI + GT Triggers (Exclusivo Infinix GT 30 Pro)
# ══════════════════════════════════════════════════════════════════════

# XBOOST-AI: motor AI de Infinix para optimizacion de FPS por juego
setprop vendor.infinix.xboost.enable         1
settings put global xboost_game_mode          1 2>/dev/null

# GT Triggers: elevar prioridad de los gatillos fisicos del GT 30 Pro
setprop vendor.infinix.gt.trigger.priority   99
setprop debug.input.lowlatency               1

# Ultra Touch Sampling: 240Hz base / 2160Hz instantaneo
setprop vendor.touch.report_rate             240
setprop debug.sf.default_touch_timer_ms      2
setprop debug.sf.set_touch_timer_ms          2
setprop debug.touchscreen.latency.scale      1

# Scroll friction reducida
setprop view.scroll_friction                 0
setprop windowsmgr.max_events_per_sec        300

log_astra "XBOOST-AI + GT Triggers + Ultra Touch activados"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 5 — I/O: UFS 4.0
#  El Infinix GT 30 Pro usa UFS 4.0 — optimizar el scheduler de I/O
# ══════════════════════════════════════════════════════════════════════

# Para UFS 4.0, el scheduler 'none' (NCQ nativo) o 'mq-deadline' son optimos
for BLOCK in /sys/block/*/queue; do
    # Verificar si es un dispositivo UFS (sda, sdb, etc.)
    DEVICE=$(echo "$BLOCK" | sed 's|/sys/block/||;s|/queue||')
    if echo "$DEVICE" | grep -qE "^sd|^ufs"; then
        # Intentar 'none' primero (mejor para UFS 4.0)
        if echo "none" > "$BLOCK/scheduler" 2>/dev/null; then
            :
        else
            echo "mq-deadline" > "$BLOCK/scheduler" 2>/dev/null
        fi
        # Readahead: 2048KB para carga rapida de assets de juegos
        write_safe "$BLOCK/read_ahead_kb" 2048
        # No usar iosched de rotacion (UFS no es HDD)
        write_safe "$BLOCK/rotational" 0
        # Reducir nr_requests para menor latencia
        write_safe "$BLOCK/nr_requests" 64
    fi
done

log_astra "I/O scheduler optimizado para UFS 4.0"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 6 — RED Y CONECTIVIDAD
#  Mejorar latencia de red para gaming online
# ══════════════════════════════════════════════════════════════════════

# TCP congestion control: BBR para menor latencia en gaming online
if grep -q "bbr" /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null; then
    write_safe /proc/sys/net/ipv4/tcp_congestion_control bbr
    log_astra "BBR congestion control activado"
else
    write_safe /proc/sys/net/ipv4/tcp_congestion_control cubic
    log_astra "BBR no disponible, usando cubic"
fi

# Buffers de red optimizados para gaming
write_safe /proc/sys/net/core/rmem_max 16777216
write_safe /proc/sys/net/core/wmem_max 16777216
write_safe /proc/sys/net/core/rmem_default 262144
write_safe /proc/sys/net/core/wmem_default 262144

# TCP buffers
write_safe /proc/sys/net/ipv4/tcp_rmem "4096 87380 16777216"
write_safe /proc/sys/net/ipv4/tcp_wmem "4096 65536 16777216"

# Reducir tiempo de espera TCP para conexiones muertas
write_safe /proc/sys/net/ipv4/tcp_fin_timeout 30
write_safe /proc/sys/net/ipv4/tcp_keepalive_time 1200
write_safe /proc/sys/net/ipv4/tcp_keepalive_intvl 30
write_safe /proc/sys/net/ipv4/tcp_keepalive_probes 5

# Fast Open para menor latencia en nuevas conexiones
write_safe /proc/sys/net/ipv4/tcp_fastopen 3

log_astra "Red optimizada para gaming online"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 8 — SURFACEFLINGER Y GRAFICOS
#  Mejorar la fluidez del compositor grafico
# ══════════════════════════════════════════════════════════════════════

# Deshabilitar transaction tracing de SurfaceFlinger (reduce overhead)
setprop debug.sf.disable_client_composition_cache 0
setprop debug.renderengine.backend "threaded"

# Ajustar duraciones de frames para 144Hz
# SF app frame duration: ~6.9ms para 144Hz
setprop debug.sf.late.app.duration 11111111
setprop debug.sf.late.sf.duration 5555555
setprop debug.sf.early.app.duration 11111111
setprop debug.sf.early.sf.duration 5555555
setprop debug.sf.earlyGl.app.duration 11111111
setprop debug.sf.earlyGl.sf.duration 5555555

# Desactivar Skia tracing (overhead de debug)
setprop debug.hwui.skia_atrace_enabled 0
setprop debug.hwui.use_hint_manager 1

log_astra "SurfaceFlinger optimizado para 144Hz"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 9 — LOGS Y DEBUGGING
#  Desactivar logs y tracing innecesarios en produccion
# ══════════════════════════════════════════════════════════════════════

# Desactivar printk del kernel (reduce jitter de interrupciones)
write_safe /proc/sys/kernel/printk "0 0 0 0"

# Desactivar atrace de sistema
setprop persist.traced.enable 0

# Reducir logging de hwcomposer
setprop debug.hwc.otf 1

# Deshabilitar estadisticas de binder
write_safe /proc/binder/proc_state_info 0

# Limpiar estadisticas de ventanas
service call window 1 2>/dev/null

log_astra "Logging/debugging del sistema reducido"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 10 — OPTIMIZACIONES DE ANDROID
#  Propiedades del sistema para mejor rendimiento
# ══════════════════════════════════════════════════════════════════════

# Animaciones del sistema — velocidad 1.0x (natural, no desactivadas)
settings put global window_animation_scale 1.0 2>/dev/null
settings put global transition_animation_scale 1.0 2>/dev/null
settings put global animator_duration_scale 1.0 2>/dev/null

# SQLite en modo WAL para mejor rendimiento de bases de datos
setprop debug.sqlite.wal.automode 1

# Mejorar el jitter monitor de Android
setprop debug.jank_monitor.thresh 10

# Activity Manager: optimizaciones para gaming
settings put global enable_game_mode 1 2>/dev/null

# Freeform windows support
setprop persist.sys.support_multi_window 1

# Politica de API oculta
setprop persist.sys.dalvik.vm.jniopts CheckJNI=false

# Background processes: para 12GB RAM, permitir mas procesos en cache
# (evita re-arrancar apps frecuentemente)
setprop ro.sys.fw.bg_apps_limit 48
setprop ro.config.max_starting_bg 8

# Doze light: ahorro de bateria sin sacrificar apps en foreground
dumpsys deviceidle enable light 2>/dev/null

log_astra "Propiedades de Android optimizadas"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 11 — MODO GAMING PARA APPS DE TERCEROS
#  Establecer performance mode para todas las apps de juegos
# ══════════════════════════════════════════════════════════════════════

# Habilitar Game Performance mode global de Android
cmd game mode 2 2>/dev/null

# Para el framework de gaming de MediaTek/Infinix
setprop persist.mtk.mtklog.disable 1
setprop persist.vendor.mtk_perf_on 1

log_astra "Gaming mode activado para apps de terceros"

# ══════════════════════════════════════════════════════════════════════
#  SECCION 12 — DALVIK / ART RUNTIME
#  Optimizado para 12GB RAM
# ══════════════════════════════════════════════════════════════════════

setprop dalvik.vm.heapstartsize 32m
setprop dalvik.vm.heapgrowthlimit 512m
setprop dalvik.vm.heapsize 1024m
setprop dalvik.vm.heapminfree 8m
setprop dalvik.vm.heapmaxfree 16m
setprop dalvik.vm.heaptargetutilization 0.75

log_astra "Dalvik VM configurado para 12GB RAM"

# ══════════════════════════════════════════════════════════════════════
#  FIN DE service.sh
# ══════════════════════════════════════════════════════════════════════

log_astra "=== ASTRA-GT30 aplicado correctamente ==="
log_astra "Perfil activo: $ACTIVE_PROFILE"
