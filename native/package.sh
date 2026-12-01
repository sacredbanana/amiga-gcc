#!/usr/bin/env bash
# Assemble the AmigaOS-hosted toolchain into an Installer package and lha it.
#
#   <out>/<name>/Install, Install.info, ReadMe(.info)
#   <out>/<name>/C/        -> C:      gcc g++ cpp as ld ar ...
#   <out>/<name>/GCC/      -> GCC:    libexec/ lib/gcc/ m68k-amigaos/
#   <out>/<name>.info      drawer icon
#   <out>/<name>.lha
#
# Native executables come from the canadian build (--root), the target
# libraries and headers from the cross toolchain (--prefix).
set -euo pipefail

while [ $# -gt 0 ]; do
	case "$1" in
	--prefix) PREFIX=$2 ;;
	--target) TARGET=$2 ;;
	--gcc-version) GCCV=$2 ;;
	--root) ROOT=$2 ;;
	--iprefix) IPREFIX=$2 ;;
	--out) OUT=$2 ;;
	--name) NAME=$2 ;;
	--version) PKGV=$2 ;;
	--cpu) CPU=$2 ;;
	--lha) LHA=$2 ;;
	*) echo "unknown option $1" >&2; exit 2 ;;
	esac
	shift 2
done

HERE=$(cd "$(dirname "$0")" && pwd)
BR=$ROOT/binutils$IPREFIX
GR=$ROOT/gcc$IPREFIX
PKG=$OUT/$NAME
STRIP=$PREFIX/bin/$TARGET-strip

rm -rf "$PKG" "$OUT/$NAME.info" "$OUT/$NAME.lha"
mkdir -p "$PKG/C" "$PKG/GCC"

# find a native program either unprefixed or as $TARGET-<name>
pick() { # dir name
	if [ -f "$1/$2" ]; then echo "$1/$2"; elif [ -f "$1/$TARGET-$2" ]; then echo "$1/$TARGET-$2"; fi
}

# ---------------------------------------------------------------------
# C:
# ---------------------------------------------------------------------
C_GCC="gcc g++ c++ cpp gcov"
C_BIN="as ld ar nm ranlib strip objcopy objdump size strings addr2line c++filt readelf"
C_FILES=""
for p in $C_GCC; do
	f=$(pick "$GR/bin" "$p"); [ -n "$f" ] || { echo "warning: no native $p" >&2; continue; }
	cp "$f" "$PKG/C/$p"; C_FILES="$C_FILES $p"
done
for p in $C_BIN; do
	f=$(pick "$BR/bin" "$p"); [ -n "$f" ] || { echo "warning: no native $p" >&2; continue; }
	cp "$f" "$PKG/C/$p"; C_FILES="$C_FILES $p"
done

# ---------------------------------------------------------------------
# GCC:
# ---------------------------------------------------------------------
# compiler internals
mkdir -p "$PKG/GCC/libexec/gcc/$TARGET/$GCCV"
rsync -aL --no-group --exclude install-tools --exclude plugin --exclude 'liblto_plugin*' \
	"$GR/libexec/gcc/$TARGET/$GCCV/" "$PKG/GCC/libexec/gcc/$TARGET/$GCCV/"

# libgcc, libstdc++, gcc's own headers: identical for any host, take the cross build's
mkdir -p "$PKG/GCC/lib/gcc/$TARGET/$GCCV"
# Leave out libstdc++'s ext/pb_ds (GNU policy-based data structures): it
# holds nearly all names longer than the 30 characters OFS/FFS allow, and
# Amiga LhA mis-extracts one of its entries.
rsync -aL --no-group --exclude install-tools --exclude plugin --exclude 'include/c++/ext/pb_ds' \
	"$PREFIX/lib/gcc/$TARGET/$GCCV/" "$PKG/GCC/lib/gcc/$TARGET/$GCCV/"

# the SDK: libnix, NDK, sys-include, libs ... but not the cross tools in bin/
rsync -aL --no-group --exclude '/bin' "$PREFIX/$TARGET/" "$PKG/GCC/$TARGET/"

# tool directory the driver runs as/ld from: GCC:m68k-amigaos/bin
mkdir -p "$PKG/GCC/$TARGET/bin"
for f in "$BR/$TARGET/bin/"*; do
	[ "$(basename "$f")" = ld.bfd ] && continue
	cp "$f" "$PKG/GCC/$TARGET/bin/"
