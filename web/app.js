const STORAGE_KEY = "colek.web.config.v1";
const LOG_STORAGE_KEY = "colek.web.logs.v1";

const el = (id) => document.getElementById(id);

const setupSection = el("setupSection");
const mainSection = el("mainSection");
const openSettingsBtn = el("openSettingsBtn");
const roomInput = el("roomInput");
const nameInput = el("nameInput");
const serverInput = el("serverInput");
const generateCodeBtn = el("generateCodeBtn");
const saveSetupBtn = el("saveSetupBtn");
const cancelSetupBtn = el("cancelSetupBtn");

const statusDot = el("statusDot");
const statusTitle = el("statusTitle");
const statusDetail = el("statusDetail");
const roomBadge = el("roomBadge");
const copyCodeBtn = el("copyCodeBtn");

const messageInput = el("messageInput");
const normalPokeBtn = el("normalPokeBtn");
const urgentPokeBtn = el("urgentPokeBtn");
const sendFeedback = el("sendFeedback");
const logList = el("logList");
const clearLogBtn = el("clearLogBtn");

let config = loadConfig();
let logs = loadLogs();
let statusSocket = null;
let reconnectTimer = null;
let statusCheckTimer = null;
let lastHeartbeatTime = 0;
let lastHeartbeatText = "";
const seenStatusIds = new Set();

function normalizeCode(raw) {
  return (raw || "")
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9\-_]/g, "");
}

function generateRandomCode() {
  const chars = "abcdefghjkmnpqrstuvwxyz23456789";
  let out = "colek-";
  for (let i = 0; i < 10; i++) {
    out += chars[Math.floor(Math.random() * chars.length)];
  }
  return out;
}

function loadConfig() {
  const params = new URLSearchParams(window.location.search);
  const queryRoom = normalizeCode(params.get("room"));
  try {
    const saved = JSON.parse(localStorage.getItem(STORAGE_KEY) || "null");
    if (saved && saved.roomCode) {
      if (queryRoom.length >= 6) saved.roomCode = queryRoom;
      return saved;
    }
  } catch (_) {}
  return {
    roomCode: queryRoom.length >= 6 ? queryRoom : "",
    displayName: "Sayang",
    serverURL: "https://ntfy.sh"
  };
}

function saveConfig(next) {
  config = next;
  localStorage.setItem(STORAGE_KEY, JSON.stringify(next));
}

function loadLogs() {
  try {
    return JSON.parse(localStorage.getItem(LOG_STORAGE_KEY) || "[]");
  } catch (_) {
    return [];
  }
}

function saveLogs() {
  logs = logs.slice(0, 25);
  localStorage.setItem(LOG_STORAGE_KEY, JSON.stringify(logs));
}

function isConfigValid(cfg) {
  return normalizeCode(cfg.roomCode).length >= 6;
}

function getBaseURL() {
  const raw = (config.serverURL || "https://ntfy.sh").trim().replace(/\/+$/, "");
  return raw || "https://ntfy.sh";
}

function pokeTopic() {
  return `colekapp-${normalizeCode(config.roomCode)}-poke`;
}

function statusTopic() {
  return `colekapp-${normalizeCode(config.roomCode)}-status`;
}

function showSetup(allowCancel) {
  roomInput.value = config.roomCode || "";
  nameInput.value = config.displayName || "Sayang";
  serverInput.value = config.serverURL || "https://ntfy.sh";
  cancelSetupBtn.classList.toggle("hidden", !allowCancel);
  setupSection.classList.remove("hidden");
  mainSection.classList.add("hidden");
}

function showMain() {
  setupSection.classList.add("hidden");
  mainSection.classList.remove("hidden");
  roomBadge.textContent = normalizeCode(config.roomCode);
  renderLogs();
  connectStatusSocket();
}

