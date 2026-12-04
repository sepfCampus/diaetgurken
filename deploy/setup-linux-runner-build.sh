#!/usr/bin/env bash
set -Eeuo pipefail

# One-time build tool setup on the Ubuntu demo VM. Run with sudo as a trusted
# administrator after reviewing the script. It does not change Runner tokens.
runner_user=gitlab-runner
flutter_version=3.41.4
flutter_sha256=c9c4e741ebcf83ee88303404176f7e22c3b6abfc8e9d60781098b6d4104327a9
flutter_url="https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_${flutter_version}-stable.tar.xz"

if [[ "$(id -u)" -ne 0 ]]; then
    echo "Run as root: sudo bash deploy/setup-linux-runner-build.sh" >&2
    exit 1
fi

runner_home="$(getent passwd "$runner_user" | cut -d: -f6)"
if [[ -z "$runner_home" || ! -d "$runner_home" ]]; then
    echo "The gitlab-runner account or its home directory is missing." >&2
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
    build-essential ca-certificates curl git libglu1-mesa \
    nodejs npm python3 unzip xz-utils zip

node -e 'const major = Number(process.versions.node.split(".")[0]); if (major < 22 || major > 24) { console.error("Node.js 22 or 24 required"); process.exit(1); }'

flutter_dir="$runner_home/flutter"
flutter_bin="$flutter_dir/bin/flutter"
flutter_shared="$flutter_dir/bin/internal/shared.sh"
archive="$runner_home/flutter_linux_${flutter_version}-stable.tar.xz"

if [[ -d "$flutter_dir" && ( ! -x "$flutter_bin" || ! -f "$flutter_shared" ) ]]; then
    echo "Incomplete Flutter directory at $flutter_dir. Move it aside, then retry." >&2
    exit 1
fi

if [[ ! -x "$flutter_bin" ]]; then
    runuser -u "$runner_user" -- env HOME="$runner_home" \
        curl --fail --location --retry 3 --output "$archive" "$flutter_url"
    printf '%s  %s\n' "$flutter_sha256" "$archive" | sha256sum --check --

    staging_dir="$(runuser -u "$runner_user" -- env HOME="$runner_home" \
        mktemp -d "$runner_home/.flutter-install.XXXXXXXX")"
    runuser -u "$runner_user" -- env HOME="$runner_home" \
        tar -xf "$archive" -C "$staging_dir"
    if [[ ! -x "$staging_dir/flutter/bin/flutter" || \
          ! -f "$staging_dir/flutter/bin/internal/shared.sh" ]]; then
        echo "Flutter archive extraction is incomplete at $staging_dir." >&2
        exit 1
    fi
    runuser -u "$runner_user" -- env HOME="$runner_home" \
        mv "$staging_dir/flutter" "$flutter_dir"
    rmdir "$staging_dir"
    rm -- "$archive"
fi

# Flutter inspects the current directory even for --version. The script may be
# invoked from /home/flo, which the runner account cannot access.
cd "$runner_home"
flutter_output="$(runuser -u "$runner_user" -- env -u ANDROID_HOME -u ANDROID_SDK_ROOT HOME="$runner_home" "$flutter_bin" --version)"
printf '%s\n' "$flutter_output"
if [[ "$flutter_output" != *"Flutter $flutter_version"* ]]; then
    echo "Expected Flutter $flutter_version for the current project." >&2
    exit 1
fi

runuser -u "$runner_user" -- env -u ANDROID_HOME -u ANDROID_SDK_ROOT HOME="$runner_home" "$flutter_bin" config --no-analytics
runuser -u "$runner_user" -- env -u ANDROID_HOME -u ANDROID_SDK_ROOT HOME="$runner_home" "$flutter_bin" precache --web

echo "Linux build tools ready for $runner_user: $(node --version), Flutter $flutter_version"
