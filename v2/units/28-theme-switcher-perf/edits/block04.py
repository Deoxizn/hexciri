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


edit('bin/hexciri-menu-images',
     '#!/bin/bash\n\n# omarchy:summary=Open a generic image selector menu\n# omarchy:args=[--selected <image>] [--print-name] [--show-labels] [--filterable] [--lazy-thumbnails] [--preload] [--prepare-only] [--cache-only] [--print-rows] <image-dir>...\n\nselected_image=""\nprint_name=false\n',
     '#!/bin/bash\n\n# omarchy:summary=Open a generic image selector menu\n# omarchy:args=[--selected <image>] [--print-name] [--show-labels] [--filterable] [--lazy-thumbnails] [--preload] [--prepare-only] [--cache-only] [--print-rows] [--theme-delete] <image-dir>...\n\nselected_image=""\nprint_name=false\n',
     'bin/hexciri-menu-images hunk 1')

edit('bin/hexciri-menu-images',
     '      ;;\n    --print-rows)\n      print_rows=true\n      shift\n      ;;\n    --help|-h)\n',
     '      ;;\n    --print-rows)\n      print_rows=true\n      shift\n      ;;\n    --theme-delete)\n      theme_delete=true\n      shift\n      ;;\n    --help|-h)\n',
     'bin/hexciri-menu-images hunk 2')

edit('bin/hexciri-menu-images',
     '     "$selection_file" \\\n     "$done_file" \\\n     "$show_labels" \\\n     "$filterable"); then\n  echo "Image selector failed to accept request" >&2\n  exit 1\nfi\n',
     '     "$selection_file" \\\n     "$done_file" \\\n     "$show_labels" \\\n     "$filterable" \\\n     "$theme_delete"); then\n  echo "Image selector failed to accept request" >&2\n  exit 1\nfi\n',
     'bin/hexciri-menu-images hunk 3')

edit('bin/hexciri-theme-switcher',
     '  --show-labels\n  --filterable\n  --lazy-thumbnails\n  --selected "$selected_preview"\n)\n\n',
     '  --show-labels\n  --filterable\n  --lazy-thumbnails\n  --theme-delete\n  --selected "$selected_preview"\n)\n\n',
     'bin/hexciri-theme-switcher hunk 4')

edit('shell/plugins/image-picker/ImagePicker.qml',
     '  // behind it.\n  property string themeRows: ""\n  property bool themeMode: false\n  property bool themeOpenPending: false\n  property string backgroundRows: ""\n  property bool backgroundMode: false\n',
     '  // behind it.\n  property string themeRows: ""\n  property bool themeMode: false\n  // A caller\'s generic picker over theme previews, opened with --theme-delete.\n  property bool themeDeleteMode: false\n  property bool themeOpenPending: false\n  property string backgroundRows: ""\n  property bool backgroundMode: false\n',
     'shell/plugins/image-picker/ImagePicker.qml hunk 5')

edit('shell/plugins/image-picker/ImagePicker.qml',
     '  }\n\n  function applySelected() {\n    if (themeMode && (deleteThemeProc.running || awaitingDeleteRefresh)) return\n    var path = currentPath()\n\n    if (themeMode) {\n',
     '  }\n\n  function applySelected() {\n    if ((themeMode || themeDeleteMode) && (deleteThemeProc.running || awaitingDeleteRefresh)) return\n    var path = currentPath()\n\n    if (themeMode) {\n',
     'shell/plugins/image-picker/ImagePicker.qml hunk 6')

edit('shell/plugins/image-picker/ImagePicker.qml',
     '\n    requestSerial += 1\n    themeMode = false\n    themeOpenPending = false\n    backgroundMode = false\n    backgroundOpenPending = false\n',
     '\n    requestSerial += 1\n    themeMode = false\n    themeDeleteMode = false\n    themeOpenPending = false\n    backgroundMode = false\n    backgroundOpenPending = false\n',
     'shell/plugins/image-picker/ImagePicker.qml hunk 7')

edit('shell/plugins/image-picker/ImagePicker.qml',
     '  }\n\n  function canDeleteSelectedTheme() {\n    return themeMode && !deleteThemeProc.running && !awaitingDeleteRefresh && stockThemesKnown && ImagePickerModel.canDeleteTheme(selectedThemeName(), extraThemeNames, stockThemeNames)\n  }\n\n  function requestDeleteSelectedTheme() {\n',
     '  }\n\n  function canDeleteSelectedTheme() {\n    return (themeMode || themeDeleteMode) && !deleteThemeProc.running && !awaitingDeleteRefresh && stockThemesKnown && ImagePickerModel.canDeleteTheme(selectedThemeName(), extraThemeNames, stockThemeNames)\n  }\n\n  function requestDeleteSelectedTheme() {\n',
     'shell/plugins/image-picker/ImagePicker.qml hunk 8')

