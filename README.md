<div align="center">

<img src="docs/assets/readme/logo.png" alt="Skydive Window 的图标:一扇窗口里有一个橙色指针,窗口外有另一个深色指针" width="160">

# Skydive Window:同一台 Mac,两双手

**Skydive 在窗口里做它的,你在外面做你的。**

给 ChatGPT 的 Skydive 一个自己的桌面、自己的鼠标和键盘,<br />
它操作电脑时,你的指针一动不动,你也不会打断它。

[![CI](https://github.com/Fredick-nc/skydive-with-window/actions/workflows/ci.yml/badge.svg)](https://github.com/Fredick-nc/skydive-with-window/actions/workflows/ci.yml)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?style=flat-square&logo=apple)](#快速开始)
[![Swift](https://img.shields.io/badge/Swift-无第三方依赖-F05138?style=flat-square&logo=swift&logoColor=white)](Package.swift)
[![MIT license](https://img.shields.io/badge/license-MIT-f4c430?style=flat-square)](LICENSE)

<a href="#快速开始"><img alt="快速开始" src="https://img.shields.io/badge/快速开始-3F6FE0?style=for-the-badge" height="40"></a> <a href="#工作原理"><img alt="工作原理" src="https://img.shields.io/badge/工作原理-1B2A6B?style=for-the-badge" height="40"></a> <a href="https://github.com/Fredick-nc/skydive-with-window/issues"><img alt="反馈问题" src="https://img.shields.io/badge/反馈问题-FF7A45?style=for-the-badge" height="40"></a>

<br />

<img src="docs/assets/readme/side-by-side.gif" alt="录屏:左边,你在自己的桌面上写周报;右边的窗口里是另一个桌面,那里的橙色指针同时在勾选京都行程、输入酒店和交通信息。两个指针各动各的。" width="1000" />

<sub>左边是你在写周报,右边窗口里是另一个桌面,那里的橙色指针同时在安排行程。录自真实的 macOS,没有加速。两边的操作都由演示脚本完成,不是 Skydive 本身。</sub>

</div>

## Skydive Window 能做什么

Skydive 是 ChatGPT 桌面端里能看屏幕、动鼠标、敲键盘的实时语音助手。问题是一台 Mac 的桌面只有一个指针:它一动,你的鼠标就跟着跑;你一动,它就以为你要接管而停下。

Skydive Window 让它在同一台 Mac 的**另一个 macOS 账户**里工作,并把那个桌面显示在一个普通窗口里。窗口里的橙色指针是它的,你可以看着它工作,也可以把窗口最小化去忙别的。

它很轻:用 npm 装一个命令,不到 1 MB。没有虚拟机,不下载第二份系统,不需要服务器,只多一个没有管理员权限的账户。

> **先看看你是否需要它。** ChatGPT 自带的「电脑使用」已经能在后台操作 App,不用安装任何东西。如果你要的不是 Skydive 的实时语音和屏幕互动,直接用它就好。

## 快速开始

需要:

- macOS 14 或更高,Intel 和 Apple 芯片都可以。Skydive 自己要求 macOS 26。
- 你是这台 Mac 的管理员。
- [Node.js](https://nodejs.org) 18 或更高,用来安装。
- 约 1 GB 空闲内存给第二个桌面,在它上面打开的 App 另算。

安装:

```bash
npm install -g https://github.com/Fredick-nc/skydive-with-window/releases/latest/download/skydive-window.tgz
```

打开:

```bash
skydive-window
```

安装包里是编译好的程序,没有别的依赖。所有操作都用这一个命令:

| 命令 | 作用 |
|---|---|
| `skydive-window` | 打开窗口。第一次运行时先安装,有新版本时先更新 |
| `skydive-window status` | 看看窗口和它的桌面是否在运行 |
| `skydive-window quit` | 退出,智能体原地暂停,下次打开接着做 |
| `skydive-window uninstall` | 全部删除,包括智能体的账户和里面的文件 |

窗口会带你走完剩下的步骤,每完成一步自动打勾:

<img src="docs/assets/readme/setup.jpg" alt="设置窗口,标题是「给 Skydive 一个自己的桌面」,下面四步:把 App 放进应用程序文件夹(已完成)、创建智能体的账户、允许辅助功能、打开屏幕共享" width="800" />

1. **创建智能体的账户。** macOS 会要你输入一次密码。
2. **允许「辅助功能」。** App 靠它把两边的鼠标键盘分开。
3. **打开「屏幕共享」。** 它把另一个桌面送进窗口,而且只有这台 Mac 自己连得上。

桌面出现之后:

1. 双击画面接管,在里面打开 ChatGPT 并登录。这是一个新账户,没有你的登录状态。
2. 设置 Skydive,允许它请求的权限。指针方式请保持默认的 **CGEvent**。
3. 把任务交给它,然后切换到任意其他 App。控制权自动交还,你们各做各的。

以后只要运行 `skydive-window`,桌面就会接着上次的样子继续。

**更新**:把安装和打开两条命令再运行一遍。它没有 Apple 开发者签名,所以每次更新之后,macOS 会要你重新允许一次「辅助功能」,并询问能否读取钥匙串里的密码。

**卸载**:先运行 `skydive-window uninstall`,再运行 `npm uninstall -g skydive-window`。如果没有别的地方要用,在系统设置里关掉「屏幕共享」。

## 实际效果

以下画面都录自真实的 macOS,在 GitHub 的 Mac 上运行。窗口里操作的是一段测试脚本,它发送鼠标键盘事件的方式和 Skydive 相同,但它不是 Skydive。

### 同时操作:两个指针,两个键盘焦点

你在写周报,它在勾选和打字。它的指针在自己的桌面上移动,你的指针停在你放下的地方;你移动鼠标,它也不会停。这就是页面顶部的那段录屏。

### 接管与交还:双击进去,点别处就出来

<img src="docs/assets/readme/take-control.gif" alt="录屏:双击窗口里的画面后边框变亮,标题显示「你正在操作」,在它的桌面上补了一行字;点回自己的窗口后边框消失,控制权交还" width="800" />

想帮它登录或纠正一下,双击画面就能操作它的桌面。切换到别的窗口,控制权立刻交还,还按着的键也会替你松开。

### 看不见也照常工作

把窗口最小化、关闭或者用别的窗口挡住,它继续做它的事。窗口看不见时 macOS 不再截取那个桌面,所以也不花额外的力气。

## 工作原理

```mermaid
flowchart LR
    subgraph you["你的桌面"]
        apps["你正在用的 App"]
        window["Skydive Window"]
    end
    subgraph agent["智能体的桌面 · 另一个 macOS 账户"]
        skydive["Skydive"]
        relay["中转程序"]
        its["它正在用的 App"]
    end
    hands(["你的鼠标和键盘"]) --> apps
    skydive -- "① 它的鼠标键盘事件<br/>被 macOS 送到你这边" --> window
    window -- "② 拦下,送回去" --> relay
    relay -- "③ 只在它的桌面上生效" --> its
    agent -. "④ 画面(屏幕共享,仅限本机)" .-> window
```

光有第二个账户不够。我们在 macOS 15 和 26 上实测发现,Skydive 发送事件的方式总是作用于**坐在 Mac 前的那个人**,哪怕它自己在另一个账户里运行。所以这个 App 守在你的桌面上,认出来自那个账户的事件,拦下来送回它自己的桌面。

如果 App 退出或崩溃,就没有人守着了。所以那边的中转程序会立刻暂停智能体的所有程序,等 App 回来再继续。它不会在无人看守时碰到你的鼠标。

完整的推导、实测数据和方案比较见[设计说明](docs/design.md)。

## 两种模式

| | 旁观(默认) | 接管 |
|---|---|---|
| 你的鼠标划过窗口 | 智能体感觉不到 | 操作的是它的桌面 |
| 键盘和 ⌘E 等快捷键 | 归你 | 归它的桌面 |
| ⌘Tab、⌘空格等系统快捷键 | 归你 | 仍然归你 |
| 怎么进入 | 切换到别的窗口、最小化,或按 ⌃⌥⌘H | 双击画面,点工具栏「接管」,或按 ⌃⌥⌘H |
| 窗口边框 | 无 | 高亮 |

默认旁观是有原因的:如果窗口照常转发鼠标,你只是划过它也会打扰智能体。

## 可以配合哪些智能体

这个桌面不挑 App。只要是在 macOS 上运行、靠鼠标键盘操作的智能体,都可以在里面登录使用。

| 智能体 | 怎么用 | 验证情况 |
|---|---|---|
| Skydive(ChatGPT) | 在它的桌面上登录 ChatGPT 并设置 Skydive,指针方式保持 CGEvent | 对照它的安装包分析过,用同样的事件测试过。**还没有用真实账号跑过** |
| [Freefall](https://github.com/walidboulanouar/freefall) | 在它的桌面上安装,选 Drive 模式并共享整个屏幕 | CI 每次都用 0.3.0 真实运行:你动鼠标不会让它停,你接管时它会让位 |
| 其他 | 在它的桌面上安装并授权 | 用 `CGEvent` 或 `IOHIDPostEvent` 发送事件的都适用 |

## 还包含这些

- **共享文件夹**:`/Users/Shared/Skydive Shared` 里的文件两边都能读写,它的桌面上有入口。除此之外,它看不到你个人文件夹里的内容。
- **菜单栏图标**:关闭窗口只是隐藏,从这里找回来。也可以关闭桌面、打开共享文件夹、删除桌面。
- **关掉用不到的后台服务**:它的桌面上没有小组件、Siri 和它的建议、照片分析,内存从约 1.3 GB 降到 0.9 GB。你自己的桌面不受影响。
- **看不见就不花力气**:窗口最小化或被挡住时停止传送画面,智能体照常工作。
- **只限本机**:防火墙规则让屏幕共享只回应这台 Mac 自己。如果你原本就开着屏幕共享,原来的连接方式不受影响。
- **密码不用你管**:智能体账户的密码随机生成,存在你的钥匙串里。
- **切换用户时让位**:其他人在这台 Mac 上登录使用时,智能体暂停,等你回来再继续。
- **中文和英文界面**,跟随系统语言。

## 常见问题

**它是插件、skill 还是 MCP?**<br />
都不是,它是一个用 npm 安装的命令,打开的是一个普通窗口。插件、skill 和 MCP 只能给 AI 增加说明和工具,Skydive 操作时用的仍然是你的鼠标。而且 Skydive 没有开放插件接口,这个 App 也不改动 ChatGPT,只是给它换了一个工作的地方。

**为什么不直接再开一个桌面空间,或者接一台虚拟显示器?**<br />
它们和你的桌面共用同一个指针和键盘焦点,Skydive 一动,你还是会受影响。

**为什么不用虚拟机?**<br />
可以,这个项目的第一版就是。但它要 60 GB 磁盘,分走一半内存,还只支持 Apple 芯片。第二个账户做到同样的隔离,代价小得多。

**它能看到我的屏幕和文件吗?**<br />
看不到你的桌面。它在另一个没有管理员权限的账户里,只能访问那个账户的文件、共享文件夹,以及你自己设为所有人可读的内容。

**我退出 App 之后它还会继续工作吗?**<br />
不会,它会原地暂停,打开 App 后继续。想让它在后台工作,最小化或关闭窗口就好,不要退出。

**接管时要先让 Skydive 停下吗?**<br />
最好是。隔着这一层,它可能察觉不到是你在动鼠标,会继续做自己的事。

**我在输入密码时它会受影响吗?**<br />
不会。实测在密码框获得焦点时,两边仍然互不干扰。

**安全吗?**<br />
建议把 macOS 更新到 26.6.1、15.7.9、14.8.9 或更高版本。更早的版本里,屏幕共享有一个可以绕过登录的漏洞(CVE-2026-65400)。

## 限制和尚未验证的部分

- **还没有用真实登录的 Skydive 测试过。** CI 上没有 ChatGPT 账号。已经验证的是桌面、指针、键盘和画面这一层。
- **麦克风没有验证。** Skydive 靠语音交流,而它运行在另一个账户的会话里。如果那边听不到声音,请先用文字输入,并在 Issues 里告诉我们。
- **在 macOS 26 上,它打开的菜单偶尔会自己合上**(实测 120 次里有 9 次没选中),要再点一次。这是在 GitHub 的虚拟 Mac 上测的,macOS 26 不支持那里的显卡,系统组件会反复崩溃,所以真机上可能不一样,还没有测过。
- Skydive 对订阅和地区的要求,这个 App 不改变。
- 同一个 ChatGPT 账号在两边同时登录是否有限制,由 OpenAI 决定。
- 同一时刻只能有一个屏幕共享会话。Apple 的许可协议对远程使用 macOS 有限制,商用前请自行确认。

每一项验证在哪里、怎么做的,见[设计说明](docs/design.md#验证状态)。

## 文档

- [设计说明](docs/design.md):问题的根源、实测数据、方案比较、协议细节、模块划分、验证状态
- [端到端测试](Tests/EndToEnd/separation.sh):在真实的 macOS 上证明两边互不干扰,也是了解它如何工作的最快方式

## 社区

用真实的 Skydive 试过,无论成功还是失败,都欢迎在 [Issues](https://github.com/Fredick-nc/skydive-with-window/issues) 里说一声,并附上 macOS 和 ChatGPT 的版本。这是目前最有用的帮助。

## 参与贡献

从源码编译、安装并打开,需要 Command Line Tools(`xcode-select --install`):

```bash
make run
```

运行单元测试需要 Xcode:

```bash
make test
```

端到端测试会创建账户、修改系统权限,只在 CI 里运行。改动输入或画面的代码后,请以 CI 的结果为准。

发布新版本:修改 [Info.plist](Resources/Info.plist) 里的版本号并合并到 main,安装包会自动编译、在 Apple 芯片和 Intel 上试装,然后发布。

<a href="https://github.com/Fredick-nc/skydive-with-window/graphs/contributors"><img src="https://contrib.rocks/image?repo=Fredick-nc/skydive-with-window" alt="贡献者" /></a>

感谢这些项目:[Freefall](https://github.com/walidboulanouar/freefall) 展示了智能体如何和人共用一台 Mac,[REA](https://github.com/morluto/rea) 帮助看清了 Skydive 的工作方式,[remotex](https://github.com/andrewtheguy/remotex) 记录了 Apple 屏幕共享的协议。

## 免责声明

本项目与 OpenAI 和 Apple 无关,也未获得它们的认可。ChatGPT 和 Skydive 是 OpenAI 的产品。本项目不包含、不修改它们的任何代码。

智能体会在你的电脑上执行真实的操作。第二个账户把它和你的文件隔开,但不会阻止它在自己登录的网站上做错事。重要的操作请自己确认。

## 许可证

[MIT](LICENSE)
