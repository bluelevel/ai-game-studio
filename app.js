'use strict';

/* ================= 공통 ================= */
const $ = (sel, el = document) => el.querySelector(sel);
// 앞 순서일수록 서로 확 다른 색이 오도록 배치 (2명: 빨강·파랑, 3명: +노랑, 4명: +초록 …)
const PALETTE = ['#ff4d4d', '#3d9bff', '#ffe14d', '#4fd65a', '#c06bff', '#ff9a3d', '#2fd6c8', '#ff7ab8', '#e8ecf5', '#b08968'];
// 캐릭터 얼굴 — 빠르거나 느린 인상이 없는 것만 (달리기에서 불리해 보이지 않게)
const FACES = ['🦊', '🐼', '🐸', '🐯', '🐵', '🐶', '🐱', '🐷', '🐨', '🦁'];
const MIN_P = 2;
const MAX_P = 10;
const STORE_KEY = 'bokbulbok-v1';
const TAU = Math.PI * 2;
// 깜짝 이벤트가 나올 확률(%) — 사다리 연장, 룰렛 한 바퀴 더, 달리기 부스터, 의자 뺏기 가짜 멈춤
const SURPRISE = { ladder: 10, roulette: 10, race: 10, chairs: 10, cup: 10, rpsall: 10 };   // 깜짝 이벤트 확률(%) — 결과와 무관한 연출

// 날짜 키 'YYYY-MM-DD' (폰의 현지 시각 기준) — 문자열 순서가 곧 날짜 순서
function dayKey(d = new Date()) {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}
// 저장 모양: { players: [{name, face}], sound, history: { 'YYYY-MM-DD': 하루 기록 } }
// 하루 기록 = { n: 판 수, g: {게임: 판 수}, r: {사람키: {name, face, plays, hits}}, games: [{m: 분(0~1439), g: 게임, p: [사람키], l: 당첨 사람키}] }
// r·g·n 은 합계, games 는 판별 기록(판 하나만 지울 때 씀). 예전 버전에서 온 날은 games 가 없다.
// 기록은 지우기 전까지 계속 쌓인다. 확률과는 아무 상관이 없다.
function loadState() {
  const st = { players: [], sound: true, history: {} };
  let s = null;
  try { s = JSON.parse(localStorage.getItem(STORE_KEY) || 'null'); } catch (e) { /* 저장소를 못 쓰는 환경이면 기본값 사용 */ }
  if (s && Array.isArray(s.players)) {
    const used = new Set();
    s.players.slice(0, MAX_P).forEach((p) => {
      const o = typeof p === 'string' ? { name: p } : (p || {});
      let f = Number.isInteger(o.face) && o.face >= 0 && o.face < FACES.length && !used.has(o.face) ? o.face : -1;
      if (f < 0) f = FACES.findIndex((_, k) => !used.has(k));
      used.add(f);
      st.players.push({ name: String(o.name || ''), face: f, hits: Number(o.hits) || 0 });
    });
    if (s.sound === false) st.sound = false;
    if (s.history && typeof s.history === 'object') {
      for (const [day, rec] of Object.entries(s.history)) {
        if (!/^\d{4}-\d{2}-\d{2}$/.test(day) || !rec || typeof rec.r !== 'object') continue;
        const r = {};
        for (const [k, v] of Object.entries(rec.r)) {
          if (!v) continue;
          const face = Number.isInteger(v.face) && v.face >= 0 && v.face < FACES.length ? v.face : 0;
          r[k] = { name: String(v.name || ''), face, plays: Number(v.plays) || 0, hits: Number(v.hits) || 0 };
        }
        const games = Array.isArray(rec.games) ? rec.games.filter((e) => e && Array.isArray(e.p) && typeof e.l === 'string') : [];
        st.history[day] = { n: Number(rec.n) || 0, g: rec.g && typeof rec.g === 'object' ? { ...rec.g } : {}, r, games };
      }
    }
    // 예전 버전(오늘 전적만 hits 로 저장)에서 넘어온 경우 — 오늘 것이면 기록으로 옮긴다
    const d = new Date();
    if (!s.history && s.day === `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`) {
      const total = st.players.reduce((sum, p) => sum + p.hits, 0);
      if (total > 0) {
        const r = {};
        st.players.forEach((p, i) => {
          const k = p.name.trim() ? `n:${p.name.trim()}` : `f:${p.face}`;
          r[k] = { name: p.name.trim() || `${i + 1}번`, face: p.face, plays: total, hits: p.hits };
        });
        st.history[dayKey(d)] = { n: total, g: {}, r, games: [] };
      }
    }
  }
  st.players.forEach((p) => { delete p.hits; });
  if (st.players.length < MIN_P) st.players = [0, 1, 2].map((f) => ({ name: '', face: f }));
  return st;
}
const state = loadState();
function persist() {
  try { localStorage.setItem(STORE_KEY, JSON.stringify(state)); } catch (e) { /* 무시 */ }
}

// 편향 없는 0..n-1 난수
function rand(n) {
  const limit = Math.floor(0x100000000 / n) * n;
  const buf = new Uint32Array(1);
  let x;
  do { crypto.getRandomValues(buf); x = buf[0]; } while (x >= limit);
  return x % n;
}
function shuffle(arr) {
  for (let i = arr.length - 1; i > 0; i--) {
    const j = rand(i + 1);
    [arr[i], arr[j]] = [arr[j], arr[i]];
  }
  return arr;
}
const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
// 기록에서 같은 사람으로 묶는 기준 — 이름이 있으면 이름, 없으면 캐릭터
const pkey = (i) => (state.players[i].name.trim() ? `n:${state.players[i].name.trim()}` : `f:${state.players[i].face}`);
const pname = (i) => state.players[i].name.trim() || `${i + 1}번`;
const face = (i) => FACES[state.players[i].face];
const color = (i) => PALETTE[i % PALETTE.length];
const avatar = (i, cls = '') => `<span class="av ${cls}" style="background:${color(i)}">${face(i)}</span>`;
const named = (i) => `<b style="color:${color(i)}">${esc(pname(i))}</b>`;
const buzz = (p) => { try { navigator.vibrate && navigator.vibrate(p); } catch (e) { /* 무시 */ } };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
// 배경색 위에 올릴 글자색 — 밝은 색(노랑·흰색) 위에는 어두운 글자
function ink(hex) {
  const r = parseInt(hex.slice(1, 3), 16), g = parseInt(hex.slice(3, 5), 16), b = parseInt(hex.slice(5, 7), 16);
  return 0.299 * r + 0.587 * g + 0.114 * b > 170 ? '#16122e' : '#ffffff';
}

/* ================= 효과음 (파일 없이 합성) ================= */
const sfx = (() => {
  let ctx = null;
  function audio() {
    if (!state.sound) return null;
    try {
      ctx = ctx || new (window.AudioContext || window.webkitAudioContext)();
      if (ctx.state !== 'running') ctx.resume().catch(() => {});   // iOS는 앱 전환·전화 뒤 'interrupted' 상태가 된다
      return ctx;
    } catch (e) { return null; }
  }
  function tone(freq, dur, type, vol, when = 0, slideTo = 0) {
    const c = audio();
    if (!c) return;
    const t = c.currentTime + when;
    const osc = c.createOscillator();
    const gain = c.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, t);
    if (slideTo) osc.frequency.exponentialRampToValueAtTime(slideTo, t + dur);
    gain.gain.setValueAtTime(vol, t);
    gain.gain.exponentialRampToValueAtTime(0.001, t + dur);
    osc.connect(gain).connect(c.destination);
    osc.start(t);
    osc.stop(t + dur + 0.02);
  }
  // ----- 배경음악: 곡을 박자마다 0.15초씩 미리 예약해 두는 작은 연주기 -----
  let noise = null;
  function voice(c, out, freq, t, dur, type, vol) {
    const g = c.createGain();
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    g.connect(out);
    if (type === 'hat') {                                                    // 짧은 잡음 = 찰랑
      noise = noise || (() => {
        const b = c.createBuffer(1, c.sampleRate * 0.1, c.sampleRate);
        const d = b.getChannelData(0);
        for (let i = 0; i < d.length; i++) d[i] = ((i * 1103515245 + 12345) % 2001) / 1000 - 1;   // 소리용 잡음 (난수 불필요)
        return b;
      })();
      const src = c.createBufferSource();
      const hp = c.createBiquadFilter();
      hp.type = 'highpass'; hp.frequency.value = 6000;
      src.buffer = noise;
      src.connect(hp).connect(g);
      src.start(t); src.stop(t + dur + 0.02);
      return;
    }
    const osc = c.createOscillator();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, t);
    osc.connect(g);
    osc.start(t); osc.stop(t + dur + 0.02);
  }
  const music = { song: null, bus: null, timer: 0, next: 0, step: 0, rate: 1, token: 0 };
  function musicStop(fade = 0.25) {
    clearTimeout(music.timer);
    music.song = null;
    const b = music.bus;
    music.bus = null;
    if (!b || !ctx) return;
    const t = ctx.currentTime;
    b.gain.cancelScheduledValues(t);
    b.gain.setValueAtTime(b.gain.value, t);
    b.gain.linearRampToValueAtTime(0.0001, t + fade);
    setTimeout(() => b.disconnect(), fade * 1000 + 300);
  }
  function pump() {
    const song = music.song;
    if (!song) return;
    if (music.token !== runToken) { musicStop(0.1); return; }                // 화면을 떠나면 멈춘다
    const c = audio();
    if (c && c.state === 'running') {
      if (!music.bus) { music.bus = c.createGain(); music.bus.gain.value = 1; music.bus.connect(c.destination); }
      if (music.next < c.currentTime) music.next = c.currentTime + 0.03;   // 멈췄다 돌아오면 밀린 음은 건너뛴다
      while (music.next < c.currentTime + 0.15) {
        song.play(music.step, music.next, (f, dur, type, vol) => voice(c, music.bus, f, music.next, dur, type, vol));
        music.next += song.step / music.rate;
        music.step++;
      }
    }
    music.timer = setTimeout(pump, 40);
  }

  return {
    unlock: audio,                                                           // 첫 터치에서 소리 장치를 깨운다
    // 곡 시작 — token 이 바뀌면(화면을 떠나면) 저절로 멈춘다
    music(song, token) { musicStop(0.05); Object.assign(music, { song, token, step: 0, next: 0, rate: 1 }); pump(); },
    musicRate(r) { music.rate = r; },                                        // 빠르기 배율 (룰렛 속도·부스터)
    musicStop,
    tick() { tone(1500, 0.03, 'square', 0.05); },                            // 룰렛 칸 넘어가는 소리
    step() { tone(560, 0.05, 'triangle', 0.08); },                           // 사다리 꺾일 때
    hoof() { tone(150, 0.06, 'triangle', 0.1, 0, 70); },                     // 달리는 발소리
    pass() { tone(660, 0.09, 'sine', 0.11); tone(990, 0.16, 'sine', 0.11, 0.08); },
    go() { tone(440, 0.1, 'square', 0.07); tone(880, 0.22, 'square', 0.07, 0.11); },
    twist() { tone(260, 0.55, 'sawtooth', 0.1, 0, 1500); },                  // 깜짝 이벤트 (부스터·한 바퀴 더·사다리 연장)
    note(f, bass) { tone(f, 0.13, 'triangle', 0.08); if (bass) tone(bass, 0.12, 'square', 0.035); },   // 의자 뺏기 음악 한 음
    halt() { tone(700, 0.28, 'sawtooth', 0.09, 0, 90); },                    // 음악이 뚝 끊기는 소리
    reveal() {
      tone(120, 0.5, 'sawtooth', 0.16, 0, 50);
      [523, 659, 784, 1047].forEach((f, i) => tone(f, 0.4, 'triangle', 0.12, 0.12 + i * 0.09));
    },
  };
})();

