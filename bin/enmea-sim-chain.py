"""Set up eNMEA2000's simulated AIS and ADS-B paths on this VM (overrides/enmea-ais.yaml, enmea-adsb.yaml).
Run inside each container through compose exec stdin by bin/enmea-sim.sh on, with that service's own token.
Safe to run again: each stage only changes what differs and starts what is stopped."""
import json
import os
import sys
import time
import urllib.request

APP = 'enmea-app-1'  # the eNMEA2000 app on the shared network enmea_default


def api(port, path, data=None, headers=None):
    request = urllib.request.Request(
        f'http://127.0.0.1:{port}/api/{path}', headers={'Content-Type': 'application/json', **(headers or {})},
        data=None if data is None else json.dumps(data).encode())
    with urllib.request.urlopen(request, timeout=20) as response:
        return json.load(response)


def wait(check, what, seconds=60):
    deadline = time.monotonic() + seconds
    while not check():
        if time.monotonic() >= deadline:
            raise RuntimeError(what)
        time.sleep(0.5)


def stage(name):
    rx = {'X-SDR-Token': os.environ.get('SDR_TOKEN', '')}
    tx = {'X-SDR-TX-Token': os.environ.get('SDR_TX_TOKEN', '')}
    if name == 'ais-receiver':
        config = api(8002, 'config', headers=rx)
        config['input'].update(kind='rtltcp', ppm=0, gain='auto', format='CU8', host='tx', port=1235,
                               sample_rate=288000)
        config['destinations'] = [{'enabled': True, 'protocol': 'tcp', 'host': APP, 'port': 10111}]
        api(8002, 'config', config, rx)
        api(8002, 'start', {}, rx)
        wait(lambda: api(8002, 'status', headers=rx)['destinations'][0]['connected'], 'AIS receiver -> app')
    elif name == 'ais-tx':
        api(80, 'config', {'amplitude': 0.65, 'noise': 0, 'offset': 0, 'corrupt': False}, tx)
    elif name == 'ais-tx-start':
        wait(lambda: api(80, 'status', headers=tx)['client'] is not None, 'AIS receiver -> transmit emulator')
        api(80, 'start', {}, tx)
    elif name == 'ais-simulator':
        status = api(8090, 'status')
        if not status.get('active'):
            api(8090, 'start', status['config'])
    elif name == 'adsb-receiver':
        config = api(8002, 'config', headers=rx)
        config['input'].update(kind='rtltcp', host='tx', port=1236)
        config['destinations'] = [
            {'enabled': True, 'protocol': 'tcp', 'host': APP, 'port': 10111, 'format': 'padsb'},
            {'enabled': True, 'protocol': 'tcp', 'host': APP, 'port': 10115, 'format': 'avr'}]
        api(8002, 'config', config, rx)
        api(8002, 'start', {}, rx)
        wait(lambda: api(8002, 'status', headers=rx)['destinations'][0]['connected'], 'ADS-B receiver -> app')
    elif name == 'adsb-tx-start':
        api(8080, 'start', {}, tx)
    else:
        raise ValueError(name)
    print(f'configured: {name}')


if __name__ == '__main__':
    try:
        stage(sys.argv[1])
    except (OSError, ValueError, KeyError, RuntimeError) as error:
        # Never print response bodies or tokens.
        print(f'eNMEA2000 simulated path: {sys.argv[1]} failed: {type(error).__name__} {error if isinstance(error, RuntimeError) else ""}',
              file=sys.stderr)
        sys.exit(1)
