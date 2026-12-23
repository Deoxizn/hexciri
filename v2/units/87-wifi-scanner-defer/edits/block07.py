import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1


edit('bin/hexciri-dns',
     '  esac\n}\n\nset_connection_dns() {\n  local uuid type\n  local ipv4_dns="${1:-}"\n',
     '  esac\n}\n\ncollect_connection_dns_searches() {\n  local uuid type raw domain\n  local -a domains=()\n  local seen=","\n\n  while IFS=: read -r uuid type; do\n    [[ -n $uuid ]] || continue\n    networkmanager_dns_connection "$type" || continue\n\n    raw=$(nmcli -g ipv4.dns-search,ipv6.dns-search connection show "$uuid" 2>/dev/null || true)\n    for domain in $(printf \'%s\\n\' "$raw" | tr \',\\t\\n;\' \' \'); do\n      [[ -n $domain ]] || continue\n      if [[ $seen != *",$domain,"* ]]; then\n        domains+=("$domain")\n        seen+="$domain,"\n      fi\n    done\n  done < <(nmcli -t -f UUID,TYPE connection show)\n\n  if (( ${#domains[@]} > 0 )); then\n    local IFS=,\n    echo "${domains[*]}"\n  fi\n}\n\nset_connection_dns() {\n  local uuid type\n  local ipv4_dns="${1:-}"\n',
     'bin/hexciri-dns hunk 1')

edit('bin/hexciri-dns',
     '\nrequire_root "$provider"\n\ncase "$provider" in\nCloudflare)\n  write_networkmanager_dns "1.1.1.1,1.0.0.1,2606:4700:4700::1111,2606:4700:4700::1001"\n  set_connection_dns "1.1.1.1 1.0.0.1" "2606:4700:4700::1111 2606:4700:4700::1001"\n  tee /etc/systemd/resolved.conf >/dev/null <<\'EOF\'\n[Resolve]\n',
     '\nrequire_root "$provider"\n\ndns_searches=$(collect_connection_dns_searches)\n\ncase "$provider" in\nCloudflare)\n  write_networkmanager_dns "1.1.1.1,1.0.0.1,2606:4700:4700::1111,2606:4700:4700::1001" "$dns_searches"\n  set_connection_dns "1.1.1.1 1.0.0.1" "2606:4700:4700::1111 2606:4700:4700::1001"\n  tee /etc/systemd/resolved.conf >/dev/null <<\'EOF\'\n[Resolve]\n',
     'bin/hexciri-dns hunk 2')

edit('bin/hexciri-dns',
     '  ;;\n\nGoogle)\n  write_networkmanager_dns "8.8.8.8,8.8.4.4,2001:4860:4860::8888,2001:4860:4860::8844"\n  set_connection_dns "8.8.8.8 8.8.4.4" "2001:4860:4860::8888 2001:4860:4860::8844"\n  tee /etc/systemd/resolved.conf >/dev/null <<\'EOF\'\n[Resolve]\n',
     '  ;;\n\nGoogle)\n  write_networkmanager_dns "8.8.8.8,8.8.4.4,2001:4860:4860::8888,2001:4860:4860::8844" "$dns_searches"\n  set_connection_dns "8.8.8.8 8.8.4.4" "2001:4860:4860::8888 2001:4860:4860::8844"\n  tee /etc/systemd/resolved.conf >/dev/null <<\'EOF\'\n[Resolve]\n',
     'bin/hexciri-dns hunk 3')

edit('bin/hexciri-dns',
     'AliDNS)\n  # Alibaba\'s resolver, which mainland China reaches where foreign ones are\n  # blocked or slow, with Tencent\'s DNSPod rather than Quad9 to fall back to.\n  write_networkmanager_dns "223.5.5.5,223.6.6.6,2400:3200::1,2400:3200:baba::1"\n  set_connection_dns "223.5.5.5 223.6.6.6" "2400:3200::1 2400:3200:baba::1"\n  tee /etc/systemd/resolved.conf >/dev/null <<\'EOF\'\n[Resolve]\n',
     'AliDNS)\n  # Alibaba\'s resolver, which mainland China reaches where foreign ones are\n  # blocked or slow, with Tencent\'s DNSPod rather than Quad9 to fall back to.\n  write_networkmanager_dns "223.5.5.5,223.6.6.6,2400:3200::1,2400:3200:baba::1" "$dns_searches"\n  set_connection_dns "223.5.5.5 223.6.6.6" "2400:3200::1 2400:3200:baba::1"\n  tee /etc/systemd/resolved.conf >/dev/null <<\'EOF\'\n[Resolve]\n',
     'bin/hexciri-dns hunk 4')

edit('bin/hexciri-dns',
     '  fi\n\n  split_dns_servers "$dns_servers"\n  write_networkmanager_dns "$dns_servers"\n  set_connection_dns "$ipv4_dns" "$ipv6_dns"\n  # omarchy:heredoc-expands paths=none -- $dns_servers is a normalized,\n  # single-line DNS server list; the //,/ turns its comma separators into the\n',
     '  fi\n\n  split_dns_servers "$dns_servers"\n  write_networkmanager_dns "$dns_servers" "$dns_searches"\n  set_connection_dns "$ipv4_dns" "$ipv6_dns"\n  # omarchy:heredoc-expands paths=none -- $dns_servers is a normalized,\n  # single-line DNS server list; the //,/ turns its comma separators into the\n',
     'bin/hexciri-dns hunk 5')

print("Group C 87-wifi-scanner-defer: %d edits applied" % changed)
