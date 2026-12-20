const post = (obj) => window.chrome?.webview?.postMessage(obj);
let strings = {};
let currentTab = "general";
let currentLang = "vi";
let toastTimer = null;
let latestState = {};

const tabMeta = {
  general:   ["Set_HeaderGeneral", "Set_SubGeneral"],
  scroll:    ["Set_HeaderScrollGesture", "Set_SubScrollGesture"],
  windows:   ["Set_GroupMoveResize", "Set_HeaderSub"],
  shortcuts: ["Set_HeaderShortcuts", "Set_SubShortcuts"],
  lock:      ["Set_HeaderLock", "Set_SubLock"],
  about:     ["Set_HeaderAbout", "Set_SubAbout"]
};

function t(key, fallback = "") {
  return strings[key] ?? fallback ?? key;
}

function showToast(msg, isWarn = false) {
  const el = document.getElementById("saveToast");
  if (!el) return;
  el.textContent = msg || (currentLang === "en" ? "✓ Saved" : "✓ Đã lưu");
  el.classList.toggle("warn", !!isWarn);
  el.classList.add("show");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.remove("show"), isWarn ? 3200 : 1300);
}

function sendChange(obj) {
  post(obj);
  showToast();
}

// Khóa hành vi trình duyệt (context menu, kéo thả, in ấn, DevTools, phím tắt Chrome)
window.print = () => {};
window.open = () => null;
document.addEventListener("contextmenu", (e) => e.preventDefault(), true);
["dragstart", "dragover", "drop"].forEach((evt) => {
  window.addEventListener(evt, (e) => {
    e.preventDefault();
    e.stopPropagation();
  }, true);
});
window.addEventListener("keydown", (e) => {
  const k = (e.key || "").toLowerCase();
  const ctrl = e.ctrlKey || e.metaKey;
  const shift = e.shiftKey;
  const alt = e.altKey;

  if (["f1", "f3", "f5", "f7", "f12"].includes(k)) {
    e.preventDefault();
    return;
  }
  if (ctrl && ["p", "s", "o", "u", "r", "g", "h", "j", "n", "t", "w", "=", "+", "-", "_", "0"].includes(k)) {
    e.preventDefault();
    return;
  }
  if (ctrl && shift && ["i", "c", "j", "r", "delete"].includes(k)) {
    e.preventDefault();
    return;
  }
  if (alt && (k === "arrowleft" || k === "arrowright")) {
    e.preventDefault();
  }
}, true);

let confirmModalResolver = null;
function closeConfirmModal(result = false) {
  const modal = document.getElementById("modalConfirm");
  if (modal) modal.classList.add("hidden");
  if (confirmModalResolver) {
    const resolve = confirmModalResolver;
    confirmModalResolver = null;
    resolve(!!result);
  }
}

function showConfirmModal(message, title = "") {
  const modal = document.getElementById("modalConfirm");
  const titleEl = document.getElementById("confirmModalTitle");
  const msgEl = document.getElementById("confirmModalMessage");
  const btnCancel = document.getElementById("btnConfirmCancel");
  const btnOk = document.getElementById("btnConfirmOk");
  if (!modal || !msgEl) return Promise.resolve(false);

  if (confirmModalResolver) closeConfirmModal(false);
  if (titleEl) titleEl.textContent = title || (currentLang === "en" ? "Confirm" : "Xác nhận");
  msgEl.textContent = message || "";
  if (btnCancel) btnCancel.textContent = t("LC_BtnCancel", currentLang === "en" ? "Cancel" : "Hủy");
  if (btnOk) btnOk.textContent = "OK";
  modal.classList.remove("hidden");
  setTimeout(() => btnOk?.focus(), 0);
  return new Promise((resolve) => { confirmModalResolver = resolve; });
}

document.getElementById("btnCloseConfirmModal")?.addEventListener("click", () => closeConfirmModal(false));
document.getElementById("btnConfirmCancel")?.addEventListener("click", () => closeConfirmModal(false));
document.getElementById("btnConfirmOk")?.addEventListener("click", () => closeConfirmModal(true));
document.getElementById("modalConfirm")?.addEventListener("click", (e) => {
  if (e.target.id === "modalConfirm") closeConfirmModal(false);
});

function normText(s) {
  return (s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/đ/g, "d");
}

function applyTheme(theme) {
  const sel = document.getElementById("selTheme");
  if (sel && theme) sel.value = theme;
  if (theme === "dark" || theme === "light") {
    document.documentElement.setAttribute("data-theme", theme);
  } else {
    document.documentElement.removeAttribute("data-theme");
  }
}

function renderHotkeyPills(elId, rawText, clearBtnId) {
  const el = document.getElementById(elId);
  if (!el) return;
  const txt = (rawText || "").trim();
  const emptyTxt = t("AOT_NoHotkey", currentLang === "en" ? "Not set" : "Chưa gán");
  const isEmpty = (!txt || txt === emptyTxt || txt === "Chưa gán" || txt === "Not set");
  if (clearBtnId) {
    const clr = document.getElementById(clearBtnId);
    if (clr) clr.classList.toggle("hidden", isEmpty);
  }
  el.innerHTML = "";
  if (isEmpty) {
    const span = document.createElement("span");
    span.className = "kbd-empty";
    span.textContent = txt || emptyTxt;
    el.appendChild(span);
    return;
  }
  const wrap = document.createElement("span");
  wrap.className = "kbd-group";
  const parts = txt.split(/\s*\+\s*/).filter(Boolean);
  parts.forEach((p, idx) => {
    if (idx > 0) {
      const plus = document.createElement("span");
      plus.className = "kbd-plus";
      plus.textContent = "+";
      wrap.appendChild(plus);
    }
    const kbd = document.createElement("kbd");
    kbd.className = "kbd-pill";
    kbd.textContent = p;
    wrap.appendChild(kbd);
  });
  el.appendChild(wrap);
}

function syncCardDisabledStates(autoExpand = false) {
  document.querySelectorAll(".card.expander").forEach(card => {
    const masterId = card.dataset.master;
    const chk = masterId ? document.getElementById(masterId) : null;
    if (!chk) return;
    const disabled = !chk.checked;
    card.querySelectorAll(".expander-body .row").forEach(r => {
      r.classList.toggle("sub-disabled", disabled);
    });
    if (autoExpand && !card.dataset.manual) {
      card.classList.toggle("open", chk.checked);
    }
  });
}

function syncQuickTiles() {
  const pairs = [
    ["qtGesture",      "chkGestureEnabled"],
    ["qtAllHotkeys",   "chkAllHotkeys"],
    ["qtPopup",        "chkPopupEnabled"],
    ["qtMic",          "chkMicEnabled"],
    ["qtMr",           "chkMrEnabled"],
    ["qtAot",          "chkAotEnabled"],
    ["qtAws",          "chkAwsEnabled"],
    ["qtWinMin",       "chkWinMinEnabled"],
    ["qtPreventSleep", "chkPreventSleep"]
  ];
  pairs.forEach(([qtId, chkId]) => {
    const qt = document.getElementById(qtId);
    const chk = document.getElementById(chkId);
    if (!qt || !chk) return;
    qt.checked = chk.checked;
    const tile = qt.closest(".quick-tile");
    if (tile) tile.classList.toggle("active", chk.checked);
  });
}

function applyTab(tab) {
  if (!tabMeta[tab]) tab = "general";
  currentTab = tab;
  document.querySelectorAll(".nav-btn").forEach(b => b.classList.toggle("active", b.dataset.tab === tab));
  document.querySelectorAll(".tab-pane").forEach(p => p.classList.toggle("active", p.id === "tab-" + tab));
  const mainEl = document.querySelector(".main");
  if (mainEl) mainEl.classList.toggle("hide-header", tab === "about");
  const [hKey, sKey] = tabMeta[tab];
  document.getElementById("pageTitle").textContent = t(hKey, document.getElementById("pageTitle").textContent);
  document.getElementById("pageSub").textContent = t(sKey, document.getElementById("pageSub").textContent);
  const content = document.getElementById("mainContent");
  if (content) content.scrollTop = 0;
}

function applySearch(rawQuery) {
  const q = normText(rawQuery.trim());
  const content = document.getElementById("mainContent");
  const searchBox = document.getElementById("searchBox");
  const emptyEl = document.getElementById("searchEmpty");
  searchBox.classList.toggle("has-value", q.length > 0);

  if (!q) {
    content.classList.remove("search-mode");
    emptyEl.classList.remove("visible");
    document.querySelectorAll(".card").forEach(c => c.classList.remove("search-hidden"));
    applyTab(currentTab);
    return;
  }

  const mainEl = document.querySelector(".main");
  if (mainEl) mainEl.classList.remove("hide-header");
  content.classList.add("search-mode");
  let matches = 0;
  document.querySelectorAll(".card").forEach(card => {
    const hit = normText(card.textContent).includes(q);
    card.classList.toggle("search-hidden", !hit);
    if (hit && card.classList.contains("expander")) card.classList.add("open");
    if (hit) matches++;
  });
  emptyEl.textContent = currentLang === "en" ? "No matching settings found." : "Không tìm thấy cài đặt phù hợp.";
  emptyEl.classList.toggle("visible", matches === 0);
  document.getElementById("pageTitle").textContent = currentLang === "en" ? "Search Results" : "Kết quả tìm kiếm";
  document.getElementById("pageSub").textContent = currentLang === "en"
    ? `${matches} matching section(s)`
    : `Tìm thấy ${matches} nhóm cài đặt phù hợp`;
}