function renderStatus() {
  if (!lastHeartbeatTime) {
    statusDot.className = "dot dot-gray";
    statusTitle.textContent = "Menunggu sinyal iPhone...";
    statusDetail.innerHTML = `Kode ruang: <strong>${escapeHtml(normalizeCode(config.roomCode))}</strong>`;
    return;
  }

  const ageSec = Math.floor((Date.now() - lastHeartbeatTime) / 1000);
  if (ageSec <= 75) {
    if (lastHeartbeatText.includes("terjeda")) {
      statusDot.className = "dot dot-yellow";
      statusTitle.textContent = "Standby iPhone Terjeda";
      statusDetail.textContent = "Suruh buka aplikasi Colek sekali lagi biar nyala lagi.";
    } else {
      statusDot.className = "dot dot-green";
      statusTitle.textContent = "iPhone Dia Siap Dicolek!";
      statusDetail.textContent = `${lastHeartbeatText} • aktif baru saja`;
    }
  } else {
    const mins = Math.max(1, Math.floor(ageSec / 60));
    statusDot.className = "dot dot-red";
    statusTitle.textContent = "Sinyal iPhone Sedang Mati";
    statusDetail.textContent = `Terakhir aktif ${mins} menit lalu (${lastHeartbeatText || "offline"})`;
  }
}

function connectStatusSocket() {
  if (statusSocket) {
    statusSocket.close();
    statusSocket = null;
  }
  clearTimeout(reconnectTimer);
  clearInterval(statusCheckTimer);

  if (!isConfigValid(config)) return;

  const wsBase = getBaseURL().replace(/^http/, "ws");
  const wsUrl = `${wsBase}/${statusTopic()}/ws?since=10m`;

  const ws = new WebSocket(wsUrl);
  statusSocket = ws;

  ws.onmessage = (event) => {
    try {
      const frame = JSON.parse(event.data);
      if (frame.event !== "message" || !frame.message) return;
      const payload = JSON.parse(frame.message);
      if (payload.sender !== "ios") return;

      if (payload.kind === "heartbeat") {
        const msgTime = (payload.timestamp || 0) * 1000;
        if (msgTime > lastHeartbeatTime) {
          lastHeartbeatTime = msgTime;
          lastHeartbeatText = payload.text || "Online";
          renderStatus();
        }
        return;
      }

      if (seenStatusIds.has(payload.id)) return;
      seenStatusIds.add(payload.id);

      if (payload.kind === "ack") {
        const target = logs.find((item) => item.id === payload.text);
        if (target) {
          target.status = "✅ Masuk di iPhone dia!";
          saveLogs();
          renderLogs();
          sendFeedback.textContent = "✅ Colek sudah bunyi di iPhone dia!";
        }
      } else if (payload.kind === "reply") {
        const ageMs = Date.now() - (payload.timestamp || 0) * 1000;
        logs.unshift({
          id: payload.id,
          title: `💬 ${payload.senderName || "Dia"}: ${payload.text}`,
          status: "Balasan dari iPhone",
          time: (payload.timestamp || Date.now() / 1000) * 1000
        });
        saveLogs();
        renderLogs();
        if (ageMs < 120000 && navigator.vibrate) {
          navigator.vibrate([100, 60, 100]);
        }
      }
    } catch (_) {}
  };

  ws.onclose = () => {
    if (statusSocket === ws) {
      reconnectTimer = setTimeout(connectStatusSocket, 4000);
    }
  };

  statusCheckTimer = setInterval(renderStatus, 10000);
  renderStatus();
}

