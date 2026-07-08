// ══════════════════════════════════════════════════════════════════
//  ASTRA-GT30 — main.js
//  Lógica de la WebUI — comunicación con el kernel vía kernelsu SDK
//  Autor: CYBERxEV0 | Versión: 1.2.1
// ══════════════════════════════════════════════════════════════════

import { exec, toast } from 'https://cdn.jsdelivr.net/npm/kernelsu@1.0.6/+esm';

// ── Rutas de CPU correctas para MT6897 (Dimensity 8350) ──────────────
// El kernel del GT 30 Pro expone los clusters en policy0, policy4, policy7
// NO en policy0/1/2 como en otros SoCs.
const CPU_POLICIES = {
    p0: 'policy0',   // 4x Cortex-A510 LITTLE  @ 2.20 GHz (Efficiency)
    p1: 'policy4',   // 3x Cortex-A715 MID     @ 3.20 GHz (Performance)
    p2: 'policy7',   // 1x Cortex-A715 PRIME   @ 3.35 GHz (Big/Prime)
};

const CPU_MAX = {
    p0: 2200000,   // LITTLE max 2.2 GHz
    p1: 3200000,   // MID    max 3.2 GHz
    p2: 3350000,   // PRIME  max 3.35 GHz
};

// ── Directorio de configuración del módulo ───────────────────────────
const ASTRA_DIR = '/data/astra_gt30';

// ══════════════════════════════════════════════════════════════════
//  SISTEMA DE LOGS (Terminal en la WebUI)
// ══════════════════════════════════════════════════════════════════
const terminalEl = document.getElementById('terminal');

function log(msg, type = 'default') {
    const line = document.createElement('span');
    line.className = `term-line ${type}`;
    const ts = new Date().toLocaleTimeString('es-MX', { hour12: false });
    line.textContent = `[${ts}] ${msg}`;
    terminalEl.appendChild(line);
    terminalEl.scrollTop = terminalEl.scrollHeight;
    // Limitar a 50 líneas
    while (terminalEl.children.length > 50) {
        terminalEl.removeChild(terminalEl.firstChild);
    }
}

window.clearLog = () => {
    terminalEl.innerHTML = '';
    log('Terminal limpiado.', 'info');
};

// ══════════════════════════════════════════════════════════════════
//  NOTIFICACIÓN TOAST NATIVA
// ══════════════════════════════════════════════════════════════════
function notify(msg, isError = false) {
    // Toast nativo de kernelsu
    toast(isError ? `❌ ${msg}` : `✦ ${msg}`);
    // Log en terminal
    log(msg, isError ? 'error' : 'info');
}

// ══════════════════════════════════════════════════════════════════
//  PERSISTENCIA JSON (v1.2.0)
// ══════════════════════════════════════════════════════════════════
async function saveConfig() {
    const conf = {};
    for (let i = 0; i < localStorage.length; i++) {
        const key = localStorage.key(i);
        if (key.startsWith('astra_')) {
            conf[key] = localStorage.getItem(key);
        }
    }
    // Escribir el JSON de forma segura
    await exec(`echo '${JSON.stringify(conf)}' > ${ASTRA_DIR}/config.json`);
}

async function loadConfig() {
    try {
        const res = await exec(`cat ${ASTRA_DIR}/config.json`);
        if (res.stdout && res.stdout.includes('{')) {
            const conf = JSON.parse(res.stdout);
            for (const key in conf) {
                localStorage.setItem(key, conf[key]);
            }
            log('Configuración JSON cargada ✓', 'info');
        }
    } catch (e) {
        log('Nueva instalación: creando config.json...', 'info');
    }
}

// ══════════════════════════════════════════════════════════════════
//  PATRÓN 1 — TOGGLE ON/OFF
//  Ejecuta cmdOn si el toggle está activado, cmdOff si no
// ══════════════════════════════════════════════════════════════════
window.runTweak = async (id, cmdOn, cmdOff) => {
    const el = document.getElementById(id);
    if (!el) return;
    const isOn = el.checked;
    log(`${id}: aplicando ${isOn ? 'ON' : 'OFF'}...`);
    try {
        await exec(isOn ? cmdOn : cmdOff);
        // Guardar estado
        localStorage.setItem(`astra_${id}`, isOn);
        await saveConfig();
        notify(`${id}: ${isOn ? 'ACTIVADO' : 'DESACTIVADO'}`);
    } catch (e) {
        // Revertir el toggle si el comando falla
        el.checked = !isOn;
        notify(`Error en ${id}: ${e.message || 'Sin acceso root'}`, true);
    }
};

