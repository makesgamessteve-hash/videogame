#!/usr/bin/env bash
# Assemble the GitHub Pages site from a web build: the game at index.html plus its files.
set -euo pipefail
src=$1; dst=$2
mkdir -p "$dst"
cp "$src"/bytestorm.js "$src"/bytestorm.wasm "$src"/bytestorm.data "$dst"/
cp "$src"/bytestorm.html "$dst"/index.html
touch "$dst"/.nojekyll
python3 "$(dirname "$0")"/gallery.py page "$(dirname "$0")"/../gallery "$dst"/gallery
