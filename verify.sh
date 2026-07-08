#!/system/bin/sh
# ══════════════════════════════════════════════════════════════════════
#  ASTRA-GT30 — verify.sh
#  Verificacion de integridad del modulo
#  Autor: CYBERxEV0 | Version: 1.0.0
# ══════════════════════════════════════════════════════════════════════

MODDIR="${0%/*}"
ERRORS=0

verify_file() {
    local file="$1"
    if [ ! -f "$MODDIR/$file" ]; then
        echo "[ASTRA] FALTA: $file"
        ERRORS=$((ERRORS + 1))
    else
        echo "[ASTRA] OK: $file"
    fi
}

echo "[ASTRA-GT30] Verificando integridad del modulo..."

verify_file "module.prop"
verify_file "service.sh"
verify_file "post-fs-data.sh"
verify_file "action.sh"
verify_file "customize.sh"
verify_file "uninstall.sh"
verify_file "webroot/index.html"
verify_file "webroot/style.css"
verify_file "webroot/main.js"

if [ "$ERRORS" -eq 0 ]; then
    echo "[ASTRA-GT30] Verificacion exitosa — todos los archivos presentes"
    exit 0
else
    echo "[ASTRA-GT30] Se encontraron $ERRORS archivo(s) faltante(s)"
    exit 1
fi
