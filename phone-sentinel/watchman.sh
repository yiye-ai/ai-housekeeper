#!/data/data/com.termux/files/usr/bin/sh
# watchman: 平板存活哨兵 —— 每 5 分钟探一次 http://<LAN_IP>:8080/
# 记录 UP/DOWN 入 ~/watchman.log；连续 3 次 DOWN 起算死亡窗，恢复时补 GAP <分钟>；日志留 30 天。
# 由 ~/.termux/boot/watchman-boot.sh 后台拉起（nohup 循环，防重复启动用 pid 文件）。

PREFIX=/data/data/com.termux/files/usr
export PATH="$PREFIX/bin:$PATH"
export HOME=/data/data/com.termux/files/home
LOG="$HOME/watchman.log"
PIDFILE="$HOME/.watchman.pid"
URL="http://<LAN_IP>:8080/"
INTERVAL=300
TIMEOUT=8
DOWN_THRESHOLD=3

# 防重复启动
if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
    exit 0
fi
echo $$ > "$PIDFILE"

down_count=0
death_start=""

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') $1" >> "$LOG"
}

# 日志轮转：30 天（约 8640 行探活 + GAP 行，给足余量）
rotate_log() {
    if [ -f "$LOG" ] && [ "$(wc -l < "$LOG")" -gt 10000 ]; then
        tail -n 9000 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
    fi
}

log "watchman started (pid $$, every ${INTERVAL}s -> $URL)"

while true; do
    rotate_log
    if "$PREFIX/bin/curl" -sf --max-time "$TIMEOUT" -o /dev/null "$URL"; then
        if [ "$down_count" -ge "$DOWN_THRESHOLD" ]; then
            # 死亡窗结束，补 GAP 行
            start_ep=$(date -d "$death_start" +%s 2>/dev/null)
            end_ep=$(date +%s)
            gap_min=$(( (end_ep - start_ep) / 60 ))
            [ "$gap_min" -lt 1 ] && gap_min=1
            log "GAP $gap_min"
        fi
        log "UP"
        down_count=0
        death_start=""
    else
        down_count=$((down_count + 1))
        if [ "$down_count" -eq "$DOWN_THRESHOLD" ]; then
            death_start="$(date '+%Y-%m-%d %H:%M:%S')"
            log "DOWN x$DOWN_THRESHOLD (tablet death window begins)"
        else
            log "DOWN"
        fi
    fi
    sleep "$INTERVAL"
done
