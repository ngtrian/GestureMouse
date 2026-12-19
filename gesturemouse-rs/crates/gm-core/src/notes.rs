use std::{
    fs, io,
    path::{Path, PathBuf},
};

use serde::{Deserialize, Serialize};
use thiserror::Error;

#[derive(Debug, Error)]
pub enum NoteStoreError {
    #[error("lỗi đọc/ghi ghi chú: {0}")]
    Io(#[from] io::Error),
    #[error("lỗi JSON ghi chú: {0}")]
    Json(#[from] serde_json::Error),
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct StickyNote {
    pub id: String,
    pub title: String,
    pub content: String,
    pub color: String,
    pub pinned: bool,
    pub updated_at_ms: u64,
}

impl Default for StickyNote {
    fn default() -> Self {
        Self {
            id: "note-default".to_string(),
            title: String::new(),
            content: String::new(),
            color: "#FFF7B2".to_string(),
            pinned: false,
            updated_at_ms: 0,
        }
    }
}

#[derive(Debug, Default, Clone)]
pub struct NoteStore {
    notes: Vec<StickyNote>,
}

impl NoteStore {
    pub fn load_or_default(path: &Path) -> Result<Self, NoteStoreError> {
        if !path.exists() {
            return Ok(Self::default());
        }
        let raw = fs::read_to_string(path)?;
        let stripped = raw.strip_prefix('\u{feff}').unwrap_or(&raw);
        let notes: Vec<StickyNote> = serde_json::from_str(stripped)?;
        Ok(Self { notes })
    }

    pub fn save_atomic(&self, path: &Path) -> Result<(), NoteStoreError> {
        if let Some(parent) = path.parent() {
            if !parent.as_os_str().is_empty() {
                fs::create_dir_all(parent)?;
            }
        }
        let mut tmp = path.as_os_str().to_os_string();
        tmp.push(".tmp");
        let tmp_path = PathBuf::from(tmp);
        let json = serde_json::to_string_pretty(&self.notes)?;
        fs::write(&tmp_path, json)?;
        if path.exists() {
            let _ = fs::remove_file(path);
        }
        fs::rename(&tmp_path, path)?;
        Ok(())
    }

    pub fn upsert(&mut self, note: StickyNote) {
        if let Some(existing) = self.notes.iter_mut().find(|n| n.id == note.id) {
            *existing = note;
        } else {
            self.notes.push(note);
        }
        self.notes.sort_by_key(|a| std::cmp::Reverse(a.updated_at_ms));
    }

    pub fn delete(&mut self, id: &str) -> bool {
        let before = self.notes.len();
        self.notes.retain(|n| n.id != id);
        self.notes.len() != before
    }

    pub fn list(&self) -> &[StickyNote] {
        &self.notes
    }

    pub fn search(&self, query: &str) -> Vec<&StickyNote> {
        let q = query.trim().to_lowercase();
        if q.is_empty() {
            return self.notes.iter().collect();
        }
        self.notes
            .iter()
            .filter(|n| {
                n.title.to_lowercase().contains(&q) || n.content.to_lowercase().contains(&q)
            })
            .collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::{SystemTime, UNIX_EPOCH};

    #[test]
    fn crud_search_and_atomic_persistence() {
        let nanos = SystemTime::now().duration_since(UNIX_EPOCH).unwrap().as_nanos();
        let dir = std::env::temp_dir().join(format!("gm_notes_{nanos}"));
        let path = dir.join("notes.json");

        let mut store = NoteStore::default();
        store.upsert(StickyNote {
            id: "n1".into(),
            title: "Mua sắm".into(),
            content: "Sữa, bánh mì".into(),
            pinned: true,
            updated_at_ms: 100,
            ..Default::default()
        });
        store.upsert(StickyNote {
            id: "n2".into(),
            title: "Công việc".into(),
            content: "Review Rust PR".into(),
            updated_at_ms: 200,
            ..Default::default()
        });

        assert_eq!(store.list()[0].id, "n2");
        assert_eq!(store.search("rust").len(), 1);
        assert_eq!(store.search("sữa").len(), 1);

        store.save_atomic(&path).unwrap();
        let loaded = NoteStore::load_or_default(&path).unwrap();
        assert_eq!(loaded.list().len(), 2);

        assert!(store.delete("n1"));
        assert!(!store.delete("missing"));
        let _ = fs::remove_dir_all(&dir);
    }
}
