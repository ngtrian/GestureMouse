use std::collections::VecDeque;

use serde::{Deserialize, Serialize};
use serde_json::Value;

pub const TRANSLATE_CACHE_LIMIT: usize = 100;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct TranslateRequest {
    pub text: String,
    pub source_lang: String,
    pub target_lang: String,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct TranslateResponse {
    pub translated_text: String,
    pub detected_lang: String,
    pub from_cache: bool,
}

pub fn url_encode_component(input: &str) -> String {
    let mut out = String::with_capacity(input.len() * 2);
    for byte in input.bytes() {
        match byte {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => {
                out.push(byte as char);
            }
            _ => {
                use std::fmt::Write;
                let _ = write!(out, "%{byte:02X}");
            }
        }
    }
    out
}

pub fn build_google_translate_url(req: &TranslateRequest) -> String {
    let sl = if req.source_lang.trim().is_empty() {
        "auto"
    } else {
        req.source_lang.trim()
    };
    let tl = if req.target_lang.trim().is_empty() {
        "vi"
    } else {
        req.target_lang.trim()
    };
    format!(
        "https://translate.googleapis.com/translate_a/single?client=gtx&sl={}&tl={}&dt=t&q={}",
        url_encode_component(sl),
        url_encode_component(tl),
        url_encode_component(&req.text)
    )
}

/// Phân tích phản hồi JSON dạng mảng lồng nhau từ Google Translate (`gtx`).
pub fn parse_google_translate_payload(payload: &Value) -> Option<TranslateResponse> {
    let segments = payload.get(0)?.as_array()?;
    let mut combined = String::new();
    for seg in segments {
        if let Some(chunk) = seg.get(0).and_then(Value::as_str) {
            combined.push_str(chunk);
        }
    }
    if combined.is_empty() {
        return None;
    }
    let detected = payload
        .get(2)
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string();
    Some(TranslateResponse {
        translated_text: combined,
        detected_lang: detected,
        from_cache: false,
    })
}

#[derive(Debug, Default)]
pub struct TranslateCache {
    entries: VecDeque<(String, TranslateResponse)>,
}

impl TranslateCache {
    fn key(req: &TranslateRequest) -> String {
        format!("{}|{}|{}", req.source_lang, req.target_lang, req.text.trim())
    }

    pub fn get(&self, req: &TranslateRequest) -> Option<TranslateResponse> {
        let k = Self::key(req);
        self.entries
            .iter()
            .find(|(ek, _)| ek == &k)
            .map(|(_, v)| TranslateResponse {
                translated_text: v.translated_text.clone(),
                detected_lang: v.detected_lang.clone(),
                from_cache: true,
            })
    }

    pub fn insert(&mut self, req: &TranslateRequest, res: TranslateResponse) {
        let k = Self::key(req);
        self.entries.retain(|(ek, _)| ek != &k);
        if self.entries.len() >= TRANSLATE_CACHE_LIMIT {
            self.entries.pop_front();
        }
        self.entries.push_back((k, res));
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn encodes_url_and_parses_google_translate_response() {
        let req = TranslateRequest {
            text: "Xin chào".into(),
            source_lang: "auto".into(),
            target_lang: "en".into(),
        };
        let url = build_google_translate_url(&req);
        assert!(url.contains("sl=auto"));
        assert!(url.contains("tl=en"));
        assert!(url.contains("Xin%20ch"));

        let sample = json!([[["Hello ", "Xin "], ["world", "chào"]], null, "vi"]);
        let parsed = parse_google_translate_payload(&sample).unwrap();
        assert_eq!(parsed.translated_text, "Hello world");
        assert_eq!(parsed.detected_lang, "vi");

        let mut cache = TranslateCache::default();
        cache.insert(&req, parsed);
        let hit = cache.get(&req).unwrap();
        assert!(hit.from_cache);
        assert_eq!(hit.translated_text, "Hello world");
    }
}
