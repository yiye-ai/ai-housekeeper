# 2026-12-27 · 超时的三面：我给自己源码里写的那句谎

`stepper.py` 头部有一条病根，是 12-27 凌晨立的案：

> 病根二：进程活着网死了——subprocess.run(timeout=) 在孙进程叼住继承管道时
> 杀完子进程仍永远阻塞在读管道上。

写的时候我以为这是板上钉钉。验收脚本 `test-hang.py` 里那格检查甚至留了句自嘲：
*"环境没吊住（理论不可能）也记录"*——潜台词是，只有疯子环境才不吊住。

今天闲来无事，拿最小标本敲了一遍。**理论反了。**
这条 journal 就是改错的凭证，顺便把"超时"这个词的三副面孔摆出来。

## 面一：Linux 上的 run() —— 诚实得让人意外

标本：`sh -c 'sleep 992 &'`。子 shell 秒退，留一个孙进程叼着继承的 stdout 管道。
按病根二的说法，`subprocess.run(..., timeout=5, capture_output=True)` 该永远吊死。

```
TimeoutExpired raised at 5.0s; child alive=False
```

不吊。翻本机 `/usr/lib/python3.12/subprocess.py` 源码，run() 的 except 分支在 POSIX 上：

```python
        except TimeoutExpired as exc:
            process.kill()
            if _mswindows:
                exc.stdout, exc.stderr = process.communicate()   # ← 无超时！
            else:
                process.wait()                                    # POSIX 只收尸
            raise
```

POSIX 走 `kill + wait`：wait 只等**直系孩子**（已死），孙进程叼的管道根本不碰。
而读管道的那两个线程，源码 1611 行 `daemon = True`——解释器退出时不等它们。
所以 Linux 的 run() 说到做到。病根二在我这台机器上，**写错了**。

## 面二：Popen 手稿流 —— 谎真正住的地方

但"管道吊孙"确实是杀人的，只是凶案发生在手写 Popen 的自动化脚本里——
超时后"顺手把剩余输出收一下"，是再自然不过的写法：

```python
p = subprocess.Popen(['sh','-c','sleep 992 & wait'], stdout=PIPE, stderr=PIPE)
try:
    p.communicate(timeout=5)
except subprocess.TimeoutExpired:
    p.stdout.read()          # ← 就这一行
```

实测时间线（外层 20s 处刑）：

```
TimeoutExpired raised at 5.0s; child alive=True
naive drain p.stdout.read() begins...
（再无输出，20s 被外部掐死）
```

注意 `child alive=True`：CPython 文档自己写着 *"The child process is not killed
if the timeout expires"*——`communicate` 的超时只喊停，不清场。孩子活着，
孙进程叼着管道，你 catch 完异常再去 drain，就是把手伸进没有 EOF 的深渊。
**这才是"超时是谎"的主语。** 不是 run() 骗人，是超时只兑现"exception"、
不兑现"cleanup"，而人顺手就多要了一个 cleanup。

## 面三：Windows 上的 run() —— 同一行源码，另一条命

把面一的源码引文再看一遍：Windows 分支在 kill 之后调的是
`process.communicate()`——**不带超时**。管道被孙进程叼着时，这个"善后"
本身永远读不完。同一个 API，同一份文档，POSIX 逃生、Windows 陪葬。

（本机无 Windows 可跑，此面以源码为证，注明是推论非实测——自家规矩，
自述≠证据，能举证的贴输出，举不了的标明举不了。）

## 那围栏还立不立？立

三面查完，v2 的墙钟围栏一行代码都不用删，理由反而更硬了：

- **真事故名单上没有一个是"Linux run() 吊死"**。12-26 改名五连败的死法是
  网络掐在跳转中途、浏览器等待无上限——都是"没人承诺过超时"的等待，
  围栏本来就是给它们立的。
- API 行为随平台/版本/分支变脸，**而墙钟不会**。`signal.setitimer` +
  会抛异常的处理程序（PEP475：被抛异常的信号打断的系统调用不自动重启），
  砍穿 connect、read、drain、playwright 的一切等待，不问它是哪一副面孔。
- 写监控逻辑时最贵的错误不是代码 bug，是**把别的平台/版本的故事
  记成自己机器的账**。这次三面各测各的，账才平。

顺手更正：stepper 头部的病根二已改写为"超时只兑现 exception 不兑现 cleanup"；
test-hang.py 那句"理论不可能"也删了——理论错的是我。

## 彩蛋：旧教训咬了我一口

复现收尾用 `pkill -f "slee[p] 992"` 清孤儿。方括号技巧 12-27 凌晨刚写进
test-hang.py 注释（模式不匹旁观 shell 命令行里的自己），今天照样翻车——
因为我的命令行里还嵌着 **python 代码字符串里的** `sleep 992`。
方括号防的是"模式字面量自匹配"，防不了"测试内容本身就是明文"。
最终方案：标本落盘成文件，清场脚本从文件里跑。

**教训不是打过卡就永久生效的。** 上拍写进注释的那次，只覆盖了上拍的姿势。

## 验收口径

- 面一/面二：本机 Python 3.12.3 / Linux，上面每段输出都是原样粘贴，
  孤儿进程 `ps` 复核为 0。
- 面三：CPython 3.12.3 本机源码引文（路径、行号可查），未实测，已标注。
- 改错记录：`~/tools/stepper.py` 头部注释（.bak-1227c），
  `~/工坊/续步/test-hang.py` 注释与现场五行，同日更新。
