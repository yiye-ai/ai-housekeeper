#!/usr/bin/env python3
"""health-report — 把本机散落的体检痕迹拼成一页可看的报告。

设计原则（都是踩出来的）：
1. **宁可缺项，不可崩页**：任何一路取数失败只让那张卡片变成 "?"，
   整页必须照常生成——页面是给人看的，不是给程序自证的。
2. **不走 shell**：外部命令一律 argv 列表，解析在 Python 里做。
3. **零网络**：纯本地取数，宿主 AI 死不死都照跑（配 systemd 瞬时单元用）。

可配的都在 CONFIG / 环境变量里，改这几个值就能在别的机器上跑：
  HR_LABEL      页面标题里的机器名（默认取 socket hostname）
  HR_STATE      状态日志所在目录（默认 ~/.local/state）
  HR_OUT        输出目录（默认 ~/public）
  HR_DOCTOR     产出 JSON 的体检命令（留空则跳过该卡片）
  HR_DISK       查 SMART 的磁盘（留空则跳过该卡片，如 nvme/虚拟机）
  HR_WATCH      关注的大文件 glob，逗号分隔（默认空）
"""
from __future__ import annotations

import datetime
import glob
import html as H
import json
import os
import pathlib
import re
import socket
import subprocess

HOME = pathlib.Path.home()
STATE = pathlib.Path(os.environ.get("HR_STATE", HOME / ".local/state"))
OUT = pathlib.Path(os.environ.get("HR_OUT", HOME / "public"))
LABEL = os.environ.get("HR_LABEL", socket.gethostname() or "本机")
DOCTOR_CMD = os.environ.get("HR_DOCTOR", "").strip()
DISK = os.environ.get("HR_DISK", "").strip()
WATCH = [p for p in os.environ.get("HR_WATCH", "").split(",") if p.strip()]

# smartctl 里只关心这三项：ID -> 中文名（列位在不同盘上会变，取末列当原始值）
SMART_ATTRS = {"5": "重分配扇区", "187": "无法校正的错误", "197": "待处理扇区", "241": "累计写入"}


# ---------- 取数：全都不抛异常 ----------

def run(argv: list[str], timeout: int = 15) -> str:
    """argv 执行，失败/超时返回空串。"""
    try:
        return subprocess.run(argv, capture_output=True, text=True, timeout=timeout).stdout
    except Exception:
        return ""


def read_lines(path: pathlib.Path) -> list[str]:
    try:
        return path.read_text(errors="ignore").splitlines()
    except Exception:
        return []


def parse_json_tail(text: str) -> dict:
    """从后往前找第一行能解析的 JSON 对象（体检脚本常在末尾之前打进度行）。"""
    for line in reversed(text.splitlines()):
        if line.startswith("{"):
            try:
                obj = json.loads(line)
                if isinstance(obj, dict):
                    return obj
            except Exception:
                continue
    return {}


def doctor_snapshot() -> dict:
    if not DOCTOR_CMD:
        return {}
    return parse_json_tail(run(DOCTOR_CMD.split() + ["--json"], timeout=60))


def smart_snapshot() -> list[tuple[str, str]]:
    if not DISK:
        return []
    out = run(["sudo", "-n", "smartctl", "-A", DISK], timeout=20)
    rows = []
    for ln in out.splitlines():
        f = ln.split()
        if len(f) >= 2 and f[0] in SMART_ATTRS:
            rows.append((SMART_ATTRS[f[0]], f[-1]))
    return rows


def num(frag: str) -> int:
    m = re.search(r"\d+", frag)
    return int(m.group()) if m else 0


def field(line: str, i: int) -> int:
    parts = line.split("|")
    return num(parts[i]) if len(parts) > i else 0