function applyAboutLang() {
  const isEn = (currentLang === "en");
  const setHtml = (id, html) => {
    const el = document.getElementById(id);
    if (el) el.innerHTML = html;
  };
  const setText = (id, txt) => {
    const el = document.getElementById(id);
    if (el) el.textContent = txt;
  };

  setText("aboutAuthor", t("About_Author", isEn ? "Author: Nguyễn Tri Ân" : "Tác giả: Nguyễn Tri Ân"));
  setText("aboutGuideTitle", t("About_GuideTitle", isEn ? "User Guide & Feature Reference" : "Hướng dẫn sử dụng & Giải thích tính năng"));
  setText("subTabBtnGestures", t("About_TabGestures", isEn ? "Gestures" : "Cử chỉ"));
  setText("subTabBtnShortcuts", t("About_TabShortcuts", isEn ? "Shortcuts" : "Phím tắt"));
  setText("subTabBtnSystem", t("About_TabSystem", isEn ? "System & Tips" : "Hệ thống & Mẹo"));

  renderAboutShortcuts();

  setText("guideMrTitle", t("Set_GroupMoveResize", isEn ? "Move & Resize Windows" : "Di chuyển & Đổi kích thước cửa sổ"));
  setText("guideMrDesc", t("MR_Desc", isEn ? "Hold modifier + left-drag to move, right-drag to resize" : "Giữ phím bổ trợ + kéo chuột trái để di chuyển, chuột phải để đổi kích thước"));
  setText("guideMrKbd", ((latestState && latestState.mrModifier) || "Alt") + " + Drag");
  setText("guideMinWheelTitle", isEn ? "Quick Wheel Minimize / Restore" : "Thu nhỏ / Phục hồi cửa sổ bằng cuộn chuột");
  setText("guideMinWheelDesc", isEn ? "Scroll down to minimize the active window, scroll up to restore the last minimized window" : "Cuộn xuống để thu nhỏ cửa sổ đang chọn, cuộn lên để phục hồi cửa sổ vừa thu nhỏ");
  setText("guideBrightOsdTitle", isEn ? "Adjust Brightness on OSD" : "Chỉnh độ sáng trên thanh OSD");
  setText("guideBrightOsdDesc", isEn ? "While the brightness OSD is visible, drag or scroll the mouse wheel directly on it" : "Khi thanh độ sáng đang hiện, có thể kéo trực tiếp hoặc cuộn con lăn chuột trên thanh OSD");

  setHtml("aboutSystemContent", isEn ? `
    <div class="guide-box">
      <h4>System Permissions & Elevated Apps (UIPI)</h4>
      <p>Windows User Interface Privilege Isolation (UIPI) blocks standard applications from sending mouse/keyboard input to elevated Administrator windows (e.g., Task Manager, Registry Editor, software installers).</p>
      <ul>
        <li>Right-click the tray icon and select <b>Run as Administrator</b>.</li>
        <li>Or choose <b>Install to System (UIAccess)</b> in Settings / Tray Menu so GestureMouse works across elevated windows on startup without UAC prompts.</li>
      </ul>
    </div>
    <div class="guide-box">
      <h4>Quick Tips & Feature Highlights</h4>
      <ul>
        <li>In File Explorer, right-click gestures work when no files are selected. If files are selected, dragging performs normal file drag & drop.</li>
        <li>Click the tray icon to quickly open Settings. Right-click the tray icon to open the Lock Center, switch language, or exit.</li>
        <li>Use <b>Enable All Hotkeys</b> in Shortcuts (or Quick Controls) to pause every keyboard shortcut at once without losing your bindings.</li>
        <li>Add games or design tools to <b>Excluded Apps</b> (Scroll & Gestures or Move & Resize) and enable <b>Game Mode</b> to avoid accidental triggers in fullscreen apps.</li>
        <li>Use <b>Popup Blocker</b> (Rule Manager + Pick Window) to auto-close or click-dismiss recurring ad/nag popups.</li>
        <li>Press <b>Ctrl + F</b> inside Settings to quickly search any option across all tabs.</li>
      </ul>
    </div>
  ` : `
    <div class="guide-box">
      <h4>Quyền hệ thống & Ứng dụng quản trị (UIPI)</h4>
      <p>Windows có cơ chế bảo mật (UIPI) ngăn ứng dụng quyền thường gửi thao tác chuột/phím vào các cửa sổ chạy quyền Administrator (ví dụ: Task Manager, Registry Editor, trình cài đặt phần mềm...).</p>
      <ul>
        <li>Nhấp chuột phải vào biểu tượng khay hệ thống và chọn <b>Chạy với quyền Administrator</b>.</li>
        <li>Hoặc chọn <b>Cài đặt vào hệ thống (UIAccess)</b> để tự động hoạt động xuyên qua các cửa sổ Admin mỗi khi khởi động mà không bị hỏi UAC.</li>
      </ul>
    </div>
    <div class="guide-box">
      <h4>Mẹo sử dụng & Tính năng nổi bật</h4>
      <ul>
        <li>Trong File Explorer, cử chỉ vẽ hoạt động khi bạn không chọn file nào. Nếu đang chọn file, thao tác kéo chuột sẽ là kéo thả file bình thường.</li>
        <li>Nhấp chuột trái 1 lần vào icon khay hệ thống để mở nhanh Cài đặt; nhấp chuột phải để mở Trung tâm Khóa, đổi ngôn ngữ hoặc thoát.</li>
        <li>Dùng công tắc <b>Bật tất cả phím tắt</b> (ở tab Phím tắt hoặc Điều khiển nhanh) để tạm ngưng mọi phím tắt cùng lúc mà không mất cấu hình đã gán.</li>
        <li>Thêm game hoặc phần mềm đồ họa vào <b>Ứng dụng loại trừ</b> và bật <b>Game Mode</b> (Move & Resize) để tránh kích hoạt nhầm khi toàn màn hình.</li>
        <li>Dùng <b>Chặn Popup</b> (Chọn cửa sổ / Quy tắc) để tự động đóng hoặc bấm nút bỏ qua các cửa sổ quảng cáo, thông báo lặp lại.</li>
        <li>Nhấn <b>Ctrl + F</b> ngay trong cửa sổ Cài đặt để tìm nhanh bất kỳ tùy chọn nào.</li>
      </ul>
    </div>
  `);
}

function applyStrings() {
  document.querySelectorAll("[data-i18n]").forEach(el => {
    const key = el.getAttribute("data-i18n");
    if (strings[key]) el.textContent = strings[key];
  });
  const txtSearch = document.getElementById("txtSearch");
  if (txtSearch) {
    txtSearch.placeholder = currentLang === "en" ? "Search settings... (Ctrl+F)" : "Tìm cài đặt... (Ctrl+F)";
  }
  const isEn = (currentLang === "en");
  const hkTip = isEn ? "Click to change hotkey" : "Nhấn để đổi phím tắt";
  document.querySelectorAll(".hotkey-pill-btn").forEach(btn => { btn.title = hkTip; });
  const setT = (id, txt) => { const el = document.getElementById(id); if (el) el.textContent = txt; };
  setT("quickTogglesTitle", isEn ? "Quick Controls" : "Điều khiển nhanh");
  const quickGrid = document.getElementById("quickGrid");
  const isQuickExpanded = quickGrid && quickGrid.classList.contains("expanded");
  setT("btnQuickExpand", isQuickExpanded ? (isEn ? "Show less" : "Thu gọn") : (isEn ? "Show more" : "Xem thêm"));
  setT("qtNameGesture", isEn ? "Scroll & Gestures" : "Cuộn & Cử chỉ");
  setT("qtSubGesture", isEn ? "Right-drag scroll" : "Cuộn chuột phải");
  setT("qtNameAllHotkeys", isEn ? "All Hotkeys" : "Mọi phím tắt");
  setT("qtSubAllHotkeys", isEn ? "Master switch" : "Công tắc tổng");
  setT("qtNamePopup", isEn ? "Popup Blocker" : "Chặn Popup");
  setT("qtSubPopup", isEn ? "Auto-close ads" : "Tự đóng popup");
  setT("qtSubAot", isEn ? "Pin windows" : "Ghim cửa sổ");
  setT("qtSubAws", isEn ? "Same-app cycle" : "Chuyển cửa sổ");
  setT("qtNameWinMin", isEn ? "Min / Restore" : "Thu nhỏ / Phục hồi");
  setT("qtSubWinMin", "Ctrl + Win + ↓/↑");
  setT("qtNamePreventSleep", isEn ? "Keep Awake" : "Chống ngủ");
  setT("qtSubPreventSleep", isEn ? "Prevent sleep" : "Giữ máy thức");
  setT("lblAllHotkeys", isEn ? "Enable All Hotkeys" : "Bật tất cả phím tắt");
  setT("subAllHotkeys", isEn ? "Turn off to pause all keyboard shortcuts without losing your bindings" : "Tắt để tạm ngưng mọi phím tắt trong ứng dụng mà không làm mất cấu hình đã gán");
  setT("lblTheme", isEn ? "Appearance (Theme)" : "Giao diện (Theme)");
  setT("optThemeSystem", isEn ? "Follow Windows" : "Theo Windows");
  setT("optThemeLight", isEn ? "Light" : "Sáng (Light)");
  setT("optThemeDark", isEn ? "Dark" : "Tối (Dark)");
  setT("lblWinWheelHint", isEn ? "Quick wheel minimize / restore" : "Cuộn chuột thu nhỏ / phục hồi nhanh");
  setT("lblWinWheelSub", isEn ? "Ctrl + Win + Wheel Down (Minimize) / Wheel Up (Restore)" : "Ctrl + Win + Cuộn xuống (Thu nhỏ) / Cuộn lên (Phục hồi)");
  setT("utilHotkeysTitle", isEn ? "Utility Shortcuts" : "Phím tắt tiện ích");
  setT("subSysMute", isEn ? "Mute or unmute Windows master volume (Ctrl + Shift + M)" : "Tắt hoặc mở lại âm lượng tổng của Windows (Ctrl + Shift + M)");
  setT("subBrightnessHk", isEn ? "Quickly decrease / increase screen brightness (Alt + F1 / Alt + F2)" : "Giảm / Tăng độ sáng màn hình nhanh (Alt + F1 / Alt + F2)");
  setT("subVolumeCtrl", isEn ? "Win + Mouse Wheel, or scroll on Taskbar / screen edge" : "Win + Cuộn chuột, hoặc cuộn trên Taskbar / mép màn hình");
  setT("btnResetAllHotkeys", isEn ? "Reset All Hotkeys" : "Khôi phục phím tắt mặc định");
  setT("subWhitelistBtn", isEn ? "Allow specific keys or mouse actions while locked" : "Cho phép một số phím hoặc chuột hoạt động khi đang khóa");
  setT("btnOpenWhitelist", isEn ? "Configure..." : "Cấu hình...");

  // Modal: Hotkey Picker
  setT("hkModalTitle", isEn ? "Change Hotkey" : "Đổi phím tắt");
  setT("hkModalPrompt", isEn ? "Press a key combination or mouse button (Esc to cancel)..." : "Nhấn tổ hợp phím hoặc nút chuột mới (Esc để hủy)...");
  setT("btnHkModalClear", isEn ? "Clear" : "Bỏ gán");

  // Modal: Excluded Apps
  setT("thExcludedProc", isEn ? "Application (.exe)" : "Ứng dụng (.exe)");
  const btnRefApps = document.getElementById("btnRefreshRunningApps");
  if (btnRefApps) btnRefApps.title = isEn ? "Refresh" : "Làm mới";

  // Modal: Popup Blocker & Rule Editor
  setT("pmTabRules", isEn ? "Rules" : "Quy tắc");
  setT("pmTabLogs", isEn ? "Logs" : "Nhật ký");
  setT("btnPopupNewRule", isEn ? "+ Add Rule" : "+ Thêm mới");
  setT("btnPopupPickWin", isEn ? "🎯 Pick Window" : "🎯 Chọn cửa sổ");
  setT("btnPopupResetDefaults", isEn ? "Restore Defaults" : "Khôi phục mặc định");
  setT("btnPopupClearLogs", isEn ? "Clear Logs" : "Xóa nhật ký");
  setT("thPmRuleName", isEn ? "Rule" : "Quy tắc");
  setT("thPmRuleProc", isEn ? "Process" : "Tiến trình");
  setT("thPmRuleAct", isEn ? "Action" : "Hành động");
  setT("thPmLogTime", isEn ? "Time" : "Thời gian");
  setT("thPmLogProc", isEn ? "Process" : "Tiến trình");
  setT("thPmLogTitle", isEn ? "Title" : "Tiêu đề");
  setT("thPmLogAct", isEn ? "Action" : "Hành động");
  const setLabelFor = (forId, txt) => {
    const lbl = document.querySelector(`label[for="${forId}"]`);
    if (lbl) lbl.textContent = txt;
  };
  setLabelFor("pmEdName", isEn ? "Rule Name" : "Tên quy tắc");
  setLabelFor("pmEdProc", isEn ? "Process (.exe) *" : "Tiến trình (.exe) *");
  setLabelFor("pmEdClass", isEn ? "Window Class" : "Class cửa sổ");
  setLabelFor("pmEdTitle", isEn ? "Title Contains" : "Tiêu đề chứa");
  setLabelFor("pmEdText", isEn ? "Text Contains" : "Nội dung chứa");
  setLabelFor("pmEdAction", isEn ? "Action" : "Hành động");
  setLabelFor("pmEdButton", isEn ? "Button (if Click)" : "Nút bấm (nếu Click)");
  const edEnLbl = document.getElementById("pmEdEnabled")?.parentElement;
  if (edEnLbl && edEnLbl.lastChild) edEnLbl.lastChild.textContent = isEn ? " Enable this rule" : " Bật quy tắc này";
  setT("btnPmEditorPick", isEn ? "🎯 Pick Window" : "🎯 Chọn cửa sổ");
  setT("btnPmEditorCancel", isEn ? "Cancel" : "Hủy");
  setT("btnPmEditorSave", isEn ? "Save Rule" : "Lưu quy tắc");

  applyAboutLang();
  applyTab(currentTab);
}