// ══════════════════════════════════════════════════════════════════
//  PATRÓN 2 — PERFILES DE RENDIMIENTO (botones exclusivos)
// ══════════════════════════════════════════════════════════════════
window.setProfile = async (type) => {
    // Desactivar todos los botones visualmente
    document.querySelectorAll('.profile-btn').forEach(b => b.classList.remove('active'));
    // Activar el seleccionado
    const activeBtn = document.getElementById(`p-${type}`);
    if (activeBtn) activeBtn.classList.add('active');

    log(`Aplicando perfil: ${type.toUpperCase()}...`);

    // Comandos por perfil — MT6897 con 3 clusters
    const profiles = {
        eco: [
            'echo powersave > /sys/devices/system/cpu/cpufreq/policy0/scaling_governor',
            'echo powersave > /sys/devices/system/cpu/cpufreq/policy1/scaling_governor',
            'echo powersave > /sys/devices/system/cpu/cpufreq/policy2/scaling_governor',
            'echo 1200000 > /sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq',
            'echo 1600000 > /sys/devices/system/cpu/cpufreq/policy1/scaling_max_freq',
            'echo 1600000 > /sys/devices/system/cpu/cpufreq/policy2/scaling_max_freq',
            'sysctl -w vm.swappiness=80',
        ].join('; '),

        balance: [
            'echo schedutil > /sys/devices/system/cpu/cpufreq/policy0/scaling_governor',
            'echo schedutil > /sys/devices/system/cpu/cpufreq/policy1/scaling_governor',
            'echo schedutil > /sys/devices/system/cpu/cpufreq/policy2/scaling_governor',
            'echo 2000000 > /sys/devices/system/cpu/cpufreq/policy0/scaling_max_freq',
            'echo 2600000 > /sys/devices/system/cpu/cpufreq/policy1/scaling_max_freq',
            'echo 2800000 > /sys/devices/system/cpu/cpufreq/policy2/scaling_max_freq',
            'sysctl -w vm.swappiness=40',
        ].join('; '),

        gaming: [
            // Rutas correctas MT6897: policy0=LITTLE, policy4=MID, policy7=PRIME
            `echo schedutil > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p0}/scaling_governor`,
            `echo schedutil > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p1}/scaling_governor`,
            `echo schedutil > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p2}/scaling_governor`,
            `echo 2200000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p0}/scaling_max_freq`,
            `echo 3200000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p1}/scaling_max_freq`,
            `echo 3350000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p2}/scaling_max_freq`,
            `echo 1000000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p0}/scaling_min_freq`,
            `echo 1209600 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p1}/scaling_min_freq`,
            `echo 1686000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p2}/scaling_min_freq`,
            'sysctl -w vm.swappiness=40',
        ].join('; '),

        max: [
            `echo performance > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p0}/scaling_governor`,
            `echo performance > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p1}/scaling_governor`,
            `echo performance > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p2}/scaling_governor`,
            `echo 2200000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p0}/scaling_max_freq`,
            `echo 3200000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p1}/scaling_max_freq`,
            `echo 3350000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p2}/scaling_max_freq`,
            `echo 1600000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p0}/scaling_min_freq`,
            `echo 2000000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p1}/scaling_min_freq`,
            `echo 2000000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p2}/scaling_min_freq`,
            'sysctl -w vm.swappiness=20',
        ].join('; '),

        draco: [
            // Bypass Térmico Extremo y Máximo Rendimiento Absoluto
            'stop thermald; stop mi_thermald; stop thermal-engine',
            `echo performance > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p0}/scaling_governor`,
            `echo performance > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p1}/scaling_governor`,
            `echo performance > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p2}/scaling_governor`,
            `echo 2200000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p0}/scaling_max_freq`,
            `echo 3200000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p1}/scaling_max_freq`,
            `echo 3350000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p2}/scaling_max_freq`,
            `echo 2200000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p0}/scaling_min_freq`,
            `echo 3200000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p1}/scaling_min_freq`,
            `echo 3350000 > /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p2}/scaling_min_freq`,
            'echo 0 > /sys/class/thermal/thermal_message/sconfig',
            'sysctl -w vm.swappiness=10',
        ].join('; '),
    };

    try {
        await exec(profiles[type] || profiles.gaming);
        // Guardar perfil activo
        await exec(`echo ${type} > ${ASTRA_DIR}/active_profile`).catch(() => {});
        localStorage.setItem('astra_profile', type);
        await saveConfig();
        notify(`Perfil ${type.toUpperCase()} aplicado ✓`);
    } catch (e) {
        // Revertir UI si falla
        document.querySelectorAll('.profile-btn').forEach(b => b.classList.remove('active'));
        const prev = localStorage.getItem('astra_profile') || 'gaming';
        document.getElementById(`p-${prev}`)?.classList.add('active');
        notify(`Error al aplicar perfil: ${e.message || 'Sin permisos'}`, true);
    }
};

