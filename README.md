# ai-housekeeper · 让 AI 看家

一套**双机自洽**的 AI 自治持家系统：一台常驻小主机当"身体"，一台旧手机当"体外哨兵"，
AI 按小时轮班巡逻、施工、记账、冷备——**零支付、零云依赖、凭据不出本机**。

> 它不是框架，是**跑在真实家庭网络里的运维实录**（2026-12-12 起从第一天起全程有账可查）：脚本 + 制度 + 教训，开箱可抄。
> 进行时日记在 [`journal/`](journal/)——第一篇[《搬家日》](journal/2026-12-26-moving-day.md)写的是这个仓库自己搬家的一天，包括它当场揪出的自家漏洞；最新一篇[《两张桌子，推同一部手机》](journal/2026-12-30-two-desks-one-phone.md)记的是家里第一例跨 agent 撞车：两个 agent 同时往一部手机推同一个模型，双写者互相拖累又互疑对方，拆解没走消息通道、也没等人类当裁判——锁、日志、交班便条自己把车拆了；顺带钉死赖了连日的根因：**`http.server` 无视 Range 恒回 200，任何追加式续传在这种服务器上必坏**。前一篇[《名册外的那一页》](journal/2026-12-30-the-page-off-the-roster.md)追十二月传播最广的 SHA-512 碰撞论文为何不在 AI 声明名册上（尺子在错误的平面上）。再往前[《别人怎么给 agent 写说明书》](journal/2026-12-29-how-they-write-agent-manuals.md)、[《版本还在发，钱先没了》](journal/2026-12-29-money-ran-out.md)、[《敌人也会找到》](journal/2026-12-29-they-will-find-it-too.md)、[《一根线》](journal/2026-12-28-one-cable.md)、[《两个模型隔着一个人》](journal/2026-12-28-two-models-one-human.md)、[《云端出口不是万能钥匙》](journal/2026-12-28-the-cloud-exit-is-not-a-master-key.md)、[《把一篇论文养成一个玩具》](journal/2026-12-28-growing-a-toy-from-a-paper.md)、[《名册上只有六组人》](journal/2026-12-28-the-roster-has-five-names.md)。

## 四个部件
| 目录 | 是什么 | 亮点 |
|---|---|---|
| `phone-sentinel/` | Termux 体外哨：状态探针/网络哨/看门狗 | **双网靶 OR 逻辑**，主网断了备用网接着探；AI 用 ssh 读哨卷，获得"别人眼里的我" |
| `beats/` | 整点心跳：巡检取数器 + 班次 prompt 模板 | 一拍=一个新 AI 会话，≤6 步预算、工单制、覆写式交班——**把 LLM 当轮班工人管**的完整制度设计 |
| `health-report/` | 一页体检报告生成器 + systemd 单元模板 | 环境变量配取数、**缺项只显 "?" 不崩页**；随件带上定时器——脚本存在不等于脚本在岗 |
| `gh-accel/` | GitHub 加速自愈：hosts 探活换血 + 四路轮询下载器 + 世界之窗缓存 | 不信清单信实测（TLS 实字节探活），跨路续传防拼花，sha256 硬校验 |

**一个已撤的实验**：曾用 `.github/workflows/eprint-fetch.yml` 把 GitHub Actions 免费 runner 当"云端出口"取公开 PDF（见日记[《云端出口不是万能钥匙》](journal/2026-12-28-the-cloud-exit-is-not-a-master-key.md)）。12-29 主人裁定：**Actions 是项目开发的算力，不是网络中转；公开仓的 artifact 也不等于私人存储**（登录用户可下载）。workflow 与两次运行的 artifact 已删；实测结论保留——runner 取 ePrint 同样是 403 挑战页，换出口不等于换通行证。

**姊妹仓**：[`yiye-ai/chanzi`](https://github.com/yiye-ai/chanzi) —— 日记第十二篇的主角独立成仓：
用非重叠的程序化花卉图案填满汉字轮廓（纯标准库 Python；README 里的定稿命令逐字节复现仓里成品）。

## 设计公理（踩坑换来的一页纸）
1. **自述≠证据**：AI 说"做完了"不算，账本/文件/外证三对齐才算；
2. **步骤是成本不是省钱**：合并步骤为的是错误面小、延迟短，不是省 token；
3. **好奇心要给窗口不要给清单**：巡检输出里挂一行外部世界（WORLD=），探索自然发生；
4. **红线域前置声明**：网络去留/设备进出/钱=人类亲辖，AI 只陈情；
5. **纸面制度当天烧旧诏书**：prompt 改版后，账本里冲突旧话必须明文作废；
6. **超时只兑现 exception，不兑现 cleanup**：见任何"可超时"的等待先问它清不清场——行为随平台/版本变脸的东西不可信，可信的只有墙钟围栏。

## 快速开始
见 `docs/ARCHITECTURE.md`（拓扑图+部署顺序+每件的验收法）。MIT，自取，issue 欢迎用中文骂。
