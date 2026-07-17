# Quota Halo for Codex

一个轻量的 macOS Codex 额度悬浮卡片。

当前公开版本：`1.1.1`

![Quota Halo 悬浮卡片](docs/preview.png)

当 ChatGPT/Codex 位于前台时，它会在屏幕右下角显示：

- 5 小时额度剩余百分比和恢复时间（账号提供时）
- 本周额度剩余百分比和恢复日期
- 蓝紫渐变进度条

Quota Halo 会按照最新一条账户额度记录自动切换：同时提供 5 小时与周额度时显示双栏；只提供周额度时显示居中的单栏，不会从旧日志补出一个过期的 5 小时数字。

卡片可拖动、缩放并记住位置。单击卡片可收成漂浮球，再次单击即可展开。双额度使用双环，单额度使用单环，圆环中心显示所选额度的剩余整数。默认显示周额度，也可在右键菜单中切换为 5 小时额度。

它不占用 macOS 菜单栏，也不需要辅助功能权限。

## 交给 Codex 安装

把本仓库链接发给 Codex，并告诉它：

> 请检查这个仓库，阅读 `AGENTS.md` 和安装 Skill，然后帮我在 Mac 上安装 Quota Halo for Codex。安装后验证额度读取和开机启动。

Codex 会先检查源码，再在本机编译和安装。仓库不使用 `curl | sh` 形式的远程执行命令。

## 手动安装

需要 macOS 13 或更高版本，以及 Apple Command Line Tools。

```bash
git clone https://github.com/DantongSybil/codex-quota-halo.git
cd codex-quota-halo
./scripts/install.sh
```

默认安装到：

```text
~/Applications/Quota Halo for Codex.app
```

并创建当前用户的登录启动项。无需重启电脑。

登录启动项会在程序异常退出时自动拉起；主动选择退出后不会强制重启。

## 使用

- 单击卡片：收成漂浮球。
- 单击漂浮球：重新展开。
- 右键选择“收起时显示”：切换圆环中心显示周额度或 5 小时额度。
- 拖动卡片或漂浮球：移动位置。
- 拖动卡片右上角手柄：调整大小。
- 右键卡片或漂浮球：刷新、展开/收起、重置位置或退出。
- 切换到其他应用：自动隐藏；回到 ChatGPT/Codex：自动出现。

## 数据与隐私

程序只读取本机以下目录中的 Codex 会话日志：

```text
~/.codex/sessions
~/.codex/archived_sessions
```

它只提取最新一条账户级 `payload.rate_limits` 中的额度窗口、百分比和恢复时间：

- 不上传会话内容
- 不读取登录凭据
- 不连接任何服务器
- 不收集遥测数据

百分比来自日志中的 `100 - used_percent`。界面每 30 秒刷新一次；本机日志可能比服务端状态短暂滞后。若 OpenAI 在单额度与双额度之间切换，下一条新日志写入后界面会自动调整。

## 卸载

```bash
./scripts/uninstall.sh
```

同时清除卡片位置偏好：

```bash
./scripts/uninstall.sh --purge-preferences
```

## 从源码验证

```bash
./scripts/build-app.sh
./scripts/verify.sh
```

验证脚本会检查应用签名、Bundle ID、额度读取，并确认源码中不存在菜单栏实现。

## 许可证与声明

[MIT License](LICENSE)

本项目不是 OpenAI 官方产品。显示结果来自本机日志，可能与服务端状态存在短暂差异。
