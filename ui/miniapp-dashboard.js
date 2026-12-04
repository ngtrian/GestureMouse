(() => {
  const wv = window.chrome && window.chrome.webview;
  const post = (obj) => {
    if (wv) wv.postMessage(obj);
  };

  let state = { apps: [], settings: {}, strings: {}, lang: "vi" };
  let activeMenuApp = null;
  let deleteConfirmArmed = false;

  const el = {
    inpOmni: document.getElementById("inpOmni"),
    btnClearOmni: document.getElementById("btnClearOmni"),
    btnToggleAdd: document.getElementById("btnToggleAdd"),
    btnSettings: document.getElementById("btnSettings"),
    formPanel: document.getElementById("formPanel"),
    settingsPanel: document.getElementById("settingsPanel"),
    settingsTitle: document.getElementById("settingsTitle"),
    optAutoPinTray: document.getElementById("optAutoPinTray"),
    lblOptAutoPinTray: document.getElementById("lblOptAutoPinTray"),
    optDefaultMobile: document.getElementById("optDefaultMobile"),
    lblOptDefaultMobile: document.getElementById("lblOptDefaultMobile"),
    optAutoHideHeader: document.getElementById("optAutoHideHeader"),
    lblOptAutoHideHeader: document.getElementById("lblOptAutoHideHeader"),
    optShowHeaderOpen: document.getElementById("optShowHeaderOpen"),
    lblOptShowHeaderOpen: document.getElementById("lblOptShowHeaderOpen"),
    optBlockPopups: document.getElementById("optBlockPopups"),
    lblOptBlockPopups: document.getElementById("lblOptBlockPopups"),
    optCloseOnX: document.getElementById("optCloseOnX"),
    lblOptCloseOnX: document.getElementById("lblOptCloseOnX"),
    formTitle: document.getElementById("formTitle"),
    formError: document.getElementById("formError"),
    editId: document.getElementById("editId"),
    nameRow: document.getElementById("nameRow"),
    lblName: document.getElementById("lblName"),
    inpName: document.getElementById("inpName"),
    lblUrl: document.getElementById("lblUrl"),
    inpUrl: document.getElementById("inpUrl"),
    chkMobileUA: document.getElementById("chkMobileUA"),
    lblMobileUA: document.getElementById("lblMobileUA"),
    btnCancelForm: document.getElementById("btnCancelForm"),
    btnSaveForm: document.getElementById("btnSaveForm"),
    appCarouselWrap: document.getElementById("appCarouselWrap"),
    appGrid: document.getElementById("appGrid"),
    appNavRow: document.getElementById("appNavRow"),
    btnSlidePrev: document.getElementById("btnSlidePrev"),
    btnSlideNext: document.getElementById("btnSlideNext"),
    appDots: document.getElementById("appDots"),
    recentSection: document.getElementById("recentSection"),
    recentHeader: document.getElementById("recentHeader"),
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
    el.formTitle.textContent = el.editId.value
      ? t("MA_FormEditTitle", "Chỉnh sửa Mini App")
      : t("MA_FormAddTitle", "Thêm Mini App mới");
    el.lblName.textContent = t("MA_FieldName", "Tên");
    el.lblUrl.textContent = t("MA_FieldUrl", "URL");
    el.lblMobileUA.textContent = t("MA_FieldMobileUA", "Giao diện điện thoại");
    el.btnCancelForm.textContent = t("MA_Cancel", "Hủy");
    el.btnSaveForm.textContent = t("MA_Save", "Lưu");
    el.settingsTitle.textContent = t("MA_SettingsTitle", "Tùy chọn Mini Apps");
    el.lblOptAutoPinTray.textContent = t("MA_OptAutoPinTray", "Tự động ghim app mới vào System Tray");
    el.lblOptDefaultMobile.textContent = t("MA_OptDefaultMobile", "Mặc định dùng giao diện điện thoại");
    el.lblOptAutoHideHeader.textContent = t("MA_OptAutoHideHeader", "Tự động ẩn thanh tiêu đề khi cuộn xuống");
    el.lblOptShowHeaderOpen.textContent = t("MA_OptShowHeaderOpen", "Hiện thanh tiêu đề khi vừa mở app");
    el.lblOptBlockPopups.textContent = t("MA_OptBlockPopups", "Chặn mở cửa sổ popup");
    el.lblOptCloseOnX.textContent = t("MA_OptCloseOnX", "Nhấn nút X để đóng hẳn (thay vì ẩn)");
    el.recentHeader.textContent = t("MA_RecentTitle", "Mở gần đây");
    el.tmEdit.textContent = t("MA_Edit", "Sửa");
    if (!deleteConfirmArmed) {
      el.tmDelete.textContent = t("MA_Delete", "Xóa");
    }
  }

  function looksLikeUrl(str) {
    const s = str.trim();
    if (!s || /\s/.test(s)) return false;
    return /^https?:\/\//i.test(s) || /^localhost(:\d+)?(\/|$)/i.test(s) || /^[a-z0-9-]+(\.[a-z0-9-]+)+/i.test(s);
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

  function clearFormError() {
    el.formError.classList.add("hidden");
    el.formError.textContent = "";
    el.inpUrl.classList.remove("input-error");
  }

  function applySettings() {
    const s = state.settings || {};
    el.optAutoPinTray.checked = s.autoPinTray !== undefined ? !!s.autoPinTray : true;
    el.optDefaultMobile.checked = s.defaultMobileUA !== undefined ? !!s.defaultMobileUA : true;
    el.optAutoHideHeader.checked = s.autoHideHeader !== undefined ? !!s.autoHideHeader : true;
    el.optShowHeaderOpen.checked = s.showHeaderOnOpen !== undefined ? !!s.showHeaderOnOpen : true;
    el.optBlockPopups.checked = s.blockPopups !== undefined ? !!s.blockPopups : true;
    el.optCloseOnX.checked = !!s.closeOnX;
  }

  function closeSettings() {
    el.settingsPanel.classList.add("hidden");
    el.btnSettings.classList.remove("active");
  }

  function openForm(app) {
    hideTileMenu();
    closeSettings();
    clearFormError();
    if (app) {
      el.editId.value = app.id;
      el.nameRow.style.display = "flex";
      el.inpName.value = app.name || "";
      el.inpUrl.value = app.url || "";
      el.chkMobileUA.checked = !!app.mobileUA;
    } else {
      el.editId.value = "";
      el.nameRow.style.display = "none";
      el.inpName.value = "";
      el.inpUrl.value = looksLikeUrl(el.inpOmni.value) ? el.inpOmni.value.trim() : "";
      el.chkMobileUA.checked = state.settings && state.settings.defaultMobileUA !== undefined ? !!state.settings.defaultMobileUA : true;
    }
    applyStrings();
    el.formPanel.classList.remove("hidden");
    if (el.btnToggleAdd) el.btnToggleAdd.classList.add("active");
    (app && el.inpUrl.value ? el.inpName : el.inpUrl).focus();
  }

  function closeForm() {
    el.formPanel.classList.add("hidden");
    if (el.btnToggleAdd) el.btnToggleAdd.classList.remove("active");
    el.editId.value = "";
    clearFormError();
  }

  function submitForm() {
    const url = el.inpUrl.value.trim();
    if (!url || !looksLikeUrl(url)) {
      el.inpUrl.classList.add("input-error");
      el.formError.textContent = t("MA_UrlRequired", "Vui lòng nhập URL hợp lệ");
      el.formError.classList.remove("hidden");
      el.inpUrl.focus();
      return;
    }
    const id = el.editId.value;
    const name = id ? el.inpName.value.trim() : "";
    post({
      action: "save",
      id,
      name,
      url,
      mobileUA: el.chkMobileUA.checked,
      openAfter: false
    });
    closeForm();
  }

  function showTileMenu(app, clientX, clientY) {
    activeMenuApp = app;
    deleteConfirmArmed = false;
    el.tmDelete.classList.remove("confirming");
    el.tmDelete.textContent = t("MA_Delete", "Xóa");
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
    deleteConfirmArmed = false;
    el.tmDelete.classList.remove("confirming");
    el.tmDelete.textContent = t("MA_Delete", "Xóa");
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
      el.appNavRow.classList.add("hidden");
      el.appDots.innerHTML = "";
      el.recentSection.classList.add("hidden");
      const empty = document.createElement("div");
      empty.className = "empty-state";
      if (query && looksLikeUrl(query)) {
        empty.innerHTML =
          '<div class="empty-icon">🚀</div>' +
          '<div class="empty-text">' + escapeHtml(t("MA_OmniPressEnter", "Nhấn Enter để mở nhanh URL này thành Mini App")) + "</div>";
      } else if (query && (state.apps || []).length > 0) {
        empty.innerHTML =
          '<div class="empty-icon">🔍</div>' +
          '<div class="empty-text">' + escapeHtml(t("MA_SearchEmpty", "Không tìm thấy Mini App phù hợp.")) + "</div>" +
          '<button class="preset-chip btn-clear-search">' + escapeHtml(t("MA_ClearSearch", "Xóa tìm kiếm")) + "</button>";
        empty.querySelector(".btn-clear-search").addEventListener("click", () => {
          el.inpOmni.value = "";
          el.btnClearOmni.classList.add("hidden");
          renderGrid();
          el.inpOmni.focus();
        });
      } else {
        empty.innerHTML =
          '<div class="empty-icon">📱</div>' +
          '<div class="empty-text">' + escapeHtml(t("MA_Empty", "Chưa có Mini App nào. Nhập URL ở trên hoặc chọn nhanh bên dưới.")) + "</div>" +
          '<div class="presets"></div>';
        const presetsWrap = empty.querySelector(".presets");
        const presets = [
          { name: "YouTube", url: "https://www.youtube.com", mobileUA: false },
          { name: "ChatGPT", url: "https://chatgpt.com", mobileUA: true },
          { name: "Messenger", url: "https://www.messenger.com", mobileUA: true }
        ];
        presets.forEach((p) => {
          const chip = document.createElement("button");
          chip.className = "preset-chip";
          chip.textContent = "+ " + p.name;
          chip.addEventListener("click", () => {
            post({ action: "save", id: "", name: p.name, url: p.url, mobileUA: p.mobileUA, openAfter: false });
          });
          presetsWrap.appendChild(chip);
        });
      }
      el.appGrid.appendChild(empty);
      return;
    }

    const pageSize = 8;
    const totalPages = Math.ceil(filtered.length / pageSize);
    for (let p = 0; p < totalPages; p++) {
      const pageEl = document.createElement("div");
      pageEl.className = "app-slide-page";
      filtered.slice(p * pageSize, (p + 1) * pageSize).forEach((app) => {
        const tile = document.createElement("div");
        tile.className = "app-tile" + (app.isOpen ? " is-open" : "");
        tile.title = app.name + (app.host ? " (" + app.host + ")" : "");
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
        pageEl.appendChild(tile);
      });
      el.appGrid.appendChild(pageEl);
    }

    el.appDots.innerHTML = "";
    el.appNavRow.classList.toggle("hidden", totalPages <= 1);
    if (totalPages > 1) {
      for (let p = 0; p < totalPages; p++) {
        const dot = document.createElement("button");
        dot.className = "app-dot" + (p === 0 ? " active" : "");
        dot.addEventListener("click", () => goToSlide(p));
        el.appDots.appendChild(dot);
      }
    }
    el.appGrid.scrollLeft = 0;
    updateSlideNav();

    // Danh sách mở gần đây bên dưới (gọn để xem được nhiều hơn)
    const recents = query
      ? []
      : (state.apps || [])
          .filter((a) => a.lastOpened)
          .sort((a, b) => (b.lastOpened || "").localeCompare(a.lastOpened || ""))
          .slice(0, 8);

    el.recentSection.classList.toggle("hidden", recents.length === 0);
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
      if (app.isOpen) {
        const statusEl = document.createElement("span");
        statusEl.className = "recent-status";
        statusEl.textContent = t("MA_StatusOpen", "Đang mở");
        card.appendChild(statusEl);
      }
      el.recentList.appendChild(card);
    });
  }

  function appendBadges(iconBox, app) {
    if (app.isOpen) {
      const dot = document.createElement("span");
      dot.className = "status-dot";
      dot.title = t("MA_StatusOpen", "Đang mở");
      iconBox.appendChild(dot);
    }
    if (app.pinTray) {
      const badge = document.createElement("span");
      badge.className = "tray-badge";
      badge.title = "System Tray";
      badge.innerHTML = '<svg width="9" height="9" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="14" rx="2"/><line x1="3" y1="14" x2="21" y2="14"/></svg>';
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
        const useMobile = state.settings && state.settings.defaultMobileUA !== undefined ? !!state.settings.defaultMobileUA : true;
        post({ action: "save", id: "", name: "", url: val, mobileUA: useMobile, openAfter: false });
        el.inpOmni.value = "";
        el.btnClearOmni.classList.add("hidden");
      }
    }
  });

  document.addEventListener("keydown", (e) => {
    if (e.key !== "Escape") return;
    if (!el.tileMenu.classList.contains("hidden")) {
      hideTileMenu();
    } else if (!el.formPanel.classList.contains("hidden")) {
      closeForm();
    } else if (!el.settingsPanel.classList.contains("hidden")) {
      closeSettings();
    } else if (el.inpOmni.value) {
      el.inpOmni.value = "";
      el.btnClearOmni.classList.add("hidden");
      renderGrid();
    } else {
      post({ action: "hide" });
    }
  });

  el.inpUrl.addEventListener("input", clearFormError);

  el.btnClearOmni.addEventListener("click", () => {
    el.inpOmni.value = "";
    el.btnClearOmni.classList.add("hidden");
    renderGrid();
    el.inpOmni.focus();
  });

  if (el.btnToggleAdd) {
    el.btnToggleAdd.addEventListener("click", () => {
      if (el.formPanel.classList.contains("hidden")) openForm(null);
      else closeForm();
    });
  }
  el.btnSettings.addEventListener("click", () => {
    if (el.settingsPanel.classList.contains("hidden")) {
      closeForm();
      hideTileMenu();
      applySettings();
      el.settingsPanel.classList.remove("hidden");
      el.btnSettings.classList.add("active");
    } else {
      closeSettings();
    }
  });
  function pushSettings() {
    post({
      action: "saveSettings",
      autoPinTray: el.optAutoPinTray.checked,
      defaultMobileUA: el.optDefaultMobile.checked,
      autoHideHeader: el.optAutoHideHeader.checked,
      showHeaderOnOpen: el.optShowHeaderOpen.checked,
      blockPopups: el.optBlockPopups.checked,
      closeOnX: el.optCloseOnX.checked
    });
  }
  el.optAutoPinTray.addEventListener("change", pushSettings);
  el.optDefaultMobile.addEventListener("change", pushSettings);
  el.optAutoHideHeader.addEventListener("change", pushSettings);
  el.optShowHeaderOpen.addEventListener("change", pushSettings);
  el.optBlockPopups.addEventListener("change", pushSettings);
  el.optCloseOnX.addEventListener("change", pushSettings);

  let currentSlide = 0;
  let lastWheelSlideTs = 0;
  function getTotalSlides() {
    return el.appGrid.querySelectorAll(".app-slide-page").length || 1;
  }
  function updateSlideNav() {
    const total = getTotalSlides();
    el.btnSlidePrev.disabled = currentSlide <= 0;
    el.btnSlideNext.disabled = currentSlide >= total - 1;
    el.appDots.querySelectorAll(".app-dot").forEach((d, i) => d.classList.toggle("active", i === currentSlide));
  }
  function goToSlide(idx) {
    const total = getTotalSlides();
    currentSlide = Math.max(0, Math.min(total - 1, idx));
    const w = el.appGrid.clientWidth || 1;
    el.appGrid.scrollTo({ left: currentSlide * w, behavior: "smooth" });
    updateSlideNav();
  }
  el.btnSlidePrev.addEventListener("click", () => goToSlide(currentSlide - 1));
  el.btnSlideNext.addEventListener("click", () => goToSlide(currentSlide + 1));
  el.appGrid.addEventListener("scroll", () => {
    const w = el.appGrid.clientWidth || 1;
    currentSlide = Math.round(el.appGrid.scrollLeft / w);
    updateSlideNav();
  });
  el.appCarouselWrap.addEventListener("wheel", (e) => {
    if (getTotalSlides() <= 1) return;
    e.preventDefault();
    const now = Date.now();
    if (now - lastWheelSlideTs < 180) return;
    lastWheelSlideTs = now;
    const delta = Math.abs(e.deltaY) >= Math.abs(e.deltaX) ? e.deltaY : e.deltaX;
    if (delta > 0) goToSlide(currentSlide + 1);
    else if (delta < 0) goToSlide(currentSlide - 1);
  }, { passive: false });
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
    if (!activeMenuApp) return;
    if (!deleteConfirmArmed) {
      deleteConfirmArmed = true;
      el.tmDelete.classList.add("confirming");
      el.tmDelete.textContent = t("MA_DeleteConfirm", "Xác nhận xóa?");
      return;
    }
    post({ action: "delete", id: activeMenuApp.id });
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
      if (!data) return;
      if (data.type === "dashHidden") {
        hideTileMenu();
        closeForm();
        closeSettings();
        return;
      }
      if (data.type !== "state") return;
      state = data;
      document.documentElement.classList.toggle("dark", data.theme === "dark");
      applyStrings();
      applySettings();
      renderGrid();
    });
  }

  post({ action: "ready" });
})();