function renderAboutShortcuts() {
  const list = document.getElementById("aboutShortcutsList");
  if (!list) return;
  const isEn = (currentLang === "en");
  const st = latestState || {};
  const emptyTxt = isEn ? "Not set" : "Chưa gán";
  const fmt = (val, def) => (val && val !== emptyTxt) ? val : def;

  const items = [
    {
      title: t("Set_PastePlain", isEn ? "Paste Plain Text" : "Dán văn bản thuần túy"),
      desc: t("TT_PastePlain", isEn ? "Strips formatting, trims extra spaces & blank lines" : "Tự động xóa định dạng, khoảng trắng và dòng trống thừa"),
      kbd: "Ctrl + Shift + V"
    },
    {
      title: t("Set_Mute", isEn ? "System Mute / Unmute" : "Tắt/Bật âm thanh hệ thống"),
      desc: isEn ? "Mute or unmute Windows master audio" : "Tắt hoặc mở lại âm lượng tổng của Windows",
      kbd: "Ctrl + Shift + M"
    },
    {
      title: t("Set_Brightness", isEn ? "Screen Brightness" : "Điều chỉnh độ sáng màn hình"),
      desc: t("TT_13", isEn ? "Decrease / Increase screen brightness" : "Giảm / Tăng độ sáng màn hình nhanh"),
      kbd: "Alt + F1 / Alt + F2"
    },
    {
      title: t("Set_Volume", isEn ? "System Volume" : "Âm lượng hệ thống"),
      desc: isEn ? "Win + Wheel, or scroll on Taskbar / screen edge" : "Win + Cuộn chuột, hoặc cuộn trên Taskbar / mép màn hình",
      kbd: "Win + Wheel"
    },
    {
      title: t("Set_GroupMoveResize", isEn ? "Move & Resize Windows" : "Di chuyển & Đổi kích thước cửa sổ"),
      desc: t("MR_Desc", isEn ? "Hold modifier + drag left to move, right to resize" : "Giữ phím bổ trợ + kéo chuột trái để di chuyển, chuột phải để đổi kích thước"),
      kbd: (st.mrModifier || "Alt") + " + Drag"
    },
    {
      title: t("Set_GroupAOT", isEn ? "Always On Top" : "Ghim cửa sổ luôn trên cùng"),
      desc: t("AOT_Desc", isEn ? "Pin/unpin the active window with an indicator border" : "Ghim/bỏ ghim cửa sổ hiện tại kèm viền nhận diện"),
      kbd: `${fmt(st.aotHotkey, "Ctrl + Alt + T")} / ${fmt(st.aotClickThroughHotkey, "Ctrl + Alt + X")}`
    },
    {
      title: t("Set_GroupMinRestore", isEn ? "Minimize & Restore Window" : "Thu nhỏ & Phục hồi cửa sổ"),
      desc: isEn ? "Minimize active window or restore last minimized (also Ctrl + Win + Wheel)" : "Thu nhỏ hoặc phục hồi cửa sổ gần nhất (hỗ trợ thêm Ctrl + Win + Wheel)",
      kbd: `${fmt(st.winMinHotkey, "Ctrl + Win + ↓")} / ${fmt(st.winRestHotkey, "Ctrl + Win + ↑")}`
    },
    {
      title: t("Set_GroupAppWinSwitch", isEn ? "App Window Switcher" : "Chuyển cửa sổ cùng ứng dụng"),
      desc: isEn ? "Cycle forward/backward between windows of the active app (navigate with Tab, Arrows, Enter, Esc)" : "Chuyển tiến/lùi giữa các cửa sổ cùng ứng dụng (hỗ trợ Tab, Mũi tên, Enter, Esc)",
      kbd: `${fmt(st.awsFwdHotkey, "Alt + `")} / ${fmt(st.awsBackHotkey, "Alt + Shift + `")}`
    },
    {
      title: t("Set_GroupMic", isEn ? "Microphone (Mute & Push-to-Talk)" : "Microphone (Tắt/Bật & Push-to-Talk)"),
      desc: isEn ? "Toggle mic mute or hold Push-to-Talk key (supports OSD badge & beep)" : "Tắt/bật micro nhanh hoặc giữ phím để nói (hỗ trợ OSD & âm báo)",
      kbd: `${fmt(st.micToggleHotkey, "Ctrl + Alt + M")} / ${fmt(st.micPttHotkey, "CapsLock")}`
    },
    {
      title: t("Set_GroupScreenOff", isEn ? "Quick Screen Off" : "Tắt màn hình nhanh"),
      desc: t("ScreenOff_Desc", isEn ? "Turn off monitor signal immediately" : "Tắt tín hiệu màn hình ngay lập tức"),
      kbd: fmt(st.screenOffHotkey, "Win + Esc")
    },
    {
      title: t("Set_GroupPopupBlocker", isEn ? "Popup Blocker" : "Chặn Popup tự động"),
      desc: isEn ? "Auto-close/dismiss matching popups by rule, or pick a window to create a rule" : "Tự đóng/bấm nút bỏ qua popup theo quy tắc, hoặc chọn nhanh cửa sổ để tạo quy tắc",
      kbd: fmt(st.popupPickHotkey, "Ctrl + Alt + P")
    },
    {
      title: t("Set_GroupLock", isEn ? "Lock Keyboard & Mouse" : "Khóa bàn phím & chuột"),
      desc: isEn ? "Open Lock Center (supports Idle Lock, Keep Awake, and Whitelist keys while locked)" : "Mở Trung tâm Khóa (hỗ trợ tự khóa khi rảnh, chống ngủ và ngoại lệ phím khi khóa)",
      kbd: fmt(st.lockCenterHotkey, "Ctrl + Alt + L")
    },
    {
      title: t("Set_GroupMiniApps", "Mini Apps"),
      desc: t("MA_SettingsSub", isEn ? "Open websites quickly as compact floating mini apps" : "Mở nhanh trang web dạng ứng dụng nổi nhỏ gọn"),
      kbd: fmt(st.miniAppDashHotkey, isEn ? "Unassigned" : "Chưa gán")
    }
  ];

  list.innerHTML = items.map(it => `
    <div class="guide-item">
      <div>
        <div class="guide-item-title">${it.title}</div>
        <div class="guide-item-desc">${it.desc}</div>
      </div>
      <span class="kbd-pill">${it.kbd}</span>
    </div>
  `).join("");
}

