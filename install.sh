#!/usr/bin/env bash
# Cyber Guard one-click installer
# Target: Kali Linux / Debian-based system using LightDM.
# Run from the root of the Cyber Guard Git repository:
#   sudo bash install.sh

set -Eeuo pipefail

PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="/var/log/cyberguard-install.log"
PAM_FILE="/etc/pam.d/lightdm"
PAM_BACKUP=""
SERVICE_NAME="cyberguard-monitor.service"
MARKER="# CYBERGUARD AUTHENTICATION BLOCK"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info(){ echo -e "${GREEN}[CyberGuard]${NC} $*"; }
warn(){ echo -e "${YELLOW}[WARNING]${NC} $*"; }
die(){ echo -e "${RED}[ERROR]${NC} $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "Run this installer with: sudo bash install.sh"
[[ -t 0 && -t 1 ]] || die "Run this script in a terminal. Google Authenticator setup needs interactive input."

# Resolve the actual desktop user. Do not install the user's OTP secret as root.
TARGET_USER="${SUDO_USER:-}"
[[ -n "$TARGET_USER" && "$TARGET_USER" != "root" ]] || die "Run with sudo from your normal Kali user account."
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
[[ -n "$TARGET_HOME" && -d "$TARGET_HOME" ]] || die "Could not find the home directory for $TARGET_USER."
TARGET_GROUP="$(id -gn "$TARGET_USER")"

mkdir -p /var/log
touch "$LOG_FILE"
chmod 600 "$LOG_FILE"
exec > >(tee -a "$LOG_FILE") 2>&1

rollback_pam() {
    if [[ -n "$PAM_BACKUP" && -f "$PAM_BACKUP" ]]; then
        cp -a "$PAM_BACKUP" "$PAM_FILE"
        warn "LightDM PAM file restored from: $PAM_BACKUP"
    fi
}
on_error() {
    local code=$?
    echo
    warn "Installer stopped with error (exit $code)."
    if [[ -n "$PAM_BACKUP" && -f "$PAM_BACKUP" ]]; then
        rollback_pam
    fi
    warn "See $LOG_FILE for details."
    exit "$code"
}
trap on_error ERR

info "Checking project files..."
for f in CMakeLists.txt monitor.cpp popup.cpp; do
    [[ -f "$PROJECT_DIR/$f" ]] || die "Missing $f. Put install.sh, CMakeLists.txt, monitor.cpp and popup.cpp in the repository root."
done

[[ -f "$PAM_FILE" ]] || die "$PAM_FILE not found. This installer is for Kali Linux using LightDM."
command -v apt-get >/dev/null 2>&1 || die "apt-get was not found. This installer supports Kali/Debian-based systems only."
command -v systemctl >/dev/null 2>&1 || die "systemctl was not found."

echo
warn "This installer changes LightDM authentication. A mistake in PAM can prevent graphical login."
warn "Take a VirtualBox snapshot first. Keep this terminal open and do not close your current session."
read -r -p "Type INSTALL to continue: " CONFIRM
[[ "$CONFIRM" == "INSTALL" ]] || die "Installation cancelled."

info "Updating package lists and installing dependencies..."
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y \
build-essential \
cmake \
git \
pkg-config \
python3 \
pamtester \
v4l-utils \
ffmpeg \
qt6-base-dev \
libopencv-dev \
libpam-google-authenticator \
lightdm \
libpam-modules

command -v google-authenticator >/dev/null 2>&1 || die "google-authenticator command was not installed."
ldconfig

info "Checking PAM module..."
PAM_GOOGLE="$(find /lib /usr/lib -name pam_google_authenticator.so -print -quit 2>/dev/null || true)"
[[ -n "$PAM_GOOGLE" ]] || die "pam_google_authenticator.so was not found after package installation."

info "Building Cyber Guard..."
cmake -S "$PROJECT_DIR" -B "$PROJECT_DIR/build" -DCMAKE_BUILD_TYPE=Release
cmake --build "$PROJECT_DIR/build" --parallel
[[ -x "$PROJECT_DIR/build/cyberguard_monitor" ]] || die "cyberguard_monitor build output is missing."
[[ -x "$PROJECT_DIR/build/cyberguard_popup" ]] || die "cyberguard_popup build output is missing."

info "Preparing shared data directory..."
SHARED_DIR="$TARGET_HOME/CyberGuardShared"
install -d -o "$TARGET_USER" -g "$TARGET_GROUP" -m 700 "$SHARED_DIR"
install -d -o "$TARGET_USER" -g "$TARGET_GROUP" -m 700 "$SHARED_DIR/captured_images"
touch "$SHARED_DIR/events.log"
chown "$TARGET_USER:$TARGET_GROUP" "$SHARED_DIR/events.log"
chmod 600 "$SHARED_DIR/events.log"

info "Installing PAM helper scripts..."
install -d -o root -g root -m 700 /usr/local/sbin

cat > /usr/local/sbin/cyberguard-password-failure <<'SCRIPT'
#!/usr/bin/env bash
USER_NAME="${PAM_USER:-}"
[[ "$USER_NAME" =~ ^[a-zA-Z0-9_-]+$ ]] || exit 1
DIR="/var/lib/cyberguard/otp-failures"
FILE="$DIR/password-$USER_NAME"
install -d -o root -g root -m 700 "$DIR"
exec 9>/run/lock/cyberguard-auth.lock
flock -x 9
COUNT="$(cat "$FILE" 2>/dev/null || echo 0)"
[[ "$COUNT" =~ ^[0-9]+$ ]] || COUNT=0
COUNT=$((COUNT + 1))
printf '%s\n' "$COUNT" > "$FILE"
chmod 600 "$FILE"
logger -t CyberGuard "Incorrect password attempt $COUNT for $USER_NAME"
exit 0
SCRIPT

cat > /usr/local/sbin/cyberguard-otp-required <<'SCRIPT'
#!/usr/bin/env bash
USER_NAME="${PAM_USER:-}"
[[ "$USER_NAME" =~ ^[a-zA-Z0-9_-]+$ ]] || exit 1
FILE="/var/lib/cyberguard/otp-failures/password-$USER_NAME"
COUNT="$(cat "$FILE" 2>/dev/null || echo 0)"
[[ "$COUNT" =~ ^[0-9]+$ ]] || COUNT=0
# Exit 0 before three password failures: skip OTP.
# Exit 1 at/after three failures: continue to Google Authenticator.
if (( COUNT >= 3 )); then exit 1; fi
exit 0
SCRIPT

cat > /usr/local/sbin/cyberguard-otp-failure <<'SCRIPT'
#!/usr/bin/env bash
USER_NAME="${PAM_USER:-}"
[[ "$USER_NAME" =~ ^[a-zA-Z0-9_-]+$ ]] || exit 1
DIR="/var/lib/cyberguard/otp-failures"
FILE="$DIR/otp-$USER_NAME"
install -d -o root -g root -m 700 "$DIR"
exec 9>/run/lock/cyberguard-auth.lock
flock -x 9
COUNT="$(cat "$FILE" 2>/dev/null || echo 0)"
[[ "$COUNT" =~ ^[0-9]+$ ]] || COUNT=0
COUNT=$((COUNT + 1))
printf '%s\n' "$COUNT" > "$FILE"
chmod 600 "$FILE"
logger -t CyberGuard "Incorrect OTP attempt $COUNT for $USER_NAME"
if (( COUNT >= 3 )); then
    logger -t CyberGuard "Three incorrect OTP attempts. Requesting system shutdown."
    /usr/bin/systemctl poweroff --no-wall
fi
exit 0
SCRIPT

cat > /usr/local/sbin/cyberguard-otp-reset <<'SCRIPT'
#!/usr/bin/env bash
USER_NAME="${PAM_USER:-}"
[[ "$USER_NAME" =~ ^[a-zA-Z0-9_-]+$ ]] || exit 1
DIR="/var/lib/cyberguard/otp-failures"
exec 9>/run/lock/cyberguard-auth.lock
flock -x 9
rm -f "$DIR/password-$USER_NAME" "$DIR/otp-$USER_NAME"
logger -t CyberGuard "Authentication successful for $USER_NAME. Counters reset."
exit 0
SCRIPT

chown root:root /usr/local/sbin/cyberguard-{password-failure,otp-required,otp-failure,otp-reset}
chmod 700 /usr/local/sbin/cyberguard-{password-failure,otp-required,otp-failure,otp-reset}
install -d -o root -g root -m 700 /var/lib/cyberguard/otp-failures

info "Backing up and updating LightDM PAM configuration..."
PAM_BACKUP="${PAM_FILE}.cyberguard-backup-$(date +%Y%m%d-%H%M%S)"
cp -a "$PAM_FILE" "$PAM_BACKUP"

# Replace the previously used Cyber Guard block in the user's known LightDM
# configuration. Abort rather than guessing if the expected insertion point
# is absent.
python3 - "$PAM_FILE" "$MARKER" <<'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
marker = sys.argv[2]
text = path.read_text()
start_marker = "# CYBERGUARD AUTHENTICATION BLOCK"
end_marker = "# END CYBERGUARD AUTHENTICATION BLOCK"

block = """
# CYBERGUARD AUTHENTICATION BLOCK

# Check Linux password
auth [success=2 default=ignore] pam_unix.so

# Count incorrect password attempts
auth required pam_exec.so quiet /usr/local/sbin/cyberguard-password-failure

# Reject incorrect password
auth requisite pam_deny.so

# Check whether OTP is required
auth [success=2 default=ignore] pam_exec.so quiet /usr/local/sbin/cyberguard-otp-required

# Verify Google Authenticator OTP
auth [success=1 default=bad] pam_google_authenticator.so [authtok_prompt=Verification code: ]

# Count incorrect OTP attempts
auth [success=1 default=die] pam_exec.so quiet /usr/local/sbin/cyberguard-otp-failure

# Reset counters after successful authentication
auth required pam_exec.so quiet /usr/local/sbin/cyberguard-otp-reset

# Final authentication permission
auth required pam_permit.so

# END CYBERGUARD AUTHENTICATION BLOCK

"""

if start_marker in text:
    before, rest = text.split(start_marker, 1)
    if end_marker not in rest:
        raise SystemExit("Found CyberGuard start marker but not end marker; refusing to edit PAM.")
    _, after = rest.split(end_marker, 1)
    text = before.rstrip() + "\n\n" + block + after
elif "# CyberGuard Conditional Authentication" in text:
    # Upgrade the exact earlier Cyber Guard block already used in this project.
    before, rest = text.split("# CyberGuard Conditional Authentication", 1)
    anchor = "-auth  optional pam_gnome_keyring.so"
    if anchor not in rest:
        anchor = "-auth optional pam_gnome_keyring.so"
    if anchor not in rest:
        raise SystemExit("Legacy Cyber Guard block found but its LightDM boundary is missing; refusing to edit PAM.")
    _, after = rest.split(anchor, 1)
    text = before.rstrip() + "\n\n" + block + "\n" + anchor + after
else:
    # On a clean file, replace the common-auth include rather than stacking
    # two independent password-authentication chains.
    include = "@include common-auth"
    if include in text:
        text = text.replace(include, block, 1)
    else:
        raise SystemExit("Neither the known Cyber Guard block nor @include common-auth was found; refusing to guess where to edit PAM.")

path.write_text(text)
PY

# Validate that the new block exists before proceeding.
grep -qF "$MARKER" "$PAM_FILE" || die "Cyber Guard PAM block was not written."
grep -qF "# END CYBERGUARD AUTHENTICATION BLOCK" "$PAM_FILE" || die "Cyber Guard PAM block is incomplete."

info "Setting up monitor service..."
if getent group video >/dev/null; then usermod -aG video "$TARGET_USER"; fi
if getent group systemd-journal >/dev/null; then usermod -aG systemd-journal "$TARGET_USER"; fi

cat > "/etc/systemd/system/$SERVICE_NAME" <<EOF
[Unit]
Description=Cyber Guard Security Event Monitor
After=systemd-journald.service
Wants=systemd-journald.service

[Service]
Type=simple
User=$TARGET_USER
Group=$TARGET_GROUP
SupplementaryGroups=video systemd-journal
WorkingDirectory=$PROJECT_DIR
ExecStart=$PROJECT_DIR/build/cyberguard_monitor
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable "$SERVICE_NAME"

info "Creating desktop shortcut and icon..."
ICON_DIR="$TARGET_HOME/.local/share/icons"
APP_DIR="$TARGET_HOME/.local/share/applications"
install -d -o "$TARGET_USER" -g "$TARGET_GROUP" -m 755 "$ICON_DIR" "$APP_DIR"

cat > "$ICON_DIR/cyberguard.svg" <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128">
 <path fill="#142d4e" stroke="#35c7d9" stroke-width="5" d="M64 7 111 25v34c0 30-19 49-47 62C36 108 17 89 17 59V25z"/>
 <path fill="none" stroke="#fff" stroke-width="8" stroke-linecap="round" stroke-linejoin="round" d="m39 65 16 16 35-38"/>
</svg>
SVG

cat > "$APP_DIR/cyberguard.desktop" <<EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=Cyber Guard Monitor
Comment=View Cyber Guard security events and captured images
Exec=$PROJECT_DIR/build/cyberguard_popup
Icon=$ICON_DIR/cyberguard.svg
Terminal=false
Categories=Utility;Security;
EOF

chown "$TARGET_USER:$TARGET_GROUP" "$ICON_DIR/cyberguard.svg" "$APP_DIR/cyberguard.desktop"
chmod 644 "$ICON_DIR/cyberguard.svg" "$APP_DIR/cyberguard.desktop"

info "Checking Google Authenticator enrollment..."
if [[ -s "$TARGET_HOME/.google_authenticator" ]]; then
    warn "An existing .google_authenticator file was found. It will NOT be overwritten."
else
    echo
    warn "Google Authenticator setup will now run for user: $TARGET_USER"
    warn "Scan the QR code in the Google Authenticator app and safely store the emergency codes."
    echo
    runuser -u "$TARGET_USER" -- google-authenticator
    [[ -s "$TARGET_HOME/.google_authenticator" ]] || die "Google Authenticator secret file was not created."
    chown "$TARGET_USER:$TARGET_GROUP" "$TARGET_HOME/.google_authenticator"
    chmod 600 "$TARGET_HOME/.google_authenticator"
fi

info "Final checks..."
bash -n /usr/local/sbin/cyberguard-password-failure
bash -n /usr/local/sbin/cyberguard-otp-required
bash -n /usr/local/sbin/cyberguard-otp-failure
bash -n /usr/local/sbin/cyberguard-otp-reset
systemctl is-enabled "$SERVICE_NAME" >/dev/null || die "Monitor service is not enabled."

trap - ERR
echo
info "Installation completed."
echo "Project:       $PROJECT_DIR"
echo "Shared data:   $SHARED_DIR"
echo "PAM backup:    $PAM_BACKUP"
echo "Install log:   $LOG_FILE"
echo
warn "Do NOT test by logging out immediately. First reboot the Kali VM from this terminal:"
echo "  sudo reboot"
echo
warn "After reboot, sign in normally. Three incorrect passwords activate the OTP prompt."
warn "Three incorrect OTP attempts request system shutdown."
warn "The monitor service may need a fresh login/reboot to receive the new video and journal group memberships."
warn "Current PAM behavior: after a failed OTP, LightDM may ask for the password again on the next attempt."
echo
echo "Recovery: from a TTY/recovery shell, restore the backup:"
echo "  sudo cp -a '$PAM_BACKUP' '$PAM_FILE'"
echo "  sudo reboot"
