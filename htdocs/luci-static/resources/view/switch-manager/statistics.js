'use strict';

'require view';
'require switch-manager.js.api as api';
'require switch-manager.js.helpers as helpers';

var REFRESH_MS = 2000;
var HISTORY = 60;
var SVG_NS = 'http://www.w3.org/2000/svg';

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

function counterValue(value, formatter) {
	var text = value != null ? formatter(value) : null;

	return text != null ? text : _('Not detected');
}

function polyline(className) {
	var node = document.createElementNS(SVG_NS, 'polyline');

	node.setAttribute('fill', 'none');
	node.setAttribute('class', className);
	node.setAttribute('vector-effect', 'non-scaling-stroke');
	node.setAttribute('stroke-linejoin', 'round');
	node.setAttribute('stroke-linecap', 'round');
	node.setAttribute('points', '');

	return node;
}

function sparkPoints(history, key) {
	if (!history.length)
		return '';

	var max = 1;

	history.forEach(function(sample) {
		if (sample[key] > max)
			max = sample[key];
	});

	var offset = HISTORY - history.length;

	return history.map(function(sample, index) {
		var x = (offset + index) / (HISTORY - 1) * 100;
		var y = 31 - Math.min(1, sample[key] / max) * 29;

		return x.toFixed(2) + ',' + y.toFixed(2);
	}).join(' ');
}

function makeCard(target) {
	var rxRate = E('span', { 'class': 'sm-traffic-value' }, _('Not detected'));
	var txRate = E('span', { 'class': 'sm-traffic-value' }, _('Not detected'));
	var rxLine = polyline('sm-spark-rx');
	var txLine = polyline('sm-spark-tx');
	var svg = document.createElementNS(SVG_NS, 'svg');

	svg.setAttribute('viewBox', '0 0 100 32');
	svg.setAttribute('preserveAspectRatio', 'none');
	svg.setAttribute('aria-hidden', 'true');
	svg.appendChild(rxLine);
	svg.appendChild(txLine);

	function counter(label) {
		var value = E('span', { 'class': 'sm-counter-value' }, _('Not detected'));

		return {
			value: value,
			row: E('div', { 'class': 'sm-counter' }, [
				E('span', { 'class': 'sm-counter-label' }, label),
				value
			])
		};
	}

	var rxBytes = counter(_('RX bytes'));
	var txBytes = counter(_('TX bytes'));
	var rxPackets = counter(_('RX packets'));
	var txPackets = counter(_('TX packets'));
	var rxErrors = counter(_('RX errors'));
	var txErrors = counter(_('TX errors'));
	var rxDropped = counter(_('RX dropped'));
	var txDropped = counter(_('TX dropped'));

	var speed = helpers.speedLabel(target.speed);

	var head = E('div', { 'class': 'sm-card-head' }, [
		E('div', { 'class': 'sm-traffic-name' }, [
			target.link != null ? dot(target.link) : '',
			E('strong', {}, target.label),
			target.label !== target.name ? E('span', { 'class': 'sm-muted' }, target.name) : ''
		]),
		speed !== _('Not detected') ? badge(speed, 'muted') : ''
	]);

	var card = E('div', { 'class': 'sm-card sm-traffic-card' }, [
		head,
		E('div', { 'class': 'sm-traffic-rates' }, [
			E('div', { 'class': 'sm-traffic-rate' }, [
				E('span', { 'class': 'sm-traffic-label' }, _('RX rate')),
				rxRate
			]),
			E('div', { 'class': 'sm-traffic-rate' }, [
				E('span', { 'class': 'sm-traffic-label' }, _('TX rate')),
				txRate
			])
		]),
		E('div', { 'class': 'sm-sparkline' }, svg),
		E('div', { 'class': 'sm-counters' }, [
			rxBytes.row, txBytes.row, rxPackets.row, txPackets.row,
			rxErrors.row, txErrors.row, rxDropped.row, txDropped.row
		])
	]);

	return {
		card: card,
		rxRate: rxRate,
		txRate: txRate,
		rxLine: rxLine,
		txLine: txLine,
		fields: {
			rx_bytes: rxBytes.value,
			tx_bytes: txBytes.value,
			rx_packets: rxPackets.value,
			tx_packets: txPackets.value,
			rx_errors: rxErrors.value,
			tx_errors: txErrors.value,
			rx_dropped: rxDropped.value,
			tx_dropped: txDropped.value
		},
		history: [],
		gone: false
	};
}

function updateCard(row, entry) {
	var counters = entry.counters || {};
	var rates = entry.rates || {};

	row.rxRate.textContent = helpers.rateLabel(rates.rx != null ? rates.rx : 0);
	row.txRate.textContent = helpers.rateLabel(rates.tx != null ? rates.tx : 0);

	row.fields.rx_bytes.textContent = counterValue(counters.rx_bytes, helpers.formatBytes);
	row.fields.tx_bytes.textContent = counterValue(counters.tx_bytes, helpers.formatBytes);
	row.fields.rx_packets.textContent = counterValue(counters.rx_packets, helpers.formatCount);
	row.fields.tx_packets.textContent = counterValue(counters.tx_packets, helpers.formatCount);
	row.fields.rx_errors.textContent = counterValue(counters.rx_errors, helpers.formatCount);
	row.fields.tx_errors.textContent = counterValue(counters.tx_errors, helpers.formatCount);
	row.fields.rx_dropped.textContent = counterValue(counters.rx_dropped, helpers.formatCount);
	row.fields.tx_dropped.textContent = counterValue(counters.tx_dropped, helpers.formatCount);

	row.history.push({
		rx: rates.rx != null ? rates.rx : 0,
		tx: rates.tx != null ? rates.tx : 0
	});

	if (row.history.length > HISTORY)
		row.history.shift();

	row.rxLine.setAttribute('points', sparkPoints(row.history, 'rx'));
	row.txLine.setAttribute('points', sparkPoints(row.history, 'tx'));
}

