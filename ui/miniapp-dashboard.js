(() => {
  const wv = window.chrome && window.chrome.webview;
  const post = (obj) => {
    if (wv) wv.postMessage(obj);
  };

  let state = { apps: [], strings: {}, lang: "vi" };

  const el = {
    title: document.getElementById("lblTitle"),
    btnToggleAdd: document.getElementById("btnToggleAdd"),
    lblAdd: document.getElementById("lblAdd"),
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
    appList: document.getElementById("appList")
  };

  const t = (key, fallback) => (state.strings && state.strings[key]) || fallback;

  function applyStrings() {
    el.title.textContent = t("MA_DashTitle", "Mini Apps");
    el.lblAdd.textContent = t("MA_Add", "Thêm");
    el.lblName.textContent = t("MA_FieldName", "Tên");
    el.lblUrl.textContent = t("MA_FieldUrl", "URL");
    el.lblMobileUA.textContent = t("MA_FieldMobileUA", "Giao diện điện thoại (Mobile UA)");
    el.btnCancelForm.textContent = t("MA_Cancel", "Hủy");
    el.btnSaveForm.textContent = el.editId.value ? t("MA_Save", "Lưu") : t("MA_SaveOpen", "Lưu & Mở");
  }

  function openForm(app) {
    if (app) {
      el.editId.value = app.id;
      el.inpName.value = app.name || "";
      el.inpUrl.value = app.url || "";
      el.chkMobileUA.checked = !!app.mobileUA;
    } else {
      el.editId.value = "";
      el.inpName.value = "";
      el.inpUrl.value = "";
      el.chkMobileUA.checked = true;
    }
    applyStrings();
    el.formPanel.classList.remove("hidden");
    el.inpUrl.focus();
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

  function renderList() {
    el.appList.innerHTML = "";
    if (!state.apps || state.apps.length === 0) {
      const empty = document.createElement("div");
      empty.className = "empty-state";
      empty.innerHTML =
        '<div class="empty-icon">📱</div>' +
        '<div class="empty-text">' + escapeHtml(t("MA_Empty", "Chưa có Mini App nào. Thêm trang web yêu thích để mở nhanh như ứng dụng di động.")) + "</div>" +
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
          openForm({ id: "", name: p.name, url: p.url, mobileUA: true });
        });
        presetsWrap.appendChild(chip);
      });
      el.appList.appendChild(empty);
      return;
    }

    state.apps.forEach((app) => {
      const card = document.createElement("div");
      card.className = "app-card";
      card.addEventListener("click", (e) => {
        if (e.target.closest(".card-btn")) return;
        post({ action: "open", id: app.id });
      });

      const iconWrap = document.createElement("div");
      iconWrap.className = "app-icon-wrap";
      const initial = (app.name || app.host || "?").charAt(0).toUpperCase();
      if (app.favicon) {
        const img = document.createElement("img");
        img.src = app.favicon;
        img.alt = "";
        img.onerror = () => {
          iconWrap.textContent = initial;
          if (app.isOpen) {
            const dot = document.createElement("span");
            dot.className = "status-dot";
            iconWrap.appendChild(dot);
          }
        };
        iconWrap.appendChild(img);
      } else {
        iconWrap.textContent = initial;
      }
      if (app.isOpen) {
        const dot = document.createElement("span");
        dot.className = "status-dot";
        iconWrap.appendChild(dot);
      }

      const info = document.createElement("div");
      info.className = "app-info";
      const nm = document.createElement("div");
      nm.className = "app-name";
      nm.textContent = app.name;
      const host = document.createElement("div");
      host.className = "app-host";
      host.textContent = app.host || app.url;
      info.appendChild(nm);
      info.appendChild(host);

      const actions = document.createElement("div");
      actions.className = "app-card-actions";

      const btnTray = document.createElement("button");
      btnTray.className = "card-btn" + (app.pinTray ? " active" : "");
      btnTray.title = t("MA_MenuPinTray", "Ghim System Tray");
      btnTray.textContent = "📥";
      btnTray.addEventListener("click", () => post({ action: "toggleTray", id: app.id }));

      const btnEdit = document.createElement("button");
      btnEdit.className = "card-btn";
      btnEdit.title = t("MA_Edit", "Sửa");
      btnEdit.textContent = "✎";
      btnEdit.addEventListener("click", () => openForm(app));

      const btnDel = document.createElement("button");
      btnDel.className = "card-btn danger";
      btnDel.title = t("MA_Delete", "Xóa");
      btnDel.textContent = "🗑";
      btnDel.addEventListener("click", () => post({ action: "delete", id: app.id }));

      actions.appendChild(btnTray);
      actions.appendChild(btnEdit);
      actions.appendChild(btnDel);

      card.appendChild(iconWrap);
      card.appendChild(info);
      card.appendChild(actions);
      el.appList.appendChild(card);
    });
  }

  function escapeHtml(str) {
    return String(str)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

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

  if (wv) {
    wv.addEventListener("message", (event) => {
      const data = event.data;
      if (!data || data.type !== "state") return;
      state = data;
      applyStrings();
      renderList();
    });
  }

  post({ action: "ready" });
})();
