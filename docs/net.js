// Raum über WebRTC (PeerJS). Der Host rechnet das Spiel, Gäste schicken ihre Hand und bekommen den Stand.
(() => {
  const PREFIX = "one-hand-car-";
  const LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  const MAX_PLAYERS = 4, TIMEOUT = 10000;
  let peer = null, isHost = false, ready = false, timer = 0;
  let conns = new Map(), events = [], latest = new Map();
  const tx = (c, m) => { if (c.open) c.send(m); };
  const emit = (e) => events.push(e);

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
    conns.delete(id); latest.delete(id); c.close();
    emit({ t: "leave", id });
  }
  function why(err) {
    if (err.type === "peer-unavailable") return "Diesen Raum gibt es nicht (mehr).";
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
  // q markiert laufende Zustände: davon zählt nur der neueste.
  function receive(id, m) {
    if (m.d && m.d.q) latest.set(id, m.d); else emit({ t: "msg", id, d: m.d });
  }
  function onGuest(c) {
    c.on("open", () => {
      if (!isHost) return;
      if (conns.size >= MAX_PLAYERS - 1) { c.send({ t: "full" }); setTimeout(() => c.close(), 500); return; }
      c.seen = Date.now(); conns.set(c.peer, c);
      tx(c, { t: "welcome" });
      emit({ t: "join", id: c.peer });
    });
    c.on("data", (m) => {
      if (!m || conns.get(c.peer) !== c) return;
      c.seen = Date.now();
      if (m.t === "ping") tx(c, { t: "pong" }); else if (m.t === "d") receive(c.peer, m);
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
          if (m.t === "welcome" && !ready) { conns.set("host", c); enter(code); }
          else if (m.t === "full") fail("Das Auto ist voll.");
          else if (m.t === "d") receive("host", m);
        });
        c.on("close", () => { if (p === peer) fail("Der Raum wurde geschlossen."); });
      });
      p.on("error", (e) => { if (p === peer && !ready) fail(why(e)); });
      timer = setTimeout(() => { if (p === peer && !ready) fail("Keine Verbindung zum Raum."); }, 20000);
    },
    send(json, id) {
      const m = { t: "d", d: JSON.parse(json) };
      if (id) { const c = conns.get(id); if (c) tx(c, m); } else for (const c of conns.values()) tx(c, m);
    },
    poll() {
      const out = events;
      for (const [id, d] of latest) out.push({ t: "msg", id, d });
      events = []; latest.clear();
      return JSON.stringify(out);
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
})();
