#!/usr/bin/env bash
# bash tools/build.sh 1.21.0  ->  ExperiencePlus-1.21.0.zip and notes.md (that version's changelog)
set -euo pipefail
cd "$(dirname "$0")/.."
v="$1"
grep -q "^## Version: $v\r\?$" ExperiencePlus/ExperiencePlus.toc || { echo "ExperiencePlus.toc isn't at version $v"; exit 1; }
awk -v h="## $v" '$0 == h { on = 1; next } /^## / { on = 0 } on' CHANGELOG.md > notes.md
[ -s notes.md ] || { echo "CHANGELOG.md has nothing for $v"; exit 1; }
rm -f "ExperiencePlus-$v.zip"
zip -qr "ExperiencePlus-$v.zip" ExperiencePlus
echo "ExperiencePlus-$v.zip"
