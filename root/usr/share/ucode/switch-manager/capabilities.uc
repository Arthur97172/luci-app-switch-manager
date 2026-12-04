'use strict';

// Capability matrix. Every "supported" value must come from a positive
// observation; everything else is "unknown" and must not be presented as a
// working control.

import * as util from 'switch-manager.util';
import * as discovery from 'switch-manager.discovery';
import * as bridges from 'switch-manager.bridges';
import * as links from 'switch-manager.links';

function feature(state, confidence, evidence, provider) {
	return {
		state: state,
		confidence: confidence,
		evidence: evidence,
		provider: provider
	};
}

export function global() {
	let bridge_list = bridges.list();
	let first = length(bridge_list) > 0 ? bridge_list[0] : null;
	let devices = discovery.devices();
	let linkinfo = first != null ? links.by_name(first.name)?.linkinfo?.info_data : null;
	let isolation_supported = false;

	for (let bridge in bridge_list)
		for (let port in bridge.ports)
			if (util.stat_is_file(`${util.SYS_NET}/${port}/brport/isolated`))
				isolation_supported = true;

	let out = {
		dsa: devices.length > 0
			? feature('supported', 'high', 'sysfs:phys_switch_id', 'dsa')
			: feature('unsupported', 'high', 'sysfs:phys_switch_id absent', 'dsa'),
		vlanFiltering: first != null
			? feature('supported', 'high', 'ip:linkinfo.vlan_filtering', 'ip')
			: feature('unknown', 'low', 'no bridge', null),
		stp: (linkinfo?.stp_state != null)
			? feature('supported', 'high', 'ip:linkinfo.stp_state', 'ip')
			: feature('unknown', 'low', 'no bridge', null),
		// The kernel bridge implements 802.1D STP, not RSTP; RSTP would need
		// an external daemon, which this application does not manage.
		rstp: feature('unsupported', 'high', 'kernel bridge: STP only', 'bridge'),
		igmpSnooping: (linkinfo?.mcast_snooping != null)
			? feature('supported', 'high', 'ip:linkinfo.mcast_snooping', 'ip')
			: feature('unknown', 'low', 'no bridge', null),
		portIsolation: isolation_supported
			? feature('supported', 'high', 'sysfs:brport/isolated', 'bridge')
			: feature('unknown', 'low', 'no bridge port', null)
	};

	return out;
};

export function providers() {
	let devices = discovery.devices();

	return [
		{
			name: 'dsa',
			available: devices.length > 0,
			reason: devices.length > 0 ? null : 'no DSA attributes'
		},
		{ name: 'ip', available: util.command_exists('ip') },
		{ name: 'rtnl', available: true },
		{ name: 'ubus.network.device', available: true },
		{ name: 'ethtool', available: util.command_exists('ethtool') },
		{ name: 'bridge', available: util.command_exists('bridge') },
		{ name: 'vendor', available: false }
	];
};

export function per_port() {
	let out = {};

	for (let port in discovery.devices())
		for (let name in port.ports)
			out[name] = {
				eee: feature('unknown', 'low', 'not probed', null),
				adminState: feature(
					util.stat_is_file(`${util.SYS_NET}/${name}/flags`) ? 'supported' : 'unknown',
					'medium',
					'sysfs:flags',
					'sysfs'
				)
			};

	return out;
};

export function all() {
	return {
		global: global(),
		perPort: per_port(),
		providers: providers()
	};
};
