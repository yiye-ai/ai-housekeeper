#!/bin/bash
# gh-get.sh — GitHub 资产多路下载：hosts直连→ghproxy.net→gh-proxy.com→ghfast 依次试，
# 续传+尺寸校验，谁先到货谁赢。用法: gh-get <github-url> <dest> [min_bytes]
U=$1; D=$2; MIN=${3:-1000}
[ -z "$U" ] || [ -z "$D" ] && { echo "用法: gh-get url dest [min]"; exit 1; }
try(){ # 跨路续传会拼花文件（12-26 sha256 案）：路由变了就从头下
  local tag="$2" mark="$D.route"
  [ -f "$D" ] && [ "$(cat "$mark" 2>/dev/null)" != "$tag" ] && rm -f "$D"
  curl -sL -C - -m "$3" -o "$D" "$1" 2>/dev/null; echo "$tag" > "$mark"; sz=$(stat -c %s "$D" 2>/dev/null || echo 0); [ "$sz" -ge "$MIN" ] && { echo "OK via $2: ${sz}B"; return 0; }; return 1; }
for round in 1 2; do
  try "$U" hosts直连 90 && exit 0
  try "https://ghproxy.net/$U" ghproxy.net 600 && exit 0
  try "https://gh-proxy.com/$U" gh-proxy.com 600 && exit 0
  try "https://ghfast.top/$U" ghfast 600 && exit 0
done
echo "FAIL 四路两轮皆北: $U"; exit 1
