# Cyber-Guard

A Linux-based security monitoring and authentication system using PAM, Google Authenticator OTP, C++, and OpenCV. Designed for Kali Linux.

## Installation

### Step 1: Clone the Repository

```bash
git clone https://github.com/CRAZY-HACKER-LAB/Cyber-Guard.git
```

### Step 2: Navigate to the Project Directory

```bash
cd Cyber-Guard
```

### Step 3: Run the Installation Script

```bash
sudo bash install.sh
```

## Important Notes

- **Take a system snapshot before installation.**
- **Do not log out of your PC during installation.** Wait until the installation process is completely finished.
- Configure Google Authenticator manually after installation.
- The `install.sh` script does not configure Google Authenticator automatically.
- If you are installing the project inside a virtual machine, make sure camera access is enabled and the webcam is properly connected to the VM.
- This project is designed for Kali Linux.

## Technologies Used

- Linux
- PAM (Pluggable Authentication Modules)
- Google Authenticator (OTP)
- C++
- OpenCV