edit('shell/plugins/image-picker/ImagePicker.qml',
     "  }\n\n  function updateThemeRows(rows) {\n    var changed = rows !== themeRows\n    themeRows = rows\n\n    if (themeOpenPending) {\n      themeOpenPending = false\n      if (rows) openThemeRows()\n    } else if (changed && rows && themeMode && opened) {\n      // A theme was added or removed since the rows were last read. Keep the\n      // user's place in the carousel rather than jumping back to the current;\n      // a just-deleted selection lands on the theme before it.\n",
     "  }\n\n  function updateThemeRows(rows) {\n    // Measured against the rows on screen: the theme switcher's generic open\n    // shows rows that never pass through themeRows.\n    var changed = rows !== imageRows\n    themeRows = rows\n\n    if (themeOpenPending) {\n      themeOpenPending = false\n      if (rows) openThemeRows()\n    } else if (changed && rows && (themeMode || themeDeleteMode) && opened) {\n      // A theme was added or removed since the rows were last read. Keep the\n      // user's place in the carousel rather than jumping back to the current;\n      // a just-deleted selection lands on the theme before it.\n",
     'shell/plugins/image-picker/ImagePicker.qml hunk 9')

edit('shell/plugins/image-picker/ImagePicker.qml',
     '    var labels = args.showLabels === true || args.showLabels === "true"\n    var filter = args.filterable === true || args.filterable === "true"\n    openSelector(dirs, rows, sel, selFile, doneF, labels, filter)\n  }\n\n  function close() {\n',
     '    var labels = args.showLabels === true || args.showLabels === "true"\n    var filter = args.filterable === true || args.filterable === "true"\n    openSelector(dirs, rows, sel, selFile, doneF, labels, filter)\n    if (args.themeDelete === true || args.themeDelete === "true") {\n      themeDeleteMode = true\n      refreshExtraThemes()\n      refreshStockThemes()\n    }\n  }\n\n  function close() {\n',
     'shell/plugins/image-picker/ImagePicker.qml hunk 10')

edit('shell/shell.qml',
     '    return loader && loader.item ? loader.item : null\n  }\n\n  ShellIpc {\n    target: "image-selector"\n\n',
     '    return loader && loader.item ? loader.item : null\n  }\n\n  function openImageSelector(imageDirs, imageRowsB64, selectedImage, selectionFile, doneFile,\n                             showLabels, filterable, themeDelete) {\n    var payload = JSON.stringify({\n      imageDirs: imageDirs,\n      imageRows: Util.decodeBase64(imageRowsB64),\n      selectedImage: selectedImage,\n      selectionFile: selectionFile,\n      doneFile: doneFile,\n      showLabels: showLabels,\n      filterable: filterable,\n      themeDelete: themeDelete\n    })\n    return shell.summon("omarchy.image-picker", payload) ? "ok" : "unknown"\n  }\n\n  ShellIpc {\n    target: "image-selector"\n\n',
     'shell/shell.qml hunk 11')

edit('shell/shell.qml',
     '                  selectionFile: string,\n                  doneFile: string,\n                  showLabels: string,\n                  filterable: string): string {\n      var payload = JSON.stringify({\n        imageDirs: imageDirs,\n        imageRows: Util.decodeBase64(imageRowsB64),\n',
     '                  selectionFile: string,\n                  doneFile: string,\n                  showLabels: string,\n                  filterable: string,\n                  themeDelete: string): string {\n      var payload = JSON.stringify({\n        imageDirs: imageDirs,\n        imageRows: Util.decodeBase64(imageRowsB64),\n',
     'shell/shell.qml hunk 12')

edit('shell/shell.qml',
     '        selectionFile: selectionFile,\n        doneFile: doneFile,\n        showLabels: showLabels,\n        filterable: filterable\n      })\n      return shell.summon("hexciri.image-picker", payload) ? "ok" : "unknown"\n    }\n',
     '        selectionFile: selectionFile,\n        doneFile: doneFile,\n        showLabels: showLabels,\n        filterable: filterable,\n        themeDelete: themeDelete\n      })\n      return shell.summon("hexciri.image-picker", payload) ? "ok" : "unknown"\n    }\n',
     'shell/shell.qml hunk 13')

print("21143: %d edits applied" % changed)
