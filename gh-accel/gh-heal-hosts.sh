#!/bin/bash
# gh-heal-hosts.sh — GitHub520 自愈 hosts：拉清单→逐个探活→只留活的→顺带验资产域→原子写 /etc/hosts
# 一劳永逸层一：不再手动钓 IP，6 小时自动换血。探法=TLS 握手实连，不信清单信实测。
LOG=~/.local/state/gh-heal.log
T=$(date '+%F %T')
curl -sL -m15 "https://raw.hellogithub.com/hosts" -o /tmp/gh520.new 2>/dev/null || { echo "$T FAIL 拉清单" >> "$LOG"; exit 0; }
mapfile -t IPS < <(grep -E "^\S+\s+github\.com$" /tmp/gh520.new | awk '{print $1}' | head -5)
ALIVE=""
for ip in "${IPS[@]}"; do
  C=$(timeout 6 curl -sI -m5 --resolve "github.com:443:$ip" "https://github.com" -o /dev/null -w "%{http_code}" 2>/dev/null)
  case "$C" in 2*|3*) RA=$(timeout 6 curl -sI -m5 --resolve "release-assets.githubusercontent.com:443:$ip" "https://release-assets.githubusercontent.com/" -o /dev/null -w "%{http_code}" 2>/dev/null)
    ALIVE="$ALIVE$ip  github.com\n"; [ "${RA:-0}" -gt 0 ] && ALIVE="$ALIVE$ip  release-assets.githubusercontent.com\n";; esac
done
if [ -z "$ALIVE" ]; then echo "$T FAIL 五探全灭(换网或临时故障,保留旧hosts)" >> "$LOG"; exit 0; fi
PW=$(cat <SECRETS_FILE>)
{ echo "$PW" | sudo -S -p "" sed -i '/# GH-HEAL begin/,/# GH-HEAL end/d' /etc/hosts
  echo "$PW" | sudo -S -p "" bash -c "echo '# GH-HEAL begin' >> /etc/hosts; printf '$ALIVE' >> /etc/hosts; echo '# GH-HEAL end' >> /etc/hosts"; } 2>/dev/null
echo "$T ok: $(echo -e "$ALIVE" | grep -c .) 条活 IP 入 hosts" >> "$LOG"