async function sendPoke(kind, customText) {
  if (!isConfigValid(config)) {
    showSetup(false);
    return;
  }

  const text = (customText ?? messageInput.value).trim() || (
    kind === "urgent" ? "COLEK DARURAT! Cek HP sekarang!" : "Colek! Cek WA ya 👋"
  );

  const id = (crypto && crypto.randomUUID)
    ? crypto.randomUUID()
    : `msg-${Date.now()}-${Math.random().toString(16).slice(2)}`;

  const payload = {
    id,
    kind,
    sender: "android",
    senderName: (config.displayName || "Sayang").trim() || "Sayang",
    text,
    timestamp: Math.floor(Date.now() / 1000)
  };

  sendFeedback.textContent = "Mengirim colek...";
  normalPokeBtn.disabled = true;
  urgentPokeBtn.disabled = true;

  try {
    const res = await fetch(`${getBaseURL()}/${pokeTopic()}`, {
      method: "POST",
      headers: { "Content-Type": "text/plain; charset=utf-8" },
      body: JSON.stringify(payload)
    });

    if (!res.ok) throw new Error(`HTTP ${res.status}`);

    logs.unshift({
      id,
      title: `${kind === "urgent" ? "🚨" : "👋"} ${text}`,
      status: "Terkirim ke server (menunggu HP dia...)",
      time: Date.now()
    });
    saveLogs();
    renderLogs();
    if (!customText) messageInput.value = "";
    sendFeedback.textContent = "Terkirim! Menunggu konfirmasi dari iPhone dia...";
    if (navigator.vibrate) navigator.vibrate(40);
  } catch (err) {
    sendFeedback.textContent = "Gagal kirim! Cek koneksi internet HP kamu.";
  } finally {
    normalPokeBtn.disabled = false;
    urgentPokeBtn.disabled = false;
  }
}

function renderLogs() {
  if (!logs.length) {
    logList.innerHTML = `<li class="empty-log">Belum ada colek terkirim.</li>`;
    return;
  }
  logList.innerHTML = logs.map((item) => {
    const timeStr = new Date(item.time).toLocaleTimeString("id-ID", {
      hour: "2-digit",
      minute: "2-digit"
    });
    return `
      <li class="log-item">
        <div>
          <div class="log-main">${escapeHtml(item.title)}</div>
          <div class="log-sub">${escapeHtml(item.status || "")}</div>
        </div>
        <span class="log-time">${timeStr}</span>
      </li>
    `;
  }).join("");
}

function escapeHtml(str) {
  return String(str)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

// Event Listeners
generateCodeBtn.addEventListener("click", () => {
  roomInput.value = generateRandomCode();
});

saveSetupBtn.addEventListener("click", () => {
  const code = normalizeCode(roomInput.value);
  if (code.length < 6) {
    alert("Kode ruang minimal 6 huruf/angka ya!");
    return;
  }
  saveConfig({
    roomCode: code,
    displayName: nameInput.value.trim() || "Sayang",
    serverURL: serverInput.value.trim() || "https://ntfy.sh"
  });
  lastHeartbeatTime = 0;
  showMain();
});

cancelSetupBtn.addEventListener("click", showMain);
openSettingsBtn.addEventListener("click", () => showSetup(isConfigValid(config)));

copyCodeBtn.addEventListener("click", async () => {
  const code = normalizeCode(config.roomCode);
  try {
    await navigator.clipboard.writeText(code);
    copyCodeBtn.textContent = "Tersalin ✓";
    setTimeout(() => { copyCodeBtn.textContent = "Salin Kode"; }, 1800);
  } catch (_) {
    prompt("Salin kode ruang ini:", code);
  }
});

document.querySelectorAll(".preset-chip").forEach((btn) => {
  btn.addEventListener("click", () => {
    sendPoke("poke", btn.dataset.msg);
  });
});

normalPokeBtn.addEventListener("click", () => sendPoke("poke"));
urgentPokeBtn.addEventListener("click", () => sendPoke("urgent"));

messageInput.addEventListener("keydown", (e) => {
  if (e.key === "Enter") {
    e.preventDefault();
    sendPoke("poke");
  }
});

clearLogBtn.addEventListener("click", () => {
  logs = [];
  saveLogs();
  renderLogs();
});

if ("serviceWorker" in navigator) {
  navigator.serviceWorker.register("./sw.js").catch(() => {});
}

if (isConfigValid(config)) {
  showMain();
} else {
  showSetup(false);
}
