#!/usr/bin/env bash
# Builds the RiftBilling Android plugin (android/riftbilling: Play Billing Library for the Play bundle) into
#   godot/addons/riftbilling/bin/RiftBilling.aar   (git-ignored; the editor addon hands it to the Gradle export)
# It compiles against the godot-lib AAR in the export templates' android_source.zip (the same engine the export
# packages) and runs the Gradle wrapper from that zip, so it needs nothing beyond tools/provision.sh, a JDK 17+
# and network access to Google Maven, Maven Central and services.gradle.org. tools/build_android.sh aab runs it.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOLS="${TOOLS:-$HOME/toolchains}"
SDK="$TOOLS/android-sdk"
GODOT="$TOOLS/godot/godot"
# The export templates matching this Godot binary's version (first four fields, e.g. 4.7.2.stable), else the newest installed.
TPLS="$HOME/.local/share/godot/export_templates"
TPL="$TPLS/$("$GODOT" --version | cut -d. -f1-4)"
[ -f "$TPL/android_source.zip" ] || TPL="$(ls -d "$TPLS"/*/ | sort -V | tail -1)"
TPL="${TPL%/}"
SRC="$TPL/android_source.zip"
[ -f "$SRC" ] || { echo "error: $SRC missing (run tools/provision.sh)" >&2; exit 1; }
PROJ="$ROOT/android/riftbilling"
WORK="$PROJ/build/tools"
OUT="$ROOT/godot/addons/riftbilling/bin/RiftBilling.aar"
mkdir -p "$WORK" "$(dirname "$OUT")"
STAMP="$(cat "$TPL/version.txt")"
if [ "$(cat "$WORK/.templates" 2>/dev/null)" != "$STAMP" ]; then
  rm -rf "$PROJ/build/godot-lib" "$WORK/wrapper"
  # godot-lib's classes, compile-only (the game's own godot-lib provides them at run time)
  unzip -q -o "$SRC" libs/release/godot-lib.template_release.aar -d "$WORK"
  unzip -q -o "$WORK/libs/release/godot-lib.template_release.aar" classes.jar -d "$PROJ/build/godot-lib"
  rm -rf "$WORK/libs"
  # the Gradle wrapper the Godot export itself runs
  unzip -q -o "$SRC" gradlew 'gradle/wrapper/*' -d "$WORK/wrapper"
  chmod +x "$WORK/wrapper/gradlew"
  echo "$STAMP" > "$WORK/.templates"
fi
export ANDROID_HOME="$SDK" ANDROID_SDK_ROOT="$SDK"
"$WORK/wrapper/gradlew" -p "$PROJ" --no-daemon --console=plain -q assembleRelease
cp "$PROJ/build/outputs/aar/riftbilling-release.aar" "$OUT"
# (listings captured first: grep -q on a pipe can end it early and trip pipefail)
LIST="$(unzip -l "$OUT")"
grep -q " classes.jar$" <<<"$LIST" || { echo "error: $OUT has no classes.jar" >&2; exit 1; }
unzip -p "$OUT" classes.jar > "$WORK/classes.jar"
LIST="$(unzip -l "$WORK/classes.jar")"
grep -q "com/brokenskies/riftbilling/RiftBilling.class" <<<"$LIST" || { echo "error: RiftBilling.class missing from $OUT" >&2; exit 1; }
ls -l "$OUT"
