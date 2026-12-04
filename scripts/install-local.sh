#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd -- "$repo_root"

if (($#)); then
    echo "Usage: cargo install-local" >&2
    exit 2
fi

# Keep the launcher bound to this checkout's development build, including when
# CARGO_TARGET_DIR points somewhere else in the caller's environment.
cargo build --locked --bin pic-rs --target-dir "$repo_root/target"
binary="$repo_root/target/debug/pic-rs"
if [[ ! -x "$binary" ]]; then
    echo "Build did not produce $binary" >&2
    exit 1
fi

bin_dir="$HOME/.local/bin"
mkdir -p -- "$bin_dir"
launcher="$(mktemp "$bin_dir/.pic-rs.XXXXXXXX")"
trap 'rm -f -- "$launcher"' EXIT
{
    printf '#!/usr/bin/env bash\n'
    printf 'cd -- %q || exit 1\n' "$repo_root"
    printf 'exec %q "$@"\n' "$binary"
} > "$launcher"
chmod 755 "$launcher"
mv -fT -- "$launcher" "$bin_dir/pic-rs"

data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
desktop_id="io.github.froggy744.PIC.Local"
app_dir="$data_home/applications"
icon_dir="$data_home/icons/hicolor/256x256/apps"
mkdir -p -- "$app_dir" "$icon_dir"
cp -- "$repo_root/icon/pic-256.png" "$icon_dir/$desktop_id.png"

# Exec values have both desktop-entry escaping and argument quoting rules.
exec_path="$(printf '%s' "$bin_dir/pic-rs" | sed \
    -e 's/\\/\\\\\\\\/g' -e 's/"/\\\\"/g' \
    -e 's/`/\\\\`/g' -e 's/\$/\\\\$/g' -e 's/%/%%/g')"
desktop_file="$(mktemp "$app_dir/.pic-rs.XXXXXXXX")"
trap 'rm -f -- "$launcher" "$desktop_file"' EXIT
cat > "$desktop_file" <<EOF_DESKTOP
[Desktop Entry]
Type=Application
Name=PIC (Local Build)
Comment=Local photo manager
Exec="$exec_path" %F
Icon=$desktop_id
Terminal=false
StartupNotify=true
Categories=Graphics;Photography;
MimeType=image/jpeg;image/png;image/webp;image/gif;image/tiff;image/bmp;image/avif;image/heif;
EOF_DESKTOP
chmod 644 "$desktop_file"
mv -fT -- "$desktop_file" "$app_dir/$desktop_id.desktop"

# Update the desktop copy when a desktop folder is enabled. Do not put a
# shortcut in the home directory when xdg-user-dir reports a disabled desktop.
desktop_dir="$HOME/Desktop"
if command -v xdg-user-dir >/dev/null 2>&1; then
    desktop_dir="$(xdg-user-dir DESKTOP 2>/dev/null || true)"
fi
if [[ -n "$desktop_dir" && "$desktop_dir" != "$HOME" && -d "$desktop_dir" ]]; then
    cp -- "$app_dir/$desktop_id.desktop" "$desktop_dir/$desktop_id.desktop"
    chmod 755 "$desktop_dir/$desktop_id.desktop"
    printf 'Updated desktop shortcut: %s\n' "$desktop_dir/$desktop_id.desktop"
fi
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$app_dir" >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "$data_home/icons/hicolor" >/dev/null 2>&1 || true
fi

printf 'Installed %s\nRun pic-rs to launch PIC. Keep this checkout in place.\n' "$bin_dir/pic-rs"
printf 'Updated application-menu entry: PIC (Local Build)\n'
case ":$PATH:" in
    *":$bin_dir:"*) ;;
    *) printf 'Add %s to your PATH to run pic-rs by name.\n' "$bin_dir" ;;
esac
