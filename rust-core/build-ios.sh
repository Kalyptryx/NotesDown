#!/bin/sh
set -eu

if command -v cargo >/dev/null 2>&1; then
    CARGO="$(command -v cargo)"
elif [ -x "$HOME/.cargo/bin/cargo" ]; then
    CARGO="$HOME/.cargo/bin/cargo"
else
    echo "Install Rust with rustup before building this iOS app." >&2
    exit 1
fi

mkdir -p "$DERIVED_FILE_DIR/rust"

build_target() {
    TARGET="$1"
    CARGO_TARGET_DIR="$DERIVED_FILE_DIR/cargo" "$CARGO" build \
        --manifest-path "$SRCROOT/rust-core/Cargo.toml" \
        --release \
        --target "$TARGET"
}

case "$SDK_NAME" in
    iphoneos*)
        build_target "aarch64-apple-ios"
        cp "$DERIVED_FILE_DIR/cargo/aarch64-apple-ios/release/libgoodnotes_core.a" \
            "$DERIVED_FILE_DIR/rust/libgoodnotes_core.a"
        ;;
    iphonesimulator*)
        set --
        for ARCH in $ARCHS; do
            case "$ARCH" in
                arm64) TARGET="aarch64-apple-ios-sim" ;;
                x86_64) TARGET="x86_64-apple-ios" ;;
                *)
                    echo "Unsupported iOS Simulator architecture: $ARCH" >&2
                    exit 1
                    ;;
            esac
            build_target "$TARGET"
            set -- "$@" "$DERIVED_FILE_DIR/cargo/$TARGET/release/libgoodnotes_core.a"
        done

        if [ "$#" -eq 1 ]; then
            cp "$1" "$DERIVED_FILE_DIR/rust/libgoodnotes_core.a"
        elif [ "$#" -gt 1 ]; then
            /usr/bin/lipo -create "$@" -output "$DERIVED_FILE_DIR/rust/libgoodnotes_core.a"
        else
            echo "Xcode did not provide any simulator architectures." >&2
            exit 1
        fi
        ;;
    *)
        echo "Unsupported iOS SDK: $SDK_NAME" >&2
        exit 1
        ;;
esac
