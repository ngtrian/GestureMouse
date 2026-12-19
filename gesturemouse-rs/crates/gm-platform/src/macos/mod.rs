pub mod audio;
pub mod display;
pub mod input;
pub mod window;

use std::fs;
use std::path::PathBuf;

use crate::{Autostart, PlatformError, PlatformResult};

pub use audio::MacAudioController;
pub use display::{MacDisplayController, MacSystemPower};
pub use input::{is_accessibility_trusted, MacInputHook, MacInputInjector};
pub use window::MacWindowManager;

pub struct MacAutostart;

impl MacAutostart {
    fn plist_path() -> Option<PathBuf> {
        let home = std::env::var_os("HOME")?;
        Some(
            PathBuf::from(home)
                .join("Library")
                .join("LaunchAgents")
                .join("com.ngtrian.gesturemouse.plist"),
        )
    }
}

impl Autostart for MacAutostart {
    fn is_enabled(&self) -> PlatformResult<bool> {
        Ok(Self::plist_path().is_some_and(|p| p.exists()))
    }

    fn set_enabled(&self, enabled: bool) -> PlatformResult<()> {
        let path = Self::plist_path()
            .ok_or_else(|| PlatformError::OsError("không tìm thấy thư mục HOME".to_string()))?;
        if !enabled {
            if path.exists() {
                fs::remove_file(&path).map_err(|e| PlatformError::OsError(e.to_string()))?;
            }
            return Ok(());
        }
        let exe = std::env::current_exe().map_err(|e| PlatformError::OsError(e.to_string()))?;
        if let Some(parent) = path.parent() {
            fs::create_dir_all(parent).map_err(|e| PlatformError::OsError(e.to_string()))?;
        }
        let plist = format!(
            r#"<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>com.ngtrian.gesturemouse</string>
  <key>ProgramArguments</key>
  <array>
    <string>{}</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
</dict>
</plist>
"#,
            exe.display()
        );
        fs::write(&path, plist).map_err(|e| PlatformError::OsError(e.to_string()))
    }
}
