use std::process::Command;
use std::sync::atomic::{AtomicU8, Ordering};
use std::thread;
use std::time::Duration;

use crate::{DisplayController, PlatformError, PlatformResult, SystemPower};

static MAC_SOFTWARE_BRIGHTNESS: AtomicU8 = AtomicU8::new(100);

#[derive(Debug, Default, Clone, Copy)]
pub struct MacDisplayController;

impl DisplayController for MacDisplayController {
    fn get_brightness(&self) -> PlatformResult<u8> {
        Ok(MAC_SOFTWARE_BRIGHTNESS.load(Ordering::Relaxed))
    }

    fn set_brightness(&self, percent: u8) -> PlatformResult<()> {
        MAC_SOFTWARE_BRIGHTNESS.store(percent.min(100), Ordering::Relaxed);
        Ok(())
    }

    fn turn_screen_off(&self) -> PlatformResult<()> {
        thread::Builder::new()
            .name("gm-mac-screen-off".to_string())
            .spawn(|| {
                thread::sleep(Duration::from_millis(350));
                let _ = Command::new("pmset").arg("displaysleepnow").status();
            })
            .map_err(|e| PlatformError::OsError(e.to_string()))?;
        Ok(())
    }
}

#[derive(Debug, Default, Clone, Copy)]
pub struct MacSystemPower;

impl SystemPower for MacSystemPower {
    fn idle_seconds(&self) -> PlatformResult<u64> {
        Err(PlatformError::Unsupported(
            "macOS CGEventSourceSecondsSinceLastEventType",
        ))
    }

    fn keep_awake(&self, _enabled: bool) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS IOPMAssertion"))
    }
}
