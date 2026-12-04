'use strict';

'require rpc';

function declare(method, params) {
	return rpc.declare({
		object: 'switch-manager',
		method: method,
		params: params || []
	});
}

return {
	status: declare('getStatus'),
	devices: declare('getDevices'),
	ports: declare('getPorts'),
	portDetails: declare('getPortDetails', [ 'port' ]),
	capabilities: declare('getCapabilities'),
	bridges: declare('getBridges'),
	vlans: declare('getVlans', [ 'device' ]),
	statistics: declare('getStatistics', [ 'ports' ]),
	live: declare('getLive')
};
