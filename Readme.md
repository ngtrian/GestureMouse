<div align="center">

# 🖱️ GestureMouse

**[🇻🇳 Tiếng Việt](README_VI.md)** • **[🇺🇸 English](Readme.md)**

[![Release](https://img.shields.io/github/v/release/ngtrian/GestureMouse?color=blue&logo=github)](https://github.com/ngtrian/GestureMouse/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Platform: Windows](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-blue?logo=windows)](https://github.com/ngtrian/GestureMouse)
[![WinGet](https://img.shields.io/badge/WinGet-ngtrian.GestureMouse-blueviolet?logo=windows-terminal)](https://github.com/microsoft/winget-pkgs/pull/468668)

> **Smart Right-Click Mouse Gestures, Physics-based Inertial Scrolling, Window Tools & Productivity Shortcuts for Windows**

🌐 **Official Website**: [https://ngtrian.github.io/GestureMouse/](https://ngtrian.github.io/GestureMouse/)

</div>

---

## 📖 Overview

**GestureMouse** is a lightweight, smooth, and open-source productivity utility for Windows. It turbocharges your daily workflow through intelligent right-click mouse gestures, physics-based inertial scrolling, instant volume & brightness controls, versatile window management tools, a unified Lock Center, and seamless **UIAccess** integration that works effortlessly on elevated windows like Task Manager — all configurable through a modern **Fluent Design WebView2 Settings** interface.

---

## ⚡ Quick Start & Installation

### Option 1: Via Windows Package Manager (Recommended)
Open **Windows Terminal** (or PowerShell / Command Prompt) and run:
```powershell
winget install GestureMouse
```

### Option 2: Standalone Executable (.exe / .zip)
1. Download the latest release from [GitHub Releases](https://github.com/ngtrian/GestureMouse/releases/latest).
2. Download `GestureMouse.exe` (single-file standalone) or `GestureMouse-v1.2.0-Portable.zip` and extract.
3. Double-click `GestureMouse.exe` to run immediately (Portable, no installation required).
4. *(Recommended)*: Right-click the system tray icon and select **"Install to System (UIAccess)"** to enable auto-start with Windows and interact with elevated windows (e.g. Task Manager) without UAC prompts.

---

## 🌟 Key Features

### 1. 🖱️ Smart Mouse Gestures
Hold down the **Right Mouse Button** and move the mouse in the indicated direction to perform fast actions across **Web Browsers** (Chrome, Edge, Firefox, Brave, Opera, Vivaldi...) and **File Explorer**:

| Icon | Movement | Action | Shortcut Equivalent |
| :---: | :--- | :--- | :--- |
| **←** | Left (L) | Go Back | `Alt + Left` |
| **→** | Right (R) | Go Forward | `Alt + Right` |
| **↑__** | Up then Left (LU) | Previous Tab | `Ctrl + Shift + Tab` |
| **↓¯¯** | Down then Left (LD) | Next Tab | `Ctrl + Tab` |
| **__↑** | Right then Up (RU) | Close Current Tab | `Ctrl + W` |
| **¯¯↓** | Right then Down (RD) | Reload / Refresh Page | `F5` / `Ctrl + R` |

- **Intuitive HUD Overlay**: Shows translucent gesture icon and action name in the center of the screen as you draw.
- **Context Protection**: Automatically suppresses gestures in excluded apps, when selecting files in File Explorer, or when the cursor is outside the target window.

---

### 2. 📜 Comprehensive Smart Scrolling
Applies universally to any scrollable application (Browsers, VS Code, Word, Excel, File Explorer...):

- **Adaptive Manual Drag-Scroll**: Hold right-click and drag the mouse up or down. Scroll speed smoothly scales with mouse acceleration. Offers two selectable styles in Settings:
  1. *Drag content up/down* (touchscreen-like flicking).
  2. *Drag scrollbar up/down*.
- **Physics-based Inertial Auto-Scroll**: Hold right-click, flick up or down quickly, and release. The page glides smoothly and decelerates naturally using simulated physics friction.
  - *To stop scrolling*: Simply left-click, middle-click, or slightly move the mouse.
- **Fast Page Flip (Page Scroll)**: Hold right-click and roll the mouse wheel to flip whole pages (`Page Up` / `Page Down`).

---

### 3. 🪟 Window Management & Utilities
- **Move & Resize Windows**: Hold a modifier key (`Alt` / `Win`) and drag anywhere inside a window to move or resize it effortlessly without hunting for title bars or thin borders.
- **App Window Switcher**: Quickly switch between windows of the same application with a visual live-preview overlay.
- **Always on Top**: Pin any window above others with a customizable highlight border.
- **Minimize / Restore (LIFO)**: Quickly minimize the active window and restore recently minimized windows in last-in, first-out order.
- **Popup Blocker**: Automatically detects and suppresses annoying desktop software popups using customizable rules.

---

### 4. 🔊 Audio, Display & Device Controls
- **Smart Mouse Volume**:
  - Scroll directly over the **Windows Taskbar**, along the **right/bottom screen edges**, or use `Win + Wheel` to adjust system volume.
  - `Ctrl + Shift + M`: Mute / Unmute system sound.
- **Display Brightness Slider OSD**:
  - Interactive GDI+ brightness slider overlay supporting direct mouse dragging and customizable hotkeys to dim or brighten the screen.
- **Mic Mute**: Toggle or Push-to-Talk microphone mute with customizable OSD, tray badge, and audio cue.
- **Quick Screen Off**: Instantly turn off the display via hotkey or tray menu.

---

### 5. 🔒 Lock Center & Productivity Shortcuts
- **Unified Lock Center (`Ctrl + Alt + L`)**:
  - Combines **Keyboard & Mouse Lock**, **Screen Lock**, and **Focus Lock** in one place.
  - Supports **Idle Auto-Lock** (automatically paused during video playback or fullscreen), scheduled countdown lock timers, sleep prevention limits, and unlocking via custom passcode or Windows Auth.
- **Quick Toggle (`Ctrl + Alt`)**:
  - Press `Ctrl + Alt` or **single-click the system tray icon** to toggle mouse gestures and scrolling on/off (Colored icon = *Active*; Grayscale icon = *Paused*).
- **Clean Plain-Text Paste (`Ctrl + Shift + V`)**:
  - Automatically strips rich formatting, font styles, colors, and trims unwanted leading/trailing whitespace, tabs, and blank lines before pasting.

---

### 6. 🎨 Modern Settings & Stability
- **Fluent Design WebView2 Settings**: Supports **Light / Dark theme**, instant search (`Ctrl + F`), Quick Toggles dashboard, and live **English / Tiếng Việt** switching.
- **Sleep & Wake Recovery Hook**: Automatically revives mouse and keyboard hooks when waking from sleep or unlocking Windows.
- **UIAccess & Elevated Windows**: Built-in certificate installer enabling smooth operation over Task Manager and admin-elevated apps without UAC dialogs.
- **Clean Uninstallation**: Built-in uninstaller accessible from both the Start Menu and the System Tray menu.

---

## 📂 Project Structure

```text
GestureMouse/
├── Main.ahk                  # Application entry point
├── Lib/                      # Core functional modules (Gestures, Scrolling, Window Tools, Lock Center, Settings)
├── ui/                       # WebView2 Settings UI (HTML / CSS / JS)
├── image/                    # App icons, gesture icons, country flags
├── docs/                     # GitHub Pages static site
├── manifests/                # Microsoft WinGet package manifests
├── tools/                    # Automated build and UIAccess signing tools
├── bin/                      # Compiled executable output
├── archive/                  # Legacy v1 source archive
├── README_VI.md              # Vietnamese documentation
└── Readme.md                 # English documentation
```

---

## 👨‍💻 Author & License

- **Author**: Nguyen Tri An
- **Email**: [nguyentrian87@gmail.com](mailto:nguyentrian87@gmail.com)
- **License**: Released under the [MIT License](LICENSE). Copyright © 2026 NGUYENTRIAN.
