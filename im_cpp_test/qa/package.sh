#!/usr/bin/env bash
# Linux only. Package a tested SDK, then consume only the unpacked archive.
set -euo pipefail
umask 022
[[ $# == 2 ]] || { echo "Usage: bash package.sh OUTPUT DEPENDENCY_LICENSES" >&2; exit 2; }
out=$(cd "$1" && pwd -P)
licenses=$(cd "$2" && pwd -P)
host=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$out"
if [[ -e sdk/lib/libemclient_sdk.so ]]; then
    echo "Refusing a mixed SDK. Use a fresh installation directory." >&2
    exit 2
fi
[[ $(uname -s)-$(uname -m) == Linux-x86_64 ]]
for file in lib/{libaosl.so,libemclient_qa_sdk.so,cmake/EMClient/EMClientConfig.cmake} include/emclient/test_support.h; do
    [[ -s sdk/$file ]] || { echo "Incomplete test SDK: $file" >&2; exit 2; }
done
for target in runner sdk.tar.gz runner.tar.gz SHA256SUMS; do
    [[ ! -e $target && ! -L $target ]] || { echo "Output exists: $target" >&2; exit 2; }
done
# Fresh build to guard against stale CMake package references and ABI mismatches.
unset CXXFLAGS CFLAGS LDFLAGS LD_PRELOAD LD_LIBRARY_PATH
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
archive() {
    tar --format=gnu --sort=name --mtime='UTC 1970-01-01' --owner=0 --group=0 \
        --numeric-owner -C "$1" -cf - "$2" | gzip -n > "$work/$2.tar.gz"
}
archive "$out" sdk
tar -xzf "$work/sdk.tar.gz" -C "$work"
diff -r sdk "$work/sdk"
cmake -G Ninja -S "$host" -B "$work/build" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_CXX_COMPILER=clang++ -DEMClient_DIR="$work/sdk/lib/cmake/EMClient" \
    -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON '-DCMAKE_INSTALL_RPATH=$ORIGIN/../lib'
cmake --build "$work/build" --parallel "${BUILD_JOBS:-2}"
mkdir -p "$work/runner"/{bin,lib}
install -m755 "$work/build/im_cpp_test" "$work/runner/bin/"
install -m755 "$work/sdk/lib/"*.so "$work/runner/lib/"
cp -R "$licenses" "$work/runner/licenses"
archive "$work" runner
mkdir "$work/check"
tar -xzf "$work/runner.tar.gz" -C "$work/check"
diff -r "$work/runner" "$work/check/runner"
deps=$(ldd "$work/check/runner/bin/im_cpp_test")
if [[ $deps == *"not found"* || $deps != *"libemclient_qa_sdk.so"* || $deps != *"libaosl.so"* ]]; then
    echo "Unresolved SDK runtime dependency" >&2
    exit 1
fi
mv "$work/runner" "$work/sdk.tar.gz" "$work/runner.tar.gz" .
sha256sum sdk.tar.gz runner.tar.gz > SHA256SUMS
sha256sum -c SHA256SUMS
