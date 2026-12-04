'use strict';

// Read-only 64-bit interface counters and byte-rate calculation. Counter state
// lives in this module; if rpcd restarts, the first sample reports rate 0
// rather than a spike.

import * as util from 'switch-manager.util';

const COUNTERS = [
	'rx_bytes', 'tx_bytes', 'rx_packets', 'tx_packets',
	'rx_errors', 'tx_errors', 'rx_dropped', 'tx_dropped'
];

let previous = {};

function read_counter(ifname, counter) {
	let value = util.sysfs_sub(ifname, `statistics/${counter}`);

	return value != null && match(value, /^[0-9]+$/) ? value : null;
}

export function snapshot(names) {
	let now = util.clock_ms();
	let elapsed = null;
	let ports = [];

	for (let name in names) {
		if (!util.ifname_valid(name))
			continue;

		let counters = {};
		let raw = {};
		let valid = false;

		for (let counter in COUNTERS) {
			let value = read_counter(name, counter);

			counters[counter] = value;

			if (value != null) {
				raw[counter] = int(value);
				valid = true;
			}
		}

		if (!valid)
			continue;

		let last = previous[name];
		let rates = { rx: 0, tx: 0 };

		if (last != null && now > last.at) {
			elapsed = now - last.at;

			for (let dir in [ 'rx', 'tx' ]) {
				let key = `${dir}_bytes`;
				let now_bytes = raw[key];
				let prev_bytes = last.counters[key];

				if (now_bytes != null && prev_bytes != null && now_bytes >= prev_bytes)
					rates[dir] = int((now_bytes - prev_bytes) * 1000 / elapsed);
			}
		}

		previous[name] = { at: now, counters: raw };

		push(ports, {
			name: name,
			counters: counters,
			rates: rates
		});
	}

	return { ports: ports, elapsed: elapsed };
}

export function reset() {
	previous = {};
}