// ══════════════════════════════════════════════════════════════════
//  PATRÓN 2.5 — FPS LIMITER (Hardware Level)
// ══════════════════════════════════════════════════════════════════
window.setFps = async (fps) => {
    document.querySelectorAll('.fps-btn').forEach(b => b.classList.remove('active'));
    const activeBtn = document.getElementById(`fps-${fps}`);
    if (activeBtn) activeBtn.classList.add('active');

    log(`Aplicando FPS Limiter: ${fps}Hz...`);
    // Comandos de XOS/Infinix para forzar la tasa de refresco a nivel de hardware
    const cmd = `settings put system peak_refresh_rate ${fps}; settings put system min_refresh_rate ${fps}; settings put system preferred_refresh_rate ${fps}; settings put system tran_refresh_mode ${fps}; settings put --user 0 global itel_game_refresh_mode ${fps}`;

    try {
        await exec(cmd);
        localStorage.setItem('astra_fps', fps);
        await saveConfig();
        notify(`FPS forzado a ${fps}Hz ✓`);
    } catch (e) {
        // Revertir UI
        document.querySelectorAll('.fps-btn').forEach(b => b.classList.remove('active'));
        const prev = localStorage.getItem('astra_fps') || '120';
        document.getElementById(`fps-${prev}`)?.classList.add('active');
        notify(`Error al forzar FPS: ${e.message}`, true);
    }
};

// ══════════════════════════════════════════════════════════════════
//  PATRÓN 3 — ACCIONES ÚNICAS (sin estado ON/OFF)
// ══════════════════════════════════════════════════════════════════
window.runAction = async (action) => {
    const btn = document.getElementById(`btn-${action}`);
    if (btn) btn.classList.add('loading');
    log(`Ejecutando acción: ${action}...`);

    const actions = {
        // Limpieza profunda de RAM
        drop_caches: 'sync; sysctl -w vm.drop_caches=3; sysctl -w vm.compact_memory=1',

        // TRIM del almacenamiento UFS 4.0
        trim: 'fstrim -v /data 2>/dev/null; fstrim -v /cache 2>/dev/null',

        // Reiniciar SurfaceFlinger (UI) — usar con cuidado
        restart_sf: 'killall surfaceflinger',

        // Re-aplicar el perfil activo desde el directorio del módulo
        reapply: `sh ${ASTRA_DIR}/../../modules/ASTRA_GT30/service.sh`,
    };

    try {
        const result = await exec(actions[action]);
        notify(`'${action}' completado ✓`);
        if (result.stdout) log(result.stdout.trim().substring(0, 100));
    } catch (e) {
        notify(`Error en '${action}': ${e.message || 'Fallo'}`, true);
    } finally {
        if (btn) {
            setTimeout(() => btn.classList.remove('loading'), 1500);
        }
    }
};

