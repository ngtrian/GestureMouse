// Cầu nối tương thích WebView2 -> Tauri v2 cho toàn bộ HTML/JS tái sử dụng từ ui/
(function () {
  const tauri = window.__TAURI__;
  if (!tauri || !tauri.core || !tauri.event) {
    return;
  }

  const listeners = new Set();
  const windowLabel =
    tauri.window && typeof tauri.window.getCurrentWindow === "function"
      ? tauri.window.getCurrentWindow().label
      : "main";

  // Đợi listener sẵn sàng trước khi gửi message (tránh mất gói `init` lúc mở app)
  const listenerReady = tauri.event
    .listen("host-message", (event) => {
      const wrapped = { data: event.payload };
      listeners.forEach((fn) => {
        try {
          fn(wrapped);
        } catch (err) {
          console.error("[gm-tauri-bridge] listener error:", err);
        }
      });
    })
    .catch((err) => {
      console.error("[gm-tauri-bridge] listen error:", err);
    });

  window.chrome = window.chrome || {};
  window.chrome.webview = {
    postMessage(payload) {
      listenerReady
        .then(() => tauri.core.invoke("handle_webview_message", { windowLabel, payload }))
        .catch((err) => {
          console.error("[gm-tauri-bridge] invoke error:", err);
        });
    },
    addEventListener(type, handler) {
      if (type === "message" && typeof handler === "function") {
        listeners.add(handler);
      }
    },
    removeEventListener(type, handler) {
      if (type === "message") {
        listeners.delete(handler);
      }
    },
  };
})();
