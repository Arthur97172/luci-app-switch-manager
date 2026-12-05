'use strict';

// Read-only switching providers. The RPC layer and capability reporting talk
// to this registry instead of a concrete switch implementation, so a second
// backend can be added without changing response shapes. Bridges, VLANs,
// isolation and configuration are intentionally not part of this seam: they
// remain Linux bridge/UCI operations shared by every provider.

import * as dsa from 'switch-manager.providers.dsa';

const PROVIDERS = [ dsa ];

export function descriptors() {
	let out = [];

	for (let provider in PROVIDERS) {
		let devices = provider.devices();
		let ids = [];

		for (let dev in devices)
			push(ids, dev.id);

		let detected = length(devices) > 0;
		let available = provider.available();

		push(out, {
			id: provider.id,
			name: provider.name,
			available: available,
			switchDetected: detected,
			status: !available ? 'unavailable' : (detected ? 'ok' : 'not_detected'),
			confidence: provider.confidence,
			evidence: provider.evidence,
			version: null,
			reason: detected ? null : provider.reason,
			devices: ids
		});
	}

	return out;
};

export function hasSwitch() {
	for (let provider in PROVIDERS)
		if (length(provider.devices()) > 0)
			return true;

	return false;
};

export function devices() {
	let out = [];

	for (let provider in PROVIDERS)
		for (let dev in provider.devices())
			push(out, dev);

	return out;
};

export function deviceMap() {
	let out = {};

	for (let dev in devices())
		out[dev.id] = dev;

	return out;
};

export function listPorts() {
	let out = [];

	for (let provider in PROVIDERS)
		for (let port in provider.listPorts())
			push(out, port);

	return out;
};

export function portDetails(name) {
	for (let provider in PROVIDERS) {
		let detail = provider.portDetails(name);

		if (detail != null)
			return detail;
	}

	return null;
};

export function statistics(names) {
	let out = [];
	let elapsed = null;

	for (let provider in PROVIDERS) {
		let result = provider.statistics(names);

		for (let port in result.ports)
			push(out, port);

		if (result.elapsed != null && (elapsed == null || result.elapsed > elapsed))
			elapsed = result.elapsed;
	}

	return { ports: out, elapsed: elapsed };
};

export function summary(names) {
	let result = {
		rx: 0, tx: 0,
		rx_bytes: 0, tx_bytes: 0,
		ports: 0, elapsed: null
	};

	for (let provider in PROVIDERS) {
		let part = provider.summary(names);

		result.rx += part.rx;
		result.tx += part.tx;
		result.rx_bytes += part.rx_bytes;
		result.tx_bytes += part.tx_bytes;
		result.ports += part.ports;

		if (part.elapsed != null && (result.elapsed == null || part.elapsed > result.elapsed))
			result.elapsed = part.elapsed;
	}

	return result;
};
