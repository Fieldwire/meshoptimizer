#!/usr/bin/env bash
# Runs INSIDE the bim_local container. Builds gltfpack from a tag of our
# meshoptimizer fork and zips it. /app is the bind-mounted repo, so the zip
# shows up on the host in <repo>/meshoptimizer/.
#
# Usage: build_gltfpack.sh <tag>
set -euo pipefail

TAG="${1:?usage: build_gltfpack.sh <tag>}"
URL="https://github.com/Fieldwire/meshoptimizer.git"
DIR="/app/meshoptimizer"

# The bind mount can be owned by the host user, which git refuses by default
g() { git -c safe.directory="$DIR" -C "$DIR" "$@"; }

# Wrapped in a function so bash reads the whole script before running it: it is
# piped in on stdin, which yum or cmake could otherwise consume.
main() {
if [[ -d "$DIR/.git" ]]; then
  # `cmake .` overwrites the fork's tracked Makefile. Restore it, but only when
  # it is the generated one, so real edits still trip the check below.
  if head -n 1 "$DIR/Makefile" | grep -q "CMAKE generated file"; then
    g checkout HEAD -- Makefile
  fi
  if [[ -n "$(g status --porcelain --untracked-files=no)" ]]; then
    echo "ERROR: $DIR has uncommitted changes, not switching tags" >&2
    exit 1
  fi
  g fetch --tags origin
else
  git clone "$URL" "$DIR"
fi

g checkout --detach "refs/tags/$TAG"

cd "$DIR"
cmake . -DMESHOPT_BUILD_GLTFPACK=ON -DCMAKE_BUILD_TYPE=Release
cmake --build . --target gltfpack --config Release

yum install -y zip

# The binary only runs on the architecture it was built on, so name it accordingly
ZIP="gltfpack-${TAG}-$(uname -m).zip"
rm -f "$ZIP"
zip "$ZIP" gltfpack

echo "GLTFPACK_ZIP_READY: meshoptimizer/$ZIP"
}

main </dev/null