function errorView() {
	return E('div', { 'class': 'sm-app' }, [
		E('div', { 'class': 'sm-header' }, [
			E('div', {}, [
				E('h2', { 'class': 'sm-title' }, _('Switch Manager')),
				E('div', { 'class': 'sm-subtitle' }, _('Traffic Statistics'))
			])
		]),
		E('div', { 'class': 'sm-error' }, [
			E('strong', {}, _('Backend unavailable')),
			E('p', {}, _('Unable to load traffic statistics.')),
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
			api.bridges().catch(function() { return null; })
		]).then(function(results) {
			return {
				status: results[0],
				ports: results[1],
				bridges: results[2]
			};
		});
	},

	render: function(data) {
		var status = data.status && data.status.status === 'ok' ? data.status.data : null;

		if (!status)
			return errorView();

		var portList = data.ports && data.ports.status === 'ok' ? data.ports.data.ports : [];
		var bridgeList = data.bridges && data.bridges.status === 'ok' ? data.bridges.data.bridges : [];
		var targets = [];
		var fallback = false;

		portList.forEach(function(port) {
			targets.push({
				name: port.name,
				label: port.label || port.name,
				link: port.link === true,
				speed: port.speed
			});
		});

		// On a board without switch ports the statistics page still has
		// something honest to show: the interfaces that make up existing
		// bridges. They are labelled as bridge members, never as switch ports.
		if (!targets.length) {
			fallback = true;

			var seen = {};

			bridgeList.forEach(function(bridge) {
				(bridge.ports || []).forEach(function(name) {
					if (seen[name])
						return;

					seen[name] = true;
					targets.push({ name: name, label: name, link: null, speed: null });
				});
			});
		}

		var children = [
			E('div', { 'class': 'sm-header' }, [
				E('div', {}, [
					E('h2', { 'class': 'sm-title' }, _('Switch Manager')),
					E('div', { 'class': 'sm-subtitle' }, _('Traffic Statistics'))
				]),
				E('button', {
					'class': 'btn cbi-button',
					'type': 'button',
					'click': function() { window.location.reload(); }
				}, _('Refresh'))
			])
		];

		if (fallback) {
			children.push(E('div', { 'class': 'sm-notice' }, [
				E('strong', {}, _('No physical ports detected')),
				E('p', {}, _('Showing bridge member interfaces instead. Rates and counters come from the kernel.'))
			]));
		}

		if (!targets.length) {
			children.push(E('div', { 'class': 'sm-empty' }, [
				E('div', { 'class': 'sm-empty-title' }, _('No interfaces to monitor')),
				E('div', { 'class': 'sm-muted' }, _('Create a bridge or connect a switch port.'))
			]));

			return E('div', { 'class': 'sm-app' }, children);
		}

		var liveNote = E('div', { 'class': 'sm-muted sm-live-note' }, _('Rates update every 2 seconds. Statistics are read-only.'));
		var grid = E('div', { 'class': 'sm-grid sm-traffic-grid' }, '');
		var rows = {};
		var names = [];

		targets.forEach(function(target) {
			var row = makeCard(target);

			rows[target.name] = row;
			names.push(target.name);
			grid.appendChild(row.card);
		});

		children.push(liveNote);
		children.push(grid);

		var root = E('div', { 'class': 'sm-app' }, children);
		var stopped = false;
		var timer = null;

		function schedule(delay) {
			if (!stopped && timer == null)
				timer = window.setTimeout(tick, delay);
		}

		function tick() {
			timer = null;

			if (stopped)
				return;

			if (!document.body.contains(root)) {
				stopped = true;
				return;
			}

			if (document.hidden) {
				schedule(REFRESH_MS);
				return;
			}

			api.statistics(names).then(function(reply) {
				if (stopped || !reply || reply.status !== 'ok') {
					liveNote.textContent = _('Unable to refresh statistics.');
					return;
				}

				liveNote.textContent = _('Rates update every 2 seconds. Statistics are read-only.');

				var present = {};

				(reply.data.ports || []).forEach(function(entry) {
					var row = rows[entry.name];

					if (!row)
						return;

					present[entry.name] = true;

					if (row.gone) {
						row.gone = false;
						grid.appendChild(row.card);
					}

					updateCard(row, entry);
				});

				Object.keys(rows).forEach(function(name) {
					var row = rows[name];

					if (present[name] || row.gone)
						return;

					// The interface disappeared (removed, renamed or gone down).
					// Drop its history so a later re-appearance starts clean.
					row.gone = true;
					row.history = [];
					row.rxLine.setAttribute('points', '');
					row.txLine.setAttribute('points', '');
					row.rxRate.textContent = '—';
					row.txRate.textContent = '—';

					if (row.card.parentNode)
						row.card.parentNode.removeChild(row.card);
				});
			}).catch(function() {
				liveNote.textContent = _('Unable to refresh statistics.');
			}).then(function() {
				schedule(REFRESH_MS);
			});
		}

		// Populate counters immediately; the first sample only establishes the
		// rate baseline, so the first measured rate appears one interval later.
		schedule(0);

		return root;
	}
});
