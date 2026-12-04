'use strict';

// Presentation helpers shared by Switch Manager views.

'require baseclass';

function speedLabel(speed) {
	if (speed == null || speed <= 0)
		return _('Not detected');

	if (speed >= 1000)
		return _('%s Gbit/s').format((speed / 1000).toFixed(speed % 1000 ? 1 : 0));

	return _('%s Mbit/s').format(speed);
}

function duplexLabel(duplex) {
	if (duplex == 'full')
		return _('Full duplex');

	if (duplex == 'half')
		return _('Half duplex');

	return null;
}

function rateLabel(bytes) {
	if (bytes == null)
		return _('Not detected');

	if (bytes >= 1000000)
		return _('%s MB/s').format((bytes / 1000000).toFixed(1));

	if (bytes >= 1000)
		return _('%s KB/s').format((bytes / 1000).toFixed(1));

	return _('%s B/s').format(bytes);
}

function bridgeHasWarning(status) {
	return status && status.warnings && status.warnings.indexOf('no_dsa_switch') !== -1;
}

return baseclass.extend({
	speedLabel: speedLabel,
	duplexLabel: duplexLabel,
	rateLabel: rateLabel,
	bridgeHasWarning: bridgeHasWarning
});
