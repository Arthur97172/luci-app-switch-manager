'use strict';

// Bridge VLAN projection read through the kernel's rtnetlink bridge interface.
// Runtime VLAN output is never the configuration source of truth; UCI owns the
// persistent configuration. The default VLAN may or may not be reported
// depending on the kernel when bridge VLAN filtering is disabled.

import * as rtnl from 'rtnl';
import * as util from 'switch-manager.util';
import * as links from 'switch-manager.links';

const FLAG_PVID     = 2;
const FLAG_UNTAGGED = 4;

function dump() {
	try {
		let result = rtnl.request(rtnl.const.RTM_GETLINK, rtnl.const.NLM_F_DUMP, {
			family: rtnl.const.AF_BRIDGE,
			ext_mask: 2
		});

		return type(result) == 'array' ? result : [];
	}
	catch (e) {
		return [];
	}
}

function expand(entry) {
	let out = [];
	let first = entry.vid;
	let last = entry.vid_end ?? entry.vid;

	if (type(first) != 'int' || type(last) != 'int')
		return out;

	for (let vid = first; vid <= last; vid++)
		push(out, {
			vlan: vid,
			tagged: (entry.flags & FLAG_UNTAGGED) == 0,
			pvid: (entry.flags & FLAG_PVID) != 0
		});

	return out;
}

function bridges_by_name() {
	let out = {};

	for (let entry in links.all()) {
		if (entry.linkinfo?.info_kind != 'bridge')
			continue;

		out[entry.ifname] = {
			device: entry.ifname,
			filtering: entry.linkinfo?.info_data?.vlan_filtering == 1,
			vlans: []
		};
	}

	return out;
}

export function list(filter) {
	let devices = bridges_by_name();
	let order = [];

	for (let name in devices)
		push(order, name);

	let seen = {};

	for (let entry in dump()) {
		let info = entry.af_spec?.bridge?.bridge_vlan_info;

		if (type(info) != 'array' || length(info) == 0)
			continue;

		let bridge = entry.master ?? (devices[entry.dev] ? entry.dev : null);

		if (!bridge || !devices[bridge])
			continue;

		if (filter != null && bridge != filter)
			continue;

		let dev = devices[bridge];

		if (entry.dev == bridge)
			continue; // bridge's own VLAN membership is not a port membership

		for (let raw in info) {
			for (let vlan in expand(raw)) {
				let key = `${bridge}:${vlan.vlan}`;
				let group;

				if (!seen[key]) {
					group = { vlan: vlan.vlan, ports: {} };
					seen[key] = group;
					push(dev.vlans, group);
				}
				else {
					group = seen[key];
				}

				group.ports[entry.dev] = {
					tagged: vlan.tagged,
					pvid: vlan.pvid
				};
			}
		}
	}

	for (let name in order) {
		let dev = devices[name];

		dev.vlans = sort(dev.vlans, function(a, b) { return a.vlan - b.vlan; });
	}

	let out = [];

	for (let name in order)
		push(out, devices[name]);

	return out;
}

export function membership(port) {
	let out = [];
	let by_vlan = {};

	if (!util.ifname_valid(port))
		return out;

	for (let entry in dump()) {
		if (entry.dev != port)
			continue;

		let info = entry.af_spec?.bridge?.bridge_vlan_info;

		if (type(info) != 'array')
			continue;

		for (let raw in info) {
			for (let vlan in expand(raw)) {
				if (by_vlan[vlan.vlan])
					continue;

				by_vlan[vlan.vlan] = true;
				push(out, vlan);
			}
		}
	}

	return sort(out, function(a, b) { return a.vlan - b.vlan; });
}
