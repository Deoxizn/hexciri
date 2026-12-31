#!/usr/bin/env python3
"""Unit 57-123 block41: dock folder containers (coastalnotes dock folders plugin, MIT)."""
import sys
from pathlib import Path

root = Path(sys.argv[1])
fp = root / "shell/plugins/dock/DockModel.js"
s = fp.read_text(encoding="utf-8")
folder = '// Folder containers ported from coastalnotes\' dock folders plugin (MIT).\n// Full license text: FOLDERS-LICENSE beside the dock files.\nvar FOLDER_PREFIX = "folder:"\nvar MAX_FOLDERS = 32\nvar MAX_FOLDER_APPS = 64\n\nfunction isFolderKey(key) {\n  var value = String(key || "")\n  return value.indexOf(FOLDER_PREFIX) === 0 && value.length > FOLDER_PREFIX.length\n}\n\nfunction folderIdFromKey(key) {\n  return isFolderKey(key) ? String(key).slice(FOLDER_PREFIX.length) : ""\n}\n\nfunction folderKey(id) {\n  var clean = sanitizeFolderId(id)\n  return clean ? FOLDER_PREFIX + clean : ""\n}\n\nfunction sanitizeFolderId(value) {\n  var clean = String(value || "").trim().toLowerCase()\n    .replace(/[^a-z0-9_-]+/g, "-")\n    .replace(/^-+|-+$/g, "")\n    .slice(0, 48)\n  return clean\n}\n\nfunction sanitizeFolderName(value) {\n  var clean = String(value || "")\n    .replace(/[\\u0000-\\u001f\\u007f]/g, " ")\n    .replace(/\\s+/g, " ")\n    .trim()\n    .slice(0, 40)\n  return clean\n}\n\nfunction uniqueFolderId(name, folders) {\n  var base = sanitizeFolderId(name) || "folder"\n  var taken = {}\n  var list = folders || []\n  for (var i = 0; i < list.length; i++) taken[list[i].id] = true\n  if (!taken[base]) return base\n  for (var n = 2; n < 1000; n++) {\n    var candidate = base.slice(0, 44) + "-" + n\n    if (!taken[candidate]) return candidate\n  }\n  return base.slice(0, 38) + "-" + String(Date.now()).slice(-6)\n}\n\nfunction parseFolders(rawText) {\n  var text = String(rawText || "").trim()\n  if (!text) return []\n  var parsed = null\n  try {\n    parsed = JSON.parse(text)\n  } catch (e) {\n    return []\n  }\n  var source = Array.isArray(parsed) ? parsed\n    : (parsed && typeof parsed === "object" && Array.isArray(parsed.folders) ? parsed.folders : [])\n  var out = []\n  var seenIds = {}\n  for (var i = 0; i < source.length && out.length < MAX_FOLDERS; i++) {\n    var entry = source[i]\n    if (!entry || typeof entry !== "object") continue\n    var id = sanitizeFolderId(entry.id || entry.name)\n    if (!id || seenIds[id]) continue\n    var name = sanitizeFolderName(entry.name || entry.id) || "Folder"\n    var rawApps = Array.isArray(entry.apps) ? entry.apps : []\n    var apps = []\n    var seenApps = {}\n    for (var j = 0; j < rawApps.length && apps.length < MAX_FOLDER_APPS; j++) {\n      var appId = normalizeId(rawApps[j])\n      if (!appId || isFolderKey(appId) || seenApps[appId]) continue\n      seenApps[appId] = true\n      apps.push(appId)\n    }\n    seenIds[id] = true\n    out.push({ id: id, name: name, apps: apps })\n  }\n  return out\n}\n\nfunction folderMap(folders) {\n  var map = {}\n  var list = folders || []\n  for (var i = 0; i < list.length; i++) {\n    var folder = list[i]\n    if (folder && folder.id) map[FOLDER_PREFIX + folder.id] = folder\n  }\n  return map\n}\n\nfunction buildItemsWithFolders(pinned, windows, folders) {\n  var items = []\n  var byKey = {}\n  var byFolderKey = folderMap(folders)\n  var appToFolderKey = {}\n  var pinnedFolders = {}\n\n  function itemFor(key, isPinned, folder) {\n    if (!byKey[key]) {\n      byKey[key] = {\n        key: key,\n        pinned: isPinned,\n        isFolder: !!folder,\n        folder: folder || null,\n        windows: []\n      }\n      items.push(byKey[key])\n    }\n    return byKey[key]\n  }\n\n  for (var i = 0; i < (pinned || []).length; i++) {\n    var key = pinned[i]\n    if (!key) continue\n    if (isFolderKey(key) && byFolderKey[key]) {\n      var folder = byFolderKey[key]\n      pinnedFolders[key] = folder\n      for (var a = 0; a < folder.apps.length; a++) {\n        if (!appToFolderKey[folder.apps[a]]) appToFolderKey[folder.apps[a]] = key\n      }\n    }\n  }\n\n  for (var p = 0; p < (pinned || []).length; p++) {\n    var pinKey = pinned[p]\n    if (!pinKey) continue\n    if (isFolderKey(pinKey)) {\n      if (pinnedFolders[pinKey]) itemFor(pinKey, true, pinnedFolders[pinKey])\n    } else if (!appToFolderKey[pinKey]) {\n      itemFor(pinKey, true, null)\n    }\n  }\n\n  for (var j = 0; j < (windows || []).length; j++) {\n    var window = windows[j]\n    if (!isDockWindow(window)) continue\n    var owningFolderKey = appToFolderKey[window.key]\n    if (owningFolderKey && byKey[owningFolderKey]) {\n      byKey[owningFolderKey].windows.push(window)\n    } else {\n      itemFor(window.key, false, null).windows.push(window)\n    }\n  }\n\n  return items\n}\n'
anchor = "// Whether a divider goes before the slot at index: where pinned apps meet those\n"
if "function buildItemsWithFolders(" not in s:
    if s.count(anchor) != 1:
        raise SystemExit(f"DockModel.js: anchor count {s.count(anchor)}, want 1")
    s = s.replace(anchor, folder + "\n" + anchor, 1)
    old_exp = "    standInKey: standInKey,\n"
    new_exp = (
        "    standInKey: standInKey,\n"
        "    FOLDER_PREFIX: FOLDER_PREFIX,\n"
        "    isFolderKey: isFolderKey,\n"
        "    folderIdFromKey: folderIdFromKey,\n"
        "    folderKey: folderKey,\n"
        "    sanitizeFolderId: sanitizeFolderId,\n"
        "    sanitizeFolderName: sanitizeFolderName,\n"
        "    uniqueFolderId: uniqueFolderId,\n"
        "    parseFolders: parseFolders,\n"
        "    folderMap: folderMap,\n"
        "    buildItemsWithFolders: buildItemsWithFolders,\n"
    )
    if s.count(old_exp) != 1:
        raise SystemExit(f"DockModel.js: export anchor count {s.count(old_exp)}, want 1")
    s = s.replace(old_exp, new_exp, 1)
    fp.write_text(s, encoding="utf-8")
    print("patched: DockModel.js folder containers")
else:
    print("DockModel.js foldered model already present, skipping")
