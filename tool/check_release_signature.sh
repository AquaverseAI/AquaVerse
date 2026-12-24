#!/usr/bin/env bash
# Checks that a built APK carries the release certificate.
#
#     AQUA_RELEASE_CERT_SHA256=<digest> tool/check_release_signature.sh app-release.apk
#
# The digest is printed by `keytool -list -v -keystore <release keystore>`.
set -euo pipefail

apk=${1:?usage: check_release_signature.sh <apk>}
: "${AQUA_RELEASE_CERT_SHA256:?set it to the SHA-256 digest of the release certificate}"
sdk=${ANDROID_HOME:-${ANDROID_SDK_ROOT:?ANDROID_HOME is not set}}
apksigner=$(find "$sdk/build-tools" -name apksigner | sort -V | tail -n 1)
[ -n "$apksigner" ] || { echo "apksigner was not found in $sdk" >&2; exit 1; }

certificates=$("$apksigner" verify --print-certs "$apk")
clean() { tr -d ': \n' | tr '[:upper:]' '[:lower:]'; }
found=$(sed -n 's/.*certificate SHA-256 digest: //p' <<<"$certificates" | sort -u | clean)
wanted=$(clean <<<"$AQUA_RELEASE_CERT_SHA256")
if [ "$found" != "$wanted" ]; then
    echo "The APK is not signed with the release certificate:" >&2
    echo "$certificates" >&2
    exit 1
fi
echo "Signed with the release certificate."
