# 交换机管理 (luci-app-switch-manager)

简体中文 | [English](README.en.md)

面向 OpenWrt 的 Linux DSA 交换机管理界面，采用 LuCI JavaScript 前端与 ucode 后端，直接构建在 OpenWrt 原生的 DSA、Linux 网桥、netifd、UCI 和 ubus/rpcd 之上，不引入独立的网络配置体系。

五个页面位于 **网络 → 交换机管理**，以标签页形式呈现：概览（`admin/network/switch-manager/overview`）、网桥管理（`admin/network/switch-manager/bridges`）、VLAN 管理（`admin/network/switch-manager/vlans`）、流量统计（`admin/network/switch-manager/statistics`）与端口隔离（`admin/network/switch-manager/isolation`）。父级菜单 `admin/network/switch-manager` 打开时进入概览。概览页包含完整的物理端口信息与端口详情。

> **当前状态：** 1.1.0 在 1.0.0 基础上把能力检测接入了界面：概览、端口管理和网桥管理页不再硬编码 DSA 提示，而是根据后端上报的交换机提供者状态显示通用空态；设备、端口和统计响应新增 `provider` 与规范化 ID 字段，原有字段保持不变。1.0.0 提供设备发现、概览、端口管理、网桥管理、VLAN 管理、流量统计与端口隔离，六个页面统一为 **网络 → 交换机管理** 下的标签页。VLAN 页面以矩阵方式编辑端口成员，支持带标签、不带标签（PVID）和不参与；流量统计页面每 2 秒读取内核 64 位计数，计算 RX/TX 速率并绘制趋势；端口隔离页面切换 Linux 网桥端口隔离，并明确说明不声称提供硬件卸载；网桥表单支持 STP 与 IGMP 监听。所有配置变更先校验、备份，再通过服务端计时器等待确认，超时自动回滚。已在 OpenWrt 25.12 上完成安装、RPC、页面与移动端浏览器流程验证（使用 `dummy0` 测试网桥）；在 Bootstrap 与 Argon 3.2.0 的浅色/深色外观、英文/简体中文以及 320–1440 像素宽度下逐页验证，对话框在窄屏为底部抽屉、宽屏为居中，并适配安全区域；已用 Release 产物在 25.12 上完成安装、0.7.0 → 0.8.0-r2 升级验证，并在此前版本上完成卸载验证。另在 OpenWrt 24.10.8 的 x86_64 rootfs 运行时环境中验证了页面加载、RPC、英文/中文界面与浅色/深色外观，并据此处发现的 24.10 ucode 语法差异修正了后端导出函数。六个页面作为单一菜单项下的标签页呈现（0.8.1 修复了此前各自出现在“网络”菜单中的问题），已在 25.12 真机与 24.10.8 运行时环境中验证。另在 OpenWrt 24.10-SNAPSHOT（ipq95xx）真机上用 Release 的 ipk 完成安装与中文语言包验证：RPC 全部方法可用，六个页面在 Argon 3.2.0 与 Bootstrap 的浅色/深色外观、英文/简体中文以及 320/390 像素宽度下逐页正常，流量统计从内核读取 LAN 口 eth2/eth3 的实时速率，安装前后 `/etc/config/network` 与防火墙规则未变化。该设备本身没有 DSA 交换机，真实 DSA 硬件上的端口、VLAN 与隔离仍待相应设备验证；Qualcomm SSDK 等非 DSA 交换机后端在该版本中尚未实现。1.1.0 已直接部署到一台 OpenWrt SNAPSHOT（qualcommbe/ipq95xx、Argon 3.2.0）设备：`getStatus` 与 `getCapabilities` 正常响应，非法 RPC 输入被拒绝，概览与网桥页面在英文/简体中文、浅色/深色外观及 390 像素宽度下正常渲染，端口页面在相同宽度下以英文正常渲染。该设备没有 DSA 交换机，因此页面显示提供者提示而不是交换机端口。1.1.0 也在真实的 OpenWrt 24.10-SNAPSHOT（ipq95xx/generic、QCA SSDK 3.1.0）设备上重复部署验证：`getStatus` 与 `getCapabilities` 正常响应，非法输入被拒绝，概览、端口与网桥页面以英文正常渲染，概览与网桥页面在简体中文、浅色/深色外观及 390 像素宽度下正常渲染。1.2.0 把设备、端口、端口详情与流量统计的只读操作集中到交换机提供者接口（`providers.uc` 与 `providers/dsa.uc`）：RPC 层与能力检测通过该接口读取数据，不再直接调用 DSA 模块，为后续接入 SSDK 等非 DSA 后端预留位置；网桥、VLAN、端口隔离与配置变更仍走共享的 Linux 网桥与 UCI 路径，行为与 1.1.0 一致。1.3.0 新增只读的 Qualcomm SSDK 提供者：在 QSDK 设备上通过设备树的 `qcom,id` 属性映射物理端口，因此无需硬编码板卡名称或端口编号即可发现设备与端口；交换机端口号与接口模式等静态信息通过 `ssdk_sh` 的只读命令获取。链路状态、速率、计数器以及网桥/VLAN 成员关系仍来自 sysfs、ubus 与 `ip`。该提供者标记为只读，界面会明确说明不配置交换机 ASIC：VLAN、PVID 与隔离仍使用 Linux 网桥和 UCI，未实现任何 SSDK 写命令。已在 OpenWrt SNAPSHOT（qualcommbe/ipq95xx）与 OpenWrt 24.10-SNAPSHOT（ipq95xx/generic）QSDK 设备上验证：`getStatus` 报告 1 台交换机、4 个端口且无“未检测到交换机”警告，端口详情显示 SSDK 端口号与接口模式，非法 RPC 输入被拒绝，流量统计使用 Linux 计数器，五个页面在 390 像素宽度下以英文/简体中文、浅色/深色外观渲染且无横向溢出（网桥页面另在 320 像素深色外观下验证）。`/etc/config/network` 与防火墙规则未被修改。1.3.1 把概览页的交换机提供者提示移到标题栏正下方，与端口管理、网桥管理、VLAN 管理和端口隔离页保持相同的布局。已在 OpenWrt 24.10-SNAPSHOT（ipq95xx/generic）与 OpenWrt SNAPSHOT（qualcommbe/ipq95xx、内核 6.18）QSDK 设备上直接部署验证：后端报告 1.3.1，概览、端口管理与网桥管理页的只读提示都位于标题栏下方同一位置，英文/简体中文、浅色/深色外观以及 320/390 像素宽度下渲染正常且无横向溢出。1.3.2 修正无线接口识别：除标准的 `/sys/class/net/<if>/wireless` 外，也把带有 `phy80211` 链接的网卡识别为无线，避免 ath12k 等驱动的 AP 接口被当成普通网桥端口。已在 OpenWrt SNAPSHOT（qualcommbe/ipq95xx）设备上验证 `getDevices` 将 wl0.0/1/2-ap0 报告为 `wireless`；插件仍不展示或管理无线，SSID、频段和信道继续在 LuCI 原生无线页面查看。1.3.3 在流量统计页面新增只读的无线接口区域：后端报告的无线接口以独立卡片显示在交换机端口下方，包含接口名、内核 64 位 RX/TX 计数与速率，并带有“无线”标识；该区域明确说明这些接口是网桥成员而非交换机端口，不计入交换机端口总量，计数为只读，不提供任何无线配置。已在 OpenWrt SNAPSHOT（qualcommbe/ipq95xx、内核 6.18）设备上验证：统计页面显示四张交换机端口卡片和三张无线卡片（wl0.0/1/2-ap0）及实时计数，英文/简体中文、浅色/深色外观以及 320、390、1024 像素宽度下均无横向溢出，无线卡片未计入交换机端口网格。1.3.4 在端口管理页以只读卡片显示无线接口，包含链路状态、驱动、网桥、MTU 与内核计数；只读交换机提供者提示只保留在概览页，其余页面保持简洁。已在 OpenWrt SNAPSHOT（qualcommbe/ipq95xx、内核 6.18）设备上验证：端口管理页列出 wl0.0/1/2-ap0 及其链路状态、驱动、网桥和实时计数，提供者提示仅在概览页出现，五个页面在英文/简体中文、浅色/深色外观以及 320/390 像素宽度下渲染正常且无横向溢出。1.3.5 移除端口管理页的无线接口卡片；无线接口及其内核计数仅保留在流量统计页的只读区域，端口管理页只显示物理交换机端口。已在同一台 OpenWrt SNAPSHOT 设备上验证：端口管理页不再显示无线区域，流量统计页仍列出 wl0.0/1/2-ap0，五个页面在英文/简体中文、浅色/深色外观以及 320/390 像素宽度下均无横向溢出。1.3.6 把完整的端口信息合并到概览页：概览中的物理端口卡片现在显示自动协商、MTU 与 VLAN 成员，并可展开查看端口详情；独立的端口管理标签页已移除，应用现有五个标签页。已在同一台 OpenWrt SNAPSHOT 设备上验证：概览页列出全部四个交换机端口及展开详情，端口管理标签页不再出现，其余页面在英文/简体中文、浅色/深色外观以及 320/390 像素宽度下渲染正常且无横向溢出。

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

