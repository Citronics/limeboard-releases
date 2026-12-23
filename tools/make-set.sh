#!/bin/sh
# Build a Limeboard set from published inputs, without rebuilding them.
#
# tools/make-set.sh SET OUT_DIR
#
# Inputs, from the environment (each file is checked against its sha256):
#   UBOOT_IMG, UBOOT_SHA256, UBOOT_RELEASE   u-boot-fp2.img of a Citronics/u-boot release
#   IMAGE_XZ, IMAGE_XZ_SHA256                ubuntu-lime-fp2.img.xz as published by debos-citronics
#   IMAGE_SHA256                             sha256 of the decompressed image
#   IMAGE_COMMIT, IMAGE_SOURCE               debos-citronics commit and where the file was published
#   IMAGE_LICENSES                           ubuntu-lime-fp2.img.licenses.txt published with the image
#   MAKE_SPARSE                              command run as: $MAKE_SPARSE IMAGE SPARSE_IMAGE
#
# Writes into OUT_DIR the release files (u-boot-fp2.img,
# sparse-ubuntu-lime-fp2.img, ubuntu-lime-fp2.img.xz,
# ubuntu-lime-fp2.img.licenses.txt, MANIFEST, SHA256SUMS), and copies MANIFEST
# to sets/SET/MANIFEST. Needs xz and simg2img (android-sdk-libsparse-utils).
# Whatever MAKE_SPARSE does, the sparse image is checked against the image.
set -eu

SET=${1:?usage: make-set.sh SET OUT_DIR}
OUT=${2:?usage: make-set.sh SET OUT_DIR}
HERE=$(cd "$(dirname "$0")/.." && pwd)
: "${UBOOT_IMG:?}" "${UBOOT_SHA256:?}" "${UBOOT_RELEASE:?}"
: "${IMAGE_XZ:?}" "${IMAGE_XZ_SHA256:?}" "${IMAGE_SHA256:?}"
: "${IMAGE_COMMIT:?}" "${IMAGE_SOURCE:?}" "${IMAGE_LICENSES:?}"
: "${MAKE_SPARSE:?}"

check() { # check FILE SHA256
	got=$(sha256sum "$1" | cut -d' ' -f1)
	[ "$got" = "$2" ] || { echo "make-set: $1: sha256 $got, expected $2" >&2; exit 1; }
	echo "checked $1"
}

[ ! -e "$OUT" ] || { echo "make-set: $OUT exists" >&2; exit 1; }
mkdir -p "$OUT"
WORK=$(mktemp -d "$OUT/.work.XXXXXX")
trap 'rm -rf "$WORK"' EXIT

check "$UBOOT_IMG" "$UBOOT_SHA256"
check "$IMAGE_XZ" "$IMAGE_XZ_SHA256"
cp "$UBOOT_IMG" "$OUT/u-boot-fp2.img"
cp "$IMAGE_XZ" "$OUT/ubuntu-lime-fp2.img.xz"
cp "$IMAGE_LICENSES" "$OUT/ubuntu-lime-fp2.img.licenses.txt"

# The sparse image must give back the exact published image.
xz -dc "$IMAGE_XZ" > "$WORK/image.img"
check "$WORK/image.img" "$IMAGE_SHA256"
$MAKE_SPARSE "$WORK/image.img" "$OUT/sparse-ubuntu-lime-fp2.img"
simg2img "$OUT/sparse-ubuntu-lime-fp2.img" "$WORK/roundtrip.img"
# simg2img stops at the last block it writes: compare over the image size.
truncate -s "$(stat -c %s "$WORK/image.img")" "$WORK/roundtrip.img"
cmp -s "$WORK/image.img" "$WORK/roundtrip.img" ||
	{ echo "make-set: the sparse image does not convert back to the image" >&2; exit 1; }
echo "checked the sparse image against the image"

version() { # version PACKAGE: its version in the image's licences file
	awk -F'\t' -v p="$1" '$1 == p { print $2; exit }' "$OUT/ubuntu-lime-fp2.img.licenses.txt"
}
kernel=$(awk -F'\t' '/^linux-image-[0-9]/ { sub(/^linux-image-/, "", $1); print $1; exit }' \
	"$OUT/ubuntu-lime-fp2.img.licenses.txt")

{
	echo "set=$SET"
	echo "uboot=$UBOOT_RELEASE https://github.com/Citronics/u-boot/releases/tag/$UBOOT_RELEASE"
	echo "image=debos-citronics $IMAGE_COMMIT https://github.com/Citronics/debos-citronics/commit/$IMAGE_COMMIT"
	echo "image_source=$IMAGE_SOURCE"
	echo "image_sha256=$IMAGE_SHA256"
	echo "base-files=$(version base-files)"
	echo "kernel=$kernel $(version "linux-image-$kernel")"
	echo "citronics-lime-fp2=$(version citronics-lime-fp2)"
	echo "limeboard-io-firmware=$(version limeboard-io-firmware)"
	echo "limeboard-io=$(version limeboard-io)"
	echo "citronics-net-id=$(version citronics-net-id)"
	echo "# files"
	(cd "$OUT" && sha256sum u-boot-fp2.img sparse-ubuntu-lime-fp2.img \
		ubuntu-lime-fp2.img.xz ubuntu-lime-fp2.img.licenses.txt)
} > "$OUT/MANIFEST"

(cd "$OUT" && sha256sum u-boot-fp2.img sparse-ubuntu-lime-fp2.img \
	ubuntu-lime-fp2.img.xz ubuntu-lime-fp2.img.licenses.txt MANIFEST > SHA256SUMS)
mkdir -p "$HERE/sets/$SET"
cp "$OUT/MANIFEST" "$HERE/sets/$SET/MANIFEST"
echo "set $SET written to $OUT"
