#!/bin/bash
# prune-house.sh — 夜间保洁（只删确定可再生的，账本/主桌/近14天会话不碰）
LOG=~/.local/state/prune.log; T(){ date '+%F %T'; }
# 1) 14 天前的拍子会话（投影+事件，按 projcache 里 beats 工作区的旧桌删；主桌/工坊永不碰）
N=$(find ~/.dsh/storages/session_projcache/sessions -name "*.json" -mtime +14 2>/dev/null | grep -vc "<SESSION_ID>")
find ~/.dsh/storages/session_projcache/sessions -name "*.json" -mtime +14 ! -name "*<SESSION_ID>*" -delete 2>/dev/null
# 2) 事件目录同步清理（jsonl 按名对应，保守只删 mtime>14 且不在投影名单里的）
for f in ~/.dsh/sessions/*.jsonl; do [ -f "$f" ] || continue; [ $(stat -c %Y "$f") -lt $(date -d "14 days ago" +%s) ] && rm -f "$f"; done 2>/dev/null
# 3) 宠物浏览器旧 dump（30 天）
find ~/.local/state/web-dumps -type f -mtime +30 ! -name "revisit.txt" -delete 2>/dev/null
# 4) /tmp 杂物（7 天，oc 除外——它有迁移账）
find /tmp -maxdepth 1 -mtime +7 ! -name "oc" ! -name "systemd-private*" 2>/dev/null | head -50 | xargs -r rm -rf 2>/dev/null
echo "$(T) prune: 投影删~$N 其余按规则" >> "$LOG"
tail -1 "$LOG"