功能：

- **设备发现**：综合 `/sys/class/net`、DSA sysfs 属性、网桥、驱动与 PHY 信息识别物理端口，区分 DSA 用户端口、CPU/conduit 口、网桥、VLAN、无线与虚拟接口。
- **能力检测**：按 Linux DSA、Linux 网桥、PHY、ethtool 等能力提供者分别报告支持情况，界面按后端上报的交换机提供者状态渲染空态与不可用提示；缺省工具不会导致页面崩溃。
- **提供者接口**：设备、端口、端口详情与统计的只读操作通过统一的交换机提供者接口汇总，当前提供者为 Linux DSA；RPC 与能力检测不直接依赖具体交换机实现，为后续后端预留接入点。
- **概览**：显示交换机数量、已连接/总端口数、网桥数、VLAN 数、设备驱动与型号、端口链路/速率/双工/自动协商/MTU/所属网桥/VLAN 状态，以及网桥的 VLAN 过滤与 STP 状态及成员。展开物理端口可查看提供者上报的交换机端口号与接口模式、PHY 地址/驱动/ID、支持及通告的链路模式、EEE 状态（只读；驱动不支持时显示为不支持），以及 64 位 RX/TX 字节、包、错误和丢包计数。
- **网桥管理**：列出运行中的网桥及成员，创建、修改和删除网桥，配置端口成员、VLAN 过滤、STP 和 IGMP 监听；承载管理地址的网桥受保护，不能在此修改或删除。移动端使用底部抽屉表单。
- **VLAN 管理**：以矩阵编辑各端口的 VLAN 成员关系，区分带标签、不带标签（PVID）和不参与；支持新增、修改、删除 VLAN，校验 VLAN ID 范围、端口归属和 PVID 唯一性。承载管理地址的网桥会显示断开风险提示，变更仍受服务端回滚保护。移动端矩阵支持横向滚动，并固定表头与 VLAN 列。
- **端口隔离**：通过普通 `config device` 段的 `option isolate` 切换网桥端口的 `brport/isolated`，由 netifd 原生持久化。页面明确说明这是 Linux 网桥隔离，不声称硬件卸载；由于内核网桥只实现 STP，RSTP 报告为不可用。承载管理地址的网桥会显示断开风险提示。
- **流量统计**：每 2 秒读取各接口的 64 位 RX/TX 字节、包、错误和丢包计数，按计数差与经过时间计算实时速率，并用趋势图显示最近两分钟的变化；页面不可见时暂停轮询，计数器重置或接口消失时不会产生错误速率。没有物理端口的设备会改为显示网桥成员接口，并明确说明。无线接口在交换机端口下方的独立只读区域中显示，标注为网桥成员且不计入交换机端口总量，不修改任何无线设置。
- **配置安全**：应用前完整校验；写入前备份 `/etc/config/network`；变更通过 UCI 提交并由 netifd 生效；服务端独立计时器等待确认，浏览器断开或超时后自动恢复原配置；未确认期间拒绝再次应用。
- **非 DSA 设备**：明确提示没有检测到交换机管理提供者，并继续展示以太网接口与网桥信息，不把普通以太网口伪装成交换机端口；提示不再把“无交换机”表述为仅缺少 DSA。
- **RPC**：只读方法 `getStatus`、`getDevices`、`getPorts`、`getPortDetails`、`getCapabilities`、`getBridges`、`getVlans`、`getIsolation`、`getStatistics`、`getLive`；配置方法 `validateConfig`、`backupConfig`、`applyConfig`、`confirmConfig`、`rollbackConfig`，读写权限在 rpcd ACL 中分离。
- **界面**：自动跟随 LuCI 的浅色/深色主题与语言；移动优先布局，窄屏卡片自动单列。只读交换机提供者提示仅在概览页显示。

