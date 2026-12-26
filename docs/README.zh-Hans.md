# AI-Awake Lockscreen

[English](../README.md) · **简体中文** · [繁體中文](README.zh-Hant.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Deutsch](README.de.md) · [Français](README.fr.md) · [Español](README.es.md)

## 锁住屏幕，让 AI 继续工作。

让 AI 写代码、跑测试，自己去吃顿饭。AI-Awake Lockscreen 让 Mac 保持唤醒、屏幕常亮，还能用独立密码遮住所有显示器。孩子好奇按几下键盘，或者有人走到你的电脑前，都不容易打断正在运行的任务。

**[↓ 免费下载 Mac 版](https://github.com/jason-jm/AI-Awake-Lockscreen/releases/latest/download/AI-Awake-Lockscreen-universal.dmg)** · [SHA-256](https://github.com/jason-jm/AI-Awake-Lockscreen/releases/latest/download/AI-Awake-Lockscreen-universal.dmg.sha256) · [所有版本](https://github.com/jason-jm/AI-Awake-Lockscreen/releases)

免费开源 · MIT · macOS 13+ · Apple silicon + Intel

![AI-Awake Lockscreen 菜单和全屏应用锁](images/zh-Hans.jpg)

## 怎么用

**从 Keep Awake 升级？** 请先解锁并退出旧版，将旧应用移出「应用程序」，再安装 AI-Awake Lockscreen。原设置和应用锁密码会沿用。

1. 打开 DMG，把 **AI-Awake Lockscreen** 拖到「应用程序」并打开。支持 macOS 13 及以上版本，兼容 Apple 芯片和 Intel Mac。
2. 点击菜单栏的咖啡杯。打开主开关，Mac 和屏幕就不会因空闲而睡眠。点击地球图标可切换语言，默认跟随系统。
3. 启动 AI 任务，点击 **立即锁定**。首次使用时设置至少 6 个字符的独立应用锁密码，请勿使用 Mac 登录密码。离开前确认每块屏幕都已被遮住。
4. 回来后输入应用锁密码，即可继续使用电脑。保持唤醒会恢复到锁定前的状态。

## 什么时候让 Mac 休眠？

**自动暂停** 让 Mac 恢复系统默认的睡眠策略。**定时休眠** 可以指定日期和时间、设置倒计时，或安排每天休眠。请保持应用运行。锁定期间，自动暂停倒计时会暂停，到期的休眠计划会跳过本次。

## 哪些任务可以继续？

后台 AI 任务、终端命令、编译和下载通常可以继续。需要查看或操作桌面的任务可能暂停。合盖、电量过低或设备管理策略仍可能让电脑睡眠。

**应用锁适合防止误操作和随手使用。** 强制退出应用、应用崩溃或重启都会解除遮挡。需要严格保护敏感数据时，请使用 macOS 系统锁屏。

## 隐私与权限

无需账号，不收集使用统计，也不连接网络服务。密码校验值保存在本机钥匙串。保持唤醒、定时休眠和应用锁无需模拟输入权限。**模拟输入** 在新安装时默认关闭。启用并授权后，锁定时可定时发送选定的功能键，请避开已绑定快捷操作的按键。

---

[构建与贡献](../CONTRIBUTING.md) · [安全与密码恢复](../SECURITY.md) · [开源许可](../LICENSE)
