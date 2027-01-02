// Autoradio: läuft im Browser selbst statt im Spiel. So stockt die Musik nicht, wenn ein Bild einmal länger braucht.
(() => {
  let list = [], ctx, el, tape, gain, phase = "off", current = "", ended = false, start = 0, tries = 0;
  fetch("radio/liste.json").then(r => r.ok ? r.json() : []).then(l => { list = l; }).catch(() => {});
  function setup() {
    if (ctx) return;
    ctx = new AudioContext();
    el = new Audio(); tape = new Audio("radio/kassette.mp3");
    el.preload = tape.preload = "auto";
    // Kleiner Autolautsprecher: wenig Bass, Höhen weg, leicht übersteuert.
    const high = new BiquadFilterNode(ctx, { type: "highpass", frequency: 380 });
    const low = new BiquadFilterNode(ctx, { type: "lowpass", frequency: 2700 });
    const curve = new Float32Array(1025);
    for (let i = 0; i < curve.length; i++) { const x = i / 512 - 1; curve[i] = Math.tanh(x * 1.35) / Math.tanh(1.35); }
    const drive = new WaveShaperNode(ctx, { curve });
    gain = gain || new GainNode(ctx, { gain: 0.36 });
    for (const a of [el, tape]) ctx.createMediaElementSource(a).connect(high);
    high.connect(low).connect(drive).connect(gain).connect(ctx.destination);
    tape.onended = tape.onerror = () => { if (phase === "tape") song(start); };
    el.onended = el.onerror = () => { if (phase === "song") { phase = "done"; ended = true; } };
  }
  // Songs ganz laden und behalten: dann kann auch ein schwankendes Netz die Musik nicht unterbrechen.
  const files = new Map();
  const file = (name) => {
    if (!files.has(name)) files.set(name, fetch("radio/" + encodeURIComponent(name) + ".mp3").then(r => { if (!r.ok) throw 0; return r.blob(); }).then(b => URL.createObjectURL(b)).catch(() => { files.delete(name); return ""; }));
    return files.get(name);
  };
  // Ließ sich der Song nicht laden, noch zweimal versuchen, bevor der nächste drankommt.
  function broken() {
    const name = current;
    if (++tries > 2) { phase = "done"; ended = true; return; }
    phase = "tape";
    setTimeout(() => { if (phase === "tape" && current === name) song(start + (performance.now() - begun) / 1000); }, 1500);
  }
  let begun = 0;
  // Browser halten Ton manchmal an: nach einem Wechsel des Kopfhörers, im Hintergrund oder ohne Klick auf die Seite.
  // Solange das Radio an sein soll, wird es darum immer wieder angestoßen.
  function wake() {
    if (!ctx || phase === "off" || phase === "done") return;
    if (ctx.state !== "running") ctx.resume().catch(() => {});
    if (phase === "song" && el.paused && !el.ended) el.play().catch(() => {});
    if (phase === "tape" && performance.now() - begun > 6000 && tape.paused) { begun = performance.now(); song(start); }
  }
  setInterval(wake, 1000);
  for (const e of ["pointerdown", "keydown"]) addEventListener(e, wake, true);
  async function song(at) {
    const name = current, since = performance.now(), url = await file(name);
    if (current !== name || phase !== "tape") return;
    if (!url) { broken(); return; }
    phase = "song";
    el.src = url;
    el.currentTime = at ? at + (performance.now() - since) / 1000 : 0;
    el.play().catch(() => {});
  }
  window.Radio = {
    names: () => JSON.stringify(list),
    // Erst das Kassettengeräusch, dann der Song. at: Stelle, an der er einsetzt.
    play(name, at) {
      setup(); ctx.resume();
      begun = performance.now(); tries = 0;
      current = name; ended = false; start = at || 0; phase = "tape";
      el.pause(); file(name);
      tape.currentTime = 0;
      tape.play().catch(() => { if (phase === "tape") song(start); });
    },
    stop() { phase = "off"; current = ""; if (ctx) { el.pause(); tape.pause(); } },
    volume(v) { setup(); gain.gain.setTargetAtTime(v, ctx.currentTime, 0.03); },
    seek(t) { if (phase === "song") el.currentTime = t; },
    pos: () => phase === "song" ? el.currentTime : -1,
    phase: () => phase,
    done: () => ended,
    // Für Tests: Kommt wirklich Ton heraus?
    state: () => [phase, ctx ? ctx.state : "none", el ? !el.paused : false, gain ? gain.gain.value : 0].join(" "),
  };
})();
