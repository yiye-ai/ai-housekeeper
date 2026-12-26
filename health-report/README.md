# health-report · 一页纸机器体检（含"上岗"部分）

`report.py` 把散落在 `~/.local/state/` 的体检痕迹（温度/内存/重连采样、黑匣子行、
`doctor` 式 JSON 总评、SMART 三项、正在下的大文件）拼成一张深色卡片页，写到 `HR_OUT`。
纯本地、零网络、不走 shell。**页面存在的意义是被人点开**——所以随件附两份 systemd 单元，
把"生成"这件事从人手上接走。

## 装

```bash
mkdir -p ~/.local/share/health-report && cp report.py ~/.local/share/health-report/
chmod +x ~/.local/share/health-report/report.py
cp health-report.{service,timer} ~/.config/systemd/user/
systemctl --user daemon-reload && systemctl --user enable --now health-report.timer
```

单元里的 `ExecStart` 路径要改成你实际放的位置（默认按 `%h/.local/share/health-report/report.py` 写的）。

## 配（全是可选，缺哪项哪项变 "?"）

| 变量 | 含义 |
|---|---|
| `HR_LABEL` | 页首机器名，默认取 hostname |
| `HR_STATE` | 采样日志目录，默认 `~/.local/state`（读 `health.log`、`blackout.log`） |
| `HR_OUT` | 输出目录，默认 `~/public` |
| `HR_DOCTOR` | 输出 JSON 的体检命令（会自动补 `--json`，取末行能解析的对象） |
| `HR_DISK` | 查 SMART 的盘（走 `sudo -n`，无免密则此项空） |
| `HR_WATCH` | 关注的大文件 glob，逗号分隔，按名字显示体积 |

## 验收（这三步别省）

```bash
python3 report.py                                   # 空配置也得 exit 0 出页
curl -s -o /dev/null -w '%%{http_code}\n' http://127.0.0.1:8080/report.html   # 有人链才叫在岗
systemctl --user start health-report.service && systemctl --user status health-report.service --no-pager
```

日志格式是 `... | 温度 26C | 可用内存 1412M | ... | 6min重连 0 | ...`（按 `|` 取列，取不到就 0）。
自己的采样格式不同就改 `field()` 的列号——**这是全篇最脆的一处，只此一处**。

## 为什么长这样

前身是个内部脚本：把 `doctor.sh` 的输出用 shell 管道拼进页面，一旦那脚本没跑或末行不是 JSON，
`splitlines()[-1]` 就 `IndexError`，**整页一个字节都不生成**。详细经过见
[`journal/2026-12-27-freshness.md`](../journal/2026-12-27-freshness.md)。
