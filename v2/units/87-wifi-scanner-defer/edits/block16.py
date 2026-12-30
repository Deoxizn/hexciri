import sys

root = sys.argv[1]
fp = root + "/shell/plugins/panels/network/Model.js"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '''function throughputState(previous, next, now) {
  var prev = previous || {}
  var sample = next || {}
  var iface = sample.iface || ""
  var rx = parseFloat(sample.rx_bytes || "0")
  var tx = parseFloat(sample.tx_bytes || "0")
  var previousTime = Number(prev.prevSampleTime || 0)

  if (iface !== (prev.prevIface || "") || previousTime === 0) {
    return {
      prevIface: iface,
      prevRxBytes: rx,
      prevTxBytes: tx,
      prevSampleTime: now,
      downloadRate: 0,
      uploadRate: 0
    }
  }

  var downloadRate = Number(prev.downloadRate || 0)
  var uploadRate = Number(prev.uploadRate || 0)
  var dt = now - previousTime
  if (dt > 0) {
    downloadRate = Math.max(0, (rx - Number(prev.prevRxBytes || 0)) / dt)
    uploadRate = Math.max(0, (tx - Number(prev.prevTxBytes || 0)) / dt)
  }

  return {
    prevIface: iface,
    prevRxBytes: rx,
    prevTxBytes: tx,
    prevSampleTime: now,
    downloadRate: downloadRate,
    uploadRate: uploadRate
  }
}
'''

new = '''function throughputState(previous, next, now) {
  var prev = previous || {}
  var sample = next || {}
  var iface = sample.iface || ""
  // The status helper reads each sysfs counter separately. A missing read
  // breaks that direction's baseline without turning it into a zero counter.
  function counter(value) {
    return /^\\d+$/.test(String(value)) ? Number(value) : -1
  }
  var rx = counter(sample.rx_bytes)
  var tx = counter(sample.tx_bytes)
  var previousTime = Number(prev.prevSampleTime || 0)
  var sameLink = iface !== "" && iface === prev.prevIface && previousTime > 0
  var dt = now - previousTime
  // Two refreshes in the same millisecond share one measurement interval.
  if (sameLink && dt === 0) return prev

  function rate(current, last) {
    if (!sameLink || dt <= 0 || current < 0 || !(last >= 0)) return 0
    return Math.max(0, (current - last) / dt)
  }

  return {
    prevIface: iface,
    prevRxBytes: rx,
    prevTxBytes: tx,
    prevSampleTime: now,
    downloadRate: rate(rx, prev.prevRxBytes),
    uploadRate: rate(tx, prev.prevTxBytes)
  }
}
'''

if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: network throughput keeps rates across missing counters (#24886)")
elif new in s:
    print("network throughput counters: already present, skipping")
else:
    sys.exit("ERROR: throughputState anchor not found")
