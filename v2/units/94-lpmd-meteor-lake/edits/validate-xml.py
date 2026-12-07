import sys
import xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
states = root.find("States")
assert states is not None, "no <States> in hexciri-mtl.xml"
assert states.findtext("CPUFamily").strip() == "6", "CPUFamily is not 6"
assert states.findtext("CPUModel").strip() == "170", "CPUModel is not 170"
assert root.findtext("WLTProxyEnable").strip() == "1", "WLTProxyEnable is not 1"
assert len(states.findall("State")) == 4, "want exactly 4 WLT states"
print("hexciri-mtl.xml parses: Meteor Lake model 170, WLT proxy on, 4 states")