function applyState(data) {
  const hasNewStrings = !!data.strings;
  if (data.strings) strings = data.strings;
  if (data.lang) {
    currentLang = data.lang;
    document.getElementById("selLang").value = data.lang;
  }
  if (data.theme) applyTheme(data.theme);
  if (data.activeTab) {
    const txtSearch = document.getElementById("txtSearch");
    if (txtSearch && txtSearch.value) {
      txtSearch.value = "";
      applySearch("");
    }
    applyTab(data.activeTab);
  }

  const st = data.state || {};
  latestState = st;
  document.getElementById("chkAutoStart").checked = !!st.autoStart;
  document.getElementById("chkGestureEnabled").checked = !!st.gestureEnabled;

  const styleVal = String(st.scrollStyle || 1);
  document.querySelectorAll('input[name="scrollStyle"]').forEach(r => {
    r.checked = (r.value === styleVal);
  });
  document.getElementById("cardStyle1").classList.toggle("selected", styleVal === "1");
  document.getElementById("cardStyle2").classList.toggle("selected", styleVal === "2");

  const badge = document.getElementById("privBadge");
  const btnAdmin = document.getElementById("btnRunAdmin");
  if (st.privilege === "admin") {
    badge.className = "badge ok";
    badge.textContent = "Administrator";
    document.getElementById("privTitle").textContent = t("Set_PrivAdmin");
    document.getElementById("privSub").textContent = t("Set_PrivSubAdmin");
    btnAdmin.style.display = "none";
  } else if (st.privilege === "uiaccess") {
    badge.className = "badge ok";
    badge.textContent = "UIAccess";
    document.getElementById("privTitle").textContent = t("Set_PrivUIA");
    document.getElementById("privSub").textContent = t("Set_PrivSubUIA");
    btnAdmin.style.display = "none";
  } else {
    badge.className = "badge warn";
    badge.textContent = "Standard";
    document.getElementById("privTitle").textContent = t("Set_PrivStandard");
    document.getElementById("privSub").textContent = t("Set_PrivSubStandard");
    btnAdmin.style.display = "inline-flex";
  }

  if (st.appVersion) {
    document.getElementById("aboutMeta").textContent = `v${st.appVersion} • ${st.appReleaseDate || ""}`;
  }

  document.getElementById("navWindows").textContent = (currentLang === "en") ? "Windows" : "Cửa sổ";
  document.getElementById("chkMrEnabled").checked = !!st.mrEnabled;
  document.getElementById("selMrMod").value = st.mrModifier || "Alt";
  document.getElementById("chkMrGameMode").checked = !!st.mrGameMode;
  document.getElementById("chkMrOsd").checked = !!st.mrOsd;

  document.getElementById("chkAotEnabled").checked = !!st.aotEnabled;
  document.getElementById("chkAotBorder").checked = !!st.aotBorder;
  renderHotkeyPills("lblAotHotkey", st.aotHotkey, "btnClearAotHk");
  const aotOpacity = (st.aotOpacity !== undefined) ? st.aotOpacity : 100;
  document.getElementById("rngAotOpacity").value = aotOpacity;
  document.getElementById("lblAotOpacityVal").textContent = aotOpacity + "%";
  document.getElementById("chkAotAutoClickThrough").checked = !!st.aotAutoClickThrough;
  renderHotkeyPills("lblAotClickThroughHk", st.aotClickThroughHotkey, "");
  renderHotkeyPills("lblAotOpacityUpHk", st.aotOpacityUpHotkey, "");
  renderHotkeyPills("lblAotOpacityDownHk", st.aotOpacityDownHotkey, "");
  const unpinBtn = document.getElementById("btnUnpinAll");
  const baseUnpin = t("AOT_UnpinAllBtn", "Unpin All");
  unpinBtn.textContent = st.aotPinnedCount > 0 ? `${baseUnpin} (${st.aotPinnedCount})` : baseUnpin;

  document.getElementById("chkWinMinEnabled").checked = !!st.winMinEnabled;
  document.getElementById("chkWinMinTrack").checked = !!st.winMinTrackManual;
  renderHotkeyPills("lblWinMinHk", st.winMinHotkey, "btnClearWinMinHk");
  renderHotkeyPills("lblWinRestHk", st.winRestHotkey, "btnClearWinRestHk");

  document.getElementById("chkAwsEnabled").checked = !!st.awsEnabled;
  document.getElementById("chkAwsPreview").checked = !!st.awsPreview;
  renderHotkeyPills("lblAwsFwd", st.awsFwdHotkey, "btnClearAwsFwd");
  renderHotkeyPills("lblAwsBack", st.awsBackHotkey, "btnClearAwsBack");

  document.getElementById("chkMicEnabled").checked = !!st.micEnabled;
  renderHotkeyPills("lblMicToggle", st.micToggleHotkey, "btnClearMicToggle");
  renderHotkeyPills("lblMicPtt", st.micPttHotkey, "btnClearMicPtt");
  document.getElementById("chkMicPttInvert").checked = !!st.micPttInvert;
  document.getElementById("numMicDelay").value = st.micReleaseDelay ?? 200;
  document.getElementById("chkMicOsd").checked = !!st.micOsdEnabled;
  document.getElementById("numMicOsdDur").value = st.micOsdDuration ?? 1500;
  document.getElementById("chkMicBadge").checked = !!st.micBadgeEnabled;
  document.getElementById("chkMicBeep").checked = !!st.micBeepEnabled;

  const selMic = document.getElementById("selMicDevice");
  if (Array.isArray(st.micDevices)) {
    selMic.innerHTML = "";
    const optAll = document.createElement("option");
    optAll.value = "__ALL__";
    optAll.textContent = t("Mic_DevAll", "All active microphones");
    selMic.appendChild(optAll);
    const optDef = document.createElement("option");
    optDef.value = "__DEFAULT__";
    optDef.textContent = t("Mic_DevDefault", "Windows Default");
    selMic.appendChild(optDef);
    st.micDevices.forEach(d => {
      const o = document.createElement("option");
      o.value = d.id;
      o.textContent = d.name + (d.isDefault ? " ★" : "");
      selMic.appendChild(o);
    });
  }
  if (st.micDeviceVal) selMic.value = st.micDeviceVal;

  document.getElementById("chkScreenOffEnabled").checked = !!st.screenOffEnabled;
  renderHotkeyPills("lblScreenOffHk", st.screenOffHotkey, "btnClearScreenOff");
  document.getElementById("chkPopupEnabled").checked = !!st.popupEnabled;
  renderHotkeyPills("lblPopupPickHk", st.popupPickHotkey, "btnClearPopupHk");

  document.getElementById("chkAudioSwitchEnabled").checked = (st.audioSwitchEnabled !== undefined) ? !!st.audioSwitchEnabled : true;
  renderHotkeyPills("lblAudioSwitchHk", st.audioSwitchHotkey, "");
  if (Array.isArray(st.playbackDevices)) {
    const listEl = document.getElementById("audioDevicesList");
    listEl.className = "audio-dev-list";
    const selectedSet = new Set((st.audioSwitchSelectedIds || "").split("|").filter(Boolean));
    listEl.innerHTML = "";
    const defText = (currentLang === "en") ? "Default" : "Mặc định";
    st.playbackDevices.forEach(d => {
      const lbl = document.createElement("label");
      lbl.className = "audio-dev-item" + (selectedSet.has(d.id) ? " is-selected" : "");

      const left = document.createElement("div");
      left.className = "audio-dev-left";

      const cb = document.createElement("input");
      cb.type = "checkbox";
      cb.value = d.id;
      cb.checked = selectedSet.has(d.id);
      cb.style.cssText = "accent-color:var(--accent);width:15px;height:15px;cursor:pointer;flex-shrink:0;";
      cb.addEventListener("change", () => {
        lbl.classList.toggle("is-selected", cb.checked);
        const ids = Array.from(listEl.querySelectorAll("input[type='checkbox']:checked")).map(x => x.value).join("|");
        sendChange({ action: "setAudioSwitchDevices", value: ids });
      });

      const txt = document.createElement("span");
      txt.className = "audio-dev-name";
      txt.textContent = d.name;
      txt.title = d.name;

      left.appendChild(cb);
      left.appendChild(txt);
      lbl.appendChild(left);

      if (d.isDefault) {
        const badge = document.createElement("span");
        badge.className = "audio-dev-badge";
        badge.textContent = defText;
        lbl.appendChild(badge);
      }

      listEl.appendChild(lbl);
    });
  }

  document.getElementById("chkQuickTextEnabled").checked = (st.quickTextEnabled !== undefined) ? !!st.quickTextEnabled : true;
  renderHotkeyPills("lblQuickTextHk", st.quickTextHotkey, "");
  renderHotkeyPills("lblStickyNoteHk", st.stickyNoteHotkey, "");
  renderHotkeyPills("lblQuickTranslateHk", st.quickTranslateHotkey, "");
  renderQuickTextButtons(st.quickTextButtons ?? "upper,lower,title,sentence,noaccent,clean,search,translate,note,context");

  document.getElementById("chkEyeCareEnabled").checked = !!st.eyeCareEnabled;
  document.getElementById("numEyeWorkMins").value = st.eyeCareWorkMinutes ?? 20;
  document.getElementById("numEyeBreakSecs").value = st.eyeCareBreakSeconds ?? 20;
  document.getElementById("chkEyeDimScreen").checked = !!st.eyeCareDimScreen;
  const maEn = (st.maEnabled !== undefined) ? !!st.maEnabled : true;
  document.getElementById("chkMiniAppEnabled").checked = maEn;
  document.getElementById("btnOpenMiniApps").disabled = !maEn;
  renderHotkeyPills("lblMiniAppDashHk", st.miniAppDashHotkey, "");
  document.getElementById("chkMaShowDashTray").checked = st.maShowDashTray !== undefined ? !!st.maShowDashTray : true;
  document.getElementById("chkMaAutoPinTray").checked = st.maAutoPinTray !== undefined ? !!st.maAutoPinTray : true;
  document.getElementById("chkMaDefaultMobile").checked = st.maDefaultMobileUA !== undefined ? !!st.maDefaultMobileUA : true;
  document.getElementById("chkMaAutoHideHeader").checked = st.maAutoHideHeader !== undefined ? !!st.maAutoHideHeader : true;
  document.getElementById("chkMaShowHeaderOpen").checked = st.maShowHeaderOnOpen !== undefined ? !!st.maShowHeaderOnOpen : true;
  document.getElementById("chkMaBlockPopups").checked = st.maBlockPopups !== undefined ? !!st.maBlockPopups : true;
  document.getElementById("chkMaBlockAds").checked = st.maBlockAds !== undefined ? !!st.maBlockAds : true;
  document.getElementById("chkMaAutoSuspend").checked = st.maAutoSuspend !== undefined ? !!st.maAutoSuspend : true;
  document.getElementById("chkMaCloseOnX").checked = !!st.maCloseOnX;
  document.getElementById("chkAllHotkeys").checked = (st.allHotkeysEnabled !== undefined) ? !!st.allHotkeysEnabled : true;
  document.getElementById("chkPastePlain").checked = (st.pastePlainEnabled !== undefined) ? !!st.pastePlainEnabled : true;
  document.getElementById("chkSysMute").checked = (st.sysMuteEnabled !== undefined) ? !!st.sysMuteEnabled : true;
  document.getElementById("chkBrightnessHk").checked = (st.brightnessHotkeyEnabled !== undefined) ? !!st.brightnessHotkeyEnabled : true;
  document.getElementById("chkVolumeCtrl").checked = (st.volumeControlEnabled !== undefined) ? !!st.volumeControlEnabled : true;
  renderHotkeyPills("lblLockCenterHk", st.lockCenterHotkey, "");
  renderAboutShortcuts();

  document.getElementById("chkLockKB").checked = !!st.lockKeyboard;
  document.getElementById("chkLockMouse").checked = !!st.lockMouse;
  document.getElementById("chkAlwaysToast").checked = !!st.alwaysShowLockToast;
  document.getElementById("chkIdleLock").checked = !!st.idleLockEnabled;
  document.getElementById("numIdleMins").value = st.idleLockMinutes ?? 5;
  document.getElementById("chkIdleShowDesktop").checked = !!st.showDesktopOnIdleLock;
  document.getElementById("chkPreventSleep").checked = !!st.preventSleep;
  document.getElementById("chkPreventScreen").checked = !!st.preventScreenOff;
  document.getElementById("chkWinLogonOnly").checked = !!st.windowsLogonOnly;
  document.getElementById("chkAllowSpace").checked = !!st.allowSpace;
  document.getElementById("chkAllowMedia").checked = !!st.allowMedia;
  document.getElementById("chkAllowNav").checked = !!st.allowNav;
  document.getElementById("chkAllowMouseMove").checked = !!st.allowMouseMove;
  document.getElementById("chkAllowMouseWheel").checked = !!st.allowMouseWheel;

  if (hasNewStrings) applyStrings();
  syncCardDisabledStates(true);
  syncQuickTiles();
}

window.chrome?.webview?.addEventListener("message", (e) => {
  let msg = e.data;
  if (typeof msg === "string") {
    try { msg = JSON.parse(msg); } catch { return; }
  }
  if (!msg) return;
  if (msg.type === "init") applyState(msg);
  else if (msg.type === "hotkeyPreview") onHotkeyModalPreview(msg);
  else if (msg.type === "inlineHotkeyDone") onInlineHotkeyDone(msg);
  else if (msg.type === "excludedAppsData") renderExcludedAppsData(msg);
  else if (msg.type === "popupBlockerData") renderPopupBlockerData(msg);
  else if (msg.type === "openPopupModal") openPopupModal();
  else if (msg.type === "popupPickedWindow") onPopupPickedWindow(msg);
});

let activeHotkeyRecord = null;
const HOTKEY_BTN_MAP = {
  aot:             { btnId: "btnPickAotHk",           action: "pickAotHotkey" },
  aotClickThrough: { btnId: "btnPickAotClickThrough", action: "pickAotClickThroughHotkey" },
  aotOpacityUp:    { btnId: "btnPickAotOpacityUp",    action: "pickAotOpacityUpHotkey" },
  aotOpacityDown:  { btnId: "btnPickAotOpacityDown",  action: "pickAotOpacityDownHotkey" },
  winMin:    { btnId: "btnPickWinMinHk",  action: "pickWinMinimizeHotkey" },
  winRest:   { btnId: "btnPickWinRestHk", action: "pickWinRestoreHotkey" },
  awsFwd:    { btnId: "btnPickAwsFwd",    action: "pickAwsFwdHotkey" },
  awsBack:   { btnId: "btnPickAwsBack",   action: "pickAwsBackHotkey" },
  micToggle: { btnId: "btnPickMicToggle", action: "pickMicToggleHotkey" },
  micPtt:    { btnId: "btnPickMicPtt",    action: "pickMicPttHotkey" },
  screenOff:  { btnId: "btnPickScreenOff",    action: "pickScreenOffHotkey" },
  popupPick:  { btnId: "btnPickPopupHk",      action: "pickPopupHotkey" },
  lockCenter: { btnId: "btnPickLockCenterHk", action: "pickLockCenterHotkey" },
  audioSwitch:{ btnId: "btnPickAudioSwitch",  action: "pickAudioSwitchHotkey" },
  quickText:      { btnId: "btnPickQuickText",      action: "pickQuickTextHotkey" },
  stickyNote:     { btnId: "btnPickStickyNote",     action: "pickStickyNoteHotkey" },
  quickTranslate: { btnId: "btnPickQuickTranslate", action: "pickQuickTranslateHotkey" },
  miniAppDash:    { btnId: "btnPickMiniAppDash",    action: "pickMiniAppDashHotkey" }
};

