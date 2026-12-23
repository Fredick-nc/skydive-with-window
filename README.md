# Skydive Window

让 ChatGPT 的 Skydive 在**一个窗口里的独立桌面**上干活,不再和你抢鼠标。

你继续用自己的 Mac。Skydive 在窗口里用另一台(虚拟的)Mac,有自己的指针、键盘和屏幕。窗口可以最小化、被挡住或关掉,它照常工作。

> 本项目与 OpenAI 无关,不修改、不包含 ChatGPT 或 Skydive 的任何代码。

## 使用

需要 Apple 芯片的 Mac、macOS 14 或更高、60 GB 可用磁盘空间,建议 16 GB 以上内存。Skydive 自己要求 macOS 26,所以要用它的话,请先把你的 Mac 也更新到 macOS 26:新桌面能装到哪个版本,由你的 Mac 决定。编译只需要 Command Line Tools(`xcode-select --install`),不需要 Xcode。

```bash
git clone https://github.com/Fredick-nc/skydive-with-window
```

```bash
cd skydive-with-window && make run
```

第一次使用:

1. 点「创建桌面」。App 会从 Apple 下载并安装 macOS,只需一次。这期间可以最小化窗口,下载中断后能接着下。
2. 双击画面接管,完成 macOS 自带的设置。
3. 在这个桌面的访达里打开 `My Shared Files`,运行 `Prepare Skydive`。它会关掉这个桌面的休眠和锁屏,然后让你选择 Skydive 或 Freefall。
4. 安装并登录你选的那个,允许它请求的权限。Freefall 请选 Drive 模式,并共享整个屏幕。
5. 把任务交给它,然后切换到任意其他 App,控制权就自动交还了。

## 两种模式

| | 旁观(默认) | 接管 |
|---|---|---|
| 你的鼠标划过窗口 | Skydive 感觉不到 | 操作的是它的桌面 |
| 键盘和 ⌘Q 等快捷键 | 归你的 Mac | 归它的桌面 |
| 怎么进入 | 切换到其他窗口或最小化,自动回到旁观 | 双击画面,或点工具栏「接管」 |
| 快捷键 | ⌃⌥⌘H 交还 | ⌃⌥⌘H 接管(窗口在前台时) |
| 窗口边框 | 无 | 高亮 |

默认旁观是有原因的:Skydive 发现桌面上的鼠标被人移动就会停下来让位。如果窗口照常转发鼠标,你只是划过它也会打断任务。

## 其他

- **退出再打开**:退出时整个桌面存到磁盘,下次从原处继续。关闭窗口只是隐藏,从菜单栏图标可以找回来。
- **传文件**:两边都能看到你个人文件夹下的 `Skydive Shared`,在它的桌面上叫 `My Shared Files`。除此之外,Skydive 看不到你 Mac 上的文件和屏幕。
- **语音**:创建桌面时可以允许使用麦克风。之后要改,先在它的桌面里关机,再从菜单里切换。
- **其他智能体**:这个桌面不挑 App,能在 macOS 上运行的智能体都可以装进去。各自怎么适配见[接入智能体](docs/design.md#接入智能体)。

## 限制

- 两套 macOS 同时运行,8 GB 内存的 Mac 会明显变慢。
- 它的桌面是一台新电脑,要重新登录 ChatGPT 和你要用的网站。
- Skydive 对订阅和地区有要求,这个 App 不改变这些条件。
- Apple 的许可协议限制 macOS 虚拟机的数量(每台 Mac 最多两台)和用途,商用前请自行确认。

已验证和尚未验证的内容见 [docs/design.md](docs/design.md#验证状态)。

## 开发

```bash
make test
```

模块划分和选型理由见 [docs/design.md](docs/design.md)。