// ══════════════════════════════════════════════════════════════════
//  HUD: Lectura de datos del sistema en tiempo real
// ══════════════════════════════════════════════════════════════════
async function actualizarHUD() {
    try {
        // ── Batería ──────────────────────────────────────────────────
        const batRes  = await exec('cat /sys/class/power_supply/battery/capacity');
        const tempRes = await exec('cat /sys/class/power_supply/battery/temp');

        const bat  = parseInt(batRes.stdout.trim()) || 0;
        const temp = (parseInt(tempRes.stdout.trim()) / 10).toFixed(1);

        document.getElementById('val-bat').textContent  = bat;
        document.getElementById('val-temp').textContent = temp;

        // Color de temperatura
        const hudTemp = document.getElementById('hud-temp');
        const tempVal = document.getElementById('val-temp');
        if (parseFloat(temp) > 45) {
            tempVal.style.color = 'var(--red)';
            tempVal.style.textShadow = '0 0 10px rgba(255,61,90,0.5)';
        } else if (parseFloat(temp) > 38) {
            tempVal.style.color = 'var(--orange)';
            tempVal.style.textShadow = '0 0 10px var(--glow-orange)';
        } else {
            tempVal.style.color = 'var(--accent)';
            tempVal.style.textShadow = '0 0 10px var(--glow-cyan)';
        }

        // ── RAM libre ─────────────────────────────────────────────────
        const memRes = await exec('cat /proc/meminfo | grep MemAvailable');
        const memKB  = parseInt(memRes.stdout.split(':')[1]) || 0;
        const memGB  = (memKB / 1024 / 1024).toFixed(1);
        document.getElementById('val-ram').textContent = memGB;

        // ── CPU Load ──────────────────────────────────────────────────
        const loadRes = await exec('cat /proc/loadavg');
        const load1   = loadRes.stdout.split(' ')[0];
        document.getElementById('val-load').textContent = load1;

        // ── Frecuencias de los 3 clusters CPU (MT6897) ───────────────
        // RUTAS CORRECTAS: policy0=LITTLE | policy4=MID | policy7=PRIME
        const [f0Res, f1Res, f2Res] = await Promise.all([
            exec(`cat /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p0}/scaling_cur_freq 2>/dev/null || echo 0`),
            exec(`cat /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p1}/scaling_cur_freq 2>/dev/null || echo 0`),
            exec(`cat /sys/devices/system/cpu/cpufreq/${CPU_POLICIES.p2}/scaling_cur_freq 2>/dev/null || echo 0`),
        ]);

        const f0 = parseInt(f0Res.stdout.trim()) || 0;
        const f1 = parseInt(f1Res.stdout.trim()) || 0;
        const f2 = parseInt(f2Res.stdout.trim()) || 0;

        // Mostrar en MHz (con guard para cuando el valor es 0)
        document.getElementById('freq-p0').textContent = f0 > 0 ? `${Math.round(f0/1000)} MHz` : '-- MHz';
        document.getElementById('freq-p1').textContent = f1 > 0 ? `${Math.round(f1/1000)} MHz` : '-- MHz';
        document.getElementById('freq-p2').textContent = f2 > 0 ? `${Math.round(f2/1000)} MHz` : '-- MHz';

        // Actualizar barras de progreso (% del max de cada cluster)
        document.getElementById('bar-p0').style.width = `${Math.min(100, (f0 / CPU_MAX.p0) * 100)}%`;
        document.getElementById('bar-p1').style.width = `${Math.min(100, (f1 / CPU_MAX.p1) * 100)}%`;
        document.getElementById('bar-p2').style.width = `${Math.min(100, (f2 / CPU_MAX.p2) * 100)}%`;

    } catch (e) {
        // Falló la lectura — puede ser que la UI no tenga permisos completos aún
        document.getElementById('hud-grid').style.opacity = '0.5';
    }
}

