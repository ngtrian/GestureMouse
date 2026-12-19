use windows::Win32::Media::Audio::{
    eCapture, eConsole, eRender, Endpoints::IAudioEndpointVolume, IMMDeviceEnumerator,
    MMDeviceEnumerator, DEVICE_STATE_ACTIVE,
};
use windows::Win32::System::Com::{
    CoCreateInstance, CoInitializeEx, CoTaskMemFree, CoUninitialize, CLSCTX_ALL,
    COINIT_MULTITHREADED,
};

use crate::{AudioController, AudioDeviceInfo, PlatformError, PlatformResult};

struct ComGuard {
    should_uninit: bool,
}

impl ComGuard {
    fn new() -> Self {
        let hr = unsafe { CoInitializeEx(None, COINIT_MULTITHREADED) };
        Self {
            should_uninit: hr.is_ok(),
        }
    }
}

impl Drop for ComGuard {
    fn drop(&mut self) {
        if self.should_uninit {
            unsafe {
                CoUninitialize();
            }
        }
    }
}

#[derive(Debug, Default, Clone, Copy)]
pub struct WinAudioController;

fn create_enumerator() -> PlatformResult<IMMDeviceEnumerator> {
    unsafe {
        CoCreateInstance(&MMDeviceEnumerator, None, CLSCTX_ALL)
            .map_err(|e| PlatformError::OsError(format!("không tạo được MMDeviceEnumerator: {e}")))
    }
}

fn default_endpoint_volume(
    data_flow: windows::Win32::Media::Audio::EDataFlow,
) -> PlatformResult<IAudioEndpointVolume> {
    let enumerator = create_enumerator()?;
    unsafe {
        let device = enumerator
            .GetDefaultAudioEndpoint(data_flow, eConsole)
            .map_err(|e| PlatformError::OsError(format!("không lấy được thiết bị mặc định: {e}")))?;
        device
            .Activate::<IAudioEndpointVolume>(CLSCTX_ALL, None)
            .map_err(|e| PlatformError::OsError(format!("không kích hoạt IAudioEndpointVolume: {e}")))
    }
}

fn list_devices(
    data_flow: windows::Win32::Media::Audio::EDataFlow,
) -> PlatformResult<Vec<AudioDeviceInfo>> {
    let _com = ComGuard::new();
    let enumerator = create_enumerator()?;
    let default_id = unsafe {
        enumerator
            .GetDefaultAudioEndpoint(data_flow, eConsole)
            .ok()
            .and_then(|d| d.GetId().ok())
            .map(|pw| {
                let s = pw.to_string().unwrap_or_default();
                CoTaskMemFree(Some(pw.0 as *const _));
                s
            })
            .unwrap_or_default()
    };

    let mut result = Vec::new();
    unsafe {
        let collection = enumerator
            .EnumAudioEndpoints(data_flow, DEVICE_STATE_ACTIVE)
            .map_err(|e| PlatformError::OsError(format!("liệt kê thiết bị âm thanh thất bại: {e}")))?;
        let count = collection
            .GetCount()
            .map_err(|e| PlatformError::OsError(format!("GetCount thiết bị thất bại: {e}")))?;

        for idx in 0..count {
            if let Ok(device) = collection.Item(idx) {
                if let Ok(pw) = device.GetId() {
                    let id = pw.to_string().unwrap_or_default();
                    CoTaskMemFree(Some(pw.0 as *const _));
                    let is_default = !default_id.is_empty() && id == default_id;
                    let short = id.chars().take(12).collect::<String>();
                    let prefix = if data_flow == eRender { "Speaker" } else { "Mic" };
                    result.push(AudioDeviceInfo {
                        id,
                        name: format!("{prefix} #{} ({short})", idx + 1),
                        is_default,
                    });
                }
            }
        }
    }
    Ok(result)
}

impl AudioController for WinAudioController {
    fn get_volume(&self) -> PlatformResult<u8> {
        let _com = ComGuard::new();
        let vol = default_endpoint_volume(eRender)?;
        let scalar = unsafe {
            vol.GetMasterVolumeLevelScalar()
                .map_err(|e| PlatformError::OsError(format!("GetMasterVolumeLevelScalar: {e}")))?
        };
        Ok((scalar * 100.0).round().clamp(0.0, 100.0) as u8)
    }

    fn set_volume(&self, percent: u8) -> PlatformResult<()> {
        let _com = ComGuard::new();
        let vol = default_endpoint_volume(eRender)?;
        let scalar = (percent.min(100) as f32) / 100.0;
        unsafe {
            vol.SetMasterVolumeLevelScalar(scalar, std::ptr::null())
                .map_err(|e| PlatformError::OsError(format!("SetMasterVolumeLevelScalar: {e}")))
        }
    }

    fn is_mic_muted(&self) -> PlatformResult<bool> {
        let _com = ComGuard::new();
        let vol = default_endpoint_volume(eCapture)?;
        let muted = unsafe {
            vol.GetMute()
                .map_err(|e| PlatformError::OsError(format!("GetMute mic thất bại: {e}")))?
        };
        Ok(muted.as_bool())
    }

    fn set_mic_muted(&self, muted: bool) -> PlatformResult<()> {
        let _com = ComGuard::new();
        let vol = default_endpoint_volume(eCapture)?;
        unsafe {
            vol.SetMute(muted, std::ptr::null())
                .map_err(|e| PlatformError::OsError(format!("SetMute mic thất bại: {e}")))
        }
    }

    fn list_output_devices(&self) -> PlatformResult<Vec<AudioDeviceInfo>> {
        list_devices(eRender)
    }

    fn list_input_devices(&self) -> PlatformResult<Vec<AudioDeviceInfo>> {
        list_devices(eCapture)
    }

    fn set_default_output(&self, _device_id: &str) -> PlatformResult<()> {
        Err(PlatformError::Unsupported(
            "chuyển thiết bị loa mặc định qua PolicyConfig COM sẽ nối khi có helper ký số",
        ))
    }
}
