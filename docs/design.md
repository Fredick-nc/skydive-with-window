# 设计说明

## 问题出在哪里

macOS 的每个图形会话只有一个 WindowServer,也就只有**一个系统指针**和一个键盘焦点。Skydive 观察并操作的正是你所在的这个会话,所以冲突是双向的:

- 它移动指针时,你的鼠标跟着跑。
- 你移动鼠标时,它把这当成「用户要接管」而停下。

Skydive 是闭源的,指针怎么移动、何时让位都写在它自己的程序里,没有公开的开关。因此能改的不是 Skydive,而是**它所在的会话**。

### 关于 Freefall

[Freefall](https://github.com/walidboulanouar/freefall) 是功能相近的独立开源项目,并不是 Skydive 底层框架的开源版本。它的代码仍然很有参考价值,因为它必须解决同一个问题(以下基于提交 `67d3757`):

| Freefall 的模式 | 事件送到哪里 | 系统指针 |
|---|---|---|
| Drive | `CGEvent.post(tap: .cghidEventTap)`,系统输入流 | 被移动 |
| Background | 先用辅助功能 API,不行再用 `CGEvent.postToPid` 送给单个进程 | 不动 |

- 见 `EventPoster.swift` 的 `deliver` 和 `Executor.swift`。
- 「用户优先」由 `Safety.swift` 的 `InputArbiter` 实现:0.25 秒内出现 3 次非自身的指针移动,就算用户接管。Skydive 公开描述的行为与此一致,但它的内部实现没有验证过。

## 方案比较

| 方案 | 能用于闭源的 Skydive | 指针隔离 | 最小化后继续 | 代价 |
|---|---|---|---|---|
| 按进程投递事件(Freefall Background) | 否,必须由智能体自己这样发送 | 是 | 是 | 部分 App 不响应后台事件 |
| 虚拟显示器或另一个「空间」 | 是 | **否**,仍是同一个指针 | 是 | 使用私有 API |
| 第二个用户 + 屏幕共享连回本机 | 是 | 是 | 是 | 要改系统设置、建账户,系统自带客户端不支持连接自己 |
| 注入或修改 ChatGPT | 是 | 不确定 | 不确定 | 破坏签名,每次更新都可能失效 |
| **窗口里的 macOS 虚拟机(采用)** | **是** | **是**,独立的 WindowServer | **是** | 内存和磁盘 |

虚拟机是唯一一个既不用改 Skydive、又能彻底隔离,还正好表现为「一个可以最小化的桌面窗口」的方案。它只用 Apple 的公开框架 Virtualization.framework。

VirtualBuddy、UTM、Tart 等通用虚拟机工具也能运行 macOS。这个项目多做的是面向智能体的部分:默认旁观、离开窗口自动交还、固定分辨率,以及关闭客体的休眠和锁屏。

## 关键决定

**输入隔离放在画面视图 `GuestScreen` 里。** 虚拟机的指针和你的指针已经分开,但虚拟机窗口会把你在它上面的操作转发进去,这同样会让 Skydive 停下。最初的做法是在窗口的 `sendEvent` 里丢弃事件,用真虚拟机一测,打的字照样漏了进去:Virtualization.framework 用事件监视器读键盘,比窗口更早拿到按键。所以拦截必须放在它最终调用的那个视图上。接管时按 ⌃⌥⌘H 也在这里处理,等不到菜单。

**交还时松开还按着的键和鼠标按钮。** 比如你按住 Shift 点到别的窗口,松开的动作不会再传进去,智能体之后打的字就全带着 Shift。

**窗口成为前台之后才算接管。** 交还靠的是「窗口不再是前台」这个信号,如果还没到前台就开始接管,这个信号永远不会来。最小化是例外:窗口进了程序坞仍可能算前台,所以单独处理。

**离开窗口就回到旁观。** 接管是需要主动做的事,交还不应该靠记性。

**分辨率固定为 1920×1200,窗口只负责缩放。** 如果调整窗口会改变客体分辨率,屏幕上的按钮就会在 Skydive 点击的途中移位。

**退出即挂起。** macOS 客体收到关机请求只会弹出确认框,不会自己关机。把会话存到磁盘既不丢工作,也不用等。存档只在与磁盘状态一致时有效,因此恢复后立即删除,并且写完整之后才改名生效。

## 接入智能体

桌面和智能体之间没有接口,也不需要接口:智能体只要是能在 macOS 上运行的 App,装进去就行。真正需要适配的只有三件事,都由这个项目承担:

| 智能体的要求 | 谁来满足 |
|---|---|
| 指针归它一个用,别人一动就停 | 旁观模式不转发你的鼠标和键盘(`GuestScreen`) |
| 屏幕不能睡、不能锁 | 准备脚本(`Resources/Guest/`) |
| 屏幕录制、辅助功能等权限 | 你在它的桌面里点一次允许,与你自己的 Mac 无关 |

准备脚本会问让谁来工作:

| | Skydive | Freefall |
|---|---|---|
| 安装 | 打开 ChatGPT 下载页,自己登录 | 运行它官方的安装脚本(会核对校验和) |
| 应选的模式 | 没有选项 | **Drive**。它在你自己的 Mac 上会抢指针,在这里指针本来就归它,而且比 Background 兼容更多 App |
| 应共享的范围 | 没有选项 | **整个屏幕**。限定为单个 App 时,在 macOS 26 上测到 Drive 会把程序坞的透明窗口当成遮挡而拒绝点击 |
| 你动鼠标时 | 停下让位 | Drive 模式下 0.25 秒内 3 次移动就停下 |
| 账号 | ChatGPT 订阅,受地区限制 | 自带模型 key,或本地模型 |

如果只用 Freefall,而且要操作的 App 都能响应后台事件,那么直接在自己的 Mac 上用它的 Background 模式更省资源,不需要这个项目。

想用脚本驱动 Freefall 时要注意:只有启动后台服务的那个 App 默认能用 Drive,其他客户端(包括它自己的 `freefall-client`)要先在配置里写 `drive_allowed = true`。完整例子见 `Tests/EndToEnd/Freefall/run.sh`。

## 模块

```text
Sources/
├── DesktopCore/      规则和文件布局,只依赖 Foundation
│   ├── DesktopPhase    桌面的状态,界面由它决定
│   ├── HardwarePlan    分多少 CPU 和内存,Mac 够不够用
│   ├── DesktopBundle   磁盘上的文件,以及安装、存档何时算完整
│   └── SharedFolder    两个桌面共用的文件夹
├── DesktopVM/        唯一接触 Virtualization.framework 的模块
│   ├── DesktopInstaller、RestoreImageDownloader    创建一次
│   └── DesktopMachine、MachineConfiguration        启动、挂起、恢复
└── SkydiveWindow/    AppKit 应用
    ├── Session/        状态的唯一持有者,连接界面与虚拟机
    ├── Window/         窗口、输入隔离、状态页
    └── Menus/          菜单与对话框
Resources/Guest/      在客体桌面里运行的准备脚本
```

依赖只有一个方向:`SkydiveWindow → DesktopVM → DesktopCore`。

## 验证状态

### 已经验证

每次推送都由 CI 在 GitHub 的 Mac 上重新检查:

| 结论 | 怎么验证的 |
|---|---|
| 旁观时,鼠标划过、点击和打字都进不了虚拟桌面(0 个输入事件);接管后同样的动作能进去 | `Tests/EndToEnd/Isolation`:真虚拟机、真窗口、真指针 |
| 双击接管;⌃⌥⌘H 和最小化交还;交还时松开还按着的键和鼠标按钮 | 同上 |
| 最小化后虚拟桌面继续运行 | 同上 |
| Freefall 的 Drive 模式能在虚拟的 Mac 上工作;同一桌面上的指针被别人移动时,它会停下 | `Tests/EndToEnd/Freefall`:真的 Freefall v0.3.0 |
| App 能编译、打包、签名;文件布局、硬件分配、窗口行为和中文翻译 | `make test` 和打包检查 |

第一行里的虚拟桌面是一个很小的 Linux,不是 macOS:GitHub 能跑虚拟机的 Mac 是 Intel 的,而 macOS 虚拟机只能在 Apple 芯片上运行。两者走的是同一条输入路径(`NSWindow` → `VZVirtualMachineView` → 虚拟输入设备),但输入设备的型号不同。

### 尚未验证

以下几项需要一台 Apple 芯片的真 Mac:

- 下载并安装 macOS,第一次启动,以及准备脚本在里面的实际效果。
- 退出时存档、再打开时恢复。可以先运行 `Tests/EndToEnd/Saving/run.sh`,几秒钟就能知道当前的设备组合能否存档。
- 麦克风传入虚拟桌面。
- **Skydive 本身**:能否在虚拟机里登录和运行。它的「有人动鼠标就停」来自公开描述,没有实测过。

Skydive 的内部实现也没有分析过,本文关于它的内容都来自公开资料。