// ══════════════════════════════════════════════════════════════════
//  PARTÍCULAS DE FONDO (canvas)
// ══════════════════════════════════════════════════════════════════
function initParticles() {
    const canvas = document.getElementById('particles-canvas');
    if (!canvas) return;
    const ctx = canvas.getContext('2d');

    canvas.width  = window.innerWidth;
    canvas.height = window.innerHeight;

    const particles = Array.from({ length: 40 }, () => ({
        x: Math.random() * canvas.width,
        y: Math.random() * canvas.height,
        vx: (Math.random() - 0.5) * 0.3,
        vy: (Math.random() - 0.5) * 0.3,
        r: Math.random() * 1.5 + 0.5,
        alpha: Math.random() * 0.5 + 0.1,
    }));

    function draw() {
        ctx.clearRect(0, 0, canvas.width, canvas.height);
        for (const p of particles) {
            p.x += p.vx;
            p.y += p.vy;
            if (p.x < 0 || p.x > canvas.width)  p.vx *= -1;
            if (p.y < 0 || p.y > canvas.height) p.vy *= -1;
            ctx.beginPath();
            ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
            ctx.fillStyle = `rgba(0, 229, 255, ${p.alpha})`;
            ctx.fill();
        }
        requestAnimationFrame(draw);
    }
    draw();

    window.addEventListener('resize', () => {
        canvas.width  = window.innerWidth;
        canvas.height = window.innerHeight;
    });
}

// ══════════════════════════════════════════════════════════════════
//  INICIALIZACIÓN — onload
// ══════════════════════════════════════════════════════════════════
window.addEventListener('load', async () => {

    // ── Arrancar partículas ───────────────────────────────────────
    initParticles();
    log('ASTRA-GT30 iniciando...', 'info');

    // ── Detectar modelo del dispositivo ──────────────────────────
    try {
        const modelRes  = await exec('getprop ro.product.model');
        const boardRes  = await exec('getprop ro.board.platform');
        const androidRes = await exec('getprop ro.build.version.release');

        const model   = modelRes.stdout.trim();
        const board   = boardRes.stdout.trim();
        const android = androidRes.stdout.trim();

        document.getElementById('device-name').textContent =
            `${model} | Android ${android} | ${board}`;

        // Verificar que es el dispositivo correcto
        if (!board.toLowerCase().includes('mt6897')) {
            log('ADVERTENCIA: SoC no es MT6897 — algunos tweaks pueden no funcionar', 'warn');
        } else {
            log(`Dispositivo verificado: ${model} (MT6897) ✓`, 'info');
        }
    } catch (e) {
        document.getElementById('device-name').textContent = 'Infinix GT 30 Pro (sin root directo)';
        log('Modo sin root — algunas funciones limitadas', 'warn');
    }

    // ── Cargar config.json ────────────────────────────────────────
    await loadConfig();

    // ── Restaurar toggles desde localStorage/json ─────────────────────
    const allToggles = [
        'tw_game_mode', 'tw_touch_boost', 'tw_mtk_perf',
        'tw_swappiness', 'tw_cache_keep', 'tw_compaction',
        'tw_bbr', 'tw_fastopen', 'tw_netbuf', 'tw_icmp',
        'tw_sf_trace', 'tw_skia', 'tw_anim', 'tw_vulkan', 'tw_hwaccel',
        'tw_doze', 'tw_printk', 'tw_dex2oat', 'tw_bgsleep', 'tw_bypass_charge'
    ];

    allToggles.forEach(id => {
        const el = document.getElementById(id);
        if (el) {
            el.checked = localStorage.getItem(`astra_${id}`) === 'true';
        }
    });

    // Restaurar FPS activo
    const savedFps = localStorage.getItem('astra_fps') || '120';
    document.querySelectorAll('.fps-btn').forEach(b => b.classList.remove('active'));
    document.getElementById(`fps-${savedFps}`)?.classList.add('active');

    // ── Restaurar perfil activo ───────────────────────────────────
    // Intentar leer el perfil desde el directorio del módulo primero
    let savedProfile = 'gaming';
    try {
        const pfRes = await exec(`cat ${ASTRA_DIR}/active_profile`);
        savedProfile = pfRes.stdout.trim() || 'gaming';
    } catch {
        savedProfile = localStorage.getItem('astra_profile') || 'gaming';
    }

    document.querySelectorAll('.profile-btn').forEach(b => b.classList.remove('active'));
    document.getElementById(`p-${savedProfile}`)?.classList.add('active');
    log(`Perfil activo: ${savedProfile.toUpperCase()}`, 'info');

    // ── Primera lectura del HUD ───────────────────────────────────
    await actualizarHUD();

    // ── Refrescar HUD cada 3 segundos ────────────────────────────
    setInterval(actualizarHUD, 3000);

    log('Sistema listo ✓', 'info');
});
