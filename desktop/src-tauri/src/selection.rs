#[cfg(target_os = "macos")]
pub fn read(
    allowed: impl FnOnce(&str) -> bool,
) -> Result<Option<crate::features::Highlight>, String> {
    use std::ffi::{c_char, CStr};
    extern "C" {
        fn glance_front_app(pid: *mut i32) -> *mut c_char;
        fn glance_selection(pid: i32, status: *mut i32) -> *mut c_char;
        fn glance_free(text: *mut c_char);
    }
    let mut status = 0;
    let mut pid = 0;
    let name = unsafe { glance_front_app(&mut pid) };
    if name.is_null() {
        return Ok(None);
    }
    let app = unsafe { CStr::from_ptr(name) }
        .to_string_lossy()
        .into_owned();
    unsafe { glance_free(name) };
    if !allowed(&app) {
        return Ok(None);
    }
    let ptr = unsafe { glance_selection(pid, &mut status) };
    if ptr.is_null() {
        return if status == 1 {
            Err(
                "Allow Glance Desktop in macOS Accessibility settings, then turn Live highlights on."
                    .into(),
            )
        } else {
            Ok(Some(crate::features::Highlight {
                app,
                text: String::new(),
            }))
        };
    }
    let text = unsafe { CStr::from_ptr(ptr) }
        .to_string_lossy()
        .into_owned();
    unsafe { glance_free(ptr) };
    Ok(Some(crate::features::Highlight { app, text }))
}

#[cfg(windows)]
pub fn read(
    allowed: impl FnOnce(&str) -> bool,
) -> Result<Option<crate::features::Highlight>, String> {
    use windows::{
        core::Interface,
        Win32::{
            System::Com::*,
            UI::{Accessibility::*, WindowsAndMessaging::*},
        },
    };
    unsafe {
        CoInitializeEx(None, COINIT_MULTITHREADED)
            .ok()
            .map_err(|e| e.to_string())?;
        struct Apartment;
        impl Drop for Apartment {
            fn drop(&mut self) {
                unsafe { CoUninitialize() }
            }
        }
        let _apartment = Apartment;
        let hwnd = GetForegroundWindow();
        let mut pid = 0;
        GetWindowThreadProcessId(hwnd, Some(&mut pid));
        if pid == 0 || pid == std::process::id() {
            return Ok(None);
        }
        use windows::{
            core::PWSTR,
            Win32::{Foundation::CloseHandle, System::Threading::*},
        };
        let process = match OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid) {
            Ok(p) => p,
            Err(_) => return Ok(None),
        };
        let mut path = [0u16; 32768];
        let mut len = path.len() as u32;
        let queried = QueryFullProcessImageNameW(
            process,
            PROCESS_NAME_WIN32,
            PWSTR(path.as_mut_ptr()),
            &mut len,
        );
        let _ = CloseHandle(process);
        if queried.is_err() {
            return Ok(None);
        }
        let exe = String::from_utf16_lossy(&path[..len as usize]);
        let stem = std::path::Path::new(&exe)
            .file_stem()
            .and_then(|s| s.to_str())
            .unwrap_or("Unknown");
        let app = match stem.to_ascii_lowercase().as_str() {
            "chrome" => "Google Chrome",
            "msedge" => "Microsoft Edge",
            "ms-teams" | "teams" => "Microsoft Teams",
            "outlook" | "olk" => "Microsoft Outlook",
            _ => stem,
        }
        .to_string();
        if !allowed(&app) {
            return Ok(None);
        }
        let automation: IUIAutomation =
            CoCreateInstance(&CUIAutomation, None, CLSCTX_INPROC_SERVER)
                .map_err(|e| e.to_string())?;
        let selected = || -> windows::core::Result<String> {
            let element = automation.GetFocusedElement()?;
            if element.CurrentProcessId()? as u32 != pid || element.CurrentIsPassword()?.as_bool() {
                return Ok(String::new());
            }
            let pattern = element
                .GetCurrentPattern(UIA_TextPatternId)?
                .cast::<IUIAutomationTextPattern>()?;
            let ranges = pattern.GetSelection()?;
            if ranges.Length()? == 0 {
                return Ok(String::new());
            }
            let text = ranges.GetElement(0)?.GetText(2000)?.to_string();
            Ok(if GetForegroundWindow() == hwnd {
                text
            } else {
                String::new()
            })
        };
        Ok(Some(crate::features::Highlight {
            app,
            text: selected().unwrap_or_default(),
        }))
    }
}

#[cfg(not(any(windows, target_os = "macos")))]
pub fn read(
    allowed: impl FnOnce(&str) -> bool,
) -> Result<Option<crate::features::Highlight>, String> {
    let _ = allowed;
    Err("Live highlights are currently available on macOS and Windows.".into())
}