/* ================= 게임별 배경음악 (직접 지은 짧은 반복곡) ================= */
// 'C5' 같은 음 이름 → 주파수. '.' 은 쉼표
const hz = (nm) => {
  const m = /^([A-G])(#?)(\d)$/.exec(nm);
  if (!m) return 0;
  const k = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 }[m[1]] + (m[2] ? 1 : 0);
  return 440 * Math.pow(2, (k + 12 * (+m[3] + 1) - 69) / 12);
};
const seq = (txt) => txt.trim().split(/\s+/).filter((x) => x !== '|').map(hz);
const SONGS = {
  // 사다리: 통통 튀는 산책곡 (다장조)
  ladder: (() => {
    const lead = seq(`E5 . G5 E5 D5 . C5 . | D5 E5 G5 . E5 . . . | A5 . A5 G5 F5 . A5 . | G5 . F5 D5 B4 . C5 .
                      E5 . G5 E5 D5 . C5 . | D5 E5 G5 . A5 . G5 . | F5 . E5 . D5 . B4 . | C5 . G4 . C5 . . .`);
    const bass = seq(`C3 . G3 . C3 . G3 . | C3 . G3 . C3 . E3 . | F2 . C3 . F2 . C3 . | G2 . D3 . G2 . C3 .
                      C3 . G3 . C3 . G3 . | C3 . G3 . F2 . C3 . | F2 . C3 . G2 . D3 . | C3 . G2 . C3 . . .`);
    return {
      step: 0.19,
      play(i, t, v) {
        const k = i % lead.length;
        if (lead[k]) v(lead[k], 0.14, 'triangle', 0.09);
        if (bass[k]) v(bass[k], 0.11, 'square', 0.03);
        if (k % 2 === 1) v(0, 0.03, 'hat', 0.025);
      },
    };
  })(),
  // 룰렛: 서커스 왈츠 (가단조, 3박) — 판이 느려지면 음악도 같이 느려진다
  roulette: (() => {
    const lead = seq(`E5 . A5 . C6 . | B5 A5 G#5 . A5 . | F5 . A5 . D6 . | C6 A5 F5 . D5 .
                      E5 . G#5 . B5 . | D6 B5 G#5 . E5 . | A5 . E5 . C5 . | B4 . G#4 . A4 .`);
    const bars = [['A2', 'C4', 'E4'], ['A2', 'C4', 'E4'], ['D3', 'D4', 'F4'], ['D3', 'D4', 'F4'],
                  ['E2', 'D4', 'G#4'], ['E2', 'D4', 'G#4'], ['A2', 'C4', 'E4'], ['E2', 'D4', 'G#4']].map((b) => b.map(hz));
    return {
      step: 0.15,
      play(i, t, v) {
        const k = i % lead.length;
        const [root, c1, c2] = bars[Math.floor(k / 6)];
        if (lead[k]) v(lead[k], 0.16, 'square', 0.035);
        if (k % 6 === 0) v(root, 0.22, 'triangle', 0.12);                    // 쿵
        if (k % 6 === 2 || k % 6 === 4) { v(c1, 0.1, 'triangle', 0.05); v(c2, 0.1, 'triangle', 0.05); }   // 짝 짝
      },
    };
  })(),
  // 달리기: 빠르게 달리는 갤럽 (사장조)
  race: (() => {
    const lead = seq(`D5 G5 B5 G5 D5 G5 B5 G5 | A4 D5 F#5 D5 A4 D5 F#5 D5 | B4 D5 G5 D5 B5 . A5 G5 | F#5 . A5 . D5 . . .
                      D5 G5 B5 G5 D5 G5 B5 G5 | C5 E5 G5 E5 C5 E5 A5 G5 | F#5 A5 D6 A5 F#5 . E5 F#5 | G5 . D5 . G4 . . .`);
    const roots = ['G2', 'D3', 'G2', 'D3', 'G2', 'C3', 'D3', 'G2'].map(hz);
    return {
      step: 0.115,
      play(i, t, v) {
        const k = i % lead.length;
        const root = roots[Math.floor(k / 8)];
        if (lead[k]) v(lead[k], 0.09, 'square', 0.03);
        if (k % 2 === 0) v(k % 4 === 0 ? root : root * 1.5, 0.1, 'triangle', 0.11);   // 쿵-짝
        v(0, 0.025, 'hat', k % 2 ? 0.03 : 0.015);
      },
    };
  })(),
  // 가위바위보 토너먼트: 긴장감 있는 대결 행진곡 (라단조) — 결승에서는 조금 빨라진다
  cup: (() => {
    const lead = seq(`D5 . D5 F5 A5 . F5 . | G5 . E5 . C#5 . A4 . | D5 . D5 F5 A5 . D6 . | C6 A5 G5 E5 D5 . . .
                      F5 . F5 G5 A5 . A5 . | A#5 . A5 G5 E5 . A4 . | D5 . F5 . E5 . C#5 . | D5 . A4 . D5 . . .`);
    const roots = ['D3', 'A2', 'D3', 'A2', 'D3', 'G2', 'A2', 'D3'].map(hz);
    return {
      step: 0.14,
      play(i, t, v) {
        const k = i % lead.length;
        const root = roots[Math.floor(k / 8)];
        if (lead[k]) v(lead[k], 0.11, 'square', 0.03);
        if (k % 2 === 0) v(k % 4 === 0 ? root : root * 1.5, 0.12, 'triangle', 0.11);
        if (k % 4 === 0) v(70, 0.09, 'sine', 0.2);                          // 둥 (북)
        if (k % 2 === 1) v(0, 0.03, 'hat', 0.03);
      },
    };
  })(),
  // 다같이 가위바위보: 손뼉 치며 부르는 듯한 통통 튀는 곡 (바장조)
  rpsall: (() => {
    const lead = seq(`C5 . F5 . A5 G5 F5 . | G5 . A5 . G5 . C5 . | C5 . F5 . A5 G5 F5 A5 | C6 . A5 . F5 . . .
                      A#5 . A#5 A5 G5 . G5 . | A5 . A5 G5 F5 . F5 . | G5 . E5 . C5 D5 E5 . | F5 . C5 . F5 . . .`);
    const roots = ['F2', 'C3', 'F2', 'F2', 'A#2', 'F2', 'C3', 'F2'].map(hz);
    return {
      step: 0.16,
      play(i, t, v) {
        const k = i % lead.length;
        const root = roots[Math.floor(k / 8)];
        if (lead[k]) v(lead[k], 0.13, 'triangle', 0.09);
        if (k % 2 === 0) v(k % 4 === 0 ? root : root * 1.5, 0.11, 'square', 0.03);
        if (k % 4 === 2) v(0, 0.06, 'hat', 0.07);                           // 짝 (손뼉)
        else v(0, 0.025, 'hat', 0.015);
      },
    };
  })(),
};

/* ================= 홈 ================= */
const homeEl = $('#home');
const gameEl = $('#game');
const historyEl = $('#history');
const stage = $('#stage');
let runToken = 0;       // 화면을 벗어나면 진행 중인 애니메이션을 끊기 위한 값
let currentGame = null;

function renderPlayers() {
  const n = state.players.length;
  $('#players').innerHTML = state.players.map((p, i) => `
    <li>
      <button class="av-btn" data-face="${i}" aria-label="참가자 ${i + 1} 캐릭터 바꾸기">${avatar(i)}</button>
      <input data-i="${i}" value="${esc(p.name)}" maxlength="6" placeholder="${i + 1}번" aria-label="참가자 ${i + 1} 이름" enterkeyhint="done" autocomplete="off">
      ${n > MIN_P ? `<button class="del" data-del="${i}" aria-label="참가자 ${i + 1} 삭제">✕</button>` : ''}
    </li>`).join('')
    + (n < MAX_P ? '<li><button class="av add" data-add aria-label="참가자 추가">+</button><span class="add-label">추가</span></li>' : '');
  $('#player-count').textContent = `${n}명`;
  renderTally();
}
function renderTally() {
  const day = state.history[dayKey()];
  $('#tally').hidden = !day || day.n === 0;
  if (!day) return;
  $('#tally-list').innerHTML = state.players.map((p, i) => `<span>${avatar(i)}${(day.r[pkey(i)] || {}).hits || 0}</span>`).join('');
}
// 한 판의 결과를 오늘 기록에 더한다 — 판이 끝나는 순간의 날짜로 (자정을 넘겨도 맞는 날에 쌓인다)
function recordResult(who, game) {
  const k = dayKey();
  const day = state.history[k] || (state.history[k] = { n: 0, g: {}, r: {}, games: [] });
  const now = new Date();
  day.n++;
  day.g[game] = (day.g[game] || 0) + 1;
  const seen = new Set();                                   // 이름이 같은 두 사람은 한 사람으로 센다
  state.players.forEach((p, i) => {
    const k = pkey(i);
    const r = day.r[k] || (day.r[k] = { name: '', face: p.face, plays: 0, hits: 0 });
    if (!seen.has(k)) { seen.add(k); r.name = pname(i); r.face = p.face; r.plays++; }
    if (i === who) r.hits++;
  });
  day.games.push({ m: now.getHours() * 60 + now.getMinutes(), g: game, p: [...seen], l: pkey(who) });
  persist();
}
// 판 하나 지우기 — 그 판이 더했던 만큼 합계에서 뺀다
function deleteGame(dayK, idx) {
  const day = state.history[dayK];
  const e = day && day.games[idx];
  if (!e) return;
  day.n--;
  if (day.g[e.g] && --day.g[e.g] <= 0) delete day.g[e.g];
  e.p.forEach((k) => { if (day.r[k]) day.r[k].plays--; });
  if (day.r[e.l]) day.r[e.l].hits--;
  for (const k of Object.keys(day.r)) if (day.r[k].plays <= 0) delete day.r[k];
  day.games.splice(idx, 1);
  if (day.n <= 0) delete state.history[dayK];
  persist();
}
const freeFace = (from = 0) => {
  const used = new Set(state.players.map((p) => p.face));
  for (let k = 0; k < FACES.length; k++) {
    const f = (from + k) % FACES.length;
    if (!used.has(f)) return f;
  }
  return from % FACES.length;
};

$('#players').addEventListener('input', (e) => {
  const i = e.target.dataset.i;
  if (i !== undefined) { state.players[+i].name = e.target.value; persist(); }
});
$('#players').addEventListener('click', (e) => {
  const t = e.target.closest('button');
  if (!t) return;
  if (t.dataset.face !== undefined) {                       // 얼굴 바꾸기: 남이 안 쓰는 다음 얼굴
    const p = state.players[+t.dataset.face];
    p.face = freeFace(p.face + 1);
  } else if (t.dataset.del !== undefined && state.players.length > MIN_P) {
    state.players.splice(+t.dataset.del, 1);
  } else if (t.dataset.add !== undefined && state.players.length < MAX_P) {
    state.players.push({ name: '', face: freeFace() });
  } else return;
  persist(); renderPlayers();
});
document.addEventListener('keydown', (e) => { if (e.key === 'Enter' && e.target.tagName === 'INPUT') e.target.blur(); });
$('#tally-reset').addEventListener('click', () => {
  const day = state.history[dayKey()];
  if (!day) return;
  delete state.history[dayKey()];
  persist(); renderTally();
});
const soundBtn = $('#sound');
function renderSound() { soundBtn.textContent = state.sound ? '🔊' : '🔇'; }
soundBtn.addEventListener('click', () => {
  state.sound = !state.sound;
  persist(); renderSound();
  sfx.pass();
});

function goHome() {
  runToken++;
  currentGame = null;
  stage.innerHTML = '';
  gameEl.hidden = true;
  historyEl.hidden = true;
  homeEl.hidden = false;
  renderPlayers();
  window.scrollTo(0, 0);
}
// 폰의 뒤로가기(버튼·제스처)로 앱이 꺼지지 않고 홈으로 오게: 홈에서 다른 화면으로 들어갈 때
// 방문 기록을 한 칸 쌓고, 뒤로 가면 그 칸을 빼면서 홈을 보여 준다. 화면의 ← 버튼도 같은 길을 쓴다.
let leaving = false;                                         // 두 번 눌러 앱 밖까지 나가지 않게
function enter() { if (!(history.state && history.state.sub)) history.pushState({ sub: true }, ''); }
function leave() {
  if (leaving) return;
  if (history.state && history.state.sub) { leaving = true; history.back(); } else goHome();
}
window.addEventListener('popstate', () => {
  leaving = false;
  // 브라우저의 '앞으로'로 다시 들어온 칸은 홈으로 취급한다
  if (history.state && history.state.sub) history.replaceState(null, '');
  goHome();
});
if (history.state && history.state.sub) history.replaceState(null, '');   // 게임 중 새로고침하면 홈부터 시작

