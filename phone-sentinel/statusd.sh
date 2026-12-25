#!/data/data/com.termux/files/usr/bin/sh
# statusd v2 — 双网靶（ZTE .11 / GAOKE 8.66 任一活=活）
P=/data/data/com.termux/files/usr; export PATH="$P/bin:$PATH" HOME=/data/data/com.termux/files/home
OUT="$HOME/status.json"; PID="$HOME/.statusd.pid"
[ -f "$PID" ] && kill -0 "$(cat "$PID")" 2>/dev/null && exit 0
echo $$ > "$PID"
while true; do
  T=$(date "+%F %T")
  probe(){ for u in "$@"; do C=$(timeout 6 curl -s -o /dev/null -w "%{http_code}" -m5 "$u" 2>/dev/null); case "$C" in 000|5*) continue;; *) echo up; return;; esac; done; echo down; }
  D8080=$(probe http://<LAN_IP>:8080/ http://<BACKUP_NET_IP>:8080/)
  D51888=$(probe http://<LAN_IP>:51888/ http://<BACKUP_NET_IP>:51888/)
  D8090=$(probe http://<LAN_IP>:8090/ http://<BACKUP_NET_IP>:8090/)
  D8099=$(probe http://<LAN_IP>:8099/ http://<BACKUP_NET_IP>:8099/)
  DE5=$(probe http://<LAN_IP>:8080/v1/models)
  BAT=$(cat /sys/class/power_supply/battery/capacity 2>/dev/null || echo -1)
  WM=$(tail -1 "$HOME/watchman.log" 2>/dev/null)
  printf "{\"ts\":\"%s\",\"tablet\":{\"dash\":\"%s\",\"harness\":\"%s\",\"xiazai\":\"%s\",\"favd\":\"%s\"},\"e5\":\"%s\",\"battery\":%s,\"watchman\":\"%s\"}\n" "$T" "$D8080" "$D51888" "$D8090" "$D8099" "$DE5" "$BAT" "$WM" > "$OUT"
  sleep 300
done
