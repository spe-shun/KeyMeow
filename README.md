# KeyRibbon

演示快捷键或录制教程时，让观众看清你刚刚按了什么。KeyRibbon 把按键变成桌面上的一排半透明键帽。组合键占一格，连按四次方向键显示为 `→ ×4`，停下来后逐个淡出。

**[下载 macOS 版](https://github.com/spe-shun/KeyRibbon/releases/latest)**　·　macOS 13 及以上　·　Apple Silicon 和 Intel　·　[MIT](LICENSE)

![KeyRibbon 实际动效：F14、组合键与连续方向键从右滑入](docs/media/hero.gif)

## 选一套键帽

点击菜单栏的 KeyRibbon 图标即可切换外观。**液态玻璃**是默认样式，在 macOS 26 及以后使用系统 Liquid Glass，早期系统使用原生磨砂材质。**原版双色**保留初版的暖白和深墨色，最新一组最醒目。**经典 Mac**采用银灰色键帽和细边框，适合喜欢简洁桌面的人。

![同一组快捷键在液态玻璃、原版双色、经典 Mac 三种主题下的实际外观](docs/media/styles.png)

## 放在合适的位置

键帽可以放在屏幕上方或下方，每一排都能选靠左、居中或靠右，默认在右下角。使用多台显示器时，按键会出现在鼠标所在的那一台。浮层能穿透点击，输入焦点留在正在操作的应用。

默认最多显示 4 组，每组从首次按下起保留 3 秒。显示数量、时长和不透明度都可以在菜单里调整，设置会在下次启动时恢复。开启 macOS 的「减弱动态效果」后，键帽会在选定位置淡入淡出。

## 开始使用

1. 从[版本页](https://github.com/spe-shun/KeyRibbon/releases/latest)下载压缩包，解压后将 `KeyRibbon.app` 移入「应用程序」并打开。
2. 点击菜单栏的 KeyRibbon 图标，选择「预览按键效果」。预览可以在授权前使用。
3. 选择「允许输入监控…」，在「系统设置 → 隐私与安全性 → 输入监控」中允许 KeyRibbon。如果 macOS 提示重启应用，请按系统提示操作。

## 输入和隐私

支持 F1–F20（包括 F14）、修饰键、组合键、方向键及系统送达的常见亮度、音量和播放控制。KeyRibbon 在当前登录会话中只读监听。如果改键工具已将 F14 替换为 Esc，浮层显示会话收到的 Esc。

按键历史只保存在内存中。检测到系统安全输入时会清空浮层；如果系统停止送达事件，已有键帽会按原定时间消失。在菜单中暂停显示会移除监听。应用使用 Swift、AppKit 和 Core Animation，空闲时浮窗隐藏，动画和到期计时器均已停止。

## 从源码构建

使用 Xcode 26 或更高版本打开 [KeyRibbon.xcodeproj](KeyRibbon.xcodeproj)，选择 KeyRibbon 运行。也可以在仓库目录构建 Release 版本。

```sh
./build.sh
open build/KeyRibbon.app
```

发布包使用本地临时签名，尚未经过 Apple 公证。修改源码并重新构建后，系统可能要求重新授予输入监控权限。

KeyRibbon 采用 [MIT 许可证](LICENSE)。
