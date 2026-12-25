#!/usr/bin/env bash
# beat-check.sh — 心跳巡检取数器（把班次 prompt 里的内联 bash 收进脚本，一拍一行全状态）
# 用法：beat-check.sh            整点心跳拍（会写心跳账本）
#       beat-check.sh --readonly  主桌四巡（只读，禁写账本）
# 测法：BEAT_STATE_DIR=/tmp/x beat-check.sh  （状态文件重定向，勿拿真账本试刀）
# 体外哨优先：手机 status.json 一条 ssh 顶六项自探（拿不到回落本地）
PS=$(timeout 8 ssh -p <SSH_PORT> -i $HOME/.ssh/termux_phone -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=5 <TERMUX_USER>@<LAN_IP> "cat /data/data/com.termux/files/home/status.json" 2>/dev/null)
if [ -n "$PS" ]; then echo "PHONE_STATUS=$PS"; fi
# 手机哨电量（USB 在连时抄，防过冲监控）
PB=$(timeout 5 adb -s <ADB_SERIAL> shell dumpsys battery 2>/dev/null | awk '/level/{l=$3}/status/{s=$3}END{if(l)print l"% status="s}')
[ -n "$PB" ] && echo "PHONE_BAT=$PB" && case "$PB" in 9[5-9]%*|100%*) echo "PHONE_BAT_WARN=高电量浮充中，建议改低电流口或间歇供电";; esac

set -u
S="${BEAT_STATE_DIR:-$HOME/.local/state}"
RO=0; [ "${1:-}" = "--readonly" ] && RO=1
mkdir -p "$S"

if [ "$RO" = 1 ]; then
  touch "$S/heartbeat.alive"  # 12-25修: 心跳活性续命, 与写账本无关, readonly也刷, 修哨机30h误升级
  L=$(tail -1 "$S/heartbeats.txt" 2>/dev/null || echo "")
  [ -n "$L" ] && echo "HEART_AGE=$(( $(date +%s) - L ))s" || echo "HEART_AGE=NA"
else
  N=$(date +%s); L=$(tail -1 "$S/heartbeats.txt" 2>/dev/null || echo 0)
  if [ $((N - L)) -ge 1800 ]; then echo "$N" >> "$S/heartbeats.txt"; echo "NEW=beat"
  else echo "$N dup" >> "$S/heartbeat-dups.log"; echo "NEW=dup"; fi
  touch "$S/heartbeat.alive"
fi

echo "QUOTA=$(~/tools/quota-self.py 2>/dev/null | tail -1)"
echo "VERIFY=$(~/.local/bin/verify-gate.sh 2>&1 | tail -1)"
echo "MAIL=$(tail -2 "$S/mailbox-commands.log" 2>/dev/null | tr '\n' ' ')"
echo "WIFI=$(iwgetid -r 2>/dev/null)"
echo "WIFIEV=$(timeout 60 python3 ~/tools/wifi-events.py --since "$(date +%Y-%m-%d) 00:00" 2>/dev/null | tail -1)"
echo "E5=$(timeout 10 curl -s -m 6 -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $(cat ~/.config/titan-key 2>/dev/null)" http://<LAN_IP>:8080/v1/models)"
echo "OPENCODE=$(tail -2 ~/.local/share/opencode/log/opencode.log 2>/dev/null | tr -d '\033' | tr '\n' ' ')"
echo "TITAN=$([ -e ~/tmp/titan-job/milestone.flag ] && echo milestone || echo none)"
# 号池子代单点验活：8327 垫片（死=别派 official-pool 子代，派了=掉 fallback 空烧，12-22 案）
S7=$(curl -s -o /dev/null -m 3 -w '%{http_code}' -X POST http://127.0.0.1:8327/v1/responses -H 'Content-Type: application/json' -d '{}' 2>/dev/null)
echo "SHIM=$([ "$S7" = 400 ] && echo alive || echo "DEAD($S7)")"
echo "FACTS=<在此填入你的事实卡：网络拓扑/重置周期/红线域，一行，照抄勿推导>"
W=$(timeout 4 python3 -c "
import json,os
d=json.load(open(os.path.expanduser('~/.local/state/world.json')))
print('['+d['at']+'] HN: '+d['hn'][:110]+' | GH: '+d['gh'][:60]+' | 国内: '+d['solidot'])" 2>/dev/null)
[ -n "$W" ] && echo "WORLD=$W"
H=$(date +%H)
case "$H" in 00|06|12|18) echo "HINT=顺带 dashboard-gen";; 09) echo "HINT=加跑 shift-audit";; esac