function startInlineHotkey(id) {
  const item = HOTKEY_BTN_MAP[id];
  if (!item) return;
  activeHotkeyRecord = id;
  const modal = document.getElementById("modalHotkeyPicker");
  const titleEl = document.getElementById("hkModalTitle");
  const promptEl = document.getElementById("hkModalPrompt");
  const prevEl = document.getElementById("hkModalPreview");
  const confEl = document.getElementById("hkModalConflict");
  if (titleEl) titleEl.textContent = currentLang === "en" ? "Change Hotkey" : "Đổi phím tắt";
  if (promptEl) promptEl.textContent = currentLang === "en" ? "Press a key combo or mouse button (Esc to cancel)..." : "Nhấn tổ hợp phím hoặc nút chuột mới (Esc để hủy)...";
  if (prevEl) prevEl.textContent = "...";
  if (confEl) confEl.textContent = "";
  if (modal) modal.classList.remove("hidden");
  post({ action: item.action });
}

function onHotkeyModalPreview(msg) {
  const prevEl = document.getElementById("hkModalPreview");
  const confEl = document.getElementById("hkModalConflict");
  if (prevEl) prevEl.textContent = msg.text || (currentLang === "en" ? "Not set" : "Chưa gán");
  if (confEl) {
    if (msg.conflict) {
      const prefix = t("Hk_ConflictWarn", currentLang === "en" ? "⚠ Conflicts with: " : "⚠ Trùng phím tắt với: ");
      confEl.textContent = prefix + msg.conflict;
    } else {
      confEl.textContent = "";
    }
  }
}

function closeHotkeyModal(cancel = true) {
  const modal = document.getElementById("modalHotkeyPicker");
  if (modal) modal.classList.add("hidden");
  if (cancel && activeHotkeyRecord) {
    post({ action: "cancelInlineHotkey" });
  }
  activeHotkeyRecord = null;
}

function onInlineHotkeyDone(msg) {
  const modal = document.getElementById("modalHotkeyPicker");
  if (modal && !modal.classList.contains("hidden"))
    modal.classList.add("hidden");
  activeHotkeyRecord = null;
  if (!msg.cancelled) {
    if (msg.conflict) {
      const prefix = t("Hk_ConflictWarn", currentLang === "en" ? "⚠ Conflicts with: " : "⚠ Trùng phím tắt với: ");
      showToast(prefix + msg.conflict, true);
    } else {
      showToast(currentLang === "en" ? "✓ Hotkey updated" : "✓ Đã cập nhật phím tắt");
    }
  }
}

document.getElementById("btnCloseHkModal")?.addEventListener("click", () => closeHotkeyModal(true));
document.getElementById("btnHkModalCancel")?.addEventListener("click", () => closeHotkeyModal(true));
document.getElementById("modalHotkeyPicker")?.addEventListener("click", (e) => {
  if (e.target.id === "modalHotkeyPicker") closeHotkeyModal(true);
});
document.getElementById("btnHkModalReset")?.addEventListener("click", () => post({ action: "hotkeyModalReset" }));
document.getElementById("btnHkModalClear")?.addEventListener("click", () => post({ action: "hotkeyModalClear" }));
document.getElementById("btnHkModalSave")?.addEventListener("click", () => {
  post({ action: "hotkeyModalSave" });
  closeHotkeyModal(false);
});

document.querySelectorAll(".nav-btn").forEach(btn => {
  btn.addEventListener("click", () => {
    const txtSearch = document.getElementById("txtSearch");
    if (txtSearch && txtSearch.value) {
      txtSearch.value = "";
      applySearch("");
    }
    applyTab(btn.dataset.tab);
  });
});

document.querySelectorAll(".subtab-btn").forEach(btn => {
  btn.addEventListener("click", () => {
    const target = btn.dataset.subtab;
    document.querySelectorAll(".subtab-btn").forEach(b => b.classList.toggle("active", b === btn));
    document.querySelectorAll(".subtab-pane").forEach(p => p.classList.toggle("active", p.id === "subtab-" + target));
  });
});

const txtSearch = document.getElementById("txtSearch");
txtSearch.addEventListener("input", (e) => applySearch(e.target.value));
document.getElementById("btnClearSearch").addEventListener("click", () => {
  txtSearch.value = "";
  applySearch("");
  txtSearch.focus();
});

window.addEventListener("keydown", (e) => {
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "f") {
    e.preventDefault();
    txtSearch.focus();
    txtSearch.select();
  } else if (e.key === "Escape") {
    if (document.activeElement === txtSearch && txtSearch.value) {
      e.stopPropagation();
      txtSearch.value = "";
      applySearch("");
      return;
    }
    const isVisible = (id) => {
      const el = document.getElementById(id);
      return el && !el.classList.contains("hidden");
    };
    if (isVisible("modalConfirm")) { closeConfirmModal(false); return; }
    if (isVisible("modalHotkeyPicker")) { closeHotkeyModal(true); return; }
    if (isVisible("modalPopupRuleEditor")) { closePopupRuleEditor(); return; }
    if (isVisible("modalPopupBlocker")) { closePopupModal(); return; }
    if (isVisible("modalExcludedApps")) { closeExcludedModal(); return; }
    if (isVisible("modalUnlockCode")) { closeUnlockCodeModal(); return; }
    post({ action: "closeSettings" });
  }
});

document.getElementById("chkAutoStart").addEventListener("change", (e) => sendChange({ action: "setAutoStart", value: e.target.checked }));
document.getElementById("selLang").addEventListener("change", (e) => sendChange({ action: "setLanguage", lang: e.target.value }));
document.getElementById("selTheme").addEventListener("change", (e) => {
  applyTheme(e.target.value);
  sendChange({ action: "setTheme", value: e.target.value });
});

document.querySelectorAll(".expander-head").forEach(head => {
  head.addEventListener("click", (e) => {
    if (e.target.closest(".switch, button, select, input")) return;
    const card = head.closest(".card.expander");
    if (!card) return;
    card.dataset.manual = "1";
    card.classList.toggle("open");
  });
});

document.querySelectorAll(".quick-tile").forEach(tile => {
  tile.addEventListener("click", (e) => {
    if (e.target.closest(".switch")) return;
    const targetTab = tile.dataset.targetTab;
    if (targetTab) applyTab(targetTab);
    const targetCard = tile.dataset.targetCard;
    if (targetCard) {
      const card = document.querySelector(`.card.expander[data-master="${targetCard}"]`);
      if (card) {
        card.dataset.manual = "1";
        card.classList.add("open");
        setTimeout(() => card.scrollIntoView({ behavior: "smooth", block: "nearest" }), 40);
      }
    }
  });
});

[
  ["qtGesture",      "chkGestureEnabled", "setGestureEnabled"],
  ["qtAllHotkeys",   "chkAllHotkeys",     "setAllHotkeysEnabled"],
  ["qtPopup",        "chkPopupEnabled",   "setPopupEnabled"],
  ["qtMic",          "chkMicEnabled",     "setMicEnabled"],
  ["qtMr",           "chkMrEnabled",      "setMoveResizeEnabled"],
  ["qtAot",          "chkAotEnabled",     "setAotEnabled"],
  ["qtAws",          "chkAwsEnabled",     "setAwsEnabled"],
  ["qtWinMin",       "chkWinMinEnabled",  "setWinMinRestoreEnabled"],
  ["qtPreventSleep", "chkPreventSleep",   "setPreventSleep"]
].forEach(([qtId, chkId, actionName]) => {
  const qt = document.getElementById(qtId);
  if (!qt) return;
  qt.addEventListener("change", (e) => {
    const chk = document.getElementById(chkId);
    if (chk) {
      chk.checked = e.target.checked;
      const card = chk.closest(".card.expander");
      if (card) {
        delete card.dataset.manual;
      }
      syncCardDisabledStates(true);
    }
    syncQuickTiles();
    sendChange({ action: actionName, value: e.target.checked });
  });
});

