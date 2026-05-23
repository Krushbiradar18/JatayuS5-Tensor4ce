#!/bin/bash
# ============================================================
# Jatayu / ARIA AI — Watchdog Auto-Restart Script
# Keeps backend, frontend, and Cloudflare tunnel always alive
# ============================================================

LOG_DIR="/home/computer/comps_jatayu/Tensor4ce-Jatayu-POC/logs"
FRONTEND_DIR="/home/computer/comps_jatayu/Tensor4ce-Jatayu-POC/frontend"
BACKEND_DIR="/home/computer/comps_jatayu/Tensor4ce-Jatayu-POC/backend"
WATCHDOG_LOG="$LOG_DIR/watchdog.log"

# Ensure log dir exists
mkdir -p "$LOG_DIR"

timestamp() { date '+%Y-%m-%d %H:%M:%S'; }

log() { echo "[$(timestamp)] $1" | tee -a "$WATCHDOG_LOG"; }

# Always log a heartbeat so the file always exists
log "🔍 Watchdog check started"

# ── PostgreSQL ────────────────────────────────────────────────────────────────
if ! /home/computer/miniconda3/envs/jatayu/bin/pg_isready -q 2>/dev/null; then
    log "⚠️  PostgreSQL not running — starting..."
    /home/computer/miniconda3/envs/jatayu/bin/pg_ctl \
        -D /home/computer/pgdata \
        -l "$LOG_DIR/postgres.log" start >> "$WATCHDOG_LOG" 2>&1
    sleep 3
    log "✅ PostgreSQL started"
fi

# ── Backend (uvicorn) ─────────────────────────────────────────────────────────
if ! pgrep -f "uvicorn main:app" > /dev/null 2>&1; then
    log "⚠️  Backend not running — restarting..."
    cd "$BACKEND_DIR" || exit 1
    nohup /home/computer/miniconda3/envs/jatayu/bin/uvicorn main:app \
        --host 0.0.0.0 \
        --port 8000 \
        --workers 4 \
        >> "$LOG_DIR/backend.log" 2>&1 &
    log "✅ Backend restarted (PID: $!)"
fi

# ── Frontend (vite) ───────────────────────────────────────────────────────────
if ! pgrep -f "node.*vite" > /dev/null 2>&1; then
    log "⚠️  Frontend not running — restarting..."
    cd "$FRONTEND_DIR" || exit 1
    nohup /home/computer/miniconda3/bin/node \
        "$FRONTEND_DIR/node_modules/.bin/vite" \
        >> "$LOG_DIR/frontend.log" 2>&1 &
    log "✅ Frontend restarted (PID: $!)"
fi

# ── Cloudflare Tunnel ─────────────────────────────────────────────────────────
if ! pgrep -f "cloudflared tunnel.*jatayu-tunnel" > /dev/null 2>&1; then
    log "⚠️  Cloudflare tunnel not running — restarting..."
    nohup /home/computer/bin/cloudflared tunnel \
        --config /home/computer/.cloudflared-tensor4ce/config.yml \
        run jatayu-tunnel \
        >> "$LOG_DIR/tunnel.log" 2>&1 &
    log "✅ Cloudflare tunnel restarted (PID: $!)"
fi