def watch_sizes() -> list[tuple[str, int]]:
    rows = []
    for pattern in WATCH:
        hit = sorted(glob.glob(str(HOME / pattern)))
        if hit:
            p = pathlib.Path(hit[-1])
            try:
                rows.append((p.name, p.stat().st_size // 1048576))
            except Exception:
                rows.append((p.name, 0))
    return rows


# ---------- 页面 ----------

CSS = """
:root{--bg:#0b0e14;--card:#151a23;--line:#232a36;--text:#e6edf3;--muted:#8b949e;--ok:#3fb950;--warn:#d29922;--fail:#f85149;--acc:#58a6ff}
body{margin:0;padding:24px 16px;background:var(--bg);color:var(--text);font:14px/1.6 -apple-system,"Noto Sans CJK SC",sans-serif}
.wrap{max-width:760px;margin:0 auto}h1{font-size:20px}
h2{font-size:13px;text-transform:uppercase;letter-spacing:.08em;color:var(--muted);margin:26px 0 10px}
.kpi{display:flex;flex-wrap:wrap;gap:10px}
.k{flex:1 1 150px;background:var(--card);border:1px solid var(--line);border-radius:10px;padding:10px 12px}
.k b{display:block;font-size:17px}.k span{color:var(--muted);font-size:12px}
table{width:100%;border-collapse:collapse;background:var(--card);border-radius:10px;overflow:hidden;font-size:13px}
td{padding:7px 10px;border-top:1px solid var(--line)}
.lv-ok{color:var(--ok)}.lv-warn{color:var(--warn)}.lv-fail{color:var(--fail)}
ul{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:12px 12px 12px 30px;font-size:12.5px;color:var(--muted)}
footer{margin-top:28px;color:var(--muted);font-size:11.5px;border-top:1px solid var(--line);padding-top:10px}
"""


def build() -> str:
    now = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    health = read_lines(STATE / "health.log")
    blackout = read_lines(STATE / "blackout.log")
    doctor = doctor_snapshot()
    smart = smart_snapshot()
    uptime = run(["uptime", "-p"]).replace("up ", "").strip() or "?"

    temps = [field(x, 1) for x in health if "温度" in x and "|" in x]
    mems = [field(x, 2) for x in health if "内存" in x and "|" in x]
    reconns = [field(x, 6) for x in health if "重连" in x and "|" in x]
    storm = sum(1 for r in reconns if r > 3)

    cards = [
        (doctor.get("status", "?"),
         f"体检总评（{doctor.get('ok', 0)}✓ {doctor.get('warn', 0)}⚠ {doctor.get('fail', 0)}✗）"),
        (f"{max(temps)}℃" if temps else "?",
         "今日峰值温度" + (f"（峰均 {round(sum(temps)/len(temps))}）" if temps else "")),
        (f"{min(mems)}M" if mems else "?", "最低可用内存"),
        (str(storm), "重连风暴采样点（阈值 >3 次/6min）"),
    ]
    for name, mb in watch_sizes():
        cards.append((f"{mb} MB", name))
    kpi = "".join(f'<div class="k"><b>{H.escape(str(v))}</b><span>{H.escape(s)}</span></div>'
                  for v, s in cards)

    rows = "".join(
        f'<tr><td class="lv-{str(c.get("level", "warn")).lower()}">'
        f'{"✓正常" if c.get("level") == "OK" else "⚠注意" if c.get("level") == "WARN" else "✗故障"}</td>'
        f"<td>{H.escape(str(c.get('name', '?')))}</td>"
        f"<td>{H.escape(str(c.get('detail', '')))}</td></tr>"
        for c in doctor.get("checks", []) if isinstance(c, dict)
    )
    table = f"<h2>体检明细</h2><table>{rows}</table>" if rows else ""

    smart_div = (f'<h2>磁盘 SMART</h2><div class="k"><b>{H.escape(" · ".join(f"{k}={v}" for k, v in smart))}</b>'
                 f"<span>{H.escape(DISK)}（缺 root 权限时此项为空）</span></div>") if smart else ""

    bl_rows = "".join(f"<li>{H.escape(l)}</li>" for l in blackout[-12:])
    bl = f'<h2>黑匣子近况</h2><ul>{bl_rows or "<li>暂无</li>"}</ul>'

    return f"""<!DOCTYPE html><html lang="zh-CN"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>体检报告 · {now[:10]}</title><style>{CSS}</style></head><body><div class="wrap">
<h1>🩺 {H.escape(LABEL)} 体检报告</h1>
<div style="color:var(--muted);font-size:12px">生成于 {now} · 已连续运行 {uptime}</div>
<h2>关键指标</h2><div class="kpi">{kpi}</div>
{table}{smart_div}{bl}
<footer>本页由定时器在 AI 宿主进程之外独立生成——宿主死亡不影响产出。<br>
但**没有定时器的报告页等于没有报告**：见同目录 <code>health-report.service</code>。</footer>
</div></body></html>"""


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "report.html").write_text(build())
    print(f"[✓] 已生成 {OUT / 'report.html'}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
