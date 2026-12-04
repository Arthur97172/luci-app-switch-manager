include $(TOPDIR)/rules.mk

LUCI_TITLE:=LuCI Switch Manager
LUCI_DESCRIPTION:=DSA switch discovery, port, bridge and VLAN management
LUCI_DEPENDS:=+luci-base +rpcd-mod-ucode +ucode-mod-fs +ucode-mod-uci +ucode-mod-rtnl +ip-full
LUCI_PKGARCH:=all

PKG_NAME:=luci-app-switch-manager
PKG_VERSION:=0.1.0
PKG_RELEASE:=1
PKG_LICENSE:=GPL-3.0-only
PKG_MAINTAINER:=Switch Manager contributors

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
