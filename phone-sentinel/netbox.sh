#!/data/data/com.termux/files/usr/bin/sh
# netbox — 网络黑匣子：每30s 记 网关/DNS/外网/平板/E5 五路通断，滚动7天
P=/data/data/com.termux/files/usr; export PATH="$P/bin:$PATH" HOME=/data/data/com.termux/files/home
LOG="$HOME/netbox.csv"; PID="$HOME/.netbox.pid"
[ -f "$PID" ] && kill -0 "$(cat "$PID")" 2>/dev/null && exit 0
echo $$ > "$PID"
[ -f "$LOG" ] || echo "ts,gw,dns,wan,tablet,e5" > "$LOG"
p4(){ timeout 5 "$P/bin/ping" -c1 -W2 "$1" >/dev/null 2>&1 && echo 1 || echo 0; }
ph(){ timeout 6 "$P/bin/curl" -s -o /dev/null -m4 "$1" && echo 1 || echo 0; }
while true; do
  L=$(wc -l < "$LOG"); [ "$L" -gt 21000 ] && tail -n 20000 "$LOG" > "$LOG.t" && mv "$LOG.t" "$LOG"
  echo "$(date '+%F %T'),$(p4 <LAN_IP>),$(p4 223.5.5.5),$(ph https://baidu.com),$(ph http://<LAN_IP>:8080/),$(ph http://<LAN_IP>:8080/v1/models)" >> "$LOG"
  sleep 30
done
