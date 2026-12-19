use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

const KEYWORD_SALT: &str = "GestureMouse::LockKeyword::v2::";
pub const DEFAULT_UNLOCK_KEYWORD: &str = "unlock";
const MAX_KEYWORD_BUFFER: usize = 64;

/// Băm SHA-256 kèm salt ứng dụng (không bao giờ lưu hay ghi log mã mở khóa dạng chữ rõ).
pub fn hash_unlock_keyword(keyword: &str) -> String {
    let normalized = keyword.trim().to_ascii_lowercase();
    let mut hasher = Sha256::new();
    hasher.update(KEYWORD_SALT.as_bytes());
    hasher.update(normalized.as_bytes());
    let digest = hasher.finalize();
    let mut hex = String::with_capacity(digest.len() * 2);
    for b in digest {
        use std::fmt::Write;
        let _ = write!(hex, "{b:02x}");
    }
    hex
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(tag = "mode", rename_all = "camelCase")]
pub enum LockMode {
    #[default]
    Unlocked,
    FullLock,
    FocusLock {
        window_id: u64,
    },
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct LockWhitelist {
    pub allow_space: bool,
    pub allow_media: bool,
    pub allow_nav: bool,
    pub allow_mouse_move: bool,
    pub allow_mouse_wheel: bool,
}

impl Default for LockWhitelist {
    fn default() -> Self {
        Self {
            allow_space: false,
            allow_media: true,
            allow_nav: false,
            allow_mouse_move: true,
            allow_mouse_wheel: false,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LockDecision {
    Allow,
    Block,
    UnlockedByKeyword,
}

#[derive(Debug, Clone)]
pub struct LockManager {
    pub mode: LockMode,
    pub lock_keyboard: bool,
    pub lock_mouse: bool,
    pub idle_lock_enabled: bool,
    pub idle_lock_minutes: u32,
    pub show_desktop_on_idle_lock: bool,
    pub prevent_sleep: bool,
    pub prevent_screen_off: bool,
    pub whitelist: LockWhitelist,
    keyword_hash: String,
    typed_buffer: String,
    max_match_len: usize,
}

impl Default for LockManager {
    fn default() -> Self {
        Self::new(hash_unlock_keyword(DEFAULT_UNLOCK_KEYWORD), DEFAULT_UNLOCK_KEYWORD.len())
    }
}

impl LockManager {
    pub fn new(keyword_hash: String, keyword_len: usize) -> Self {
        let effective_hash = if keyword_hash.trim().is_empty() {
            hash_unlock_keyword(DEFAULT_UNLOCK_KEYWORD)
        } else {
            keyword_hash
        };
        Self {
            mode: LockMode::Unlocked,
            lock_keyboard: true,
            lock_mouse: true,
            idle_lock_enabled: false,
            idle_lock_minutes: 5,
            show_desktop_on_idle_lock: false,
            prevent_sleep: false,
            prevent_screen_off: false,
            whitelist: LockWhitelist::default(),
            keyword_hash: effective_hash,
            typed_buffer: String::new(),
            max_match_len: keyword_len.clamp(1, MAX_KEYWORD_BUFFER),
        }
    }

    pub fn set_keyword(&mut self, new_keyword: &str) -> bool {
        let trimmed = new_keyword.trim();
        if trimmed.is_empty() || trimmed.len() > MAX_KEYWORD_BUFFER {
            return false;
        }
        self.keyword_hash = hash_unlock_keyword(trimmed);
        self.max_match_len = trimmed.len();
        self.typed_buffer.clear();
        true
    }

    pub fn keyword_hash(&self) -> &str {
        &self.keyword_hash
    }

    pub fn is_locked(&self) -> bool {
        self.mode != LockMode::Unlocked
    }

    pub fn lock_full(&mut self) {
        self.mode = LockMode::FullLock;
        self.typed_buffer.clear();
    }

    pub fn lock_focus(&mut self, window_id: u64) {
        self.mode = LockMode::FocusLock { window_id };
        self.typed_buffer.clear();
    }

    pub fn unlock(&mut self) {
        self.mode = LockMode::Unlocked;
        self.typed_buffer.clear();
    }

    pub fn verify_keyword(&self, candidate: &str) -> bool {
        hash_unlock_keyword(candidate) == self.keyword_hash
    }

    /// Đưa từng ký tự người dùng gõ vào bộ đệm trượt để khớp mã mở khóa mà không kẹt phím.
    pub fn feed_char(&mut self, ch: char) -> LockDecision {
        if !self.is_locked() {
            return LockDecision::Allow;
        }
        self.typed_buffer.push(ch.to_ascii_lowercase());
        while self.typed_buffer.len() > MAX_KEYWORD_BUFFER {
            self.typed_buffer.remove(0);
        }

        // Thử so khớp các hậu tố từ độ dài 1..=len để nhận diện chính xác cả khi đổi mã độ dài khác
        let buf_len = self.typed_buffer.len();
        for start in 0..buf_len {
            let suffix = &self.typed_buffer[start..];
            if suffix.len() <= MAX_KEYWORD_BUFFER && self.verify_keyword(suffix) {
                self.unlock();
                return LockDecision::UnlockedByKeyword;
            }
        }
        if self.lock_keyboard {
            LockDecision::Block
        } else {
            LockDecision::Allow
        }
    }

    /// Đánh giá phím vật lý khi đang khóa; luôn cho phép tổ hợp khẩn cấp `Ctrl+Alt+Del`.
    pub fn evaluate_key(&self, vk: u32, is_ctrl_alt_del: bool) -> LockDecision {
        if !self.is_locked() || is_ctrl_alt_del || !self.lock_keyboard {
            return LockDecision::Allow;
        }
        if self.whitelist.allow_space && vk == 0x20 {
            return LockDecision::Allow;
        }
        if self.whitelist.allow_media && matches!(vk, 0xAD..=0xB3) {
            return LockDecision::Allow;
        }
        if self.whitelist.allow_nav && matches!(vk, 0x21..=0x28) {
            return LockDecision::Allow;
        }
        LockDecision::Block
    }

    pub fn evaluate_mouse(&self, is_move: bool, is_wheel: bool) -> LockDecision {
        if !self.is_locked() || !self.lock_mouse {
            return LockDecision::Allow;
        }
        if is_move && self.whitelist.allow_mouse_move {
            return LockDecision::Allow;
        }
        if is_wheel && self.whitelist.allow_mouse_wheel {
            return LockDecision::Allow;
        }
        LockDecision::Block
    }

    /// Tự động khóa khi máy rảnh quá `idle_lock_minutes`.
    pub fn check_idle(&mut self, idle_seconds: u64) -> bool {
        if !self.idle_lock_enabled || self.is_locked() {
            return false;
        }
        let threshold = (self.idle_lock_minutes.max(1) as u64) * 60;
        if idle_seconds >= threshold {
            self.lock_full();
            true
        } else {
            false
        }
    }

    /// Giải phóng ngay `keep_awake` khi đã mở khóa để không làm máy thức mãi.
    pub fn should_keep_awake(&self) -> bool {
        self.is_locked() && (self.prevent_sleep || self.prevent_screen_off)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hashes_and_verifies_keyword_without_storing_plaintext() {
        let mut mgr = LockManager::default();
        assert!(mgr.set_keyword("MySecret42"));
        assert!(!mgr.keyword_hash().contains("mysecret"));
        assert!(!mgr.keyword_hash().contains("MySecret42"));
        assert_eq!(mgr.keyword_hash().len(), 64);
        assert!(mgr.verify_keyword("mysecret42"));
        assert!(!mgr.verify_keyword("wrong"));
        assert!(!mgr.set_keyword("   "));
    }

    #[test]
    fn unlocks_via_sliding_buffer_and_always_passes_ctrl_alt_del() {
        let mut mgr = LockManager::default();
        mgr.lock_full();
        assert!(mgr.is_locked());

        assert_eq!(mgr.evaluate_key(0x41, false), LockDecision::Block);
        assert_eq!(mgr.evaluate_key(0x2E, true), LockDecision::Allow); // Ctrl+Alt+Del
        assert_eq!(mgr.evaluate_key(0xAF, false), LockDecision::Allow); // VolumeUp (media)
        assert_eq!(mgr.evaluate_mouse(true, false), LockDecision::Allow); // Mouse move
        assert_eq!(mgr.evaluate_mouse(false, false), LockDecision::Block); // Mouse click

        for ch in "xxunlock".chars() {
            let d = mgr.feed_char(ch);
            if ch == 'k' {
                assert_eq!(d, LockDecision::UnlockedByKeyword);
            } else {
                assert_eq!(d, LockDecision::Block);
            }
        }
        assert!(!mgr.is_locked());
    }

    #[test]
    fn idle_auto_lock_and_keep_awake_release_on_unlock() {
        let mut mgr = LockManager {
            idle_lock_enabled: true,
            idle_lock_minutes: 2,
            prevent_sleep: true,
            ..Default::default()
        };

        assert!(!mgr.should_keep_awake());
        assert!(!mgr.check_idle(119));
        assert!(mgr.check_idle(120));
        assert!(mgr.is_locked());
        assert!(mgr.should_keep_awake());

        mgr.unlock();
        assert!(!mgr.should_keep_awake());

        mgr.lock_focus(42);
        assert_eq!(mgr.mode, LockMode::FocusLock { window_id: 42 });
    }
}
