import sys


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


path = sys.argv[1]
with open(path) as f:
    text = f.read()
old = ('      sudo systemctl enable intel_lpmd.service\n'
       '    fi\n'
       '  fi\n'
       'fi\n')
if text.count(old) != 1:
    _die('lpmd.sh tail anchor occurs %d times, want exactly 1 (is patch 90 applied?)' % text.count(old))
new = ('      sudo systemctl enable intel_lpmd.service\n'
       '    fi\n'
       '\n'
       '    # Upstream intel-lpmd ships Meteor Lake-L/P/U/H (F6_M170) disabled by default\n'
       '    # (BalancedDef=-1, PowersaverDef=-1); model 172 (Meteor Lake-S) has no F6_M172\n'
       '    # upstream WLT Proxy profile and is left untouched. Point intel_lpmd at\n'
       '    # /etc/intel_lpmd/hexciri-mtl.xml (Mode=-1, BalancedDef=0, PowersaverDef=0)\n'
       '    # via -c so package upgrades never overwrite it and all TDP SKUs use it.\n'
       '    # Flags mirror upstream intel_lpmd.service (--systemd --dbus-enable).\n'
       '    if [[ $cpu_model == "170" ]]; then\n'
       '      mkdir -p /etc/systemd/system/intel_lpmd.service.d\n'
       "      cat >/etc/systemd/system/intel_lpmd.service.d/10-hexciri-mtl.conf <<'CONF'\n"
       '[Service]\n'
       'ExecStart=\n'
       'ExecStart=/usr/bin/intel_lpmd --systemd --dbus-enable -c /etc/intel_lpmd/hexciri-mtl.xml\n'
       'CONF\n'
       '    fi\n'
       '  fi\n'
       'fi\n')
text = text.replace(old, new, 1)
if text.count('10-hexciri-mtl.conf') != 1:
    _die('patched lpmd.sh has 10-hexciri-mtl.conf %d times, want exactly 1 (heredoc target)' % text.count('10-hexciri-mtl.conf'))
if 'omarchy-' in text or 'OMARCHY_' in text or 'omarchy-mtl' in text:
    _die('patched lpmd.sh still carries an upstream omarchy name')
with open(path, "w") as f:
    f.write(text)
print("patched: install/hardware/intel/lpmd.sh Meteor Lake WLT drop-in added")