document.getElementById("btnQuickExpand")?.addEventListener("click", () => {
  const grid = document.getElementById("quickGrid");
  const btn = document.getElementById("btnQuickExpand");
  if (!grid || !btn) return;
  const expanded = grid.classList.toggle("expanded");
  const isEn = (currentLang === "en");
  btn.textContent = expanded ? (isEn ? "Show less" : "Thu gọn") : (isEn ? "Show more" : "Xem thêm");
});
document.getElementById("btnRunAdmin").addEventListener("click", () => post({ action: "runAsAdmin" }));
document.getElementById("chkGestureEnabled").addEventListener("change", (e) => { syncQuickTiles(); sendChange({ action: "setGestureEnabled", value: e.target.checked }); });
document.querySelectorAll('input[name="scrollStyle"]').forEach(r => {
  r.addEventListener("change", (e) => {
    document.getElementById("cardStyle1").classList.toggle("selected", e.target.value === "1");
    document.getElementById("cardStyle2").classList.toggle("selected", e.target.value === "2");
    sendChange({ action: "setScrollStyle", value: Number(e.target.value) });
  });
});
document.getElementById("btnExcludedApps").addEventListener("click", () => openExcludedModal("Gesture"));
document.getElementById("btnResetAllHotkeys").addEventListener("click", async () => {
  const msg = currentLang === "en"
    ? "Reset all customizable hotkeys back to their default values?"
    : "Khôi phục toàn bộ phím tắt tùy chỉnh về giá trị mặc định?";
  if (!(await showConfirmModal(msg))) return;
  post({ action: "resetAllHotkeys" });
  showToast(currentLang === "en" ? "✓ Hotkeys reset to defaults" : "✓ Đã khôi phục phím tắt mặc định");
});
const modalWhitelist = document.getElementById("modalWhitelist");
const closeWhitelistModal = () => modalWhitelist?.classList.add("hidden");
document.getElementById("btnOpenWhitelist")?.addEventListener("click", () => modalWhitelist?.classList.remove("hidden"));
document.getElementById("btnCloseWhitelistModal")?.addEventListener("click", closeWhitelistModal);
document.getElementById("btnDoneWhitelistModal")?.addEventListener("click", closeWhitelistModal);
modalWhitelist?.addEventListener("click", (e) => { if (e.target === modalWhitelist) closeWhitelistModal(); });
document.getElementById("chkAllHotkeys")?.addEventListener("change", (e) => { syncQuickTiles(); sendChange({ action: "setAllHotkeysEnabled", value: e.target.checked }); });
document.getElementById("chkPastePlain").addEventListener("change", (e) => sendChange({ action: "setPastePlainEnabled", value: e.target.checked }));
document.getElementById("chkSysMute").addEventListener("change", (e) => sendChange({ action: "setSysMuteEnabled", value: e.target.checked }));
document.getElementById("chkBrightnessHk").addEventListener("change", (e) => sendChange({ action: "setBrightnessHotkeyEnabled", value: e.target.checked }));
document.getElementById("chkVolumeCtrl").addEventListener("change", (e) => sendChange({ action: "setVolumeControlEnabled", value: e.target.checked }));
document.getElementById("chkMrEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); syncQuickTiles(); sendChange({ action: "setMoveResizeEnabled", value: e.target.checked }); });
document.getElementById("selMrMod").addEventListener("change", (e) => sendChange({ action: "setMoveResizeModifier", value: e.target.value }));
document.getElementById("chkMrGameMode").addEventListener("change", (e) => sendChange({ action: "setMoveResizeGameMode", value: e.target.checked }));
document.getElementById("chkMrOsd").addEventListener("change", (e) => sendChange({ action: "setMoveResizeOsd", value: e.target.checked }));
document.getElementById("btnMrExcluded").addEventListener("click", () => openExcludedModal("MoveResize"));

document.getElementById("chkAotEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); syncQuickTiles(); sendChange({ action: "setAotEnabled", value: e.target.checked }); });
document.getElementById("chkAotBorder").addEventListener("change", (e) => sendChange({ action: "setAotBorder", value: e.target.checked }));
document.getElementById("btnPickAotHk").addEventListener("click", () => startInlineHotkey("aot"));
document.getElementById("rngAotOpacity").addEventListener("input", (e) => {
  document.getElementById("lblAotOpacityVal").textContent = e.target.value + "%";
});
document.getElementById("rngAotOpacity").addEventListener("change", (e) => {
  document.getElementById("lblAotOpacityVal").textContent = e.target.value + "%";
  sendChange({ action: "setAotOpacity", value: Number(e.target.value) });
});
document.getElementById("chkAotAutoClickThrough").addEventListener("change", (e) => sendChange({ action: "setAotAutoClickThrough", value: e.target.checked }));
document.getElementById("btnPickAotClickThrough").addEventListener("click", () => startInlineHotkey("aotClickThrough"));
document.getElementById("btnPickAotOpacityUp").addEventListener("click", () => startInlineHotkey("aotOpacityUp"));
document.getElementById("btnPickAotOpacityDown").addEventListener("click", () => startInlineHotkey("aotOpacityDown"));
document.getElementById("btnUnpinAll").addEventListener("click", () => post({ action: "unpinAllAot" }));

document.getElementById("chkWinMinEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); syncQuickTiles(); sendChange({ action: "setWinMinRestoreEnabled", value: e.target.checked }); });
document.getElementById("chkWinMinTrack").addEventListener("change", (e) => sendChange({ action: "setWinMinRestoreTrackManual", value: e.target.checked }));
document.getElementById("btnPickWinMinHk").addEventListener("click", () => startInlineHotkey("winMin"));
document.getElementById("btnPickWinRestHk").addEventListener("click", () => startInlineHotkey("winRest"));

document.getElementById("chkAwsEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); syncQuickTiles(); sendChange({ action: "setAwsEnabled", value: e.target.checked }); });
document.getElementById("chkAwsPreview").addEventListener("change", (e) => sendChange({ action: "setAwsPreview", value: e.target.checked }));
document.getElementById("btnPickAwsFwd").addEventListener("click", () => startInlineHotkey("awsFwd"));
document.getElementById("btnPickAwsBack").addEventListener("click", () => startInlineHotkey("awsBack"));

document.getElementById("chkMicEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); syncQuickTiles(); sendChange({ action: "setMicEnabled", value: e.target.checked }); });
document.getElementById("btnPickMicToggle").addEventListener("click", () => startInlineHotkey("micToggle"));
document.getElementById("btnPickMicPtt").addEventListener("click", () => startInlineHotkey("micPtt"));
document.getElementById("chkMicPttInvert").addEventListener("change", (e) => sendChange({ action: "setMicPttInvert", value: e.target.checked }));
document.getElementById("numMicDelay").addEventListener("change", (e) => sendChange({ action: "setMicReleaseDelay", value: Number(e.target.value) }));
document.getElementById("selMicDevice").addEventListener("change", (e) => sendChange({ action: "setMicDevice", value: e.target.value }));
document.getElementById("btnRefreshMic").addEventListener("click", () => { post({ action: "refreshMicDevices" }); showToast(currentLang === "en" ? "✓ Refreshed" : "✓ Đã làm mới"); });
document.getElementById("chkMicOsd").addEventListener("change", (e) => sendChange({ action: "setMicOsdEnabled", value: e.target.checked }));
document.getElementById("numMicOsdDur").addEventListener("change", (e) => sendChange({ action: "setMicOsdDuration", value: Number(e.target.value) }));
document.getElementById("chkMicBadge").addEventListener("change", (e) => sendChange({ action: "setMicBadgeEnabled", value: e.target.checked }));
document.getElementById("chkMicBeep").addEventListener("change", (e) => sendChange({ action: "setMicBeepEnabled", value: e.target.checked }));
document.getElementById("btnTestMicOsd").addEventListener("click", () => post({ action: "testMicOsd" }));

document.getElementById("chkScreenOffEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); sendChange({ action: "setScreenOffEnabled", value: e.target.checked }); });
document.getElementById("btnPickScreenOff").addEventListener("click", () => startInlineHotkey("screenOff"));
document.getElementById("btnScreenOffNow").addEventListener("click", () => post({ action: "triggerScreenOff" }));

document.getElementById("chkPopupEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); syncQuickTiles(); sendChange({ action: "setPopupEnabled", value: e.target.checked }); });
document.getElementById("btnPickPopupHk").addEventListener("click", () => startInlineHotkey("popupPick"));
document.getElementById("btnOpenPopupMgr").addEventListener("click", openPopupModal);

document.getElementById("chkAudioSwitchEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); sendChange({ action: "setAudioSwitchEnabled", value: e.target.checked }); });
document.getElementById("btnPickAudioSwitch").addEventListener("click", () => startInlineHotkey("audioSwitch"));
document.getElementById("btnRefreshAudioDevs").addEventListener("click", () => { post({ action: "refreshAudioDevices" }); showToast(currentLang === "en" ? "✓ Refreshed" : "✓ Đã làm mới"); });
document.getElementById("btnTestAudioOsd").addEventListener("click", () => post({ action: "testAudioOsd" }));

document.getElementById("chkQuickTextEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); sendChange({ action: "setQuickTextEnabled", value: e.target.checked }); });
document.getElementById("btnPickQuickText").addEventListener("click", () => startInlineHotkey("quickText"));
document.getElementById("btnPickStickyNote").addEventListener("click", () => startInlineHotkey("stickyNote"));
document.getElementById("btnOpenStickyNote").addEventListener("click", () => post({ action: "openStickyNote" }));

const QT_BUTTON_DEFS = [
  { id: "context",   i18n: "QT_BtnContext",   fallback: "Context",   accent: true,  tipI18n: "QT_ContextHint", glyph: `<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/><polyline points="15 3 21 3 21 9"/><line x1="10" y1="14" x2="21" y2="3"/></svg>` },
  { id: "upper",     i18n: "QT_BtnUpper",     fallback: "UPPER",     accent: false, glyph: `<span style="font-weight:700;font-size:11px;">AA</span>` },
  { id: "lower",     i18n: "QT_BtnLower",     fallback: "lower",     accent: false, glyph: `<span style="font-weight:700;font-size:11px;">aa</span>` },
  { id: "title",     i18n: "QT_BtnTitle",     fallback: "Title",     accent: false, glyph: `<span style="font-weight:700;font-size:11px;">Aa</span>` },
  { id: "sentence",  i18n: "QT_BtnSentence",  fallback: "Sentence",  accent: false, glyph: `<span style="font-weight:700;font-size:11px;">A.</span>` },
  { id: "noaccent",  i18n: "QT_BtnNoAccent",  fallback: "No Accent", accent: false, glyph: `<span style="font-weight:700;font-size:10.5px;">Â→A</span>` },
  { id: "clean",     i18n: "QT_BtnClean",     fallback: "Clean",     accent: false, glyph: `<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><line x1="4" y1="7" x2="20" y2="7"/><line x1="4" y1="12" x2="15" y2="12"/><line x1="4" y1="17" x2="20" y2="17"/></svg>` },
  { id: "search",    i18n: "QT_BtnSearch",    fallback: "Google",    accent: false, glyph: `<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><circle cx="11" cy="11" r="7"/><line x1="20" y1="20" x2="16.2" y2="16.2"/></svg>` },
  { id: "translate", i18n: "QT_BtnTranslate", fallback: "Translate", accent: false, glyph: `<span style="font-weight:700;font-size:11px;">文A</span>` },
  { id: "note",      i18n: "QT_BtnNote",      fallback: "+ Note",    accent: true,  glyph: `<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="4" y="3" width="13" height="17" rx="2"/><line x1="8" y1="8" x2="13" y2="8"/><line x1="8" y1="12" x2="12" y2="12"/><line x1="19" y1="15" x2="19" y2="21"/><line x1="16" y1="18" x2="22" y2="18"/></svg>` }
];

function renderQuickTextButtons(csv) {
  const wrap = document.getElementById("qtButtonsWrap");
  if (!wrap) return;
  const activeSet = new Set((csv || "").split(",").map(s => s.trim()).filter(Boolean));
  wrap.innerHTML = "";
  QT_BUTTON_DEFS.forEach(def => {
    const isOn = activeSet.has(def.id);
    const lbl = (strings && strings[def.i18n]) ? strings[def.i18n] : def.fallback;
    const tip = (def.tipI18n && strings && strings[def.tipI18n]) ? strings[def.tipI18n] : lbl;
    const btn = document.createElement("button");
    btn.type = "button";
    btn.title = tip;
    btn.style.cssText = [
      "flex:1 1 0",
      "min-width:38px",
      "padding:4px 5px",
      "border-radius:7px",
      "display:inline-flex",
      "flex-direction:column",
      "align-items:center",
      "justify-content:center",
      "gap:2px",
      "cursor:pointer",
      "font-family:inherit",
      "transition:all 0.14s ease",
      isOn
        ? (def.accent
            ? "background:rgba(56,189,248,0.22);border:1px solid rgba(56,189,248,0.55);color:#7dd3fc;opacity:1;"
            : "background:rgba(255,255,255,0.12);border:1px solid rgba(255,255,255,0.28);color:#f8fafc;opacity:1;")
        : "background:rgba(255,255,255,0.03);border:1px dashed rgba(255,255,255,0.16);color:#94a3b8;opacity:0.4;"
    ].join(";");
    btn.innerHTML = `<span style="height:14px;display:inline-flex;align-items:center;justify-content:center;">${def.glyph}</span><span style="font-size:9.5px;line-height:1.1;white-space:nowrap;">${lbl}</span>`;
    btn.addEventListener("click", () => {
      if (activeSet.has(def.id)) {
        if (activeSet.size <= 1) return;
        activeSet.delete(def.id);
      } else {
        activeSet.add(def.id);
      }
      const nextCsv = QT_BUTTON_DEFS.map(d => d.id).filter(id => activeSet.has(id)).join(",");
      renderQuickTextButtons(nextCsv);
      sendChange({ action: "setQuickTextButtons", value: nextCsv });
    });
    wrap.appendChild(btn);
  });
}

document.getElementById("chkEyeCareEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); sendChange({ action: "setEyeCareEnabled", value: e.target.checked }); });
document.getElementById("numEyeWorkMins").addEventListener("change", (e) => sendChange({ action: "setEyeCareWorkMinutes", value: Number(e.target.value) }));
document.getElementById("numEyeBreakSecs").addEventListener("change", (e) => sendChange({ action: "setEyeCareBreakSeconds", value: Number(e.target.value) }));
document.getElementById("chkEyeDimScreen").addEventListener("change", (e) => sendChange({ action: "setEyeCareDimScreen", value: e.target.checked }));
document.getElementById("btnPreviewEyeCareOsd").addEventListener("click", () => post({ action: "previewEyeCareOsd" }));

document.getElementById("chkMiniAppEnabled").addEventListener("change", (e) => {
  const c = e.target.closest(".card.expander");
  if (c) delete c.dataset.manual;
  syncCardDisabledStates(true);
  document.getElementById("btnOpenMiniApps").disabled = !e.target.checked;
  sendChange({ action: "setMiniAppSetting", key: "enabled", value: e.target.checked });
});
document.getElementById("btnOpenMiniApps").addEventListener("click", () => post({ action: "openMiniApps" }));
document.getElementById("btnPickMiniAppDash").addEventListener("click", () => startInlineHotkey("miniAppDash"));
document.getElementById("chkMaShowDashTray").addEventListener("change", (e) => sendChange({ action: "setMiniAppSetting", key: "showDashTray", value: e.target.checked }));
document.getElementById("chkMaAutoPinTray").addEventListener("change", (e) => sendChange({ action: "setMiniAppSetting", key: "autoPinTray", value: e.target.checked }));
document.getElementById("chkMaDefaultMobile").addEventListener("change", (e) => sendChange({ action: "setMiniAppSetting", key: "defaultMobileUA", value: e.target.checked }));
document.getElementById("chkMaAutoHideHeader").addEventListener("change", (e) => sendChange({ action: "setMiniAppSetting", key: "autoHideHeader", value: e.target.checked }));
document.getElementById("chkMaShowHeaderOpen").addEventListener("change", (e) => sendChange({ action: "setMiniAppSetting", key: "showHeaderOnOpen", value: e.target.checked }));
document.getElementById("chkMaBlockPopups").addEventListener("change", (e) => sendChange({ action: "setMiniAppSetting", key: "blockPopups", value: e.target.checked }));
document.getElementById("chkMaBlockAds").addEventListener("change", (e) => sendChange({ action: "setMiniAppSetting", key: "blockAds", value: e.target.checked }));
document.getElementById("chkMaAutoSuspend").addEventListener("change", (e) => sendChange({ action: "setMiniAppSetting", key: "autoSuspend", value: e.target.checked }));
document.getElementById("chkMaCloseOnX").addEventListener("change", (e) => sendChange({ action: "setMiniAppSetting", key: "closeOnX", value: e.target.checked }));
document.getElementById("btnRefreshMiniAppFavicons").addEventListener("click", () => {
  post({ action: "refreshMiniAppFavicons" });
  showToast(currentLang === "en" ? "✓ Refreshing all favicons..." : "✓ Đang làm mới toàn bộ Favicon...");
});

document.getElementById("btnOpenLockCenter").addEventListener("click", () => post({ action: "openLockCenter" }));
document.getElementById("btnPickLockCenterHk").addEventListener("click", () => startInlineHotkey("lockCenter"));
document.getElementById("chkLockKB").addEventListener("change", (e) => sendChange({ action: "setLockKeyboard", value: e.target.checked }));
document.getElementById("chkLockMouse").addEventListener("change", (e) => sendChange({ action: "setLockMouse", value: e.target.checked }));
document.getElementById("chkAlwaysToast").addEventListener("change", (e) => sendChange({ action: "setAlwaysShowLockToast", value: e.target.checked }));
document.getElementById("chkIdleLock").addEventListener("change", (e) => sendChange({ action: "setIdleLockEnabled", value: e.target.checked }));
document.getElementById("numIdleMins").addEventListener("change", (e) => sendChange({ action: "setIdleLockMinutes", value: Number(e.target.value) }));
document.getElementById("chkIdleShowDesktop").addEventListener("change", (e) => sendChange({ action: "setShowDesktopOnIdleLock", value: e.target.checked }));
document.getElementById("chkPreventSleep").addEventListener("change", (e) => { syncQuickTiles(); sendChange({ action: "setPreventSleep", value: e.target.checked }); });
document.getElementById("chkPreventScreen").addEventListener("change", (e) => sendChange({ action: "setPreventScreenOff", value: e.target.checked }));
document.getElementById("chkWinLogonOnly").addEventListener("change", (e) => sendChange({ action: "setWindowsLogonOnly", value: e.target.checked }));
document.getElementById("btnChangeUnlockCode").addEventListener("click", openUnlockCodeModal);

function openUnlockCodeModal() {
  const modal = document.getElementById("modalUnlockCode");
  const inpNew = document.getElementById("inpUnlockNew");
  const inpConf = document.getElementById("inpUnlockConfirm");
  const errEl = document.getElementById("errUnlockCode");
  if (!modal) return;
  inpNew.value = "";
  inpConf.value = "";
  errEl.textContent = "";
  modal.classList.remove("hidden");
  setTimeout(() => inpNew.focus(), 20);
}

function closeUnlockCodeModal() {
  const modal = document.getElementById("modalUnlockCode");
  if (modal) modal.classList.add("hidden");
}

function submitUnlockCodeModal() {
  const inpNew = document.getElementById("inpUnlockNew");
  const inpConf = document.getElementById("inpUnlockConfirm");
  const errEl = document.getElementById("errUnlockCode");
  const c1 = inpNew.value;
  const c2 = inpConf.value;
  if (c1.length < 3) {
    errEl.textContent = t("Unlock_ErrTooShort", currentLang === "en" ? "Unlock code must be at least 3 characters." : "Mã mở khóa phải có ít nhất 3 ký tự.");
    inpNew.focus();
    return;
  }
  if (c1 !== c2) {
    errEl.textContent = t("Unlock_ErrMismatch", currentLang === "en" ? "Confirmation code does not match." : "Mã nhập lại không khớp.");
    inpConf.value = "";
    inpConf.focus();
    return;
  }
  post({ action: "saveUnlockCode", code: c1 });
  closeUnlockCodeModal();
  showToast(t("Unlock_Success", currentLang === "en" ? "✓ Unlock code updated" : "✓ Đã cập nhật mã mở khóa"));
}

document.getElementById("btnCloseUnlockModal").addEventListener("click", closeUnlockCodeModal);
document.getElementById("btnCancelUnlockModal").addEventListener("click", closeUnlockCodeModal);
document.getElementById("btnSaveUnlockModal").addEventListener("click", submitUnlockCodeModal);
document.getElementById("inpUnlockConfirm").addEventListener("keydown", (e) => {
  if (e.key === "Enter") submitUnlockCodeModal();
});
document.getElementById("modalUnlockCode").addEventListener("click", (e) => {
  if (e.target.id === "modalUnlockCode") closeUnlockCodeModal();
});

// ========================================================
// MODAL: ỨNG DỤNG LOẠI TRỪ (EXCLUDED APPS)
// ========================================================
let currentExcludedContext = "Gesture";

function openExcludedModal(ctx) {
  currentExcludedContext = ctx || "Gesture";
  const modal = document.getElementById("modalExcludedApps");
  const titleEl = document.getElementById("excludedModalTitle");
  if (titleEl) {
    if (currentExcludedContext === "MoveResize") {
      titleEl.textContent = currentLang === "en" ? "Excluded Apps (Move & Resize)" : "Ứng dụng loại trừ (Di chuyển & Đổi cỡ)";
    } else {
      titleEl.textContent = t("Ex_Title", currentLang === "en" ? "Excluded Applications" : "Ứng dụng loại trừ");
    }
  }
  document.getElementById("inpManualExcluded").value = "";
  modal.classList.remove("hidden");
  post({ action: "getExcludedAppsData", context: currentExcludedContext });
}

function closeExcludedModal() {
  document.getElementById("modalExcludedApps")?.classList.add("hidden");
}

function renderExcludedAppsData(data) {
  const sel = document.getElementById("selRunningApps");
  const list = document.getElementById("excludedAppsList");
  if (!sel || !list) return;

  const running = Array.isArray(data.running) ? data.running : [];
  sel.innerHTML = "";
  if (running.length === 0) {
    const opt = document.createElement("option");
    opt.value = "";
    opt.textContent = currentLang === "en" ? "(No running apps found)" : "(Không tìm thấy ứng dụng đang chạy)";
    sel.appendChild(opt);
  } else {
    running.forEach(item => {
      const opt = document.createElement("option");
      opt.value = item.proc;
      opt.textContent = item.display || item.proc;
      sel.appendChild(opt);
    });
  }

  const excluded = Array.isArray(data.excluded) ? data.excluded : [];
  list.innerHTML = "";
  if (excluded.length === 0) {
    const tr = document.createElement("tr");
    const td = document.createElement("td");
    td.colSpan = 3;
    td.className = "row-sub";
    td.style.padding = "14px 10px";
    td.style.textAlign = "center";
    td.textContent = currentLang === "en" ? "No excluded applications yet." : "Chưa có ứng dụng nào trong danh sách loại trừ.";
    tr.appendChild(td);
    list.appendChild(tr);
    return;
  }
  excluded.forEach((proc, idx) => {
    const tr = document.createElement("tr");

    const tdNum = document.createElement("td");
    tdNum.className = "col-num";
    tdNum.textContent = String(idx + 1);

    const tdProc = document.createElement("td");
    tdProc.className = "cell-ellipsis";
    tdProc.textContent = proc;

    const tdAct = document.createElement("td");
    tdAct.className = "col-act";
    const btn = document.createElement("button");
    btn.type = "button";
    btn.className = "btn btn-xs";
    btn.textContent = currentLang === "en" ? "Remove" : "Xóa";
    btn.addEventListener("click", () => {
      post({ action: "removeExcludedApp", context: currentExcludedContext, proc });
    });
    tdAct.appendChild(btn);

    tr.appendChild(tdNum);
    tr.appendChild(tdProc);
    tr.appendChild(tdAct);
    list.appendChild(tr);
  });
}

document.getElementById("btnCloseExcludedModal").addEventListener("click", closeExcludedModal);
document.getElementById("modalExcludedApps").addEventListener("click", (e) => {
  if (e.target.id === "modalExcludedApps") closeExcludedModal();
});
document.getElementById("btnRefreshRunningApps").addEventListener("click", () => {
  post({ action: "refreshRunningApps", context: currentExcludedContext });
});
document.getElementById("btnAddRunningApp").addEventListener("click", () => {
  const proc = document.getElementById("selRunningApps").value;
  if (proc) post({ action: "addExcludedApp", context: currentExcludedContext, proc });
});
document.getElementById("btnAddManualExcluded").addEventListener("click", () => {
  const inp = document.getElementById("inpManualExcluded");
  const proc = (inp.value || "").trim();
  if (!proc) return;
  post({ action: "addExcludedApp", context: currentExcludedContext, proc });
  inp.value = "";
});
document.getElementById("inpManualExcluded").addEventListener("keydown", (e) => {
  if (e.key === "Enter") document.getElementById("btnAddManualExcluded").click();
});
document.getElementById("btnBrowseExcluded").addEventListener("click", () => {
  post({ action: "browseExcludedApp", context: currentExcludedContext });
});

// ========================================================
// MODAL: POPUP BLOCKER
// ========================================================
let popupEditIndex = 0;
let popupLastData = { rules: [], logs: [], blockedCount: 0, activeRuleCount: 0 };

function openPopupModal() {
  const modal = document.getElementById("modalPopupBlocker");
  if (!modal) return;
  switchPopupModalView("rules");
  modal.classList.remove("hidden");
  post({ action: "getPopupBlockerData" });
}

function closePopupModal() {
  document.getElementById("modalPopupBlocker")?.classList.add("hidden");
}

function switchPopupModalView(view) {
  const paneRules = document.getElementById("pmPaneRules");
  const paneLogs = document.getElementById("pmPaneLogs");
  if (paneRules) paneRules.classList.toggle("hidden", view !== "rules");
  if (paneLogs) paneLogs.classList.toggle("hidden", view !== "logs");
  document.querySelectorAll("#popupModalTabs .modal-tab-btn").forEach(b => {
    b.classList.toggle("active", b.dataset.pmtab === view);
  });
}

function closePopupRuleEditor() {
  document.getElementById("modalPopupRuleEditor")?.classList.add("hidden");
}

function renderPopupBlockerData(data) {
  popupLastData = data || popupLastData;
  const stats = document.getElementById("popupModalStats");
  if (stats) {
    const rCnt = data.activeRuleCount ?? 0;
    const bCnt = data.blockedCount ?? 0;
    stats.textContent = currentLang === "en"
      ? `${rCnt} active rules • ${bCnt} blocked`
      : `${rCnt} quy tắc bật • Đã chặn ${bCnt}`;
  }

  const rulesList = document.getElementById("popupRulesList");
  if (rulesList) {
    rulesList.innerHTML = "";
    const rules = Array.isArray(data.rules) ? data.rules : [];
    if (rules.length === 0) {
      const tr = document.createElement("tr");
      const td = document.createElement("td");
      td.colSpan = 5;
      td.className = "row-sub";
      td.style.padding = "14px 10px";
      td.style.textAlign = "center";
      td.textContent = currentLang === "en" ? "No rules yet." : "Chưa có quy tắc nào.";
      tr.appendChild(td);
      rulesList.appendChild(tr);
    } else {
      rules.forEach((r, i) => {
        const idx = i + 1;
        const tr = document.createElement("tr");

        const tdChk = document.createElement("td");
        tdChk.className = "col-chk";
        const chk = document.createElement("input");
        chk.type = "checkbox";
        chk.checked = !!r.enabled;
        chk.addEventListener("change", () => post({ action: "togglePopupRule", index: idx }));
        tdChk.appendChild(chk);

        const tdName = document.createElement("td");
        tdName.className = "cell-ellipsis";
        tdName.textContent = r.name || r.process;
        tdName.title = r.title || r.name || "";

        const tdProc = document.createElement("td");
        tdProc.className = "cell-ellipsis";
        tdProc.textContent = r.process || "";

        const tdActName = document.createElement("td");
        tdActName.textContent = r.action || "Close";

        const tdBtns = document.createElement("td");
        tdBtns.className = "col-act";
        const btnEdit = document.createElement("button");
        btnEdit.type = "button";
        btnEdit.className = "btn btn-xs";
        btnEdit.textContent = currentLang === "en" ? "Edit" : "Sửa";
        btnEdit.addEventListener("click", () => openPopupRuleEditor(idx, r));
        const btnDel = document.createElement("button");
        btnDel.type = "button";
        btnDel.className = "btn btn-xs";
        btnDel.style.marginLeft = "4px";
        btnDel.textContent = "✕";
        btnDel.addEventListener("click", () => post({ action: "deletePopupRule", index: idx }));
        tdBtns.appendChild(btnEdit);
        tdBtns.appendChild(btnDel);

        tr.appendChild(tdChk);
        tr.appendChild(tdName);
        tr.appendChild(tdProc);
        tr.appendChild(tdActName);
        tr.appendChild(tdBtns);
        rulesList.appendChild(tr);
      });
    }
  }

  const logsList = document.getElementById("popupLogsList");
  if (logsList) {
    logsList.innerHTML = "";
    const logs = Array.isArray(data.logs) ? data.logs : [];
    if (logs.length === 0) {
      const tr = document.createElement("tr");
      const td = document.createElement("td");
      td.colSpan = 4;
      td.className = "row-sub";
      td.style.padding = "14px 10px";
      td.style.textAlign = "center";
      td.textContent = currentLang === "en" ? "No blocked popups logged." : "Chưa có nhật ký chặn popup.";
      tr.appendChild(td);
      logsList.appendChild(tr);
    } else {
      logs.forEach(lg => {
        const tr = document.createElement("tr");
        const tdTime = document.createElement("td");
        tdTime.textContent = lg.time || "";
        const tdProc = document.createElement("td");
        tdProc.className = "cell-ellipsis";
        tdProc.textContent = lg.proc || "";
        const tdTitle = document.createElement("td");
        tdTitle.className = "cell-ellipsis";
        tdTitle.textContent = lg.title || "";
        tdTitle.title = lg.title || "";
        const tdAct = document.createElement("td");
        tdAct.textContent = lg.action || "";
        tr.appendChild(tdTime);
        tr.appendChild(tdProc);
        tr.appendChild(tdTitle);
        tr.appendChild(tdAct);
        logsList.appendChild(tr);
      });
    }
  }
}

function openPopupRuleEditor(idx, rule) {
  popupEditIndex = idx || 0;
  const r = rule || {};
  const titleEl = document.getElementById("pmEditorTitle");
  if (titleEl) {
    titleEl.textContent = popupEditIndex > 0
      ? (currentLang === "en" ? "Edit Rule" : "Sửa quy tắc")
      : (currentLang === "en" ? "Add Rule" : "Thêm quy tắc mới");
  }
  document.getElementById("pmEdName").value = r.name || "";
  document.getElementById("pmEdProc").value = r.process || "";
  document.getElementById("pmEdClass").value = r.class || "";
  document.getElementById("pmEdTitle").value = r.title || "";
  document.getElementById("pmEdText").value = r.text || "";
  document.getElementById("pmEdAction").value = r.action || "Close";
  document.getElementById("pmEdButton").value = r.button || "";
  document.getElementById("pmEdEnabled").checked = (r.enabled !== undefined) ? !!r.enabled : true;
  document.getElementById("pmEdError").textContent = "";
  syncPmEdButtonVisibility();
  document.getElementById("modalPopupRuleEditor")?.classList.remove("hidden");
  setTimeout(() => document.getElementById("pmEdName").focus(), 20);
}

function syncPmEdButtonVisibility() {
  const act = document.getElementById("pmEdAction").value;
  document.getElementById("pmEdBtnGroup").style.opacity = (act === "Click") ? "1" : "0.45";
  document.getElementById("pmEdButton").disabled = (act !== "Click");
}

function onPopupPickedWindow(msg) {
  const modal = document.getElementById("modalPopupBlocker");
  if (modal && modal.classList.contains("hidden")) {
    modal.classList.remove("hidden");
    post({ action: "getPopupBlockerData" });
  }
  if (!msg.data) {
    if (msg.mode === "web") document.getElementById("modalPopupRuleEditor")?.classList.remove("hidden");
    return;
  }
  const d = msg.data;
  if (msg.mode === "quick") {
    openPopupRuleEditor(0, {
      name: d.name || "",
      process: d.process || "",
      class: d.class || "",
      title: d.title || "",
      text: d.text || "",
      action: "Close",
      button: (Array.isArray(d.buttons) && d.buttons[0]) ? d.buttons[0] : "",
      enabled: true
    });
  } else {
    document.getElementById("pmEdProc").value = d.process || "";
    document.getElementById("pmEdClass").value = d.class || "";
    document.getElementById("pmEdTitle").value = d.title || "";
    if (!document.getElementById("pmEdName").value)
      document.getElementById("pmEdName").value = d.name || "";
    if (d.text) document.getElementById("pmEdText").value = d.text;
    if (Array.isArray(d.buttons) && d.buttons.length > 0 && !document.getElementById("pmEdButton").value)
      document.getElementById("pmEdButton").value = d.buttons[0];
    document.getElementById("modalPopupRuleEditor")?.classList.remove("hidden");
  }
}

document.getElementById("btnClosePopupModal").addEventListener("click", closePopupModal);
document.getElementById("modalPopupBlocker").addEventListener("click", (e) => {
  if (e.target.id === "modalPopupBlocker") closePopupModal();
});
document.getElementById("btnClosePmEditor").addEventListener("click", closePopupRuleEditor);
document.getElementById("modalPopupRuleEditor").addEventListener("click", (e) => {
  if (e.target.id === "modalPopupRuleEditor") closePopupRuleEditor();
});
document.querySelectorAll("#popupModalTabs .modal-tab-btn").forEach(btn => {
  btn.addEventListener("click", () => switchPopupModalView(btn.dataset.pmtab));
});
document.getElementById("btnPopupNewRule").addEventListener("click", () => openPopupRuleEditor(0, null));
document.getElementById("btnPopupPickWin").addEventListener("click", () => {
  popupEditIndex = 0;
  post({ action: "startPopupPickerWeb" });
});
document.getElementById("btnPopupResetDefaults").addEventListener("click", () => {
  post({ action: "resetPopupDefaults" });
  showToast();
});
document.getElementById("btnPopupClearLogs").addEventListener("click", () => {
  post({ action: "clearPopupLogs" });
});
document.getElementById("pmEdAction").addEventListener("change", syncPmEdButtonVisibility);
document.getElementById("btnPmEditorPick").addEventListener("click", () => post({ action: "startPopupPickerWeb" }));
document.getElementById("btnPmEditorCancel").addEventListener("click", closePopupRuleEditor);
document.getElementById("btnPmEditorSave").addEventListener("click", () => {
  const proc = (document.getElementById("pmEdProc").value || "").trim();
  if (!proc) {
    document.getElementById("pmEdError").textContent = currentLang === "en" ? "Process name (.exe) is required." : "Vui lòng nhập tên tiến trình (.exe).";
    document.getElementById("pmEdProc").focus();
    return;
  }
  post({
    action: "savePopupRule",
    index: popupEditIndex,
    name: document.getElementById("pmEdName").value.trim(),
    process: proc,
    class: document.getElementById("pmEdClass").value.trim(),
    title: document.getElementById("pmEdTitle").value.trim(),
    text: document.getElementById("pmEdText").value.trim(),
    ruleAction: document.getElementById("pmEdAction").value,
    button: document.getElementById("pmEdButton").value.trim(),
    enabled: document.getElementById("pmEdEnabled").checked
  });
  closePopupRuleEditor();
  showToast();
});
document.getElementById("chkAllowSpace").addEventListener("change", (e) => sendChange({ action: "setAllowSpace", value: e.target.checked }));
document.getElementById("chkAllowMedia").addEventListener("change", (e) => sendChange({ action: "setAllowMedia", value: e.target.checked }));
document.getElementById("chkAllowNav").addEventListener("change", (e) => sendChange({ action: "setAllowNav", value: e.target.checked }));
document.getElementById("chkAllowMouseMove").addEventListener("change", (e) => sendChange({ action: "setAllowMouseMove", value: e.target.checked }));
document.getElementById("chkAllowMouseWheel").addEventListener("change", (e) => sendChange({ action: "setAllowMouseWheel", value: e.target.checked }));

document.getElementById("btnCheckUpdate").addEventListener("click", () => post({ action: "checkUpdates" }));
document.getElementById("btnDonate").addEventListener("click", () => post({ action: "openExternal", url: "https://paypal.me/nguyentrian87" }));
document.getElementById("btnGithub").addEventListener("click", () => post({ action: "openExternal", url: "https://github.com/ngtrian/GestureMouse" }));
document.getElementById("btnEmail").addEventListener("click", () => post({ action: "openExternal", url: "mailto:nguyentrian87@gmail.com" }));
document.getElementById("btnClose")?.addEventListener("click", () => post({ action: "closeSettings" }));

post({ action: "ready" });
