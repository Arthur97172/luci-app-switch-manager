'use strict';

'require view';
'require switch-manager.js.api as api';
'require switch-manager.js.helpers as helpers';
'require switch-manager.js.capabilities as capabilities';

function loadStyles() {
	[ 'common.css', 'responsive.css' ].forEach(function(name) {
		var href = L.resource('switch-manager/css/' + name);

		if (!document.querySelector('link[href="' + href + '"]')) {
			document.head.appendChild(E('link', {
				rel: 'stylesheet',
				type: 'text/css',
				href: href
			}));
		}
	});
}

function badge(text, tone) {
	return E('span', { 'class': 'sm-badge' + (tone ? ' sm-badge-' + tone : '') }, text);
}

function dot(up) {
	return E('span', {
		'class': 'sm-dot ' + (up ? 'sm-dot-up' : 'sm-dot-down'),
		'aria-hidden': 'true'
	});
}

function value(text) {
	return text != null && text !== '' ? String(text) : _('Not detected');
}

function modeList(list) {
	if (!Array.isArray(list))
		return null;

	return list.length ? list.join(', ') : null;
}

function kv(label, text) {
	return [
		E('span', {}, label),
		E('span', {}, value(text))
	];
}

function healthy(port) {
	return port.link ? 'ok' : 'muted';
}

function detailSection(title, rows) {
	return E('div', { 'class': 'sm-detail-section' }, [
		E('div', { 'class': 'sm-subhead' }, title),
		E('div', { 'class': 'sm-kv' }, rows)
	]);
}

function detailView(details) {
	var children = [];

	if (details.switchPort != null) {
		var sdk = details.ssdk || {};

		children.push(detailSection(_('Switch'), [
			].concat(kv(_('Switch port'), details.switchPort))
			 .concat(kv(_('Interface mode'), sdk.interfaceMode))));
	}

	children.push(detailSection(_('PHY'), [
		].concat(kv(_('PHY address'), details.phy && details.phy.address))
		 .concat(kv(_('PHY driver'), details.phy && details.phy.driver))
		 .concat(kv(_('PHY ID'), details.phy && details.phy.id))));

	children.push(detailSection(_('Link modes'), [
		].concat(kv(_('Supported link modes'), modeList(details.supportedModes)))
		 .concat(kv(_('Advertised link modes'), modeList(details.advertisedModes)))));

	var eee = details.eee || {};

	children.push(detailSection(_('Energy-efficient Ethernet'), [
		].concat(kv(_('EEE'), eee.supported === true
			? (eee.enabled ? _('Enabled') : _('Disabled'))
			: (eee.supported === false ? _('Unsupported') : null)))));

	var counters = details.statistics || {};

	children.push(detailSection(_('Statistics'), [
		].concat(kv(_('RX bytes'), counters.rx_bytes))
		 .concat(kv(_('TX bytes'), counters.tx_bytes))
		 .concat(kv(_('RX packets'), counters.rx_packets))
		 .concat(kv(_('TX packets'), counters.tx_packets))
		 .concat(kv(_('RX errors'), counters.rx_errors))
		 .concat(kv(_('TX errors'), counters.tx_errors))
		 .concat(kv(_('RX dropped'), counters.rx_dropped))
		 .concat(kv(_('TX dropped'), counters.tx_dropped))));

	return E('div', {}, children);
}

function clear(node) {
	while (node.firstChild)
		node.removeChild(node.firstChild);
}

