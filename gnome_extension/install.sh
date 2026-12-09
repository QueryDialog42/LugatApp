#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Installs the Lügât helper and dictionary for the GNOME Shell extension into
# ${XDG_DATA_HOME:-$HOME/.local/share}/lugat/. The extension's "İndir ve kur"
# button runs it after unpacking the archive; by hand, run it from the
# unpacked lugat-helper folder: sh lugat-helper/install.sh
# It needs no root rights and no network. An earlier install is replaced.

set -eu

SRC=$(cd "$(dirname "$0")" && pwd)
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/lugat"

if [ ! -x "$SRC/helper/bin/lugat_helper" ] || [ ! -f "$SRC/lugat.db" ]; then
    echo "Hata: $SRC içinde helper/bin/lugat_helper veya lugat.db yok." >&2
    exit 1
fi

TMP="$DEST.new"
rm -rf "$TMP"
mkdir -p "$TMP"
cp -R "$SRC/helper" "$TMP/helper"
cp "$SRC/lugat.db" "$TMP/lugat.db"
if [ -d "$SRC/fonts" ]; then
    cp -RL "$SRC/fonts" "$TMP/fonts"
fi
for f in VERSION README.txt third_party_notices.txt; do
    if [ -f "$SRC/$f" ]; then
        cp "$SRC/$f" "$TMP/$f"
    fi
done

if ! printf '{"id":1,"op":"search","q":"kalem"}\n' |
    "$TMP/helper/bin/lugat_helper" --db "$TMP/lugat.db" | grep -q '"id":1'; then
    rm -rf "$TMP"
    echo "Hata: yardımcı program bu sistemde çalışmadı; eski kurulum değiştirilmedi." >&2
    exit 1
fi

rm -rf "$DEST"
mv "$TMP" "$DEST"
echo "Lügât sözlüğü kuruldu: $DEST"
echo "Paneldeki Lügât simgesine tıklayıp arama yapabilirsiniz."
