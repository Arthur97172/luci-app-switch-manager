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

// Switching providers own switch hardware (ports, VLANs, counters). This is
// separate from `providers()`, which lists the runtime evidence sources the
// generic backend uses. A provider can be available while detecting no switch:
// its Linux-side features (bridges) keep working on a board without a switch.
export function switching(devices) {
	devices = devices ?? discovery.devices();

	let ids = [];

	for (let dev in devices)
		push(ids, dev.id);

	return [ {
		id: 'dsa',
		name: 'Linux DSA',
		available: true,
		switchDetected: length(devices) > 0,
		status: length(devices) > 0 ? 'ok' : 'not_detected',
		confidence: 'high',
		evidence: [ 'sysfs:phys_switch_id', 'sysfs:device/driver' ],
		version: null,
		reason: length(devices) > 0 ? null : 'no DSA attributes',
		devices: ids
	} ];
};

function device_capabilities(dev) {
	let has_ports = length(dev.ports) > 0;

	return {
		switch: feature('supported', 'high', 'sysfs:phys_switch_id', 'dsa'),
		ports: has_ports
			? feature('supported', 'high', 'sysfs:phys_port_name', 'dsa')
			: feature('unknown', 'low', 'no user ports', 'dsa'),
		portDetails: has_ports
			? feature('supported', 'high', 'sysfs+ubus.network.device+ethtool', 'dsa')
			: feature('unknown', 'low', 'no user ports', 'dsa'),
		statistics: has_ports
			? feature('supported', 'high', 'sysfs:statistics', 'sysfs')
			: feature('unknown', 'low', 'no user ports', 'sysfs')
	};
}

export function devices() {
	let out = {};

	for (let dev in discovery.devices())
		out[dev.id] = {
			id: dev.id,
			provider: dev.provider ?? 'dsa',
			nativeId: dev.switchId ?? dev.id,
			driver: dev.driver,
			model: dev.model,
			portCount: dev.portCount,
			confidence: dev.confidence,
			evidence: dev.evidence,
			capabilities: device_capabilities(dev)
		};

	return out;
};

export function per_port() {
	let out = {};

	for (let dev in discovery.devices())
		for (let name in dev.ports)
			out[name] = {
				id: `dsa:port:${name}`,
				provider: 'dsa',
				deviceId: dev.id,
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
		providers: providers(),
		switching: switching(),
		devices: devices()
	};
};