function detailPanel(port) {
	var body = E('div', { 'class': 'sm-detail-body' });
	var loaded = false;
	var open = false;

	var panel = E('div', { 'class': 'sm-detail', 'style': 'display: none' }, body);
	var button = E('button', {
		'class': 'btn cbi-button sm-detail-toggle',
		'aria-expanded': 'false',
		'click': function() {
			open = !open;
			panel.style.display = open ? '' : 'none';
			button.setAttribute('aria-expanded', open ? 'true' : 'false');
			button.textContent = open ? _('Close') : _('Details');

			if (!open || loaded)
				return;

			loaded = true;
			clear(body);
			body.appendChild(E('div', { 'class': 'sm-muted' }, _('Loading')));

			api.portDetails(port.name).then(function(reply) {
				clear(body);

				if (reply && reply.status === 'ok' && reply.data)
					body.appendChild(detailView(reply.data));
				else
					body.appendChild(E('div', { 'class': 'sm-muted' }, _('No details available')));
			}).catch(function() {
				clear(body);
				body.appendChild(E('div', { 'class': 'sm-muted' }, _('No details available')));
			});
		}
	}, _('Details'));

	return { panel: panel, button: button };
}

function portCard(port) {
	var vlans = port.vlans || [];
	var detail = detailPanel(port);
	var rows = [
		E('div', { 'class': 'sm-port-head' }, [
			dot(port.link),
			E('strong', {}, port.label),
			E('span', { 'class': 'sm-muted' }, port.name),
			badge(port.link ? _('Connected') : _('Disconnected'), healthy(port))
		])
	];

	rows.push(E('div', { 'class': 'sm-kv' }, [
		].concat(kv(_('Link status'), port.link ? _('Connected') : _('Disconnected')))
		 .concat(kv(_('Speed'), helpers.speedLabel(port.speed)))
		 .concat(kv(_('Duplex'), helpers.duplexLabel(port.duplex)))
		 .concat(kv(_('Auto-negotiation'),
			port.autoneg === true ? _('Enabled') : (port.autoneg === false ? _('Disabled') : null)))
		 .concat(kv(_('MTU'), port.mtu))
		 .concat(kv(_('Bridge'), port.bridge))
		 .concat(kv(_('VLANs'), vlans.length ? vlans.map(function(v) { return v.vlan; }).join(', ') : null))));

	rows.push(E('div', { 'class': 'sm-card-actions' }, [ detail.button ]));
	rows.push(detail.panel);

	return E('div', { 'class': 'sm-card sm-port' }, rows);
}

// Wireless interfaces join the bridge through the kernel, so their kernel
// counters can be shown here. They are not switch ports and no wireless
// setting is read or written on this page.
function wirelessCard(iface, entry) {
	var counters = (entry && entry.counters) || {};

	function counter(value, formatter) {
		return value != null ? formatter(value) : null;
	}

	var rows = [
		E('div', { 'class': 'sm-port-head' }, [
			iface.link != null ? dot(iface.link) : '',
			E('strong', {}, iface.name),
			badge(_('Wireless'), 'muted')
		]),
		E('div', { 'class': 'sm-kv' }, [
		].concat(kv(_('Link status'), iface.link == null ? null
			: (iface.link ? _('Connected') : _('Disconnected'))))
		 .concat(kv(_('Driver'), iface.driver))
		 .concat(kv(_('Bridge'), iface.master))
		 .concat(kv(_('MTU'), iface.mtu))
		 .concat(kv(_('RX bytes'), counter(counters.rx_bytes, helpers.formatBytes)))
		 .concat(kv(_('TX bytes'), counter(counters.tx_bytes, helpers.formatBytes)))
		 .concat(kv(_('RX packets'), counter(counters.rx_packets, helpers.formatCount)))
		 .concat(kv(_('TX packets'), counter(counters.tx_packets, helpers.formatCount)))
		 .concat(kv(_('RX errors'), counter(counters.rx_errors, helpers.formatCount)))
		 .concat(kv(_('TX errors'), counter(counters.tx_errors, helpers.formatCount))))
	];

	return E('div', { 'class': 'sm-card sm-port' }, rows);
}

function wirelessList(devices) {
	var list = [];
	var data = devices && devices.status === 'ok' ? devices.data : null;

	((data && data.otherInterfaces) || []).forEach(function(iface) {
		if (iface.kind === 'wireless')
			list.push(iface);
	});

	return list;
}

