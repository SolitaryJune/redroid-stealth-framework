# Redroid Stealth Framework (RSF)

[English](#english) | [中文说明](#chinese)

---

<a name="english"></a>
# Redroid Stealth Framework (RSF)

**Production-grade system-level stealth, dual-stack IPv6 routing, and enterprise anti-tamper compatibility framework for Redroid (Android 11 Cloud Container).**

[![License](https://img.shields.io/badge/license-Apache%202.0-blue.svg)](LICENSE)
[![Android Version](https://img.shields.io/badge/Android-11%20(Redroid)-green.svg)](https://github.com/remote-android/redroid-doc)
[![IPv6 Ready](https://img.shields.io/badge/IPv6-Native%20%2B%20NAT66-purple.svg)]()

## 🌟 Overview

Enterprise and banking Android applications (protected by commercial app-hardening solutions such as Bangcle / SecNeo / DingXiang) enforce strict security policies:
1. **Anti-Hook & Anti-Tamper**: Traditional runtime hooks (Frida, Xposed, LSPosed) are actively detected and cause immediate process termination.
2. **Network Topology Enforcements**: Demands active Wi-Fi or Cellular connections; rejects wired `TYPE_ETHERNET` connections common in Docker/Redroid containers, presenting blocking modal warnings (*"您的设备移动网络/WLAN未开启"*).
3. **Display Protection (`FLAG_SECURE`)**: Marks application windows with `FLAG_SECURE (0x2000)`, preventing headless screenshots and GUI automation via SurfaceFlinger (`PERMISSION_DENIED`).
4. **IPv6 Routing & Resolution**: Modern banking endpoints prioritize IPv6. Container environments often face DNS timeout errors (e.g. `MPCC011`/`MPCC005`) due to ULA misconfiguration or broken IPv6 dual-stack routing.

**Redroid Stealth Framework (RSF)** solves all these challenges at the **system framework and kernel level**, requiring zero application repackaging, zero Xposed/Frida modules, and achieving 100% cold-reboot persistence.

---

## 🏛️ Architecture & Key Components

```
+-------------------------------------------------------------------------+
|                              Host Machine                               |
|  - Kernel sysctl: net.ipv6.conf.all.forwarding = 1                      |
|  - ip6tables: NAT66 MASQUERADE for Docker IPv6 Subnet                   |
|  - Docker Network: redroid-v6 (2001:db8:d0c::/64)                       |
+------------------------------------+------------------------------------+
                                     |
                                     v
+------------------------------------+------------------------------------+
|                      Redroid Container (Android 11)                     |
|                                                                         |
|  +-------------------------------------------------------------------+  |
|  | Init Persistence (/vendor/etc/init/redroid_stealth_persist.rc)     |  |
|  | - post-fs-data & boot hooks (/vendor/bin/redroid_stealth_boot.sh) |  |
|  | - Kernel IPv6 rule 30000 lookup main; accept_ra=2                 |  |
|  | - adbd keepalive (:15B3) & 4MB logcat buffer                       |  |
|  +-------------------------------------------------------------------+  |
|                                                                         |
|  +-------------------------------------------------------------------+  |
|  | System Framework Patches                                          |  |
|  |                                                                   |  |
|  | 1. WindowManagerService.smali (services.jar)                      |  |
|  |    * Precision Modal Suppression: Intercepts 880x508 alerts        |  |
|  |    * Strips FLAG_SECURE (0x2000) for target banking package        |  |
|  |    * Preserves DingXiang/Captcha dialogs & WebViews               |  |
|  |                                                                   |  |
|  | 2. EthernetService & ConnectivityService                          |  |
|  |    * Maps TYPE_ETHERNET -> TYPE_WIFI                              |  |
|  |    * Injects simulated SSID ("Xiaomi_Home_5G") and RSSI            |  |
|  +-------------------------------------------------------------------+  |
|                                                                         |
|  +-------------------------------------------------------------------+  |
|  | Target Application (e.g. com.ecitic.bank.mobile)                  |  |
|  | - Fully untampered APK (Bangcle / SecNeo signatures intact)        |  |
|  | - Direct communication over live IPv6 without MPCC network errors |  |
|  +-------------------------------------------------------------------+  |
+-------------------------------------------------------------------------+
```

---

## 🚀 Features

- **Zero-Detection System Patching**: Patches are applied directly to Android `services.jar` and `ethernet-service.jar` at the Smali level. Completely undetectable by app-level signature or hook scanners.
- **Precision Window Hook**: Selectively neutralizes blocking network diagnostic dialogs (`w=880, h=508`) while allowing dynamic slider captchas, SMS dialogs, and biometrics to render and accept touch events.
- **Automated `FLAG_SECURE` Stripping**: Strips `0x2000` from `WindowManager.LayoutParams.flags` transparently, enabling headless screenshots and automation without `SurfaceFlinger` permission errors.
- **Dual-Stack Native IPv6 & NAT66**: Configures Docker container with native IPv6 routing and IPv6-first DNS resolution (`2001:4860:4860::8888`), eliminating `MPCC011` / `MPCC005` connection timeouts.
- **Virtual Wi-Fi Simulation**: Maps container `eth0` to Android Wi-Fi network agent, satisfying banking connectivity checks without physical Wi-Fi hardware.
- **Cold Reboot Persistence**: Survives `docker restart` and host reboot with automated init scripts (`/vendor/bin/redroid_stealth_boot.sh`), requiring zero post-boot manual intervention.

---

## 📂 Project Structure

```text
├── docker/
│   ├── 99-redroid-ipv6.conf         # Host sysctl IPv6 forwarding configuration
│   ├── rules.v6                     # NAT66 MASQUERADE ip6tables rules
│   └── redroid11-start.sh           # Container creation and launch orchestration
├── system/
│   ├── init/
│   │   ├── redroid_stealth_boot.sh  # Boot-time network, permissions & adbd watchdog
│   │   └── redroid_stealth_persist.rc # Android init service definitions
│   └── patches/
│       ├── patch_precision_wms.py   # Precision WindowManagerService Smali patcher
│       ├── patch_eth.py             # Ethernet-to-WiFi framework patcher
│       └── patch_network.py         # ConnectivityManager network capability patcher
├── tools/
│   ├── deploy.sh                    # Automated DEX assembly, JAR packaging & container reload
│   └── snap.py                      # Framebuffer / screencap grabber & PPM converter
└── README.md
```

---

## 🛠️ Quickstart

### 1. Host Network Configuration (IPv6 Forwarding & NAT66)

Apply sysctl configuration on host:
```bash
sudo cp docker/99-redroid-ipv6.conf /etc/sysctl.d/
sudo sysctl --system
```

Setup Docker IPv6 network and NAT66 masquerade:
```bash
docker network create --ipv6 --subnet=2001:db8:d0c::/64 redroid-v6
sudo ip6tables -t nat -A POSTROUTING -s 2001:db8:d0c::/64 ! -o br-+ -j MASQUERADE
```

### 2. Apply Framework Patches

Decompile Android 11 `services.jar` and apply precision hooks:
```bash
# Decompile services.jar classes2.dex
baksmali d services_classes2.dex -o services_smali2

# Apply precision WindowManagerService patch
python3 system/patches/patch_precision_wms.py

# Assemble and deploy
bash tools/deploy.sh
```

### 3. Deploy Init Persistence inside Container

Copy persistence scripts into container `/vendor`:
```bash
docker cp system/init/redroid_stealth_boot.sh redroid11:/vendor/bin/
docker cp system/init/redroid_stealth_persist.rc redroid11:/vendor/etc/init/
docker exec redroid11 chmod 755 /vendor/bin/redroid_stealth_boot.sh
```

Commit container as persistent baseline image:
```bash
docker commit redroid11 redroid11-teesim:citic-v6-persist
```

---

<a name="chinese"></a>
# 中文说明

**Redroid 容器企业级高防护应用兼容与隐身增强框架（Android 11 云手机方案）**

## 💡 解决的核心痛点

在基于 Redroid (Android 11) 的云手机 / 容器化环境中运行银行金融类高对抗应用（如中信银行 `com.ecitic.bank.mobile`，集成帮克/梆梆加固、顶象验证码等）时，常面临以下痛点：
1. **加固与反调试封杀**：使用 Frida/Xposed/LSPosed 等 Hook 工具会直接触发反调试崩溃退出。
2. **网络硬件形态检测**：银行 App 强制校验移动网络/WLAN，Redroid 原生为 `TYPE_ETHERNET` 有线网卡，App 会弹出不可关闭的模态对话框（“您的设备移动网络/WLAN未开启”）。
3. **截屏防录屏（`FLAG_SECURE`）**：窗口强制添加 `FLAG_SECURE (0x2000)`，自动化工具通过 `screencap` 截图时报错 `SurfaceFlinger: FB is protected: PERMISSION_DENIED`，界面变黑。
4. **IPv6 选路与接口超时**：银行服务器在双栈网络下优先解析 IPv6，容器网络若未做规范的 NAT66 与 RFC 6724 优先级配置，会导致通信握手挂起（如 `MPCC011` / `MPCC005` 超时），无法触发验证码或登录。

本项目通过 **纯系统底层 Smali 字节码改造 + Android Init 守护 + Linux 宿主 IPv6 NAT66 转发**，彻底攻克上述所有壁垒，且**不篡改目标 APK**、**零 Xposed/Frida 依赖**、**容器冷重启 100% 自愈持久化**。

## 🎯 核心技术实现

1. **精准 WindowManager 窗口拦截**：
   - 传统方案通杀 `type != 1` 导致滑块验证码或短信弹窗同时失效。
   - 本项目通过 `relayoutWindow` 与 `addWindow` 精确匹配网络诊断弹窗的特征尺寸（`880x508`），仅对阻断弹窗置零并取消焦点；
   - 顶象 5 字符点击验证码、滑块、密码输入等安全弹窗保持 100% 正常显示并可点击交互。
2. **无感 `FLAG_SECURE` 剥离**：
   - 在 `WindowManagerService` 创建窗口时自动剔除目标包名的 `0x2000` 标记，使 SurfaceFlinger 始终允许正常截屏，彻底解决自动化黑屏与权限受限问题。
3. **原生 IPv6 优先选路与 NAT66 固化**：
   - 宿主机配置内核 IPv6 转发及 `ip6tables` NAT66 规则；
   - 容器内设定纯净 IPv6 DNS，Bionic C 库 `getaddrinfo` 解析全部优先走 IPv6，消除银行端 `MPCC` 通信超时。
4. **以太网模拟无线网络（Ethernet-as-WiFi）**：
   - 修改 `services.jar` 与 `ethernet-service.jar`，在系统层将有线以太网透明映射为已连接的无线网络状态，上报虚拟 SSID（如 `Xiaomi_Home_5G`）。
5. **开机自启防竞态看门狗**：
   - 编写系统级 Init 脚本注入 `sys.boot_completed=1` 与 `post-fs-data`，内置 `:15B3` 端口看门狗防止 ADB 启动竞态，容器执行 `docker restart` 后无需人工干预自动就绪。

---

## 📜 许可证 (License)

本项目采用 [Apache License 2.0](LICENSE) 开源许可证。
欢迎用于技术研究、测试与云手机合规适配。
