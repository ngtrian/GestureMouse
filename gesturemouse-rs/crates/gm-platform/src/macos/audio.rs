use crate::{AudioController, AudioDeviceInfo, PlatformError, PlatformResult};

#[derive(Debug, Default, Clone, Copy)]
pub struct MacAudioController;

impl AudioController for MacAudioController {
    fn get_volume(&self) -> PlatformResult<u8> {
        Err(PlatformError::Unsupported("macOS CoreAudio get_volume"))
    }

    fn set_volume(&self, _percent: u8) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS CoreAudio set_volume"))
    }

    fn is_mic_muted(&self) -> PlatformResult<bool> {
        Err(PlatformError::Unsupported("macOS CoreAudio is_mic_muted"))
    }

    fn set_mic_muted(&self, _muted: bool) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS CoreAudio set_mic_muted"))
    }

    fn list_output_devices(&self) -> PlatformResult<Vec<AudioDeviceInfo>> {
        Ok(Vec::new())
    }

    fn list_input_devices(&self) -> PlatformResult<Vec<AudioDeviceInfo>> {
        Ok(Vec::new())
    }

    fn set_default_output(&self, _device_id: &str) -> PlatformResult<()> {
        Err(PlatformError::Unsupported("macOS CoreAudio set_default_output"))
    }
}