function emptyState(title, text) {
	return E('div', { 'class': 'sm-empty' }, [
		E('div', { 'class': 'sm-empty-title' }, title),
		text ? E('div', { 'class': 'sm-muted' }, text) : E('span')
	]);
}

function errorView() {
	return E('div', { 'class': 'sm-app' }, [
		E('div', { 'class': 'sm-header' }, [
			E('div', {}, [
				E('h2', { 'class': 'sm-title' }, _('Port Management'))
			])
		]),
		E('div', { 'class': 'sm-error' }, [
			E('strong', {}, _('Backend unavailable')),
			E('p', {}, _('Unable to load port information.')),
			E('button', {
				'class': 'btn cbi-button cbi-button-action',
				'click': function() { window.location.reload(); }
			}, _('Retry'))
		])
	]);
}

return view.extend({
	load: function() {
		loadStyles();

		return Promise.all([
			api.status().catch(function() { return null; }),
			api.ports().catch(function() { return null; }),
			api.capabilities().catch(function() { return null; }),
			api.devices().catch(function() { return null; })
		]).then(function(results) {
			var data = {
				status: results[0],
				ports: results[1],
				capabilities: results[2],
				devices: results[3]
			};
			var names = wirelessList(data.devices).map(function(iface) {
				return iface.name;
			});

			if (!names.length)
				return data;

			return api.statistics(names).then(function(reply) {
				data.statistics = reply;
				return data;
			}).catch(function() { return data; });
		});
	},

	render: function(data) {
		var status = data.status && data.status.status === 'ok' ? data.status.data : null;

		if (!status)
			return errorView();

		var ports = data.ports && data.ports.status === 'ok' ? data.ports.data.ports : [];
		var capData = data.capabilities && data.capabilities.status === 'ok' ? data.capabilities.data : null;
		var wireless = wirelessList(data.devices);
		var counters = {};
		var children = [];

		if (data.statistics && data.statistics.status === 'ok') {
			(data.statistics.data.ports || []).forEach(function(entry) {
				counters[entry.name] = entry;
			});
		}

		children.push(E('div', { 'class': 'sm-header' }, [
			E('div', {}, [
				E('h2', { 'class': 'sm-title' }, _('Port Management'))
			]),
			E('button', {
				'class': 'btn cbi-button',
				'click': function() { window.location.reload(); }
			}, _('Refresh'))
		]));

		if (capabilities.known(capData, status) && !capabilities.hasSwitch(capData, status)) {
			children.push(E('div', { 'class': 'sm-notice' }, [
				E('strong', {}, _('No switch detected')),
				E('p', {}, _('No switch management provider was detected. Ethernet interfaces and bridges can still be inspected, but switch-specific features are unavailable.'))
			]));
		}

		if (ports.length)
			children.push(E('div', { 'class': 'sm-grid' }, ports.map(portCard)));
		else
			children.push(emptyState(_('No physical ports detected'),
				_('No switch ports were found on this device.')));

		// Wireless interfaces are bridge members, not switch ports. Kernel
		// counters are shown read-only; configuration stays in LuCI's native
		// wireless page.
		if (wireless.length) {
			children.push(E('h3', { 'class': 'sm-section-title' }, _('Wireless interfaces')));
			children.push(E('div', { 'class': 'sm-notice sm-notice-info' }, [
				E('strong', {}, _('Read-only')),
				E('p', {}, _('Wireless interfaces are bridge members, not switch ports. Their counters come from the kernel and are not included in the switch port totals.')),
				E('p', {}, _('SSID, band, channel and clients remain in LuCI\'s wireless page.'))
			]));
			children.push(E('div', { 'class': 'sm-grid' }, wireless.map(function(iface) {
				return wirelessCard(iface, counters[iface.name]);
			})));
		}

		return E('div', { 'class': 'sm-app' }, children);
	}
});
