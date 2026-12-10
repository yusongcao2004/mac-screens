# mac-screens

[English](README.md) · 简体中文 · [Deutsch](README.de.md)

我在 macOS 上用这个 shell 命令让显示器休眠，同时让任务继续运行。如果我想让显示器保持通电，也可以改为在每个屏幕上放一个黑色窗口。下面的例子我都在仓库目录里运行。

## 让显示器休眠

我先在终端里预览休眠和唤醒命令。

```sh
./mac-screens --dry-run off
./mac-screens --dry-run on
```

要真正发出休眠请求，我需要一个能访问 launchd 的 macOS 登录会话，以及一个支持文件描述符的 `lockf` 版本。

```sh
./mac-screens off
```

这会在 launchd 注册一个临时任务来运行 `caffeinate -i -m -s`，请求 macOS 让显示器休眠，然后回到终端。这个任务请求防止系统空闲休眠和磁盘休眠。额外的系统休眠断言只在接通电源时生效。如果鼠标唤醒了显示器，这个任务仍然保持注册。

```sh
./mac-screens status
./mac-screens on
```

我用 `status` 查看当前会话里注册的任务。即使有显示器亮着，它也可能输出 `OFF`。我在同一个会话里运行 `on` 来移除任务并请求唤醒。也可以运行 `./mac-screens toggle`，根据已注册的任务来切换。

只要我之后还能回到同一个会话运行 `on`，就可以用 `./mac-screens off --lock` 每两秒请求一次休眠。一旦开始，之后再发出 `off` 请求时，重复也会继续。我的账户仍按它平时的锁屏设置执行。

## 遮住屏幕

装好 Xcode Command Line Tools 和 macOS SDK 后，我先构建一次辅助程序。

```sh
mkdir -p build
clang -fobjc-arc blackout.m -framework Cocoa -framework CoreGraphics -framework IOKit -o build/blackout
```

在图形登录会话里，我用这个命令启动遮挡。

```sh
./mac-screens black
```

辅助程序会为系统和显示器请求防止空闲休眠，并在启动时存在的每个屏幕上打开一个黑色窗口。遮挡处于焦点时，点击任意窗口或按任意键就可以关闭它。需要保护我的会话时，我使用系统锁屏。

## 检查空闲休眠标志

我的合成示例故意让系统和显示器都保持唤醒。我可以在不改变任何电源设置的情况下检查它。

```sh
./mac-screens check-idle < examples/display-held.txt
```

我期望看到 `FAIL: an assertion prevents display idle sleep`，退出码为 1。只清除显示器那个标志后，同样的检查会输出 `PASS` 并返回 0。

```sh
sed '/PreventUserIdleDisplaySleep/s/1$/0/' examples/display-held.txt | ./mac-screens check-idle
```

要读取实时状态，我用 `pmset -g assertions | ./mac-screens check-idle`。这两个标志描述的是全系统的空闲休眠策略。标志缺失、重复或格式错误时，退出码为 2。

## 运行测试

```sh
./tests/run.sh
```

我用 Bash 和标准命令行工具运行离线测试套件。它用模拟的系统命令检查示例、命令参数和任务状态切换。如果有 macOS SDK 和 clang，它还会编译并链接黑色窗口辅助程序，以及 `assert_test.m` 里那个持续五秒的电源断言探测程序。显示器的实际休眠和唤醒、真实的任务状态切换以及与黑色窗口的交互，仍然需要在图形会话里测试。