function startGame(id) {
  runToken++;
  currentGame = id;
  sfx.unlock();
  homeEl.hidden = true;
  gameEl.hidden = false;
  $('#game-title').textContent = GAMES[id].title;
  stage.innerHTML = '';
  window.scrollTo(0, 0);
  GAMES[id].start(runToken);
}
$('.games').addEventListener('click', (e) => {
  const card = e.target.closest('[data-game]');
  if (!card) return;
  enter();
  startGame(card.dataset.game);
});
$('#back').addEventListener('click', leave);

/* ================= 기록 화면 ================= */
let historyRange = 'all';                                    // all | 7 | 30
const openDays = new Set();                                  // 펼쳐 둔 날짜 카드
const GAME_NAMES = () => Object.fromEntries(Object.entries(GAMES).map(([k, v]) => [k, v.title]));
function dayLabel(key) {
  const [y, m, d] = key.split('-').map(Number);
  const dt = new Date(y, m - 1, d);
  const diff = Math.round((new Date(new Date().toDateString()) - dt) / 86400000);
  const tag = diff === 0 ? '<em>오늘</em>' : diff === 1 ? '<em>어제</em>' : '';
  const year = y !== new Date().getFullYear() ? `${y}년 ` : '';
  return `${year}${m}월 ${d}일 (${'일월화수목금토'[dt.getDay()]})${tag}`;
}
// 기록 속 사람 얼굴 — 지금 참가자 중에 같은 사람이 있으면 그 색, 없으면 회색
function histAvatar(key, faceIdx) {
  const i = state.players.findIndex((_, j) => pkey(j) === key);
  return `<span class="av" style="background:${i >= 0 ? color(i) : '#5a5596'}">${FACES[faceIdx]}</span>`;
}
function renderHistory() {
  const days = Object.keys(state.history).filter((k) => state.history[k].n > 0).sort().reverse();
  const body = $('#h-body');
  if (!days.length) {
    body.innerHTML = '<p class="h-empty">아직 기록이 없습니다.<br>게임을 하면 날짜별로 쌓입니다.</p>';
    return;
  }
  const from = historyRange === 'all' ? '' : dayKey(new Date(Date.now() - (Number(historyRange) - 1) * 86400000));
  const shown = days.filter((k) => k >= from);
  // 기간 안의 사람별 합계
  const sum = {};
  let games = 0;
  shown.slice().reverse().forEach((k) => {                   // 오래된 날부터 → 이름·얼굴은 가장 최근 것으로
    const day = state.history[k];
    games += day.n;
    for (const [key, r] of Object.entries(day.r)) {
      const t = sum[key] || (sum[key] = { key, plays: 0, hits: 0 });
      t.name = r.name; t.face = r.face; t.plays += r.plays; t.hits += r.hits;
    }
  });
  const people = Object.values(sum).sort((a, b) => b.hits - a.hits || b.hits / (b.plays || 1) - a.hits / (a.plays || 1) || a.name.localeCompare(b.name));
  const max = Math.max(1, ...people.map((t) => t.hits));
  const names = GAME_NAMES();
  body.innerHTML = `
    <div class="tabs">${[['all', '전체'], ['30', '30일'], ['7', '7일']].map(([v, t]) => `<button data-range="${v}" class="${historyRange === v ? 'on' : ''}">${t}</button>`).join('')}</div>
    ${shown.length ? `
    <div class="h-sum"><span>${shown.length}일 동안</span><span><b>${games}</b>판</span></div>
    <ol class="rank-list">${people.map((t, r) => `
      <li>
        <span class="no">${r + 1}</span>
        ${histAvatar(t.key, t.face)}
        <span class="who"><b>${esc(t.name)}</b><span class="bar"><i style="width:${(t.hits / max) * 100}%"></i></span></span>
        <span class="num"><b>${t.hits}회</b>${t.plays}판 중 ${Math.round((t.hits / (t.plays || 1)) * 100)}%</span>
      </li>`).join('')}</ol>
    <p class="h-title">날짜별</p>
    ${shown.map((k) => {
    const day = state.history[k];
    const rows = Object.entries(day.r).sort((a, b) => b[1].hits - a[1].hits);
    const by = Object.entries(day.g).filter(([g]) => names[g]).map(([g, c]) => `${names[g]} ${c}`).join(' · ');
    const hm = (m) => `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
    const list = day.games.map((e, idx) => ({ e, idx })).reverse();     // 최근 판부터
    const old = day.n - day.games.length;                               // 예전 버전에서 온, 판별 기록이 없는 판
    return `
      <details class="day-card" data-day="${k}" ${openDays.has(k) ? 'open' : ''}>
        <summary>
          <div class="day-head"><b>${dayLabel(k)}</b><span>${day.n}판 <i class="chev">▾</i></span></div>
          ${by ? `<p class="day-games">${by}</p>` : ''}
          <div class="day-people">${rows.map(([key, r]) => `<span class="${r.hits ? '' : 'zero'}">${histAvatar(key, r.face)}${esc(r.name)} ${r.hits}</span>`).join('')}</div>
        </summary>
        <ul class="game-log">${list.map(({ e, idx }) => {
    const r = day.r[e.l] || { name: '?', face: 0 };
    return `<li><span class="t">${hm(e.m)}</span><span class="g">${names[e.g] || ''}</span><span class="w">${histAvatar(e.l, r.face)}<b>${esc(r.name)}</b></span><button class="del-game" data-del-game="${idx}" aria-label="이 판 지우기">✕</button></li>`;
  }).join('')}${old > 0 ? `<li class="old">이전 버전 기록 ${old}판 — 판별로는 지울 수 없음</li>` : ''}</ul>
        <button class="del-day" data-del-day="${k}">이 날 기록 지우기</button>
      </details>`;
  }).join('')}` : '<p class="h-empty">이 기간에는 기록이 없습니다.</p>'}
    <button class="h-clear" id="h-clear">기록 전체 지우기</button>`;
}
$('#h-body').addEventListener('click', (e) => {
  const tab = e.target.closest('[data-range]');
  if (tab) { historyRange = tab.dataset.range; renderHistory(); return; }
  const card = e.target.closest('[data-day]');
  const dk = card && card.dataset.day;
  const g = e.target.closest('[data-del-game]');
  if (g) {                                                   // 판 하나 지우기 — 확인 없이 바로
    deleteGame(dk, +g.dataset.delGame);
    renderHistory(); renderTally();
    return;
  }
  if (e.target.closest('[data-del-day]')) {                  // 하루치 지우기 — 확인 없이 바로
    delete state.history[dk];
    openDays.delete(dk);
    persist(); renderHistory(); renderTally();
    return;
  }
  if (e.target.id === 'h-clear' && confirm('지금까지의 기록을 모두 지울까요? 되돌릴 수 없습니다.')) {
    state.history = {};
    persist(); renderHistory(); renderTally();
  }
});
$('#h-body').addEventListener('toggle', (e) => {                // 펼침 상태를 기억해 다시 그려도 유지
  const d = e.target.dataset && e.target.dataset.day;
  if (d) { if (e.target.open) openDays.add(d); else openDays.delete(d); }
}, true);
$('#open-history').addEventListener('click', () => {
  enter();
  homeEl.hidden = true;
  historyEl.hidden = false;
  renderHistory();
  window.scrollTo(0, 0);
});
$('#h-back').addEventListener('click', leave);

// 결과 공개 — 판이 멈춘 모습을 잠깐 보여 준 뒤 당첨자 색으로 화면 전체를 덮는다
function showResult(who) {
  const token = runToken;
  sfx.musicStop(0.4);
  recordResult(who, currentGame);
  setTimeout(() => {
    if (token !== runToken) return;
    sfx.reveal();
    buzz([150, 70, 300]);
    const c = color(who);
    const text = ink(c);
    const name = pname(who);
    const len = [...name].length;
    const size = len <= 2 ? 100 : len === 3 ? 86 : len === 4 ? 70 : 54;
    const bits = ['#ffd23f', '#ffffff', '#16122e', ...PALETTE.filter((k) => k !== c)];
    let confetti = '';
    for (let k = 0; k < 64; k++) {
      confetti += `<i style="--x:${rand(100)}%;--w:${8 + rand(8)}px;--h:${8 + rand(14)}px;--k:${bits[rand(bits.length)]};--d:${2200 + rand(2600)}ms;--delay:-${rand(4000)}ms;--r:${200 + rand(700)}deg"></i>`;
    }
    const el = document.createElement('section');
    el.className = 'reveal';
    el.style.cssText = `--c:${c};--ink:${text};--shade:${text === '#ffffff' ? '#16122e' : '#ffffff'}`;
    el.innerHTML = `
      <div class="rays"></div>
      <div class="confetti">${confetti}</div>
      <div class="reveal-in">
        <p class="reveal-tag">오늘의 당첨</p>
        ${avatar(who, 'reveal-av')}
        <p class="reveal-name" style="font-size:${size}px">${esc(name)}</p>
        <div class="row">
          <button class="btn primary" data-act="again">한 번 더</button>
          <button class="btn" data-act="home">게임 고르기</button>
        </div>
      </div>`;
    el.addEventListener('click', (e) => {
      const act = e.target.dataset.act;
      if (act === 'again') startGame(currentGame);
      if (act === 'home') leave();
    });
    stage.appendChild(el);
  }, 1100);
}

function setupCanvas(canvas, w, h) {
  const dpr = window.devicePixelRatio || 1;
  canvas.width = Math.round(w * dpr);
  canvas.height = Math.round(h * dpr);
  canvas.style.height = `${h}px`;
  const ctx = canvas.getContext('2d');
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return ctx;
}
function drawAvatar(ctx, x, y, r, p, alpha = 1) {
  ctx.save();
  ctx.globalAlpha = alpha;
  ctx.beginPath();
  ctx.arc(x, y, r, 0, TAU);
  ctx.fillStyle = color(p);
  ctx.fill();
  ctx.font = `${Math.round(r * 1.16)}px system-ui, sans-serif`;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(face(p), x, y + r * 0.08);
  ctx.restore();
}

// 캔버스 위 이름표 — 폭(max)에 맞게 글씨를 줄이고(최소 11px), 그래도 넘치면 … 로 줄인다
function drawName(ctx, x, y, p, px, max, W = Infinity) {
  let text = pname(p);
  const font = () => { ctx.font = `800 ${px}px system-ui, sans-serif`; };
  ctx.save();
  font();
  while (px > 11 && ctx.measureText(text).width > max) { px--; font(); }
  if (ctx.measureText(text).width > max) {
    const ch = [...text];
    while (ch.length > 1 && ctx.measureText(`${ch.join('')}…`).width > max) ch.pop();
    text = `${ch.join('')}…`;
  }
  const w = ctx.measureText(text).width;
  if (W < Infinity) x = Math.max(w / 2 + 6, Math.min(W - w / 2 - 6, x));   // 화면 가장자리에서 잘리지 않게
  ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.lineJoin = 'round';
  ctx.strokeStyle = '#14122b'; ctx.lineWidth = 4;
  ctx.strokeText(text, x, y);
  ctx.fillStyle = '#ffffff';
  ctx.fillText(text, x, y);
  ctx.restore();
}
// 시작 버튼까지 한 화면에 들어오는 캔버스 높이
function fitHeight(canvas, min, max) {
  canvas.style.height = '0px';
  const rest = $('#app').getBoundingClientRect().height;
  return Math.round(Math.max(min, Math.min(max, window.innerHeight - rest)));
}

/* ================= 1. 사다리 타기 ================= */
const LADDER = { BASE: 18, EXTRA: 4, P: 60 };   // 기본 단 수, 깜짝 연장 단 수, 단마다 가로줄이 놓일 확률(%)
// 사다리 생성 — 테스트할 수 있도록 순수 함수로 분리
function buildLadder(n, levels) {
  const rungs = [];
  for (let l = 0; l < levels; l++) {
    const row = new Array(n - 1).fill(false);
    for (let c = 0; c < n - 1; c++) {
      if (!(c > 0 && row[c - 1]) && rand(100) < LADDER.P) row[c] = true;
    }
    rungs.push(row);
  }
  // 모든 칸 사이에 가로줄이 최소 하나는 있게
  for (let c = 0; c < n - 1; c++) {
    if (rungs.some((r) => r[c])) continue;
    const free = [];
    for (let l = 0; l < levels; l++) if (!rungs[l][c - 1] && !rungs[l][c + 1]) free.push(l);
    const l = free.length ? free[rand(free.length)] : rand(levels);
    if (c > 0) rungs[l][c - 1] = false;
    if (c < n - 2) rungs[l][c + 1] = false;
    rungs[l][c] = true;
  }
  return rungs;
}
// 깜짝 연장 구간 — 뭔가 일어나도록 가로줄이 너무 적으면 다시 뽑는다
function extraRungs(n, levels) {
  for (;;) {
    const rows = [];
    let count = 0;
    for (let l = 0; l < levels; l++) {
      const row = new Array(n - 1).fill(false);
      for (let c = 0; c < n - 1; c++) {
        if (!(c > 0 && row[c - 1]) && rand(100) < 50) { row[c] = true; count++; }
      }
      rows.push(row);
    }
    if (count >= Math.min(2, n - 1)) return rows;
  }
}
function traceLadder(rungs, start) {
  let c = start;
  for (let l = 0; l < rungs.length; l++) {
    if (rungs[l][c]) c++;
    else if (c > 0 && rungs[l][c - 1]) c--;
  }
  return c;
}
// 한 판의 계획 — 출발 자리, 사다리, 당첨 칸을 서로 따로 균등하게 뽑는다.
// 당첨 칸은 사다리·자리와 상관없이 섞으므로 누가 어디서 출발하든 당첨 확률은 모두 1/n 이다.
function planLadder(n) {
  const slotOf = shuffle(Array.from({ length: n }, (_, i) => i));          // 참가자 p 의 출발 자리 (무작위)
  const hasExt = rand(100) < SURPRISE.ladder;
  const rungs = buildLadder(n, LADDER.BASE);
  if (hasExt) rungs.push(...extraRungs(n, LADDER.EXTRA));
  const outcome = shuffle(Array.from({ length: n }, (_, i) => i === 0));   // 도착 칸별 당첨 여부 (당첨은 한 칸)
  const loser = slotOf.findIndex((c) => outcome[traceLadder(rungs, c)]);
  return { slotOf, hasExt, rungs, outcome, loser };
}

function ladderGame(token) {
  const n = state.players.length;
  const { BASE, EXTRA } = LADDER;
  const { slotOf, hasExt, rungs, outcome, loser } = planLadder(n);
  const L = rungs.length;
  const taken = new Array(n);                                              // 자리 -> 참가자
  slotOf.forEach((c, p) => { taken[c] = p; });

  // 참가자마다 한 단씩 움직일 길. 모두 같은 박자로 한 단씩 내려가고, 가로줄도 같은 순간에 건넌다.
  // 한 단 = [윗단 높이 → 이 단 높이로 내려가기, (가로줄이 있으면) 옆 줄로 건너기]. l === to 는 바닥까지 내려가는 칸.
  function legs(start, from, to, flatFirst) {
    const out = [];
    let c = start;
    for (let l = from; l <= to; l++) {
      const pts = [[c, flatFirst && l === from ? l : l - 1], [c, l]];
      if (l < to) {
        if (rungs[l][c]) { c++; pts.push([c, l]); }
        else if (c > 0 && rungs[l][c - 1]) { c--; pts.push([c, l]); }
      }
      out.push(pts);
    }
    return { out, end: c };
  }
  const FIRST = hasExt ? BASE : L;                                         // 연장 전 바닥까지의 단 수
  const units = [];
  for (let p = 0; p < n; p++) {
    const a = legs(slotOf[p], 0, FIRST, false);
    units.push(hasExt ? a.out.concat(legs(a.end, BASE, L, true).out) : a.out);
  }
  const STEPS1 = FIRST + 1, STEPS = units[0].length;
  let ext = 0;                                                             // 0: 원래 길이 → 1: 늘어난 길이
  let s = 0;                                                               // 지금까지 내려간 단 수 (소수 포함)
  let started = false, finished = false;

  stage.innerHTML = `
    <p class="turn" id="l-msg">자리는 무작위 · 다 같이 출발!</p>
    <div class="board"><canvas id="ladder"></canvas></div>
    <button class="btn primary big" id="l-go">출발!</button>`;
  const msg = $('#l-msg');
  const W = $('.board', stage).clientWidth;                // 테두리 안쪽 폭 — 화면에 보이는 폭과 같아야 찌그러지지 않는다
  const H = fitHeight($('#ladder'), 340, 600);
  const ctx = setupCanvas($('#ladder'), W, H);
  const ar = n <= 5 ? 20 : n <= 7 ? 17 : 14;              // 캐릭터 반지름 — 인원이 적을수록 크게
  const padX = ar + 12;
  const rows = n <= 4 ? 1 : 2;                            // 이름 줄 수 — 5명부터는 두 줄로 엇갈려 놓는다
  const top = ar * 2 + 22 + rows * 17, bot = H - (ar * 2 + 26);
  const labelPx = n <= 5 ? 16 : n <= 7 ? 14 : 12;
  const X = (c) => padX + (c * (W - 2 * padX)) / (n - 1);
  const gapX = (W - 2 * padX) / (n - 1);
  const nameMax = (c) => (c === 0 || c === n - 1 ? (gapX * rows) / 2 + padX - 5 : gapX * rows - 6);
  // 늘어날 때는 위쪽 사다리가 줄어들며 아래에 새 칸이 생긴다
  const Y = (l) => (l < 0 ? top : Math.min(bot, top + ((l + 1) * (bot - top)) / (BASE + EXTRA * ext + 1)));

  // s 단만큼 내려간 길을 화면 좌표로 — 각 단 안에서는 길이에 비례해 고르게 움직인다
  function trailOf(us, upto) {
    const pts = [[X(us[0][0][0]), Y(us[0][0][1])]];
    const k = Math.min(us.length, Math.floor(upto));
    for (let i = 0; i < k; i++) for (const q of us[i].slice(1)) pts.push([X(q[0]), Y(q[1])]);
    if (k < us.length) {
      const u = us[k].map(([c, l]) => [X(c), Y(l)]);
      const seg = [];
      let total = 0;
      for (let i = 1; i < u.length; i++) { const d = Math.abs(u[i][0] - u[i - 1][0]) + Math.abs(u[i][1] - u[i - 1][1]); seg.push(d); total += d; }
      let left = (upto - k) * total;
      for (let i = 1; i < u.length && left > 0; i++) {
        const t = seg[i - 1] === 0 ? 1 : Math.min(1, left / seg[i - 1]);
        pts.push([u[i - 1][0] + (u[i][0] - u[i - 1][0]) * t, u[i - 1][1] + (u[i][1] - u[i - 1][1]) * t]);
        left -= seg[i - 1];
      }
    }
    return pts;
  }
  function pill(x, y, text, bg, fg) {
    const w = labelPx * 2 + 14, h = labelPx + 12, r = 9;
    ctx.beginPath();
    ctx.moveTo(x - w / 2 + r, y - h / 2);
    ctx.arcTo(x + w / 2, y - h / 2, x + w / 2, y + h / 2, r);
    ctx.arcTo(x + w / 2, y + h / 2, x - w / 2, y + h / 2, r);
    ctx.arcTo(x - w / 2, y + h / 2, x - w / 2, y - h / 2, r);
    ctx.arcTo(x - w / 2, y - h / 2, x + w / 2, y - h / 2, r);
    ctx.fillStyle = bg; ctx.fill();
    ctx.fillStyle = fg;
    ctx.font = `900 ${labelPx}px system-ui, sans-serif`;
    ctx.fillText(text, x, y + 1);
  }
  function strokeRungs(from, to) {
    ctx.beginPath();
    for (let l = from; l < to; l++) rungs[l].forEach((on, c) => { if (on) { ctx.moveTo(X(c), Y(l)); ctx.lineTo(X(c + 1), Y(l)); } });
    ctx.stroke();
  }
  function draw() {
    ctx.clearRect(0, 0, W, H);
    ctx.lineCap = 'round'; ctx.lineJoin = 'round';
    ctx.strokeStyle = '#5a5596'; ctx.lineWidth = 4;
    ctx.beginPath();
    for (let c = 0; c < n; c++) { ctx.moveTo(X(c), top); ctx.lineTo(X(c), bot); }
    ctx.stroke();
    strokeRungs(0, Math.min(L, BASE));
    if (ext > 0) {                                                       // 새로 생긴 칸은 노랗게 나타난다
      ctx.save();
      ctx.globalAlpha = ext; ctx.strokeStyle = '#ffd23f';
      strokeRungs(BASE, L);
      ctx.restore();
    }
    const heads = [];
    for (let p = 0; p < n; p++) {                                        // 지나온 길
      const pts = trailOf(units[p], s);
      heads.push(pts[pts.length - 1]);
      if (!started) continue;
      for (const [w, al] of [[13, 0.2], [5, 0.95]]) {
        ctx.save();
        ctx.globalAlpha = al; ctx.strokeStyle = color(p); ctx.lineWidth = w;
        ctx.beginPath();
        pts.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y)));
        ctx.stroke();
        ctx.restore();
      }
    }
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    for (let c = 0; c < n; c++) {
      drawAvatar(ctx, X(c), ar + 8, ar, taken[c], started ? 0.3 : 1);   // 출발한 캐릭터는 흐리게
      drawName(ctx, X(c), ar * 2 + 20 + (c % rows) * 17, taken[c], 15, nameMax(c), W);
      const by = H - (ar + 12);
      if (!started) {                                                    // 출발 전에는 상자
        ctx.font = `${Math.round(ar * 1.5)}px system-ui, sans-serif`;
        ctx.fillText('🎁', X(c), by);
      } else if (outcome[c]) pill(X(c), by, '당첨', '#ff4d4d', '#ffffff');
      else pill(X(c), by, '통과', '#3fd6a1', '#0b3527');
    }
    if (!started) return;
    for (let p = 0; p < n; p++) {                                        // 내려가는 캐릭터
      const [x, y] = heads[p];
      ctx.beginPath(); ctx.arc(x, y, ar + 5, 0, TAU);
      ctx.fillStyle = finished && p === loser ? '#ff4d4dcc' : `${color(p)}55`;
      ctx.fill();
      drawAvatar(ctx, x, y, ar, p, finished && p !== loser ? 0.55 : 1);
    }
  }
  draw();

  $('#l-go').addEventListener('click', async () => {
    if (token !== runToken) return;
    started = true;                                                      // 출발과 동시에 아래 당첨/통과를 모두 공개
    sfx.go();
    sfx.music(SONGS.ladder, token);
    let skip = false;
    const go = $('#l-go');
    go.textContent = '결과 바로 보기';
    go.classList.remove('primary');
    go.addEventListener('click', () => { skip = true; }, { once: true });
    const stopped = () => skip || token !== runToken;
    const UNIT = 300;                                                    // 한 단 내려가는 시간 (ms)

    const tween = (dur, step) => new Promise((res) => {
      const t0 = performance.now();
      (function frame(now) {
        if (stopped()) return res();
        const t = Math.max(0, Math.min(1, (now - t0) / dur));
        step(t);
        if (t < 1) requestAnimationFrame(frame); else res();
      })(t0);
    });
    // from 단 → to 단까지 다 같이 내려간다. 가로줄을 건너는 단마다 '톡'
    function descend(from, to) {
      let lastK = -1;
      return tween((to - from) * UNIT, (t) => {
        s = from + (to - from) * t;
        const k = Math.floor(s);
        if (k !== lastK && k < STEPS) {
          lastK = k;
          if (units.some((u) => u[k].length > 2)) sfx.step();
        }
        draw();
      });
    }

    msg.textContent = '다 같이 내려가는 중…';
    draw();
    await descend(0, STEPS1);
    if (hasExt && !stopped()) {                                          // 모두 바닥에 닿는 순간 사다리가 늘어난다
      msg.innerHTML = '앗! 사다리가 <b style="color:#ffd23f">더 길어집니다</b>';
      sfx.twist();
      buzz([60, 40, 60]);
      await tween(900, (t) => { ext = t * t * (3 - 2 * t); draw(); });
      if (!stopped()) {
        ext = 1;
        await sleep(350);
        if (!stopped()) {
          msg.textContent = '더 내려가는 중…';
          await descend(STEPS1, STEPS);
        }
      }
    }
    if (token !== runToken) return;
    if (hasExt) ext = 1;
    s = STEPS;
    finished = true;
    sfx.pass();
    draw();
    go.remove();
    msg.innerHTML = `${named(loser)} 당첨!`;
    showResult(loser);
  }, { once: true });
}

/* ================= 2. 룰렛 ================= */
function rouletteGame(token) {
  const n = state.players.length;
  const a = TAU / n;
  const mod = (x) => ((x % TAU) + TAU) % TAU;
  let rot = 0;
  let lit = 0;            // 테두리 전구 깜빡임 단계

  stage.innerHTML = `
    <p class="turn" id="r-msg">화살표에 멈춘 사람이 당첨</p>
    <div class="wheel-wrap"><div class="pointer"></div><canvas id="wheel"></canvas></div>
    <button class="btn primary big" id="spin">돌리기</button>`;
  const size = Math.min(stage.clientWidth, 360);
  const ctx = setupCanvas($('#wheel'), size, size);
  const msg = $('#r-msg');
  const btn = $('#spin');
  const pointer = $('.pointer', stage);
  const C = size / 2;
  const R = C - 22;                                   // 판 반지름 (바깥은 전구 테두리)
  const FACE_R = R * 0.7;                             // 가운데에서 얼굴까지 거리
  const fr = Math.min(28, FACE_R * Math.sin(a / 2) * 0.58);           // 칸 안 얼굴 크기
  const nameMax = Math.min(96, 2 * FACE_R * Math.sin(a / 2) - 4);     // 이름표 폭 (옆 칸과 안 겹치게)

  // 안 변하는 부분은 미리 한 번만 그려 두고, 매 프레임에는 붙이기만 한다
  const dpr = window.devicePixelRatio || 1;
  function layer(w, h, paint) {
    const c = document.createElement('canvas');
    c.width = Math.ceil(w * dpr); c.height = Math.ceil(h * dpr);
    const g = c.getContext('2d');
    g.setTransform(dpr, 0, 0, dpr, 0, 0);
    paint(g);
    return c;
  }
  // 테두리와 전구 — 깜빡임은 두 가지 모양뿐이라 둘 다 만들어 둔다 (판과 함께 돌지 않는다)
  const rims = [0, 1].map((phase) => layer(size, size, (g) => {
    g.beginPath(); g.arc(C, C, C - 2, 0, TAU);
    g.fillStyle = '#2a2656'; g.fill();
    g.strokeStyle = '#ffd23f'; g.lineWidth = 4; g.stroke();
    for (let k = 0; k < 20; k++) {
      const on = (k + phase) % 2 === 0;
      const t = (k * TAU) / 20;
      g.beginPath(); g.arc(C + (R + 10) * Math.cos(t), C + (R + 10) * Math.sin(t), on ? 5.5 : 4.5, 0, TAU);
      g.shadowColor = '#ffd23f'; g.shadowBlur = on ? 10 : 0;
      g.fillStyle = on ? '#fffbe0' : '#b8900a'; g.fill();
    }
  }));
  // 칸 안 얼굴 (판이 돌아도 늘 바로 선 채로)
  const fs = Math.ceil(fr * 2 + 2);
  const faces = Array.from({ length: n }, (_, i) => layer(fs, fs, (g) => {
    g.beginPath(); g.arc(fs / 2, fs / 2, fr, 0, TAU);
    g.fillStyle = '#ffffffe6'; g.fill();
    g.font = `${Math.round(fr * 1.2)}px system-ui, sans-serif`;
    g.textAlign = 'center'; g.textBaseline = 'middle';
    g.fillStyle = '#16122e';
    g.fillText(face(i), fs / 2, fs / 2 + fr * 0.08);
  }));
  const tw = Math.ceil(nameMax + 6);
  const tags = faces.map((_, i) => layer(tw, 22, (g) => drawName(g, tw / 2, 11, i, 15, nameMax)));   // 이름표
  // 입체감을 주는 가장자리 그늘과 가운데 축
  const cover = layer(size, size, (g) => {
    const shade = g.createRadialGradient(C, C, R * 0.55, C, C, R);
    shade.addColorStop(0, '#00000000'); shade.addColorStop(1, '#00000055');
    g.beginPath(); g.arc(C, C, R, 0, TAU); g.fillStyle = shade; g.fill();
    g.beginPath(); g.arc(C, C, 24, 0, TAU);
    g.fillStyle = '#14122b'; g.fill();
    g.strokeStyle = '#ffd23f'; g.lineWidth = 5; g.stroke();
  });

  function draw() {
    ctx.clearRect(0, 0, size, size);
    ctx.drawImage(rims[lit % 2], 0, 0, size, size);
    ctx.strokeStyle = '#14122b'; ctx.lineWidth = 3;
    for (let i = 0; i < n; i++) {                      // 칸은 선명하도록 매번 벡터로 그린다
      const a0 = rot - Math.PI / 2 + i * a;
      ctx.beginPath(); ctx.moveTo(C, C); ctx.arc(C, C, R, a0, a0 + a); ctx.closePath();
      ctx.fillStyle = color(i); ctx.fill(); ctx.stroke();
    }
    for (let i = 0; i < n; i++) {
      const am = rot - Math.PI / 2 + (i + 0.5) * a;
      const x = C + FACE_R * Math.cos(am), y = C + FACE_R * Math.sin(am) - 6;
      ctx.drawImage(faces[i], x - fs / 2, y - fs / 2, fs, fs);
      ctx.drawImage(tags[i], x - tw / 2, y + fr - 2, tw, 22);
    }
    ctx.drawImage(cover, 0, 0, size, size);
  }

  btn.addEventListener('click', () => {
    btn.remove();
    sfx.go();
    sfx.music(SONGS.roulette, token);
    msg.textContent = '두구두구…';
    const who = rand(n);                                 // 멈출 칸 = 당첨자
    const f = (8 + rand(85)) / 100;                      // 칸 안에서의 위치 (경계 바로 위는 피함)
    const to = TAU * (5 + rand(3)) + mod(-(who + f) * a);
    const dur = 10000;                                   // 마지막 3초쯤은 한두 칸을 기어가듯 넘어간다
    // 가끔: 거의 멈출 때쯤 한 바퀴 넘게 더 돈다. 멈출 칸(who)은 이미 정해져 있어 결과는 그대로다.
    const encore = rand(100) < SURPRISE.roulette;
    const to1 = encore ? to - TAU * (1 + rand(100) / 100) : to;    // 처음에 멈추는 척하는 자리
    const CUT = 0.86, MORE = 4400;
    const rot1 = to1 * (1 - Math.pow(1 - CUT, 3));
    let again = false;
    const t0 = performance.now();
    let lastTick = -1;
    let lastSound = 0;
    let prevRot = 0, prevNow = t0;
    (function frame(now) {
      if (token !== runToken) return;
      let t = Math.min(1, (now - t0) / dur);
      let end = t >= 1;
      if (encore && t >= CUT) {
        if (!again) {
          again = true;
          msg.innerHTML = '<b style="color:#ffd23f">한 바퀴 더!</b>';
          sfx.twist();
          buzz([60, 40, 60]);
        }
        const u = Math.min(1, (now - t0 - dur * CUT) / MORE);
        rot = rot1 + (to - rot1) * (1 - Math.pow(1 - Math.pow(u, 1.6), 3));
        end = u >= 1;
        t = u < 0.5 ? 0 : u;                             // 다시 빨라진 동안은 바늘을 튕기지 않는다
      } else {
        rot = to1 * (1 - Math.pow(1 - t, 3));
        end = !encore && t >= 1;
      }
      if (now - prevNow > 30) {                          // 판이 도는 빠르기에 맞춰 음악 빠르기도 바뀐다
        const speed = (rot - prevRot) / ((now - prevNow) / 1000);
        sfx.musicRate(0.45 + 0.75 * Math.min(1, Math.max(0, speed) / 8));
        prevRot = rot; prevNow = now;
      }
      lit = Math.max(0, Math.floor((now - t0) / 170));   // 첫 프레임 시각이 누른 시각보다 살짝 앞설 수 있어 음수가 되지 않게
      const tick = Math.floor(mod(-rot) / a);
      if (tick !== lastTick) {
        lastTick = tick;
        if (now - lastSound > 45) { lastSound = now; sfx.tick(); }   // 칸이 넘어갈 때마다 딸깍
        if (t > 0.45) {                                              // 느려진 뒤로는 바늘도 튕긴다
          buzz(t > 0.7 ? 25 : 8);
          pointer.classList.remove('tick');
          void pointer.offsetWidth;
          pointer.classList.add('tick');
        }
      }
      draw();
      if (!end) return requestAnimationFrame(frame);
      msg.innerHTML = `${named(who)} 당첨!`;
      showResult(who);
    })(t0);
  }, { once: true });

  draw();
}

/* ================= 3. 달리기 경주 ================= */
// 경주 계획 — 순위는 여기서 균등하게 정해지고(모든 순서가 같은 확률), 화면의 달리기는
// 그 결과를 향해 가는 연출이다. 앞 75% 구간의 빠르기는 순위와 무관하게 뽑으므로
// 중간에 앞서 있다고 유리한 것이 아니고, 순위는 마지막 구간에서 갈린다.
function buildRace(n) {
  const order = shuffle(Array.from({ length: n }, (_, i) => i));   // order[r] = r+1등으로 들어올 참가자
  const finish = new Array(n);
  let t = 7200;
  order.forEach((p, r) => { if (r > 0) t += 250 + rand(201); finish[p] = t; });
  const SEG = 6;
  const runners = [];
  for (let p = 0; p < n; p++) {
    const t75 = 4600 + rand(901);                     // 75% 지점 통과 시각 (ms)
    const w = Array.from({ length: SEG }, () => 60 + rand(81));
    const sum = w.reduce((x, y) => x + y, 0);
    const pts = [[0, 0]];
    let d = 0;
    for (let j = 0; j < SEG; j++) { d += (w[j] / sum) * 0.75; pts.push([(t75 * (j + 1)) / SEG, d]); }
    const k = (35 + rand(31)) / 100;
    pts.push([t75 + (finish[p] - t75) * k, 0.75 + 0.25 * ((35 + rand(31)) / 100)]);
    pts.push([finish[p], 1]);
    runners.push(pts);
  }
  // 가끔: 앞 순위로 들어올 사람 하나가 뒤처져 있다가 부스터로 치고 나온다.
  // 순위(order)는 위에서 이미 정해졌고 여기서는 그 사람이 달리는 모양만 바꾼다.
  let boost = null;
  if (rand(100) < SURPRISE.race) {
    const p = order[rand(Math.max(1, Math.min(n - 1, Math.ceil(n / 2))))];
    const from = 4700 + rand(601);
    const to = from + 850;
    const w = Array.from({ length: SEG }, () => 60 + rand(81));
    const sum = w.reduce((x, y) => x + y, 0);
    const pts = [[0, 0]];
    let d = 0;
    for (let j = 0; j < SEG; j++) { d += (w[j] / sum) * 0.5; pts.push([(from * (j + 1)) / SEG, d]); }
    pts.push([to, 0.88]);
    pts.push([finish[p], 1]);
    runners[p] = pts;
    boost = { p, from, to };
  }
  return { order, finish, runners, boost };
}
function raceProgress(pts, t) {
  for (let i = 1; i < pts.length; i++) {
    if (t <= pts[i][0]) {
      const [t0, d0] = pts[i - 1];
      const [t1, d1] = pts[i];
      return d0 + ((d1 - d0) * (t - t0)) / (t1 - t0);
    }
  }
  return 1;
}

function raceGame(token) {
  const n = state.players.length;
  stage.innerHTML = `
    <div class="rankbar" id="g-rank" style="--cols:${n <= 5 ? n : Math.ceil(n / 2)}"></div>
    <div class="board track"><canvas id="track"></canvas></div>
    <p class="turn" id="g-msg" hidden></p>
    <button class="btn primary big" id="g-go">출발! · 꼴찌가 당첨</button>`;
  const msg = $('#g-msg');
  const rankbar = $('#g-rank');
  const W = $('.board', stage).clientWidth;
  showRanks(state.players.map((_, p) => p));              // 순위표 높이까지 잡힌 뒤에 재야 한다
  const H = fitHeight($('#track'), 340, 580);
  const ctx = setupCanvas($('#track'), W, H);

  // 트랙 모양: 세로로 긴 운동장 (양옆 직선 + 위아래 반원). 오른쪽 직선 가운데가 결승선이고 시계 반대
  // 방향으로 돈다. 실제 육상 트랙처럼 모두 같은 거리(1번 레인 한 바퀴)를 달리도록, 바깥 레인일수록
  // 출발점이 앞에 있다 (계단식 출발). 결승선은 모두 같다.
  const cx = W / 2, cy = H / 2;
  const rOut = Math.min(W / 2 - 10, H / 2 - 40);          // 낮은 화면에서도 직선 구간이 남게
  const laneW = Math.min(n <= 4 ? 28 : n <= 6 ? 22 : n <= 8 ? 17 : 14, (rOut - 16) / n);
  const ar = Math.min(18, laneW * 0.72);                  // 캐릭터 반지름
  const rIn = rOut - laneW * n;
  const h = Math.max(30, H / 2 - 10 - rOut);              // 직선 길이의 절반
  const laneR = (p) => rIn + (p + 0.5) * laneW;           // 참가자 p 의 레인 가운데 반지름 (p=0 이 1번 안쪽 레인)
  const lapOf = (r) => 4 * h + 2 * Math.PI * r;           // 그 레인 한 바퀴 길이
  const DIST = lapOf(laneR(0));                           // 모두가 달리는 거리 = 1번 레인 한 바퀴
  // 반지름 r 레인에서 결승선부터 d 만큼 간 곳의 좌표와 바깥쪽 방향
  function onLane(d, r) {
    const L = lapOf(r), A = Math.PI * r;
    d = ((d % L) + L) % L;
    if (d <= h) return [cx + r, cy - d, 1, 0];
    d -= h;
    if (d <= A) { const t = d / r; return [cx + r * Math.cos(t), cy - h - r * Math.sin(t), Math.cos(t), -Math.sin(t)]; }
    d -= A;
    if (d <= 2 * h) return [cx - r, cy - h + d, -1, 0];
    d -= 2 * h;
    if (d <= A) { const t = Math.PI + d / r; return [cx + r * Math.cos(t), cy + h - r * Math.sin(t), Math.cos(t), -Math.sin(t)]; }
    d -= A;
    return [cx + r, cy + h - d, 1, 0];
  }
  const startD = (p) => lapOf(laneR(p)) - DIST;           // 출발점: 바깥 레인일수록 앞
  function at(p, s) {                                     // 참가자 p 가 진행률 s(0..1)일 때 화면 좌표
    const [x, y] = onLane(startD(p) + Math.min(1, Math.max(0, s)) * DIST, laneR(p));
    return [x, y];
  }
  function oval(g, r) {
    g.beginPath();
    g.moveTo(cx + r, cy + h);
    g.lineTo(cx + r, cy - h);
    g.arc(cx, cy - h, r, 0, Math.PI, true);
    g.lineTo(cx - r, cy + h);
    g.arc(cx, cy + h, r, Math.PI, 0, true);
    g.closePath();
  }
  // 안 변하는 트랙은 한 번만 그려 둔다
  const dpr = window.devicePixelRatio || 1;
  const bg = document.createElement('canvas');
  bg.width = Math.ceil(W * dpr); bg.height = Math.ceil(H * dpr);
  (() => {
    const g = bg.getContext('2d');
    g.setTransform(dpr, 0, 0, dpr, 0, 0);
    g.fillStyle = '#1d5c33'; g.fillRect(0, 0, W, H);
    oval(g, rOut + 4); g.fillStyle = '#ffffff'; g.fill();
    oval(g, rOut); g.fillStyle = '#c2543c'; g.fill();
    for (let k = 1; k < n; k++) {                         // 레인 줄
      oval(g, rIn + k * laneW);
      g.strokeStyle = '#ffffffaa'; g.lineWidth = 1.5; g.stroke();
    }
    oval(g, rIn); g.fillStyle = '#ffffff'; g.fill();
    oval(g, rIn - 3);
    g.save(); g.clip();
    for (let y = 0; y < H; y += 24) { g.fillStyle = (y / 24) % 2 ? '#3a9d5d' : '#43a866'; g.fillRect(0, y, W, 24); }   // 잔디 줄무늬
    g.restore();
    const sq = Math.max(5, Math.min(8, laneW / 3));       // 출발·결승선 (체크무늬)
    for (let x = cx + rIn, i = 0; x < cx + rOut - 0.1; x += sq, i++) {
      for (let row = 0; row < 2; row++) {
        g.fillStyle = (i + row) % 2 ? '#14122b' : '#ffffff';
        g.fillRect(x, cy - sq + row * sq, Math.min(sq, cx + rOut - x), sq);
      }
    }
    for (let p = 0; p < n; p++) {                         // 레인마다 출발선 (계단식)
      const [x, y, nx, ny] = onLane(startD(p), laneR(p));
      g.beginPath();
      g.moveTo(x - nx * laneW / 2, y - ny * laneW / 2);
      g.lineTo(x + nx * laneW / 2, y + ny * laneW / 2);
      g.strokeStyle = '#ffffff'; g.lineWidth = 3; g.stroke();
    }
    if (rIn >= 70) {                                      // 안쪽 잔디가 넉넉할 때만 글씨
      g.fillStyle = '#ffffffcc';
      g.font = '900 22px system-ui, sans-serif';
      g.textAlign = 'center'; g.textBaseline = 'middle';
      g.fillText('🏁 한 바퀴', cx - 8, cy);
    }
  })();

  const pos = new Array(n).fill(0);
  const rankOf = new Array(n).fill(0);                    // 도착 등수 (0 = 아직)
  let boostP = -1, loser = -1, t = 0;
  function draw() {
    ctx.clearRect(0, 0, W, H);
    ctx.drawImage(bg, 0, 0, W, H);
    const order = [...Array(n).keys()].sort((x, y) => pos[x] - pos[y]);   // 앞선 사람이 위에 보이게
    for (const p of order) {
      const done = rankOf[p] > 0 || p === loser;
      const running = t > 0 && !done;
      if (running) {                                      // 지나온 자국
        for (const [k, al] of [[0.018, 0.28], [0.034, 0.14]]) {
          const [x, y] = at(p, pos[p] - k);
          ctx.beginPath(); ctx.arc(x, y, ar * 0.8, 0, TAU);
          ctx.fillStyle = color(p); ctx.globalAlpha = al; ctx.fill(); ctx.globalAlpha = 1;
        }
      }
      const [x, y0] = at(p, pos[p]);
      const y = running ? y0 + Math.sin(t / 60 + p) * 2 : y0;             // 달리는 동안 통통
      if (p === boostP) {
        ctx.beginPath(); ctx.arc(x, y, ar + 9, 0, TAU);
        ctx.fillStyle = '#ffd23f88'; ctx.fill();
        ctx.font = `${Math.round(ar * 1.2)}px system-ui, sans-serif`;
        ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
        ctx.fillText('🔥', x - ar * 0.9, y + ar * 0.9);
      }
      if (p === loser) {                                  // 꼴찌: 흰 테두리 + 빨간 테두리
        ctx.beginPath(); ctx.arc(x, y, ar + 7, 0, TAU);
        ctx.fillStyle = '#ff4d4d'; ctx.fill();
        ctx.beginPath(); ctx.arc(x, y, ar + 3.5, 0, TAU);
        ctx.fillStyle = '#ffffff'; ctx.fill();
      }
      drawAvatar(ctx, x, y, ar, p);
      if (rankOf[p] > 0) {                                // 등수 배지
        const bx = x + ar * 0.8, by = y - ar * 0.8, br = Math.max(8, ar * 0.5);
        ctx.beginPath(); ctx.arc(bx, by, br, 0, TAU);
        ctx.fillStyle = '#ffffff'; ctx.fill();
        ctx.fillStyle = '#16122e';
        ctx.font = `900 ${Math.round(br * 1.3)}px system-ui, sans-serif`;
        ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
        ctx.fillText(rankOf[p], bx, by + 1);
      }
    }
  }
  // 위쪽 순위표: 들어온 사람은 등수 고정, 달리는 사람은 지금 위치 순
  function showRanks(list, last = -1) {
    rankbar.innerHTML = list.map((p, r) => `<span class="${p === last ? 'last' : ''}"><i>${p === last ? '꼴찌' : r + 1}</i>${avatar(p)}<b>${esc(pname(p))}</b></span>`).join('');
  }
  draw();

  $('#g-go').addEventListener('click', (e) => {
    e.currentTarget.remove();
    msg.textContent = '출발!';
    msg.hidden = false;
    sfx.go();
    sfx.music(SONGS.race, token);
    const plan = buildRace(n);
    const boost = plan.boost;
    let boosting = false;
    const t0 = performance.now();
    let arrived = 0;
    let lastTalk = -1000;
    let lastHoof = 0;
    (function frame(now) {
      if (token !== runToken) return;
      t = Math.max(1, now - t0);                          // 첫 프레임 시각이 앞설 수 있어 음수 방지
      for (let p = 0; p < n; p++) pos[p] = raceProgress(plan.runners[p], t);
      if (t - lastHoof > 130) { lastHoof = t; sfx.hoof(); }
      if (boost) {
        const on = t >= boost.from && t < boost.to;
        if (on && !boosting) { sfx.twist(); buzz([60, 40, 60]); }
        if (on !== boosting) { boosting = on; sfx.musicRate(on ? 1.3 : 1); boostP = on ? boost.p : -1; lastTalk = -1000; }
      }
      while (arrived < n - 1 && t >= plan.finish[plan.order[arrived]]) {
        const p = plan.order[arrived++];
        rankOf[p] = arrived;
        pos[p] = 1;
        sfx.pass();
        buzz(12);
      }
      const running = plan.order.slice(arrived).sort((x, y) => pos[y] - pos[x]);
      if (arrived >= n - 1) {                             // 한 명만 남으면 그 사람이 꼴찌
        loser = plan.order[n - 1];
        boostP = -1;
        draw();
        showRanks(plan.order, loser);
        msg.innerHTML = `${named(loser)} 꼴찌!`;
        showResult(loser);
        return;
      }
      draw();
      if (t - lastTalk > 350) {
        lastTalk = t;
        showRanks([...plan.order.slice(0, arrived), ...running]);
        if (boosting) msg.innerHTML = `🔥 ${named(boost.p)} 부스터!`;
        else if (arrived === 0) msg.innerHTML = `${named(running[0])} 선두 · ${named(running[n - 1])} 위험`;
        else msg.textContent = `${arrived}명 도착 · 남은 ${n - arrived}명 중 꼴찌는?`;
      }
      requestAnimationFrame(frame);
    })(t0);
  }, { once: true });
}

/* ================= 4. 의자 뺏기 ================= */
// 계획 — 못 앉을 사람(loser)을 먼저 균등하게 뽑고, 음악이 멈추는 순간 그 사람이 마침
// 의자 사이 빈틈에 오도록 도는 위치를 맞춘다. 나머지는 가장 가까운 의자에 앉는다.
function buildChairs(n) {
  const loser = rand(n);
  const T = 5000 + rand(5001);                                   // 음악이 흐르는 시간 (ms)
  const fake = rand(100) < SURPRISE.chairs ? 2200 + rand(T - 4000) : -1;   // 가짜 멈춤 시각, 없으면 -1
  const gap = (rand(360) * TAU) / 360;                           // 빈틈(의자가 없는 곳)의 방향
  const target = n > 2 && rand(2) ? n - 2 : 0;                   // 못 앉는 사람이 노리다 놓치는 의자
  return { loser, T, fake, gap, target };
}
// 의자 k 의 방향, 참가자 p 가 앉을 의자 (못 앉는 사람은 -1)
const chairAngle = (plan, n, k) => plan.gap + ((k + 0.5) * TAU) / (n - 1);
const chairOf = (plan, n, p) => (p === plan.loser ? -1 : (p - plan.loser + n) % n - 1);

function chairsGame(token) {
  const n = state.players.length;
  stage.innerHTML = `
    <p class="turn" id="c-msg">멈추면 앉기 · 못 앉으면 당첨</p>
    <div class="board"><canvas id="chairs"></canvas></div>
    <button class="btn primary big" id="c-go">음악 시작!</button>`;
  const msg = $('#c-msg');
  const W = $('.board', stage).clientWidth;
  const H = fitHeight($('#chairs'), 300, Math.min(W, 400));
  const ctx = setupCanvas($('#chairs'), W, H);
  const cx = W / 2, cy = H / 2;
  const ar = n <= 5 ? 24 : n <= 7 ? 20 : 17;                     // 캐릭터 반지름
  const rp = Math.min(cx, cy) - ar - 18;                         // 도는 원
  const rc = rp * 0.5;                                           // 의자 원
  const cs = n > 2 ? Math.min(ar * 1.05, rc * Math.sin(Math.PI / (n - 1)) * 0.85) : ar * 1.05;   // 의자 크기
  const OMEGA = TAU / 3600;                                      // 한 바퀴 3.6초
  const at = (r, t) => [cx + r * Math.cos(t), cy + r * Math.sin(t)];
  const lerp = (a, b, u) => [a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u];
  const ease = (u) => 1 - Math.pow(1 - Math.min(1, Math.max(0, u)), 3);

  function drawChair(k, plan) {
    const [x, y] = at(rc, chairAngle(plan, n, k));
    ctx.save();
    ctx.translate(x, y);
    ctx.rotate(chairAngle(plan, n, k) + Math.PI / 2);          // 등받이가 바깥쪽을 보게
    ctx.fillStyle = '#7a4a2a';
    ctx.beginPath(); ctx.roundRect(-cs * 0.9, -cs * 1.05, cs * 1.8, cs * 0.42, cs * 0.15); ctx.fill();
    ctx.fillStyle = '#c98a4b';
    ctx.beginPath(); ctx.roundRect(-cs * 0.8, -cs * 0.7, cs * 1.6, cs * 1.45, cs * 0.25); ctx.fill();
    ctx.restore();
  }
  // pos[p] = [x, y], seated[p] = 앉았는지, note = 가운데 표시
  function draw(plan, pos, seated, note) {
    ctx.clearRect(0, 0, W, H);
    ctx.beginPath(); ctx.arc(cx, cy, rp + ar + 4, 0, TAU);
    ctx.fillStyle = '#2a2656'; ctx.fill();
    ctx.setLineDash([6, 10]); ctx.strokeStyle = '#5a5596'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.arc(cx, cy, rp, 0, TAU); ctx.stroke();
    ctx.setLineDash([]);
    for (let k = 0; k < n - 1; k++) drawChair(k, plan);
    ctx.font = `900 ${Math.round(rc * 0.55)}px system-ui, sans-serif`;
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    ctx.fillStyle = '#ffd23f';
    ctx.fillText(note, cx, cy);
    for (let p = 0; p < n; p++) if (seated[p]) drawAvatar(ctx, pos[p][0], pos[p][1], ar * 0.92, p);
    for (let p = 0; p < n; p++) if (!seated[p]) drawAvatar(ctx, pos[p][0], pos[p][1], ar, p);
    const seatMax = n > 2 ? Math.max(40, 2 * rc * Math.sin(Math.PI / (n - 1)) - 4) : 90;   // 앉으면 옆 사람과 가까워 이름 폭을 줄인다
    for (let p = 0; p < n; p++) drawName(ctx, pos[p][0], pos[p][1] + ar + 6, p, 15, seated[p] ? Math.min(90, seatMax) : 90, W);
  }

  // 시작 전 모습: 아무 계획이나 써서 자리만 보여 준다 (결과와 무관)
  const preview = { gap: -Math.PI / 2, loser: 0 };
  draw(preview, state.players.map((_, p) => at(rp, -Math.PI / 2 + (p * TAU) / n)), [], '♪');

  $('#c-go').addEventListener('click', (e) => {
    e.currentTarget.remove();
    sfx.go();
    const plan = buildChairs(n);
    const base = plan.gap - (plan.loser * TAU) / n - OMEGA * plan.T;   // w = T 일 때 loser 가 빈틈에 온다
    const ringAngle = (p, w) => base + (p * TAU) / n + OMEGA * w;

    // 음악 — 한 음씩 그때그때 내므로 멈추면 바로 끊긴다
    const MEL = [523, 659, 784, 659, 587, 698, 880, 698, 523, 659, 784, 1047, 988, 784, 659, 587];
    const BASS = [131, 0, 196, 0];
    let playing = false, step = 0, beat = null;
    const music = (on) => {
      playing = on;
      clearTimeout(beat);
      if (!on) return;
      (function tickNote() {
        if (!playing || token !== runToken) return;
        sfx.note(MEL[step % MEL.length], BASS[step % BASS.length]);
        step++;
        beat = setTimeout(tickNote, 165);
      })();
    };
    music(true);
    msg.innerHTML = '♪ 빙글빙글…';

    let phase = 'walk', w = 0, last = performance.now(), mark = 0, fakeDone = false;
    let said = false, sat = false;
    const seated = new Array(n).fill(false);
    const startPos = [];
    let missAt = null;

    (function frame(now) {
      if (token !== runToken) { music(false); return; }
      const dt = Math.max(0, Math.min(50, now - last));   // 첫 프레임 시각이 앞설 수 있어 음수 방지
      last = now;
      let pos;
      let note = '♪';
      if (phase === 'walk') {
        w += dt;
        if (plan.fake >= 0 && !fakeDone && w >= plan.fake) {
          w = plan.fake; phase = 'fake'; mark = now; fakeDone = true; said = false;
          music(false); sfx.halt();
          msg.innerHTML = '멈췄…다?';
        } else if (w >= plan.T) {
          w = plan.T; phase = 'rush'; mark = now;
          music(false); sfx.halt();
          msg.innerHTML = '<b style="color:#ffd23f">멈춰!</b> 의자로!';
        }
        pos = state.players.map((_, p) => {
          const [x, y] = at(rp, ringAngle(p, w));
          return [x, y - Math.abs(Math.sin(w / 140 + p)) * 5];  // 통통 튀며 걷기
        });
        if (phase === 'rush') for (let p = 0; p < n; p++) startPos[p] = at(rp, ringAngle(p, w));
      } else if (phase === 'fake') {                          // 다들 앉으려다 다시 일어난다
        const e = now - mark;
        const lunge = e < 300 ? ease(e / 300) : e < 800 ? 1 - ease((e - 300) / 500) : 0;
        pos = state.players.map((_, p) => at(rp - (rp - rc) * 0.3 * lunge, ringAngle(p, w)));
        note = '?';
        if (e >= 450 && !said) {
          said = true;
          sfx.twist();
          msg.innerHTML = '앗, <b style="color:#ffd23f">다시!</b> ♪';
        }
        if (e >= 1000) { phase = 'walk'; music(true); }
      } else {                                                // 의자로 달려가기
        const e = now - mark;
        note = '!';
        pos = state.players.map((_, p) => {
          const k = chairOf(plan, n, p);
          if (k >= 0) {
            const u = ease(e / 550);
            if (u >= 1) seated[p] = true;
            return lerp(startPos[p], at(rc, chairAngle(plan, n, k)), u);
          }
          // 못 앉는 사람: 한발 늦게 출발해 의자를 노리다 놓치고 빈틈에 선다
          const goal = at(rc, chairAngle(plan, n, plan.target));
          const e2 = e - 160;
          if (e2 < 420) return lerp(startPos[p], goal, 0.55 * ease(e2 / 420));
          missAt = missAt || lerp(startPos[p], goal, 0.55);
          const stand = lerp(missAt, at((rc + rp) / 2, plan.gap), ease((e2 - 420) / 350));
          const shake = e2 > 800 ? Math.sin(e2 / 30) * 3 : 0;
          return [stand[0] + shake, stand[1]];
        });
        if (e >= 560 && !sat) { sat = true; sfx.step(); }
        if (e >= 1250 && phase === 'rush') {
          phase = 'done';
          msg.innerHTML = `${named(plan.loser)} 못 앉았다!`;
          showResult(plan.loser);
        }
        if (e >= 2400) { draw(plan, pos, seated, note); return; }
      }
      draw(plan, pos, seated, note);
      requestAnimationFrame(frame);
    })(last);
  }, { once: true });
}

/* ================= 5·6. 가위바위보 (공통) ================= */
const HAND = ['✊', '✌️', '✋'];                       // 0 바위, 1 가위, 2 보
const beater = (h) => (h + 2) % 3;                    // h 를 이기는 손
// ※ 가위바위보 두 게임은 공정성 원칙의 예외 (사용자 결정): 당첨자를 먼저 정하지 않고, 판마다
// 모든 사람이 각자 crypto 난수로 가위·바위·보를 낸다 (진짜 가위바위보). 깜짝 이벤트는 마지막 판
// 앞에 '모두 같은 손' 비김을 세 번 끼워 넣는 연출이라 승부에는 영향이 없다.
// 한 사람씩 손을 내서 승부가 날 때까지 — 비긴 손들(ties)과 승부 난 손(hands), 진 사람들(lose)
function rpsRound(alive, dramaTies) {
  const ties = [];
  for (let i = 0; i < dramaTies; i++) { const h = rand(3); ties.push(alive.map(() => h)); }
  for (;;) {
    const hands = alive.map(() => rand(3));
    const kinds = new Set(hands);
    if (kinds.size !== 2) { ties.push(hands); continue; }   // 모두 같거나 세 가지가 다 나오면 비김
    const [x, y] = [...kinds];
    const lh = beater(x) === y ? x : y;                     // 진 손
    return { ties, hands, lh, wh: beater(lh), lose: alive.filter((_, i) => hands[i] === lh), dramaTies };
  }
}
// 비김 안내 — 깜짝 비김(앞의 dramaTies 번)은 노랗게 강조
function tieNote(i, dramaTies) {
  if (i === 0) return { html: '<b>비김!</b> 다시 한 번', big: false };
  if (i < dramaTies) return { html: `<b style="color:#ffd23f">${i === 1 ? '또' : '또또'} 비김!!</b>`, big: true };
  return { html: `<b>또 비김!</b> ${i + 1}번째`, big: false };
}

/* ================= 5. 가위바위보 토너먼트 ================= */
// 진 사람이 올라가는 토너먼트. 대결마다 두 사람이 각자 무작위로 손을 내 승부를 낸다 (위의 예외).
// 대진과 부전패는 라운드마다 완전히 새로 섞는다. 대진을 뽑기 전에는 누구나 1/n 이지만, 부전패를 받은
// 사람은 첫 판 없이 바로 올라가 한 판에 다 걸리므로 더 불리해진다 (예: 3명이면 부전패 50%, 나머지 25%).
function planCup(n) {
  const drama = rand(100) < SURPRISE.cup;                // 깜짝: 결승에서 비김이 세 번 연속 (승부와 무관)
  const rounds = [];
  let alive = Array.from({ length: n }, (_, i) => i);
  while (alive.length > 1) {
    let pool = shuffle(alive.slice());
    const bye = pool.length % 2 ? pool.pop() : -1;      // 홀수면 무작위 한 명이 부전패 → 바로 올라감
    const final = pool.length === 2 && bye < 0;
    const matches = [];
    for (let i = 0; i < pool.length; i += 2) {
      const a = pool[i], b = pool[i + 1];
      const t = rpsRound([a, b], final && drama ? 3 : 0);
      matches.push({ a, b, lose: t.lose[0], final, ties: t.ties, hands: t.hands, dramaTies: t.dramaTies });
    }
    rounds.push({ matches, bye, final });
    alive = matches.map((m) => m.lose).concat(bye >= 0 ? [bye] : []);
  }
  return { loser: alive[0], rounds, drama };
}

function cupGame(token) {
  const n = state.players.length;
  const plan = planCup(n);
  let r = 0, mi = 0, playing = false;
  const done = [];                                       // 이번 라운드에서 끝난 대결 번호

  stage.innerHTML = `
    <p class="turn" id="k-msg"></p>
    <div class="arena">
      <div class="duel" id="k-a"></div>
      <div class="vs">VS</div>
      <div class="duel" id="k-b"></div>
    </div>
    <button class="btn primary big" id="k-go">가위바위보!</button>
    <div class="bracket" id="k-bracket"></div>`;
  const msg = $('#k-msg');
  const go = $('#k-go');
  const sideA = $('#k-a'), sideB = $('#k-b');

  const duelHTML = (p) => `${avatar(p)}<span class="nm">${esc(pname(p))}</span><span class="hand">✊</span>`;
  const short = (p) => `<span class="who">${avatar(p)}<span>${esc(pname(p))}</span></span>`;
  function renderBracket() {
    const R = plan.rounds[r];
    const title = R.final ? '결승 · 지면 당첨' : `${r + 1}라운드 · 진 사람이 올라가요`;
    $('#k-bracket').innerHTML = `<h3>${title}</h3>${R.matches.map((m, i) => {
      const fin = done.includes(i);
      const side = (p) => `<span class="${fin && p !== m.lose ? 'safe' : ''}">${short(p)}</span>`;
      const tag = fin ? `<span class="tag up">${esc(pname(m.lose))} ${R.final ? '당첨' : '↑'}</span>` : '';
      return `<div class="mrow ${i === mi && !fin ? 'now' : ''}">${side(m.a)}<i>vs</i>${side(m.b)}${tag}</div>`;
    }).join('')}${R.bye >= 0 ? `<div class="mrow bye">${short(R.bye)}<span class="tag up">부전패 ↑</span></div>
      <p class="hint">부전패: 이번 판 없이 바로 올라가요</p>` : ''}`;
  }
  function setup() {
    const m = plan.rounds[r].matches[mi];
    sideA.className = 'duel'; sideB.className = 'duel';
    sideA.innerHTML = duelHTML(m.a);
    sideB.innerHTML = duelHTML(m.b);
    msg.innerHTML = m.final ? `결승! ${named(m.a)} vs ${named(m.b)}` : `${named(m.a)} vs ${named(m.b)}`;
    go.textContent = m.final ? '결승 가위바위보!' : '가위바위보!';
    go.disabled = false;
    renderBracket();
  }
  const hands = () => [$('.hand', sideA), $('.hand', sideB)];
  function show(ha, hb) {
    hands().forEach((el, i) => { el.textContent = HAND[i ? hb : ha]; el.classList.remove('shake', 'pop'); void el.offsetWidth; el.classList.add('pop'); });
  }
  async function chant(fast) {                            // 비김이 이어지면 구호를 조금 빠르게
    for (const [w, k] of [['가위', 0], ['바위', 1], ['보!', 2]]) {
      if (token !== runToken) return;
      msg.innerHTML = `<b>${w}</b>`;
      hands().forEach((el) => { el.textContent = '✊'; el.classList.remove('shake', 'pop'); void el.offsetWidth; el.classList.add('shake'); });
      if (k < 2) sfx.tick(); else sfx.go();
      await sleep(k < 2 ? (fast ? 300 : 420) : 160);
    }
  }

  go.addEventListener('click', async () => {
    if (go.disabled) return;
    go.disabled = true;
    const m = plan.rounds[r].matches[mi];
    if (!playing) { playing = true; sfx.music(SONGS.cup, token); }     // 첫 대결부터 결과까지 음악
    sfx.musicRate(m.final ? 1.15 : 1);
    for (let i = 0; i < m.ties.length; i++) {
      await chant(i >= 2);
      if (token !== runToken) return;
      show(m.ties[i][0], m.ties[i][1]);
      const note = tieNote(i, m.dramaTies);
      msg.innerHTML = note.html;
      if (note.big) { sfx.twist(); buzz([60, 40, 60]); } else sfx.step();
      await sleep(i >= 2 && !note.big ? 750 : 1000);
    }
    await chant(m.ties.length >= 2);
    if (token !== runToken) return;
    const aLose = m.lose === m.a;
    show(m.hands[0], m.hands[1]);
    (aLose ? sideA : sideB).classList.add('lose');
    (aLose ? sideB : sideA).classList.add('win');
    sfx.pass();
    buzz(15);
    done.push(mi);
    renderBracket();
    if (m.final) {
      msg.innerHTML = `${named(m.lose)} 당첨!`;
      go.remove();
      showResult(plan.loser);
      return;
    }
    msg.innerHTML = `${named(m.lose)} 졌어요 → 올라가요`;
    await sleep(1400);
    if (token !== runToken) return;
    mi++;
    if (mi >= plan.rounds[r].matches.length) { r++; mi = 0; done.length = 0; }
    setup();
  });
  setup();
}

/* ================= 6. 다같이 가위바위보 ================= */
// 남은 사람이 다 같이 각자 무작위로 손을 내고 (위의 예외), 진 사람끼리 또 한다. 마지막 한 명이 당첨.
// 모두가 똑같은 규칙으로 내므로 누구나 당첨 확률은 1/n 이다. 사람이 많을수록 비김이 잦다.
function planAll(n) {
  const drama = rand(100) < SURPRISE.rpsall;             // 깜짝: 둘만 남은 판에서 비김이 세 번 연속
  const rounds = [];
  let alive = Array.from({ length: n }, (_, i) => i);
  while (alive.length > 1) {
    const t = rpsRound(alive, alive.length === 2 && drama ? 3 : 0);
    rounds.push({ alive, last: t.lose.length === 1, ...t });
    alive = t.lose;
  }
  return { loser: alive[0], rounds, drama };
}

function allGame(token) {
  const n = state.players.length;
  const plan = planAll(n);
  let r = 0, playing = false;
  stage.innerHTML = `
    <p class="turn" id="a-msg">다 같이 내요 · 진 사람끼리 또!</p>
    <div class="rps-circle ${n <= 4 ? 'few' : ''}">${state.players.map((_, p) => `
      <div class="rp" data-p="${p}">${avatar(p)}<span class="nm">${esc(pname(p))}</span><span class="hand">✊</span><span class="tag"></span></div>`).join('')}
    </div>
    <button class="btn primary big" id="a-go">다 같이 가위바위보!</button>`;
  const msg = $('#a-msg');
  const go = $('#a-go');
  const cards = [...stage.querySelectorAll('.rp')];
  const handOf = (p) => $('.hand', cards[p]);

  async function chant(alive, fast) {                     // 비김이 이어지면 구호를 조금 빠르게
    for (const [w, k] of [['가위', 0], ['바위', 1], ['보!', 2]]) {
      if (token !== runToken) return;
      msg.innerHTML = `<b>${w}</b>`;
      alive.forEach((p) => { const el = handOf(p); el.textContent = '✊'; el.classList.remove('shake', 'pop'); void el.offsetWidth; el.classList.add('shake'); });
      if (k < 2) sfx.tick(); else sfx.go();
      await sleep(k < 2 ? (fast ? 300 : 420) : 160);
    }
  }
  function show(alive, hs, pop = true) {
    alive.forEach((p, i) => { const el = handOf(p); el.textContent = HAND[hs[i]]; el.classList.remove('shake', 'pop'); if (pop) { void el.offsetWidth; el.classList.add('pop'); } });
  }

  go.addEventListener('click', async () => {
    if (go.disabled) return;
    go.disabled = true;
    const R = plan.rounds[r];
    if (!playing) { playing = true; sfx.music(SONGS.rpsall, token); }  // 첫 판부터 결과까지 음악
    sfx.musicRate(R.alive.length === 2 ? 1.15 : 1);                     // 둘만 남으면 조금 빨라진다
    cards.forEach((c) => c.classList.remove('lose'));
    // 사람이 많으면 비김이 수십 번 이어지기도 한다. 앞의 두 번(깜짝 비김이면 세 번)만 구호를 외치고,
    // 나머지는 실제로 나온 손을 빠르게 넘겨 보여 준다 (길어도 3초쯤). 뽑힌 손은 그대로라 승부와 무관하다.
    const slow = Math.min(R.ties.length, Math.max(2, R.dramaTies));
    for (let i = 0; i < slow; i++) {
      await chant(R.alive, i >= 2);
      if (token !== runToken) return;
      show(R.alive, R.ties[i]);
      const note = tieNote(i, R.dramaTies);
      msg.innerHTML = note.html;
      if (note.big) { sfx.twist(); buzz([60, 40, 60]); } else sfx.step();
      await sleep(1100);
    }
    const rest = R.ties.length - slow;
    if (rest > 0) {
      const frames = Math.min(rest, 20);
      const wait = Math.min(450, 2600 / frames);
      for (let f = 1; f <= frames; f++) {
        const k = slow + Math.round((rest * f) / frames);                 // 지금까지 비긴 횟수
        show(R.alive, R.ties[k - 1], false);
        msg.innerHTML = `<b>계속 비김!</b> ${k}번째`;
        sfx.tick();
        await sleep(wait);
        if (token !== runToken) return;
      }
      await sleep(500);
      if (token !== runToken) return;
    }
    await chant(R.alive, R.ties.length >= 2);
    if (token !== runToken) return;
    show(R.alive, R.hands);
    sfx.pass();
    buzz(15);
    R.alive.forEach((p) => {
      if (R.lose.includes(p)) cards[p].classList.add('lose');
      else { cards[p].classList.add('out'); $('.tag', cards[p]).textContent = '통과'; }
    });
    if (R.last) {
      msg.innerHTML = `${named(plan.loser)} 당첨!`;
      go.remove();
      showResult(plan.loser);
      return;
    }
    msg.innerHTML = `${HAND[R.wh]} ${R.alive.length - R.lose.length}명 통과 · ${HAND[R.lh]} ${R.lose.length}명 다시!`;
    r++;
    await sleep(900);
    if (token !== runToken) return;
    go.textContent = `남은 ${R.lose.length}명 가위바위보!`;
    go.disabled = false;
  });
}

const GAMES = {
  ladder: { title: '사다리 타기', start: ladderGame },
  roulette: { title: '룰렛', start: rouletteGame },
  race: { title: '달리기 경주', start: raceGame },
  chairs: { title: '의자 뺏기', start: chairsGame },
  cup: { title: '가위바위보 토너먼트', start: cupGame },
  rpsall: { title: '다같이 가위바위보', start: allGame },
};

renderSound();
renderPlayers();
// 예전에 있던 '말랑이 키우기' 데이터가 폰에 남아 있으면 지운다
try { localStorage.removeItem('bokbulbok-pet-v1'); } catch (e) { /* 무시 */ }
// 기록이 쌓이므로 저장 공간이 모자랄 때 브라우저가 자동으로 지우지 않게 요청한다
try { navigator.storage && navigator.storage.persist && navigator.storage.persist().catch(() => {}); } catch (e) { /* 무시 */ }

if ('serviceWorker' in navigator && location.protocol === 'https:') {
  // 화면 파일은 온라인이면 늘 서버에서 새로 받으므로(sw.js) 새 버전이 깔려도 새로고침하지 않는다.
  // 새로고침하면 진행 중인 판이 날아간다.
  navigator.serviceWorker.register('sw.js', { updateViaCache: 'none' })
    .then((reg) => {
      // 앱을 켜 둔 채 다시 화면으로 돌아왔을 때도 새 버전이 있는지 확인
      document.addEventListener('visibilitychange', () => { if (!document.hidden) reg.update().catch(() => {}); });
    })
    .catch(() => { /* 오프라인 지원만 빠짐 */ });
}
