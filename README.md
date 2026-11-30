# KeyRibbon

KeyRibbon 是一个原生 macOS 菜单栏应用。按键从屏幕右下角滑入，最新一组使用浅色半透明键帽，先前的键帽逐渐变深并向左移动。默认同时保留 4 组，每组自首次按下起最多显示 3 秒。浮层支持鼠标穿透，在输入或切换应用时不会抢焦点。

## 使用

从 [GitHub Releases](https://github.com/spe-shun/KeyRibbon/releases/latest) 下载 macOS 压缩包，解压并将 `KeyRibbon.app` 移入「应用程序」。打开应用后，点击菜单栏的键盘图标。选「预览按键效果」即可看到 F14、组合键和连续方向键的演示。要显示实际输入，选「允许输入监控…」，在 macOS 的「隐私与安全性 → 输入监控」中允许 KeyRibbon。授权后再次打开键盘菜单即可重新检测；如果 macOS 提示退出并重新打开，请按系统提示操作。

菜单里可以调整显示数量、停留时间和键帽不透明度，也可以暂停显示。组合键共用一张键帽，快速连按相同按键会显示次数。每张键帽的显示时长从第一次按下计算，连发计数不会让它一直留在屏幕上。多屏时，浮层使用按键发生时鼠标所在的显示器。系统已启用「减弱动态效果」时，键帽原位淡入淡出。

## 构建

使用 Xcode 打开 [KeyRibbon.xcodeproj](KeyRibbon.xcodeproj)，选择 KeyRibbon 运行。要生成可直接打开的本地 Release 包，在项目目录运行：

```sh
./build.sh
open build/KeyRibbon.app
```

部署目标为 macOS 13 或以上。Release 包采用本地临时签名，包含 Apple Silicon 和 Intel 架构。修改代码并重新构建后，macOS 可能要求重新授予输入监控权限。工程只使用 macOS 自带框架。

## 输入与资源占用

[KeyboardMonitor.swift](KeyRibbon/KeyboardMonitor.swift) 在登录会话的事件队列头部注册只读监听。F1–F20 和方向键按虚拟键码命名，普通键使用当前键盘布局。单独按下修饰键时，松开后显示。系统送来的标准亮度、音量和播放控制事件按功能名称显示。如果改键软件已经将物理 F14 替换成 Esc，浮层只能根据当前会话收到的事件显示。全局输入监控由系统授权。检测到系统安全输入时清空浮层；如果系统已停止送达事件，已有键帽会在原定时限内消失。按键只保存在内存，应用只持久化外观设置和暂停状态。

[RibbonOverlay.swift](KeyRibbon/RibbonOverlay.swift) 复用一个狭窄的透明 AppKit 面板。[KeycapLayer.swift](KeyRibbon/KeycapLayer.swift) 将移动和渐隐交给 Core Animation，第一张键帽到期时用一次性计时器清理。空闲时面板隐藏，过期计时器和动画全部结束。暂停显示会移除键盘监听。

## 许可证

KeyRibbon 采用 [MIT 许可证](LICENSE)。