规划中：EEE 写控制（当前仅只读检测）、RSTP（需要独立守护进程）以及驱动相关的扩展能力。

## 兼容性

- OpenWrt 24.10.x（opkg / ipk）。已确认 24.10 的 ucode 需要导出函数以 `};` 结尾，后端已按两版兼容方式修正，并在 24.10.8 x86_64 rootfs 中完成页面与 RPC 运行验证；已在 OpenWrt 24.10-SNAPSHOT（ipq95xx）真机上完成 ipk 安装与中文语言包、全部 RPC 方法、六个页面、双语与两种主题的验证。该设备无 DSA 交换机，交换机专属功能需 DSA 硬件验证。
- OpenWrt 25.12.x（apk）。
- 主题：`luci-theme-bootstrap` 与 `luci-theme-argon` 3.x 已在浅色/深色外观下逐页验证；`luci-theme-argon` 2.x 未在 OpenWrt 25.12 的软件源中提供，本版本未能在真机验证，仅沿用同一套 `sm-` 前缀主题变量与回退样式，不做兼容性承诺。无独立主题开关，自动跟随 LuCI 外观。
- 语言：English / 简体中文，跟随 LuCI 语言设置；缺失翻译回退英文。
- 与 `luci-app-sqm`、`firewall4`、netifd 及原生 LuCI 网络配置共存；不修改防火墙，不操作 SQM，不直接写交换机 ASIC。

## 安全说明

- 所有 RPC 调用都经过 LuCI 会话与 rpcd ACL 校验；只读方法与配置方法权限分离。
- 后端不提供任意命令执行接口，不拼接用户输入到 shell 命令；网桥名、接口名和令牌都经过严格校验。
- 配置方法只修改 `/etc/config/network` 中受管的网桥与伴随接口，不触碰 WAN、LAN 或防火墙；管理网桥受保护。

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
│   ├── view/switch-manager/bridges.js
│   ├── view/switch-manager/vlans.js
│   ├── view/switch-manager/statistics.js
│   ├── view/switch-manager/isolation.js
│   └── switch-manager/
│       ├── js/api.js
│       ├── js/capabilities.js
│       ├── js/helpers.js
│       ├── js/dialog.js
│       ├── js/flow.js
│       ├── js/pending.js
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
