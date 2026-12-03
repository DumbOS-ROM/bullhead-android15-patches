#!/usr/bin/env bash
set -euo pipefail

# Build DumbOS (lineage-22.2) -user variant for Nexus 5X (bullhead)
# Usage: ./scripts/build_user.sh [/path/to/dumbos-15] [certs_dir]

ROM_DIR="${1:-$HOME/dumbos-15}"
CERTS_DIR="${2:-$HOME/.android-certs}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== [1/4] Ensuring blobs and all 30 bullhead patches are applied ==="
"$SCRIPT_DIR/extract_blobs.sh" "$ROM_DIR"
"$SCRIPT_DIR/apply_patches.sh" "$ROM_DIR"

export USE_CCACHE=1
export CCACHE_EXEC=/usr/bin/ccache

cd "$ROM_DIR"
set +u
source build/envsetup.sh
lunch lineage_bullhead-bp1a-user
set -u

if [[ -d "$CERTS_DIR" && -f "$CERTS_DIR/releasekey.pk8" ]]; then
  echo "=== [2/4] Release keys found in $CERTS_DIR — building target-files & otatools ==="
  mka target-files-package otatools-package

  OUT_DIR="$ROM_DIR/out/target/product/bullhead"
  TF_ZIP="$(ls -1 "$OUT_DIR"/obj/PACKAGING/target_files_intermediates/lineage_bullhead-target_files-*.zip | head -n 1)"
  SIGNED_TF="$OUT_DIR/signed-target_files.zip"
  DATE_STR="$(date +%Y%m%d)"
  FINAL_ZIP="$OUT_DIR/DumbOS-22.2-${DATE_STR}-UNOFFICIAL-bullhead-user-signed.zip"

  echo "=== [3/4] Signing target-files (including vendor/etc/recovery.img via build/make patch) ==="
  sign_target_files_apks -o -d "$CERTS_DIR" "$TF_ZIP" "$SIGNED_TF"

  echo "=== [4/4] Generating signed OTA zip ==="
  ota_from_target_files -k "$CERTS_DIR/releasekey" \
    --block --backup=true \
    "$SIGNED_TF" "$FINAL_ZIP"

  sha256sum "$FINAL_ZIP" > "${FINAL_ZIP}.sha256sum"
  echo "Done! Signed -user ROM: $FINAL_ZIP"
else
  echo "=== [2/2] No release keys at $CERTS_DIR — building -user with testkey (mka bacon) ==="
  mka bacon
fi
