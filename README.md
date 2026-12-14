# Cyber Guard

Cyber Guard is a Linux-based security monitoring and authentication system designed to prevent unauthorized access. It uses PAM (Pluggable Authentication Modules) to monitor login attempts and detect suspicious activity. When an incorrect password is entered, the system captures a photo of the person attempting to log in and records the failed attempt. After three consecutive failed password attempts, Google Authenticator OTP verification is triggered, adding an extra layer of security. It also monitors successful logins and alerts users about login activity.
<img width="1015" height="786" alt="image" src="https://github.com/user-attachments/assets/44925dd6-6e6b-429e-9595-aedaaf77051d" />


**Key Features:**
- **Photo Capture:** Captures an image after an incorrect password attempt.
- **Login Monitoring:** Monitors successful and failed login attempts.
- **Two-Factor Authentication:** Activates Google Authenticator OTP after three failed password attempts.
- **OTP Verification:** Provides additional authentication to prevent unauthorized access.
- **Security Alerts:** Notifies users about login activity.

# Cyber-Guard Setup Guide

## Step 1: Install Google Authenticator on Kali

Open a terminal on the second Kali PC and run these commands:

```bash
sudo apt update
sudo apt install -y libpam-google-authenticator
```

Verify the installation:

```bash
command -v google-authenticator
```

Expected output:

```text
/usr/bin/google-authenticator
```

Check for the PAM module:

```bash
find /lib /usr/lib -name pam_google_authenticator.so 2>/dev/null
```

## Step 2: Download and Install the GitHub Repository

Run:

```bash
git clone https://github.com/CRAZY-HACKER-LAB/Cyber-Guard.git
cd Cyber-Guard
sudo bash install.sh
```

When the installer asks for confirmation, enter:

```text
INSTALL
```

After installation, the installer will provide either a QR code or a Google Authenticator setup key. Enter the key in your authenticator app, or scan the QR code with the app.

If you are installing this in a virtual machine, make sure to connect the camera through the virtual machine's removable devices menu.

Then paste and run this command:

```bash
mkdir -p ~/.local/share/icons

cat > ~/.local/share/icons/cyberguard.svg <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128">
  <defs>
    <linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#168cff"/>
      <stop offset="1" stop-color="#102d63"/>
    </linearGradient>
  </defs>
  <path d="M64 5 L111 23 V57 C111 88 91 111 64 124 C37 111 17 88 17 57 V23 Z"
        fill="url(#g)" stroke="#63c5ff" stroke-width="4"/>
  <path d="M64 25 L91 36 V57 C91 76 80 91 64 101 C48 91 37 76 37 57 V36 Z"
        fill="none" stroke="#ffffff" stroke-width="5"/>
  <path d="M49 63 L60 74 L81 51"
        fill="none" stroke="#ffffff" stroke-width="7"
        stroke-linecap="round" stroke-linejoin="round"/>
</svg>
EOF
```

### Create a Desktop Shortcut

Then run these commands to create the desktop shortcut:

```bash
DESKTOP_DIR="$(xdg-user-dir DESKTOP)"

cat > "$DESKTOP_DIR/Cyber-Guard.desktop" <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Cyber-Guard
Comment=Cyber Guard Security Monitoring Dashboard
Exec=/home/kali/Cyber-Guard/build/cyberguard_popup
Icon=/home/kali/.local/share/icons/cyberguard.svg
Terminal=false
Categories=Utility;Security;
StartupNotify=true
EOF

chmod +x "$DESKTOP_DIR/Cyber-Guard.desktop"
gio set "$DESKTOP_DIR/Cyber-Guard.desktop" metadata::trusted true
```

### Enable Automatic Startup

To start Cyber-Guard automatically, run:

```bash
mkdir -p ~/.config/autostart

cat > ~/.config/autostart/Cyber-Guard.desktop <<'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Cyber-Guard
Comment=Cyber Guard Security Monitoring Dashboard
Exec=/home/kali/Cyber-Guard/build/cyberguard_popup
Terminal=false
StartupNotify=false
X-GNOME-Autostart-enabled=true
EOF

chmod 644 ~/.config/autostart/Cyber-Guard.desktop
```

Verify the autostart entry:

```bash
cat ~/.config/autostart/Cyber-Guard.desktop
```

Then reboot and check that the popup appears.
```bash
reboot
```
