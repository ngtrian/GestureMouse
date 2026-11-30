const post = (obj) => window.chrome?.webview?.postMessage(obj);
let strings = {};
let currentTab = "general";
let currentLang = "vi";
let toastTimer = null;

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

function showToast(msg) {
  const el = document.getElementById("saveToast");
  if (!el) return;
  el.textContent = msg || (currentLang === "en" ? "✓ Saved" : "✓ Đã lưu");
  el.classList.add("show");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.remove("show"), 1300);
}

function sendChange(obj) {
  post(obj);
  showToast();
}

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
    ["qtGesture", "chkGestureEnabled"],
    ["qtMr",      "chkMrEnabled"],
    ["qtAot",     "chkAotEnabled"],
    ["qtMic",     "chkMicEnabled"],
    ["qtPopup",   "chkPopupEnabled"],
    ["qtAws",     "chkAwsEnabled"]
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
  const [hKey, sKey] = tabMeta[tab];
  document.getElementById("pageTitle").textContent = t(hKey, document.getElementById("pageTitle").textContent);
  document.getElementById("pageSub").textContent = t(sKey, document.getElementById("pageSub").textContent);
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
      <h4>Quick Tips</h4>
      <ul>
        <li>In File Explorer, right-click gestures work when no files are selected. If files are selected, dragging performs normal file drag & drop.</li>
        <li>Double-click the tray icon to quickly open Settings.</li>
        <li>Single-click the tray icon to pause/resume gestures while gaming.</li>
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
      <h4>Mẹo sử dụng nhanh</h4>
      <ul>
        <li>Trong File Explorer, cử chỉ vẽ hoạt động khi bạn không chọn file nào. Nếu đang chọn file, thao tác kéo chuột sẽ là kéo thả file bình thường.</li>
        <li>Nhấp đúp chuột trái vào icon khay hệ thống để mở nhanh cửa sổ Cài đặt.</li>
        <li>Nhấp chuột trái 1 lần vào icon khay hệ thống để bật/tắt nhanh cử chỉ khi chơi game.</li>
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
  const setT = (id, txt) => { const el = document.getElementById(id); if (el) el.textContent = txt; };
  setT("quickTogglesTitle", isEn ? "Quick Controls" : "Điều khiển nhanh");
  setT("qtNameGesture", isEn ? "Scroll & Gestures" : "Cuộn & Cử chỉ");
  setT("qtSubGesture", isEn ? "Right-drag scroll" : "Cuộn chuột phải");
  setT("qtSubAot", isEn ? "Pin windows" : "Ghim cửa sổ");
  setT("qtNamePopup", isEn ? "Popup Blocker" : "Chặn Popup");
  setT("qtSubPopup", isEn ? "Auto-close ads" : "Tự đóng popup");
  setT("qtSubAws", isEn ? "Same-app cycle" : "Chuyển cửa sổ");
  setT("lblTheme", isEn ? "Appearance (Theme)" : "Giao diện (Theme)");
  setT("optThemeSystem", isEn ? "Follow Windows" : "Theo Windows");
  setT("optThemeLight", isEn ? "Light" : "Sáng (Light)");
  setT("optThemeDark", isEn ? "Dark" : "Tối (Dark)");

  applyAboutLang();
  applyTab(currentTab);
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
    document.getElementById("brandVer").textContent = "v" + st.appVersion;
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

  document.getElementById("chkLockKB").checked = !!st.lockKeyboard;
  document.getElementById("chkLockMouse").checked = !!st.lockMouse;
  document.getElementById("chkAlwaysToast").checked = !!st.alwaysShowLockToast;
  document.getElementById("chkIdleLock").checked = !!st.idleLockEnabled;
  document.getElementById("numIdleMins").value = st.idleLockMinutes ?? 5;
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
  if (msg && msg.type === "init") applyState(msg);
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
  } else if (e.key === "Escape" && document.activeElement === txtSearch && txtSearch.value) {
    e.stopPropagation();
    txtSearch.value = "";
    applySearch("");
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

document.querySelectorAll(".btn-clear-hk").forEach(btn => {
  btn.addEventListener("click", () => {
    sendChange({ action: "clearHotkey", id: btn.dataset.clearHk });
  });
});

[
  ["qtGesture", "chkGestureEnabled", "setGestureEnabled"],
  ["qtMr",      "chkMrEnabled",      "setMoveResizeEnabled"],
  ["qtAot",     "chkAotEnabled",     "setAotEnabled"],
  ["qtMic",     "chkMicEnabled",     "setMicEnabled"],
  ["qtPopup",   "chkPopupEnabled",   "setPopupEnabled"],
  ["qtAws",     "chkAwsEnabled",     "setAwsEnabled"]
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
document.getElementById("btnRunAdmin").addEventListener("click", () => post({ action: "runAsAdmin" }));
document.getElementById("chkGestureEnabled").addEventListener("change", (e) => { syncQuickTiles(); sendChange({ action: "setGestureEnabled", value: e.target.checked }); });
document.querySelectorAll('input[name="scrollStyle"]').forEach(r => {
  r.addEventListener("change", (e) => {
    document.getElementById("cardStyle1").classList.toggle("selected", e.target.value === "1");
    document.getElementById("cardStyle2").classList.toggle("selected", e.target.value === "2");
    sendChange({ action: "setScrollStyle", value: Number(e.target.value) });
  });
});
document.getElementById("btnExcludedApps").addEventListener("click", () => post({ action: "openExcludedApps" }));
document.getElementById("chkMrEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); syncQuickTiles(); sendChange({ action: "setMoveResizeEnabled", value: e.target.checked }); });
document.getElementById("selMrMod").addEventListener("change", (e) => sendChange({ action: "setMoveResizeModifier", value: e.target.value }));
document.getElementById("chkMrGameMode").addEventListener("change", (e) => sendChange({ action: "setMoveResizeGameMode", value: e.target.checked }));
document.getElementById("chkMrOsd").addEventListener("change", (e) => sendChange({ action: "setMoveResizeOsd", value: e.target.checked }));
document.getElementById("btnMrExcluded").addEventListener("click", () => post({ action: "openMoveResizeExcluded" }));

document.getElementById("chkAotEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); syncQuickTiles(); sendChange({ action: "setAotEnabled", value: e.target.checked }); });
document.getElementById("chkAotBorder").addEventListener("change", (e) => sendChange({ action: "setAotBorder", value: e.target.checked }));
document.getElementById("btnPickAotHk").addEventListener("click", () => post({ action: "pickAotHotkey" }));
document.getElementById("btnUnpinAll").addEventListener("click", () => post({ action: "unpinAllAot" }));

document.getElementById("chkWinMinEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); sendChange({ action: "setWinMinRestoreEnabled", value: e.target.checked }); });
document.getElementById("chkWinMinTrack").addEventListener("change", (e) => sendChange({ action: "setWinMinRestoreTrackManual", value: e.target.checked }));
document.getElementById("btnPickWinMinHk").addEventListener("click", () => post({ action: "pickWinMinimizeHotkey" }));
document.getElementById("btnPickWinRestHk").addEventListener("click", () => post({ action: "pickWinRestoreHotkey" }));

document.getElementById("chkAwsEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); syncQuickTiles(); sendChange({ action: "setAwsEnabled", value: e.target.checked }); });
document.getElementById("chkAwsPreview").addEventListener("change", (e) => sendChange({ action: "setAwsPreview", value: e.target.checked }));
document.getElementById("btnPickAwsFwd").addEventListener("click", () => post({ action: "pickAwsFwdHotkey" }));
document.getElementById("btnPickAwsBack").addEventListener("click", () => post({ action: "pickAwsBackHotkey" }));

document.getElementById("chkMicEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); syncQuickTiles(); sendChange({ action: "setMicEnabled", value: e.target.checked }); });
document.getElementById("btnPickMicToggle").addEventListener("click", () => post({ action: "pickMicToggleHotkey" }));
document.getElementById("btnPickMicPtt").addEventListener("click", () => post({ action: "pickMicPttHotkey" }));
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
document.getElementById("btnPickScreenOff").addEventListener("click", () => post({ action: "pickScreenOffHotkey" }));
document.getElementById("btnScreenOffNow").addEventListener("click", () => post({ action: "triggerScreenOff" }));

document.getElementById("chkPopupEnabled").addEventListener("change", (e) => { const c = e.target.closest(".card.expander"); if (c) delete c.dataset.manual; syncCardDisabledStates(true); syncQuickTiles(); sendChange({ action: "setPopupEnabled", value: e.target.checked }); });
document.getElementById("btnPickPopupHk").addEventListener("click", () => post({ action: "pickPopupHotkey" }));
document.getElementById("btnOpenPopupMgr").addEventListener("click", () => post({ action: "openPopupManager" }));

document.getElementById("btnOpenLockCenter").addEventListener("click", () => post({ action: "openLockCenter" }));
document.getElementById("chkLockKB").addEventListener("change", (e) => sendChange({ action: "setLockKeyboard", value: e.target.checked }));
document.getElementById("chkLockMouse").addEventListener("change", (e) => sendChange({ action: "setLockMouse", value: e.target.checked }));
document.getElementById("chkAlwaysToast").addEventListener("change", (e) => sendChange({ action: "setAlwaysShowLockToast", value: e.target.checked }));
document.getElementById("chkIdleLock").addEventListener("change", (e) => sendChange({ action: "setIdleLockEnabled", value: e.target.checked }));
document.getElementById("numIdleMins").addEventListener("change", (e) => sendChange({ action: "setIdleLockMinutes", value: Number(e.target.value) }));
document.getElementById("chkPreventSleep").addEventListener("change", (e) => sendChange({ action: "setPreventSleep", value: e.target.checked }));
document.getElementById("chkPreventScreen").addEventListener("change", (e) => sendChange({ action: "setPreventScreenOff", value: e.target.checked }));
document.getElementById("chkWinLogonOnly").addEventListener("change", (e) => sendChange({ action: "setWindowsLogonOnly", value: e.target.checked }));
document.getElementById("btnChangeUnlockCode").addEventListener("click", () => post({ action: "changeUnlockCode" }));
document.getElementById("chkAllowSpace").addEventListener("change", (e) => sendChange({ action: "setAllowSpace", value: e.target.checked }));
document.getElementById("chkAllowMedia").addEventListener("change", (e) => sendChange({ action: "setAllowMedia", value: e.target.checked }));
document.getElementById("chkAllowNav").addEventListener("change", (e) => sendChange({ action: "setAllowNav", value: e.target.checked }));
document.getElementById("chkAllowMouseMove").addEventListener("change", (e) => sendChange({ action: "setAllowMouseMove", value: e.target.checked }));
document.getElementById("chkAllowMouseWheel").addEventListener("change", (e) => sendChange({ action: "setAllowMouseWheel", value: e.target.checked }));

document.getElementById("btnCheckUpdate").addEventListener("click", () => post({ action: "checkUpdates" }));
document.getElementById("btnDonate").addEventListener("click", () => post({ action: "openExternal", url: "https://paypal.me/nguyentrian87" }));
document.getElementById("btnGithub").addEventListener("click", () => post({ action: "openExternal", url: "https://github.com/ngtrian/GestureMouse" }));
document.getElementById("btnEmail").addEventListener("click", () => post({ action: "openExternal", url: "mailto:nguyentrian87@gmail.com" }));
document.getElementById("btnClose").addEventListener("click", () => post({ action: "closeSettings" }));

post({ action: "ready" });
