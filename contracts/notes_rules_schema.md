# Hợp đồng Dữ liệu `QuickNote` & `PopupBlocker`

Tài liệu quy định schema JSON (`camelCase`, UTF-8) cho dữ liệu ghi chú nhanh và rule chặn popup của GestureMouse v2.

## 1. `PopupRule` (`popup_rules.json`)
```json
{
  "id": "rule-1",
  "enabled": true,
  "name": "Chặn quảng cáo update",
  "process": "updater.exe",
  "className": "#32770",
  "title": "Update Available",
  "text": "",
  "action": "close",
  "button": ""
}
```
* `action`: `"close" | "minimize" | "hide" | "clickButton"`.
* An toàn: Luôn áp dụng whitelist cứng cho các lớp hệ thống (`Progman`, `WorkerW`, `Shell_TrayWnd`, `DV2ControlHost`, `TaskManagerWindow`, và tiến trình `GestureMouse`).
* Nhật ký `PopupLogEntry`: `{ id, timestampMs, ruleName, process, className, title, action }`, giới hạn vòng tối đa 200 bản ghi.

## 2. `StickyNote` (`notes.json`)
```json
{
  "id": "note-1734600000000",
  "title": "Ghi chú nhanh",
  "content": "Nội dung...",
  "color": "#FFF7B2",
  "pinned": false,
  "updatedAtMs": 1734600000000
}
```
* Ghi nguyên tử (`.tmp` → `rename`) tại thư mục dữ liệu người dùng.
