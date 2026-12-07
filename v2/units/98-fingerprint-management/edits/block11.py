import re
import sys

root = sys.argv[1]
files = ["shell/plugins/panels/fingerprint/Panel.qml",
         "shell/plugins/panels/fingerprint/EnrollView.qml",
         "shell/plugins/panels/fingerprint/Enrollment.qml",
         "shell/plugins/panels/fingerprint/FingerprintArt.qml",
         "shell/plugins/panels/fingerprint/Management.qml",
         "shell/plugins/panels/fingerprint/ManagementView.qml"]
for rel in files:
    with open(root + "/" + rel, encoding="utf-8") as f:
        text = f.read()
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r"//[^\n]*", "", text)
    text = re.sub(r'"(?:\\.|[^"\\])*"', '""', text)
    text = re.sub(r"'(?:\\.|[^'\\])*'", "''", text)
    for a, b in (("{", "}"), ("(", ")"), ("[", "]")):
        if text.count(a) != text.count(b):
            print("ERROR: %s: unbalanced %s/%s (%d vs %d)" % (rel, a, b, text.count(a), text.count(b)), file=sys.stderr)
            sys.exit(1)
print("QML balance check passed (%d files)" % len(files))