done

# ---------------------------------------------------------------------
# strip and check the executables really are AmigaOS hunk files
# ---------------------------------------------------------------------
while IFS= read -r -d '' f; do
	if [ "$(head -c 4 "$f" | xxd -p)" = "000003f3" ]; then
		"$STRIP" "$f"
	fi
done < <(find "$PKG/C" "$PKG/GCC/libexec" "$PKG/GCC/$TARGET/bin" -type f -print0)

for f in "$PKG"/C/* "$PKG"/GCC/$TARGET/bin/* "$PKG"/GCC/libexec/gcc/$TARGET/$GCCV/cc1; do
	[ "$(head -c 4 "$f" | xxd -p)" = "000003f3" ] || { echo "error: $f is not an AmigaOS executable" >&2; exit 1; }
done

# ---------------------------------------------------------------------
# Amiga filesystem limits
# ---------------------------------------------------------------------
# OFS/FFS names are at most 30 characters; FFS2/PFS/SFS allow more.
LONG=$(cd "$PKG" && find . -name '???????????????????????????????*' | sort || true)
if [ -n "$LONG" ]; then
	echo "warning: names longer than 30 characters (need FFS2, PFS3 or SFS):" >&2
	echo "$LONG" | sed 's/^/  /' >&2
	LONG_COUNT=$(echo "$LONG" | wc -l | tr -d ' ')
else
	LONG_COUNT=0
fi
# Amiga filesystems are case-insensitive: two names differing only in case clash
CLASH=$(cd "$PKG" && find . | awk '{print tolower($0)}' | sort | uniq -d)
if [ -n "$CLASH" ]; then
	echo "error: names that differ only in case:" >&2; echo "$CLASH" >&2; exit 1
fi

# ---------------------------------------------------------------------
# Installer script, ReadMe, icons
# ---------------------------------------------------------------------
mb() { du -sk "$1" | awk '{ printf "%d", ($1 + 1023) / 1024 }'; }
SDK_MB=$(mb "$PKG/GCC")
C_MB=$(mb "$PKG/C")
PKG_DATE=$(date +%d.%m.%Y)

C_DELETE=""
for p in $C_FILES; do
	# AmigaDOS Delete, not the Installer's exists/delete (see Install.in)
	C_DELETE="$C_DELETE        (run \"Delete >NIL: C:$p QUIET FORCE\" (safe))
"
done

# the delete list is multi-line: BSD awk refuses newlines in -v, so use the environment
C_DELETE="$C_DELETE" awk -v ver="$GCCV" -v date="$PKG_DATE" -v sdk="$SDK_MB" -v c="$C_MB" '
	/^@C_DELETE@$/ { printf "%s", ENVIRON["C_DELETE"]; next }
	{ gsub(/@GCC_VERSION@/, ver); gsub(/@PKG_DATE@/, date); gsub(/@SDK_MB@/, sdk); gsub(/@C_MB@/, c); print }
' "$HERE/Install.in" > "$PKG/Install"

sed -e "s|@GCC_VERSION@|$GCCV|g" -e "s|@PKG_VERSION@|$PKGV|g" -e "s|@CPU@|$CPU|g" \
	-e "s|@SDK_MB@|$SDK_MB|g" -e "s|@C_MB@|$C_MB|g" -e "s|@C_FILES@|$C_FILES|g" \
	"$HERE/ReadMe.in" > "$PKG/ReadMe"

python3 -I "$HERE/mkicon.py" project "$PKG/Install.info" --tool Installer \
	--tooltype "APPNAME=GCC $GCCV" --tooltype "MINUSER=AVERAGE" --stack 16384
python3 -I "$HERE/mkicon.py" project "$PKG/ReadMe.info" --tool MultiView
python3 -I "$HERE/mkicon.py" drawer "$OUT/$NAME.info"

# ---------------------------------------------------------------------
# lha (header level 1: the format every Amiga LhA reads; level-2 headers
# from LHa for UNIX mis-extract some long paths on the Amiga)
# ---------------------------------------------------------------------
( cd "$OUT" && "$LHA" a1qo5 "$NAME.lha" "$NAME" "$NAME.info" )

echo "package: $OUT/$NAME.lha ($(du -h "$OUT/$NAME.lha" | cut -f1); C: $C_MB MB, GCC: $SDK_MB MB, long names: $LONG_COUNT)"
