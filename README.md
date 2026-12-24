# ACE 调试台 · iOS 遥控端

`ACE仪表调试台-离线版-1.0.0.apk` 的 iPhone 端。

APK 本体是一个 71 MB 的包：`classes.dex` 只有 27 KB，是个 WebView 壳；真正的重头戏在 `assets/bundle.00~08`，拼起来是一个完整的 aarch64 Linux 根目录（busybox、Python 3.12、qemu-system-arm，还有 `opt/ace/emu/live_console.py`）。安卓能这么干是因为允许 `fork/exec` 自己的二进制、允许 `chroot`。iOS 三样都不允许，所以 **APK 不可能变成可运行的 IPA**。

这个 App 做的是把 iPhone 当成那块屏幕和触控板：

```
iPhone ──http──► http://<后端IP>:8766/m/   手机版调试台 UI
              ◄── /api/fb.png  854×480 帧
              ◄── /api/state /api/set /api/poll
```

后端跑在电脑或安卓上，iPhone 只负责显示和转发操作，功能跟安卓 App 里那套手机版 UI 一致。

## 后端必须监听 0.0.0.0

```bash
cd /opt/ace/emu
python3 live_console.py --host 0.0.0.0 --port 8766
```

默认绑 `127.0.0.1`，手机永远连不上。电脑浏览器打开 `http://<电脑IP>:8766/api/info` 能看到 JSON 就对了。

## 编译

推送到 `main` 会自动跑 `.github/workflows/build-ipa.yml`（macos-14），IPA 传到 Release。本地 Mac 上跑：

```bash
bash build-unsigned-ipa.sh
# build/ACEConsole-iOS-v1.0.0-unsigned.ipa
```

## 签名

IPA 未签名，装之前要签：Sideloadly + 免费 Apple ID（7 天）、AltStore/SideStore（自动续签）、TrollStore（iOS 14.0–16.6.1，永久）。

首次打开必须允许「本地网络」，否则扫不到后端。

## 目录

```
Sources/
  Target.swift        后端地址模型
  AppModel.swift      状态、最近连接、/24 扫描
  ConnectView.swift   连接页
  ConsoleScreen.swift WKWebView 容器 + 失败重试
Resources/Info.plist  NSLocalNetworkUsageDescription + ATS 放行
build-unsigned-ipa.sh
```
