(() => {
  const wv = window.chrome && window.chrome.webview;
  const post = (obj) => {
    if (wv) wv.postMessage(obj);
  };

  let state = { apps: [], strings: {}, lang: "vi" };
  let activeMenuApp = null;

  const el = {
    inpOmni: document.getElementById("inpOmni"),
    btnClearOmni: document.getElementById("btnClearOmni"),
    btnToggleAdd: document.getElementById("btnToggleAdd"),
    btnCloseDash: document.getElementById("btnCloseDash"),
    formPanel: document.getElementById("formPanel"),
    editId: document.getElementById("editId"),
    lblName: document.getElementById("lblName"),
    inpName: document.getElementById("inpName"),
    lblUrl: document.getElementById("lblUrl"),
    inpUrl: document.getElementById("inpUrl"),
    chkMobileUA: document.getElementById("chkMobileUA"),
    lblMobileUA: document.getElementById("lblMobileUA"),
    btnCancelForm: document.getElementById("btnCancelForm"),
    btnSaveForm: document.getElementById("btnSaveForm"),
    appGrid: document.getElementById("appGrid"),
    recentList: document.getElementById("recentList"),
    tileMenu: document.getElementById("tileMenu"),
    tmOpen: document.getElementById("tmOpen"),
    tmTray: document.getElementById("tmTray"),
    tmEdit: document.getElementById("tmEdit"),
    tmDelete: document.getElementById("tmDelete")
  };

  const t = (key, fallback) => (state.strings && state.strings[key]) || fallback;

  function applyStrings() {
    el.inpOmni.placeholder = t("MA_OmniPlaceholder", "Nhập URL hoặc tìm Mini App...");
    el.lblName.textContent = t("MA_FieldName", "Tên");
    el.lblUrl.textContent = t("MA_FieldUrl", "URL");
    el.lblMobileUA.textContent = t("MA_FieldMobileUA", "Giao diện điện thoại");
    el.btnCancelForm.textContent = t("MA_Cancel", "Hủy");
    el.btnSaveForm.textContent = el.editId.value ? t("MA_Save", "Lưu") : t("MA_SaveOpen", "Lưu & Mở");
    el.tmEdit.textContent = t("MA_Edit", "Sửa");
    el.tmDelete.textContent = t("MA_Delete", "Xóa");
  }

  function looksLikeUrl(str) {
    const s = str.trim();
    if (!s || /\s/.test(s)) return false;
    return /^https?:\/\//i.test(s) || /^[a-z0-9-]+(\.[a-z0-9-]+)+/i.test(s);
  }

  function formatLastOpened(ahkts) {
    if (!ahkts || ahkts.length < 14) return "";
    const y = Number(ahkts.slice(0, 4));
    const m = Number(ahkts.slice(4, 6)) - 1;
    const d = Number(ahkts.slice(6, 8));
    const hh = Number(ahkts.slice(8, 10));
    const mm = Number(ahkts.slice(10, 12));
    const ss = Number(ahkts.slice(12, 14));
    const dt = new Date(y, m, d, hh, mm, ss);
    const diffSec = Math.max(0, Math.floor((Date.now() - dt.getTime()) / 1000));
    const isEn = state.lang === "en";
    if (diffSec < 90) return isEn ? "Just now" : "Vừa mở";
    const diffMin = Math.floor(diffSec / 60);
    if (diffMin < 60) return isEn ? diffMin + "m ago" : diffMin + " phút trước";
    const diffHr = Math.floor(diffMin / 60);
    if (diffHr < 24) return isEn ? diffHr + "h ago" : diffHr + " giờ trước";
    const diffDay = Math.floor(diffHr / 24);
    return isEn ? diffDay + " days ago" : diffDay + " ngày trước";
  }

  function openForm(app) {
    hideTileMenu();
    if (app) {
      el.editId.value = app.id;
      el.inpName.value = app.name || "";
      el.inpUrl.value = app.url || "";
      el.chkMobileUA.checked = !!app.mobileUA;
    } else {
      el.editId.value = "";
      el.inpName.value = "";
      el.inpUrl.value = looksLikeUrl(el.inpOmni.value) ? el.inpOmni.value.trim() : "";
      el.chkMobileUA.checked = true;
    }
    applyStrings();
    el.formPanel.classList.remove("hidden");
    (el.inpUrl.value ? el.inpName : el.inpUrl).focus();
  }

  function closeForm() {
    el.formPanel.classList.add("hidden");
    el.editId.value = "";
  }

  function submitForm() {
    const url = el.inpUrl.value.trim();
    if (!url) {
      el.inpUrl.focus();
      return;
    }
    const id = el.editId.value;
    const name = el.inpName.value.trim();
    post({
      action: "save",
      id,
      name,
      url,
      mobileUA: el.chkMobileUA.checked,
      openAfter: !id
    });
    closeForm();
  }

  function showTileMenu(app, clientX, clientY) {
    activeMenuApp = app;
    el.tmOpen.textContent = app.isOpen ? t("MA_MenuHide", "Ẩn") : t("MA_MenuOpen", "Mở");
    el.tmTray.textContent = app.pinTray ? t("MA_MenuUnpinTray", "Bỏ khỏi System Tray") : t("MA_MenuPinTray", "Thêm vào System Tray");
    el.tileMenu.classList.remove("hidden");

    const mw = el.tileMenu.offsetWidth || 160;
    const mh = el.tileMenu.offsetHeight || 140;
    const x = Math.min(clientX, window.innerWidth - mw - 8);
    const y = Math.min(clientY, window.innerHeight - mh - 8);
    el.tileMenu.style.left = Math.max(8, x) + "px";
    el.tileMenu.style.top = Math.max(8, y) + "px";
  }

  function hideTileMenu() {
    activeMenuApp = null;
    el.tileMenu.classList.add("hidden");
  }

  function renderGrid() {
    hideTileMenu();
    el.appGrid.innerHTML = "";
    el.recentList.innerHTML = "";

    const query = el.inpOmni.value.trim().toLowerCase();
    const filtered = (state.apps || []).filter((app) => {
      if (!query) return true;
      return (app.name || "").toLowerCase().includes(query) || (app.host || "").toLowerCase().includes(query);
    });

    if (filtered.length === 0) {
      const empty = document.createElement("div");
      empty.className = "empty-state";
      if (query && looksLikeUrl(query)) {
        empty.innerHTML =
          '<div class="empty-icon">🚀</div>' +
          '<div class="empty-text">' + escapeHtml(t("MA_OmniPressEnter", "Nhấn Enter để mở nhanh URL này thành Mini App")) + "</div>";
      } else {
        empty.innerHTML =
          '<div class="empty-icon">📱</div>' +
          '<div class="empty-text">' + escapeHtml(t("MA_Empty", "Chưa có Mini App nào. Nhập URL ở trên hoặc chọn nhanh bên dưới.")) + "</div>" +
          '<div class="presets"></div>';
        const presetsWrap = empty.querySelector(".presets");
        const presets = [
          { name: "YouTube", url: "https://m.youtube.com" },
          { name: "ChatGPT", url: "https://chatgpt.com" },
          { name: "Messenger", url: "https://www.messenger.com" }
        ];
        presets.forEach((p) => {
          const chip = document.createElement("button");
          chip.className = "preset-chip";
          chip.textContent = "+ " + p.name;
          chip.addEventListener("click", () => {
            post({ action: "save", id: "", name: p.name, url: p.url, mobileUA: true, openAfter: true });
          });
          presetsWrap.appendChild(chip);
        });
      }
      el.appGrid.appendChild(empty);
      return;
    }

    filtered.forEach((app) => {
      const tile = document.createElement("div");
      tile.className = "app-tile";
      tile.title = app.name;
      tile.addEventListener("click", (e) => {
        if (e.target.closest(".tile-more")) return;
        post({ action: "open", id: app.id });
      });
      tile.addEventListener("contextmenu", (e) => {
        e.preventDefault();
        showTileMenu(app, e.clientX, e.clientY);
      });

      const moreBtn = document.createElement("button");
      moreBtn.className = "tile-more";
      moreBtn.textContent = "⋯";
      moreBtn.addEventListener("click", (e) => {
        e.stopPropagation();
        const rect = moreBtn.getBoundingClientRect();
        showTileMenu(app, rect.right - 150, rect.bottom + 4);
      });

      const iconBox = document.createElement("div");
      iconBox.className = "tile-icon-box";
      const initial = (app.name || app.host || "?").charAt(0).toUpperCase();
      if (app.favicon) {
        const img = document.createElement("img");
        img.src = app.favicon;
        img.alt = "";
        img.onerror = () => {
          iconBox.textContent = initial;
          appendBadges(iconBox, app);
        };
        iconBox.appendChild(img);
      } else {
        iconBox.textContent = initial;
      }
      appendBadges(iconBox, app);

      const nameEl = document.createElement("div");
      nameEl.className = "tile-name";
      nameEl.textContent = app.name;

      tile.appendChild(moreBtn);
      tile.appendChild(iconBox);
      tile.appendChild(nameEl);
      el.appGrid.appendChild(tile);
    });

    // Danh sách mở gần đây bên dưới (giống mẫu)
    const recents = (state.apps || [])
      .filter((a) => a.lastOpened)
      .sort((a, b) => (b.lastOpened || "").localeCompare(a.lastOpened || ""))
      .slice(0, 5);

    recents.forEach((app) => {
      const card = document.createElement("div");
      card.className = "recent-card";
      card.addEventListener("click", () => post({ action: "open", id: app.id }));

      const rIcon = document.createElement("div");
      rIcon.className = "recent-icon";
      const initial = (app.name || app.host || "?").charAt(0).toUpperCase();
      if (app.favicon) {
        const img = document.createElement("img");
        img.src = app.favicon;
        img.alt = "";
        img.onerror = () => { rIcon.textContent = initial; };
        rIcon.appendChild(img);
      } else {
        rIcon.textContent = initial;
      }

      const rInfo = document.createElement("div");
      rInfo.className = "recent-info";
      const rName = document.createElement("div");
      rName.className = "recent-name";
      rName.textContent = app.name;
      const rTime = document.createElement("div");
      rTime.className = "recent-time";
      rTime.textContent = formatLastOpened(app.lastOpened);

      rInfo.appendChild(rName);
      rInfo.appendChild(rTime);
      card.appendChild(rIcon);
      card.appendChild(rInfo);
      el.recentList.appendChild(card);
    });
  }

  function appendBadges(iconBox, app) {
    if (app.isOpen) {
      const dot = document.createElement("span");
      dot.className = "status-dot";
      iconBox.appendChild(dot);
    }
    if (app.pinTray) {
      const badge = document.createElement("span");
      badge.className = "tray-badge";
      badge.textContent = "T";
      iconBox.appendChild(badge);
    }
  }

  function escapeHtml(str) {
    return String(str)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

  el.inpOmni.addEventListener("input", () => {
    el.btnClearOmni.classList.toggle("hidden", !el.inpOmni.value);
    renderGrid();
  });

  el.inpOmni.addEventListener("keydown", (e) => {
    if (e.key === "Enter") {
      const val = el.inpOmni.value.trim();
      if (looksLikeUrl(val)) {
        post({ action: "save", id: "", name: "", url: val, mobileUA: true, openAfter: true });
        el.inpOmni.value = "";
        el.btnClearOmni.classList.add("hidden");
      }
    } else if (e.key === "Escape") {
      post({ action: "hide" });
    }
  });

  el.btnClearOmni.addEventListener("click", () => {
    el.inpOmni.value = "";
    el.btnClearOmni.classList.add("hidden");
    renderGrid();
    el.inpOmni.focus();
  });

  el.btnToggleAdd.addEventListener("click", () => {
    if (el.formPanel.classList.contains("hidden")) openForm(null);
    else closeForm();
  });
  el.btnCloseDash.addEventListener("click", () => post({ action: "hide" }));
  el.btnCancelForm.addEventListener("click", closeForm);
  el.btnSaveForm.addEventListener("click", submitForm);
  el.inpUrl.addEventListener("keydown", (e) => {
    if (e.key === "Enter") submitForm();
  });
  el.inpName.addEventListener("keydown", (e) => {
    if (e.key === "Enter") submitForm();
  });

  el.tmOpen.addEventListener("click", () => {
    if (activeMenuApp) post({ action: "open", id: activeMenuApp.id });
    hideTileMenu();
  });
  el.tmTray.addEventListener("click", () => {
    if (activeMenuApp) post({ action: "toggleTray", id: activeMenuApp.id });
    hideTileMenu();
  });
  el.tmEdit.addEventListener("click", () => {
    if (activeMenuApp) openForm(activeMenuApp);
  });
  el.tmDelete.addEventListener("click", () => {
    if (activeMenuApp) post({ action: "delete", id: activeMenuApp.id });
    hideTileMenu();
  });

  document.addEventListener("click", (e) => {
    if (!e.target.closest("#tileMenu") && !e.target.closest(".tile-more")) {
      hideTileMenu();
    }
  });

  if (wv) {
    wv.addEventListener("message", (event) => {
      const data = event.data;
      if (!data || data.type !== "state") return;
      state = data;
      applyStrings();
      renderGrid();
    });
  }

  post({ action: "ready" });
})();
