#!/bin/bash
#
# Hillen-EDV: Piper-Sprachausgabe mit der Stimme Thorsten (medium) nach /opt/piper
#
# Copyright (C) 2026 Thomas Hillen, DF2TH <df2th@darc.de> (Hillen-EDV)
# SPDX-License-Identifier: GPL-2.0-or-later
# installieren. Einmal auf dem Pi ausfuehren:   sudo bash install-piper.sh
#
# Laedt ca. 85 MB: Piper 2023.11.14-2 von GitHub (rhasspy/piper) und die
# Stimme von Hugging Face (rhasspy/piper-voices).
#
set -e

DIR=/opt/piper
REL=https://github.com/rhasspy/piper/releases/download/2023.11.14-2
VOICE_URL=https://huggingface.co/rhasspy/piper-voices/resolve/v1.0.0/de/de_DE/thorsten/medium
VOICE=de_DE-thorsten-medium

[[ $EUID -eq 0 ]] || { echo "Bitte mit sudo starten"; exit 1; }

# Massgeblich ist die Architektur des Betriebssystems, nicht die des Kernels
case "$(dpkg --print-architecture)" in
  arm64) PKG=piper_linux_aarch64.tar.gz ;;
  armhf) PKG=piper_linux_armv7l.tar.gz ;;
  amd64) PKG=piper_linux_x86_64.tar.gz ;;
  *) echo "Architektur $(dpkg --print-architecture) wird nicht unterstuetzt"; exit 1 ;;
esac
echo "Paket: $PKG"

TMPD=$(mktemp -d)
trap 'rm -rf "$TMPD"' EXIT

wget -q --show-progress -O "$TMPD/$PKG" "$REL/$PKG"
rm -rf "$DIR.neu"
mkdir -p "$DIR.neu"
tar -xzf "$TMPD/$PKG" -C "$DIR.neu" --strip-components=1

mkdir -p "$DIR.neu/voices"
wget -q --show-progress -O "$DIR.neu/voices/$VOICE.onnx" "$VOICE_URL/$VOICE.onnx"
wget -q -O "$DIR.neu/voices/$VOICE.onnx.json" "$VOICE_URL/$VOICE.onnx.json"

# Alte Installation erst ersetzen, wenn alles geladen ist
rm -rf "$DIR"
mv "$DIR.neu" "$DIR"
chown -R root:root "$DIR"
chmod -R a+rX "$DIR"

echo "Test ..."
echo "Hier ist D B 0 W S M. Dies ist ein Test der Sprachausgabe." \
  | "$DIR/piper" --model "$DIR/voices/$VOICE.onnx" --output_file /tmp/piper-test.wav
ls -l /tmp/piper-test.wav
echo "Fertig. Die Testdatei nicht mit aplay abspielen (die Soundkarte gehoert"
echo "SvxLink und geht auf den Sender), sondern per scp auf den PC holen."
