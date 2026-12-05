'use strict';

// Linux DSA read provider. These functions only read sysfs, ubus, ethtool and
// kernel counters; configuration still uses the modules under switch-manager
// directly. Another switching backend can implement the same read interface
// without changing the RPC layer.

import * as discovery from 'switch-manager.discovery';
import * as port_api from 'switch-manager.ports';
import * as stat_api from 'switch-manager.statistics';

export const id = 'dsa';
export const name = 'Linux DSA';
export const confidence = 'high';
export const evidence = [ 'sysfs:phys_switch_id', 'sysfs:device/driver' ];
export const reason = 'no DSA attributes';

export function available() {
	return true;
};

export function devices() {
	return discovery.devices();
};

export function listPorts() {
	return port_api.list();
};

export function portDetails(name) {
	return port_api.details(name);
};

export function statistics(names) {
	return stat_api.snapshot(names);
};

export function summary(names) {
	return stat_api.summary(names);
};
