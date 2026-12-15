#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Installs the Lügât helper and dictionary for the GNOME Shell extension into
# ${XDG_DATA_HOME:-$HOME/.local/share}/lugat/ and registers the helper as a
# D-Bus service of the user, so that the session bus starts it when the
# extension searches. Run it from the unpacked lugat-helper folder:
# sh lugat-helper/install.sh
# It needs no root rights and no network. An earlier install is replaced.

set -eu

SRC=$(cd "$(dirname "$0")" && pwd)
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
DEST="$DATA/lugat"
SERVICES="$DATA/dbus-1/services"
NAME=io.github.querydialog42.Lugat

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

if ! "$TMP/helper/bin/lugat_helper" --db "$TMP/lugat.db" --check; then
    rm -rf "$TMP"
    echo "Hata: yardımcı program bu sistemde çalışmadı; eski kurulum değiştirilmedi." >&2
    exit 1
fi

rm -rf "$DEST"
mv "$TMP" "$DEST"

mkdir -p "$SERVICES"
cat > "$SERVICES/$NAME.service" <<EOF
[D-BUS Service]
Name=$NAME
Exec="$DEST/helper/bin/lugat_helper" --db "$DEST/lugat.db"
EOF
if ! gdbus call --session --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
    --method org.freedesktop.DBus.ReloadConfig > /dev/null; then
    echo "Uyarı: D-Bus yenilenemedi; oturumu kapatıp açın." >&2
fi

echo "Lügât sözlüğü kuruldu: $DEST"
echo "Paneldeki Lügât simgesine tıklayıp arama yapabilirsiniz."
