# 交换机管理 (luci-app-switch-manager)

简体中文 | [English](README.en.md)

面向 OpenWrt 的 Linux DSA 交换机管理界面，采用 LuCI JavaScript 前端与 ucode 后端，直接构建在 OpenWrt 原生的 DSA、Linux 网桥、netifd、UCI 和 ubus/rpcd 之上，不引入独立的网络配置体系。

页面位于 **网络 → 交换机管理**（概览，`admin/network/switch-manager`）与 **网络 → 端口管理**（`admin/network/switch-manager-ports`）。

> **当前状态：** 0.2.0 提供只读的设备发现、概览和端口管理，不会修改任何网络配置。网桥、VLAN 的编辑与回滚保护将在后续阶段加入。已在 OpenWrt 25.12 上完成安装、RPC 与页面路由验证；真实 DSA 交换机上的端口详情仍需设备验证。

## 安装

### 从 Releases 安装

1. 打开 [Releases](https://github.com/Arthur97172/luci-app-switch-manager/releases) 页面，下载与固件版本对应的包。
2. 上传到路由器（例如 `/tmp`）后安装：

   **OpenWrt 24.10 及更早版本（opkg）**

   ```sh
   opkg install /tmp/luci-app-switch-manager_*.ipk

   # 可选：简体中文语言包
   opkg install /tmp/luci-i18n-switch-manager-zh-cn_*.ipk
   ```

   **OpenWrt 25.12 及更新版本（apk）**

   ```sh
   apk add --allow-untrusted /tmp/luci-app-switch-manager-*.apk

   # 可选：简体中文语言包
   apk add --allow-untrusted /tmp/luci-i18n-switch-manager-zh-cn-*.apk
   ```

3. 刷新 LuCI，菜单中会出现 **网络 → 交换机管理**。

> 不安装语言包时界面为英文。包架构为 `all`，同一份产物可用于 ARM、ARM64、x86、MIPS 等平台。

### 从源码编译

```sh
cd openwrt
./scripts/feeds update -a
./scripts/feeds install -a
git clone https://github.com/Arthur97172/luci-app-switch-manager.git package/luci-app-switch-manager
make menuconfig     # LuCI → Applications → luci-app-switch-manager
make package/luci-app-switch-manager/compile V=s
```

产物位于 `bin/packages/<arch>/base/`。

## 功能

当前版本（只读）：

- **设备发现**：综合 `/sys/class/net`、DSA sysfs 属性、网桥、驱动与 PHY 信息识别物理端口，区分 DSA 用户端口、CPU/conduit 口、网桥、VLAN、无线与虚拟接口。
- **能力检测**：按通用 DSA、Linux 网桥、PHY、ethtool 等能力提供者分别报告支持情况；缺省工具不会导致页面崩溃。
- **概览**：交换机数量、已连接/总端口数、网桥数、VLAN 数、设备驱动与型号、端口链路/速率/双工/所属网桥、网桥的 VLAN 过滤与 STP 状态及成员。
- **端口管理**：逐个物理端口展示链路、速率、双工、自动协商、MTU、所属网桥与 VLAN；展开详情可查看 PHY 地址/驱动/ID、支持及通告的链路模式，以及 64 位 RX/TX 字节、包、错误和丢包计数。
- **非 DSA 设备**：明确提示没有检测到 Linux DSA 交换机，并继续展示以太网接口与网桥信息，不把普通以太网口伪装成交换机端口。
- **只读 RPC**：`getStatus`、`getDevices`、`getPorts`、`getPortDetails`、`getCapabilities`、`getBridges`、`getVlans`、`getStatistics`、`getLive`。
- **界面**：自动跟随 LuCI 的浅色/深色主题与语言；移动优先布局，窄屏卡片自动单列。

规划中：网桥管理、VLAN 矩阵与 PVID、端口隔离、实时流量统计、STP/IGMP Snooping/EEE 等可选能力，以及配置校验、备份、应用确认与自动回滚。

## 兼容性

- OpenWrt 24.10.x（opkg / ipk）。
- OpenWrt 25.12.x（apk）。
- 主题：`luci-theme-bootstrap`、`luci-theme-argon` 2.x / 3.x，自动适配浅色与深色外观，无独立主题开关。
- 语言：English / 简体中文，跟随 LuCI 语言设置；缺失翻译回退英文。
- 与 `luci-app-sqm`、`firewall4`、netifd 及原生 LuCI 网络配置共存；本版本不写入 UCI、不修改防火墙、不执行任何配置变更。

## 安全说明

- 所有 RPC 调用都经过 LuCI 会话与 rpcd ACL 校验；当前 ACL 只开放只读方法。
- 后端不提供任意命令执行接口，不拼接用户输入到 shell 命令。
- 统计信息为只读采集；页面不会静默修改 WAN、LAN 或防火墙配置。

## 工作原理

- 前端：`htdocs/luci-static/resources/view/switch-manager/overview.js`，配合 `switch-manager/js/` 下的 API 与辅助模块，以及 `switch-manager/css/` 中的 `sm-` 前缀样式。
- 后端：`root/usr/share/ucode/switch-manager/*.uc` 模块，由 `root/usr/share/rpcd/ucode/switch-manager.uc` 注册为 ubus 对象 `switch-manager`，运行在 LuCI 自带的 ucode 运行时上。
- 网络信息来自 `/sys/class/net`、`ip`、`bridge`、`ethtool`（存在时）、UCI 与 ubus；不直接操作交换机 ASIC 寄存器。

## 文件结构

```
luci-app-switch-manager/
├── Makefile
├── htdocs/luci-static/resources/
│   ├── view/switch-manager/overview.js
│   ├── view/switch-manager/ports.js
│   └── switch-manager/
│       ├── js/api.js
│       ├── js/helpers.js
│       └── css/{common,responsive}.css
├── root/usr/share/
│   ├── ucode/switch-manager/*.uc
│   ├── rpcd/ucode/switch-manager.uc
│   ├── rpcd/acl.d/luci-app-switch-manager.json
│   └── luci/menu.d/luci-app-switch-manager.json
├── po/
│   ├── templates/switch-manager.pot
│   ├── en/switch-manager.po
│   └── zh_Hans/switch-manager.po
├── .github/workflows/build.yml
├── README.md / README.en.md
└── LICENSE
```

## 依赖

- `luci-base`
- `rpcd-mod-ucode`
- `ucode-mod-fs`、`ucode-mod-uci`、`ucode-mod-rtnl`
- `ip-full`

`ethtool` 为可选工具：缺失时相关字段显示为未检测到，其余功能正常。

## 构建

GitHub Actions 在每次推送到 `main` 时，使用 OpenWrt 24.10.8 SDK 编译 `.ipk`、使用 25.12.6 SDK 编译 `.apk`，同时生成 `luci-i18n-switch-manager-zh-cn`，并以包版本创建 Release。详见 `.github/workflows/build.yml`。

## 许可证

[GPL-3.0-only](LICENSE)
