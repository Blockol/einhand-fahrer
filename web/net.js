// Raum über WebRTC (PeerJS). Der Host rechnet das Spiel, Gäste schicken ihre Hand und bekommen den Stand.
(() => {
  const PREFIX = "one-hand-car-dev-1-";
  const LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  const MAX_PLAYERS = 4, TIMEOUT = 10000;
  let peer = null, isHost = false, ready = false, timer = 0;
  let conns = new Map(), events = [], latest = new Map(), count = 0;
  const tx = (c, m) => { if (c.open) c.send(m); };
  const emit = (e) => events.push(JSON.stringify(e));
  // Zweite, schnelle Leitung für Bewegungen: verlorene Pakete werden nicht nachgeschickt und halten nichts auf.
  function fastLine(c) {
    try {
      const f = c.peerConnection.createDataChannel("fast", { negotiated: true, id: 100, ordered: false, maxRetransmits: 0 });
      f.onmessage = (e) => { if (conns.get(c.key) === c) { c.seen = Date.now(); fast(c, e.data); } };
      c.fast = f;
    } catch (e) { console.log("Schnelle Leitung fehlt", e.message); }
  }
  const valid = (s) => { if (typeof s !== "string" || s.length > 60000) return false; try { JSON.parse(s); return true; } catch { return false; } };
  // Aufbau: laufende Nummer | Art | Inhalt. Je Art zählt nur der neueste Stand.
  function fast(c, text) {
    if (typeof text !== "string") return;
    const cut = text.indexOf("|"), n = +text.slice(0, cut), next = text.indexOf("|", cut + 1);
    const kind = text.slice(cut + 1, next), body = text.slice(next + 1);
    if (next < 0 || !["in", "car", "cars"].includes(kind)) return;
    c.last = c.last || {};
    if (!(n > (c.last[kind] || 0)) || !valid(body)) return;
    c.last[kind] = n;
    latest.set(c.key + "|" + kind, [c.key, body]);
  }

  function reset() {
    clearTimeout(timer);
    const old = peer;
    peer = null; ready = false; isHost = false;
    conns = new Map(); latest = new Map(); events = [];
    Net.room = "";
    if (old) old.destroy();
  }
  function fail(text) { reset(); emit({ t: "error", text }); }
  function drop(id) {
    const c = conns.get(id);
    if (!c) return;
    conns.delete(id); c.close();
    for (const k of [...latest.keys()]) if (latest.get(k)[0] === id) latest.delete(k);
    emit({ t: "leave", id });
  }
  function why(err) {
    if (err.type === "peer-unavailable") return "Diesen Raum gibt es nicht (mehr). Ladet sonst beide die Seite neu.";
    if (err.type === "browser-incompatible") return "Dieser Browser unterstützt kein WebRTC.";
    return "Verbindung fehlgeschlagen. Bitte noch einmal versuchen.";
  }
  function open(id, then) {
    const p = peer = id ? new Peer(id) : new Peer();
    let done = false;
    p.on("open", () => { if (p === peer && !done) { done = true; then(p); } });
    p.on("disconnected", () => setTimeout(() => { if (p === peer && !p.destroyed && p.disconnected) p.reconnect(); }, 3000));
    return p;
  }
  function enter(code) {
    clearTimeout(timer);
    ready = true; Net.room = code;
    emit({ t: "ready", code });
  }
  const message = (id, body) => `{"t":"msg","id":${JSON.stringify(id)},"d":${body}}`;
  function receive(c, m) {
    if (m.t === "f") fast(c, m.s); else if (m.t === "d" && valid(m.s)) events.push(message(c.key, m.s));
  }
  function onGuest(c) {
    c.on("open", () => {
      if (!isHost) return;
      if (conns.size >= MAX_PLAYERS - 1) { c.send({ t: "full" }); setTimeout(() => c.close(), 500); return; }
      c.seen = Date.now(); c.key = c.peer; conns.set(c.peer, c); fastLine(c);
      tx(c, { t: "welcome" });
      emit({ t: "join", id: c.peer });
    });
    c.on("data", (m) => {
      if (!m || conns.get(c.peer) !== c) return;
      c.seen = Date.now();
      if (m.t === "ping") tx(c, { t: "pong" }); else receive(c, m);
    });
    c.on("close", () => { if (conns.get(c.peer) === c) drop(c.peer); });
  }
  const Net = window.Net = {
    room: "",
    host() {
      reset(); isHost = true;
      let code = "";
      for (const n of crypto.getRandomValues(new Uint8Array(4))) code += LETTERS[n % LETTERS.length];
      const p = open(PREFIX + code, () => enter(code));
      p.on("connection", onGuest);
      p.on("error", (e) => { if (p !== peer || ready) return; if (e.type === "unavailable-id") Net.host(); else fail(why(e)); });
    },
    join(code) {
      reset();
      const p = open(null, () => {
        const c = p.connect(PREFIX + code, { reliable: true, serialization: "json" });
        c.on("data", (m) => {
          if (p !== peer || !m) return;
          c.seen = Date.now();
          if (m.t === "welcome" && !ready) { c.key = "host"; conns.set("host", c); fastLine(c); enter(code); }
          else if (m.t === "full") fail("Das Auto ist voll.");
          else if (ready) receive(c, m);
        });
        c.on("close", () => { if (p === peer) fail("Der Raum wurde geschlossen."); });
      });
      p.on("error", (e) => { if (p === peer && !ready) fail(why(e)); });
      timer = setTimeout(() => { if (p === peer && !ready) fail("Keine Verbindung zum Raum."); }, 20000);
    },
    send(json, id) {
      const m = { t: "d", s: json };
      if (id) { const c = conns.get(id); if (c) tx(c, m); } else for (const c of conns.values()) tx(c, m);
    },
    fast(kind, json) {
      const text = ++count + "|" + kind + "|" + json;
      for (const c of conns.values()) {
        if (c.fast && c.fast.readyState === "open") { if (c.fast.bufferedAmount < 16000) c.fast.send(text); }
        else tx(c, { t: "f", s: text });
      }
    },
    poll() {
      if (!events.length && !latest.size) return "";
      const out = events;
      for (const [id, body] of latest.values()) out.push(message(id, body));
      events = []; latest.clear();
      return "[" + out.join(",") + "]";
    },
    leave() { reset(); },
    myId() { return peer && peer.id ? peer.id.slice(-6) : ""; },
    roomFromUrl() {
      const r = (new URLSearchParams(location.search).get("room") || "").toUpperCase();
      return /^[A-Z0-9]{4}$/.test(r) ? r : "";
    },
    copyLink() { navigator.clipboard?.writeText(location.origin + location.pathname + "?room=" + Net.room).catch(() => {}); },
  };
  setInterval(() => {
    if (!ready) return;
    for (const [id, c] of [...conns]) {
      if (Date.now() - c.seen > TIMEOUT) { if (isHost) drop(id); else fail("Verbindung zum Raum verloren."); }
      else if (!isHost) tx(c, { t: "ping" });
    }
  }, 2000);
  addEventListener("pagehide", reset);

  // Verdeckte oder minimierte Fenster hält der Browser an. In einem Raum muss das Spiel weiterlaufen,
  // sonst steht das Auto für alle still. Ein Worker gibt dann den Takt vor.
  const frame = window.requestAnimationFrame.bind(window), cancel = window.cancelAnimationFrame.bind(window);
  const waiting = new Map();
  let ids = 0;
  window.requestAnimationFrame = (f) => { const id = ++ids; waiting.set(id, [f, frame((t) => { if (waiting.delete(id)) f(t); })]); return id; };
  window.cancelAnimationFrame = (id) => { const w = waiting.get(id); if (w) { cancel(w[1]); waiting.delete(id); } };
  const beat = new Worker(URL.createObjectURL(new Blob(["setInterval(()=>postMessage(0),25)"])));
  beat.onmessage = () => {
    if (!document.hidden || !Net.room) return;
    const now = [...waiting.values()];
    waiting.clear();
    for (const [f, id] of now) { cancel(id); f(performance.now()); }
  };
})();
