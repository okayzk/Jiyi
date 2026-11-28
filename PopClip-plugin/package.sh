#!/usr/bin/env bash
# Modified by Targo contributors.
set -euo pipefail
cd "$(dirname "$0")/.."
. Scripts/lib.sh
ext="PopClip-plugin/$NAME.popclipext"
mkdir -p "$ext"
swift PopClip-plugin/make-icon.swift "$APP_ICON" "$ext/icon.png"
# Labels follow the display names; launching the host and upgrading an existing
# extension use the stable, alias-derived scheme and bundle identifier.
cat > "$ext/Config.yaml" <<YAML
# Modified by Targo contributors.
# Generated from app.env by PopClip-plugin/package.sh.
name:
  en: "$NAME"
  zh-hans: "$NAME_ZH"
identifier: "$BUNDLE_ID.popclip"
description:
  en: "Translate the selected text with $NAME"
  zh-hans: "用${NAME_ZH}翻译所选文本"
icon: icon.png
url: "$URL_SCHEME://translate?text=***"
app:
  name: "$NAME"
  link: "https://github.com/$REPOSITORY"
  checkInstalled: true
  bundleIdentifiers:
    - "$BUNDLE_ID"
YAML
cd PopClip-plugin
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
zip -q -X "$tmp/$NAME.zip" "$NAME.popclipext/Config.yaml" "$NAME.popclipext/icon.png"
mv "$tmp/$NAME.zip" "$NAME.popclipextz"
printf 'Built %s\n' "$PWD/$NAME.popclipextz"
