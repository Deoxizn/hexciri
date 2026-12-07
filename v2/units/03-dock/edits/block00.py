import json
import sys

root = sys.argv[1]
pins = ['io.github.lgse.Strata', 'spotify', 'brave-origin', 'dev.zed.Zed', 'kitty']
path = root + '/config/shell.json'
with open(path) as f:
    cfg = json.load(f)
if cfg.get('dock', {}).get('pinned') == pins:
    print('dock pinned list already set, skipping')
else:
    cfg.setdefault('dock', {})['pinned'] = pins
    with open(path, 'w') as f:
        json.dump(cfg, f, indent=2)
        f.write('\n')
    print('dock pinned list set: ' + ', '.join(pins))
