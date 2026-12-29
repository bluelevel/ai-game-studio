// 움직임과 소리. 소리는 파일 없이 브라우저가 그 자리에서 합성하므로 인터넷이 없어도 난다.
window.FX = (() => {
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  const fx = { speed: 1, volume: 0.3 };
  const wait = ms => new Promise(r => setTimeout(r, ms / fx.speed));

  // ---- 소리 ----
  let ac, out, noiseBuf;
  const gain = () => fx.volume ** 1.5 * 1.8; // 귀에는 이렇게 해야 고르게 커진다
  fx.setVolume = v => { fx.volume = v; if (out) out.gain.value = gain(); };
  function audio() { // 브라우저는 사용자가 한 번 누른 뒤에만 소리를 허락한다
    if (!ac) try {
      ac = new (window.AudioContext || window.webkitAudioContext)();
      const comp = ac.createDynamicsCompressor(); out = ac.createGain(); out.gain.value = gain();
      out.connect(comp); comp.connect(ac.destination);
      noiseBuf = ac.createBuffer(1, ac.sampleRate, ac.sampleRate);
      const d = noiseBuf.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    } catch { return; }
    if (ac.state === 'suspended') ac.resume().catch(() => {});
  }
  for (const e of ['pointerdown', 'touchend', 'click']) addEventListener(e, audio); addEventListener('keydown', audio);
  function env(vol, t, len) { const g = ac.createGain(); g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(0.001, t + len); g.connect(out); return g; }
  // 음: 주파수 f1 → f2
  function tone(type, f1, f2, len, vol, at = 0) {
    const t = ac.currentTime + at, o = ac.createOscillator(); o.type = type;
    o.frequency.setValueAtTime(f1, t); o.frequency.exponentialRampToValueAtTime(f2, t + len);
    o.connect(env(vol, t, len)); o.start(t); o.stop(t + len);
  }
  // 잡음: 바람 소리, 타격음, 불소리의 재료
  function noise(filter, f1, f2, len, vol, at = 0, q = 1) {
    const t = ac.currentTime + at, s = ac.createBufferSource(), b = ac.createBiquadFilter(); s.buffer = noiseBuf; s.loop = true;
    b.type = filter; b.Q.value = q; b.frequency.setValueAtTime(f1, t); b.frequency.exponentialRampToValueAtTime(f2, t + len);
    s.connect(b); b.connect(env(vol, t, len)); s.start(t, Math.random() * .5); s.stop(t + len);
  }
  const SOUNDS = {
    click: () => tone('triangle', 520, 700, .05, .3),
    swing: () => noise('bandpass', 500, 2600, .16, 1.6, 0, 1),
    hit: () => { noise('lowpass', 3200, 300, .13, .9); tone('sine', 190, 55, .16, .8); },
    heavy: () => { noise('lowpass', 2400, 120, .3, 1); tone('sine', 140, 32, .38, 1); tone('square', 90, 40, .1, .25); },
    clang: () => { for (const f of [1180, 1770, 2630]) tone('triangle', f, f * .98, .35, .2); noise('highpass', 3000, 5000, .06, .4); },
    crit: () => { tone('square', 900, 1800, .09, .3); tone('square', 1350, 2700, .12, .12, .05); },
    cast: () => tone('sine', 320, 980, .28, .2),
    fire: () => { noise('lowpass', 900, 140, .5, 1); tone('sawtooth', 120, 40, .3, .25); },
    ice: () => { for (const [i, f] of [2100, 2800, 3500, 2400].entries()) tone('triangle', f, f * .8, .18, .16, i * .04); noise('highpass', 5000, 2500, .2, .3); },
    bolt: () => { noise('highpass', 1200, 4500, .09, .9); noise('bandpass', 2500, 180, .4, .9, .05); tone('sawtooth', 1500, 60, .22, .25); },
    light: () => { tone('sine', 1400, 700, .2, .3); tone('triangle', 2100, 1050, .16, .15); },
    heal: () => [523, 659, 784, 1047].forEach((f, i) => tone('sine', f, f * 1.01, .35, .2, i * .07)),
    guard: () => { tone('triangle', 420, 640, .2, .25); noise('bandpass', 900, 1500, .1, .25); },
    taunt: () => { tone('sawtooth', 170, 90, .35, .35); tone('square', 128, 80, .35, .16); },
    growl: () => { tone('sawtooth', 95, 60, .24, .35); noise('lowpass', 500, 180, .24, .5); },
    down: () => { tone('triangle', 330, 70, .5, .35); noise('lowpass', 500, 80, .25, .6, .28); },
    bond: () => [659, 988].forEach((f, i) => tone('triangle', f, f, .25, .2, i * .1)),
    duo: () => [392, 523, 659, 784, 1047].forEach((f, i) => tone('sawtooth', f, f, .4, .1, i * .06)),
    win: () => [523, 523, 523, 698, 659, 784].forEach((f, i) => tone('triangle', f, f, i > 3 ? .5 : .16, .28, [0, .13, .26, .39, .62, .8][i])),
    lose: () => [392, 349, 311, 233].forEach((f, i) => tone('triangle', f, f * .97, .45, .26, i * .28)),
  };
  fx.sound = n => { if (fx.volume > 0 && ac && ac.state === 'running') try { SOUNDS[n](); } catch { /* 소리가 없어도 게임은 계속된다 */ } };

  // ---- 움직임 ----
  const stage = document.getElementById('stage'), layer = document.getElementById('fx');
  const pic = e => e.querySelector('svg');
  function spot(e) { const s = stage.getBoundingClientRect(), r = pic(e).getBoundingClientRect(); return { x: r.left - s.left + r.width / 2, y: r.top - s.top + r.height * .55, w: r.width }; }
  function anim(node, frames, ms, opt) { return node && !calm ? node.animate(frames, { duration: ms / fx.speed, easing: 'ease-out', ...opt }) : null; }
  function piece(cls, x, y, size) {
    const n = document.createElement('i'); n.className = 'p ' + cls; n.style.cssText = `left:${x}px;top:${y}px;width:${size}px;height:${size}px`;
    layer.append(n); setTimeout(() => n.remove(), 1500); return n;
  }
  function burst(e, cls, n, size = 12, up = 0) {
    if (calm) return; const c = spot(e);
    for (let i = 0; i < n; i++) {
      const a = i / n * 6.28 + Math.random(), d = c.w * (.25 + Math.random() * .4), s = size * (.6 + Math.random() * .8);
      const p = piece(cls, c.x, c.y, s);
      anim(p, [{ transform: 'translate(-50%,-50%) scale(1)', opacity: 1 }, { transform: `translate(${Math.cos(a) * d}px,${Math.sin(a) * d - up}px) scale(.2)`, opacity: 0 }], 420 + Math.random() * 260, { fill: 'forwards' });
    }
  }
  const ring = (e, cls) => { if (calm) return; const c = spot(e); anim(piece('ring ' + cls, c.x, c.y, c.w * 1.1), [{ transform: 'translate(-50%,-50%) scale(.3)', opacity: 1 }, { transform: 'translate(-50%,-50%) scale(1.25)', opacity: 0 }], 520, { fill: 'forwards' }); };
  fx.shake = px => anim(document.getElementById('world'), [0, -px, px, -px * .6, px * .5, 0].map((v, i) => ({ transform: `translate(${v}px,${i % 2 ? px * .4 : 0}px)` })), 280);
  function slash(e, wide) { if (calm) return; const c = spot(e), n = piece('cut', c.x, c.y, c.w * (wide ? 1.5 : 1.1)); anim(n, [{ transform: 'translate(-50%,-50%) rotate(-50deg) scaleX(.1)', opacity: 1 }, { transform: 'translate(-50%,-50%) rotate(-38deg) scaleX(1)', opacity: 1, offset: .45 }, { transform: 'translate(-50%,-50%) rotate(-34deg) scaleX(1.1)', opacity: 0 }], 300, { fill: 'forwards' }); }
  async function shoot(from, to, cls, size, ms) {
    if (calm) return; const a = spot(from), b = spot(to), p = piece(cls, a.x, a.y, size), dx = b.x - a.x, dy = b.y - a.y;
    anim(p, [{ transform: 'translate(-50%,-50%) scale(.4)' }, { transform: `translate(calc(-50% + ${dx / 2}px),calc(-50% + ${dy / 2 - 34}px)) scale(1)` }, { transform: `translate(calc(-50% + ${dx}px),calc(-50% + ${dy}px)) scale(1.1)` }], ms, { easing: 'linear', fill: 'forwards' });
    await wait(ms); p.remove();
  }
  function strike(e) { // 번개 줄기
    if (calm) return; const c = spot(e), n = document.createElementNS('http://www.w3.org/2000/svg', 'svg'); let y = 0, d = `M${c.x} 0`;
    while (y < c.y) { y += 24; d += `L${c.x + (Math.random() - .5) * 46} ${Math.min(y, c.y)}`; }
    n.setAttribute('class', 'zap'); n.innerHTML = `<path d="${d}" stroke="#7cc4ff" stroke-width="9"/><path d="${d}" stroke="#fff" stroke-width="3"/>`;
    layer.append(n); setTimeout(() => n.remove(), 240 / fx.speed);
  }
  const arm = (e, frames, ms) => anim(e.querySelector('.arm'), frames.map(d => ({ transform: `rotate(${d}deg)` })), ms);

  // 달려가 때리고 돌아온다. 맞는 순간 impact()를 부른다.
  async function melee(from, to, heavy, impact) {
    const a = spot(from), b = spot(to), side = from.closest('#foes') ? -1 : 1, rows = Math.abs(b.y - a.y) > a.w * .8; // 폰에서는 적과 아군이 위아래 줄에 선다
    const dx = b.x - a.x - side * (a.w + b.w) * (rows ? .26 : .36), dy = (b.y - a.y) * (rows ? 3 : 1);
    const s = pic(from), hold = { fill: 'forwards' }; from.style.zIndex = 3;
    anim(s, [{ transform: 'none' }, { transform: `translateX(${-side * 16}px) rotate(${-side * 7}deg)` }], heavy ? 240 : 130, hold);
    arm(from, [0, side * -75], heavy ? 240 : 130); await wait(heavy ? 250 : 135);
    anim(s, [{ transform: `translateX(${-side * 16}px) rotate(${-side * 7}deg)` }, { transform: `translate(${dx * .6}px,${dy * .5 - (heavy ? 56 : 14)}px) rotate(${side * 4}deg)` }, { transform: `translate(${dx}px,${dy * .3}px) rotate(${side * 9}deg)` }], heavy ? 270 : 190, { ...hold, easing: 'ease-in' });
    arm(from, [side * -75, side * -95, side * 55], heavy ? 300 : 230);
    fx.sound('swing'); await wait(heavy ? 270 : 190);
    impact(); await wait(heavy ? 170 : 110); // 맞는 순간 잠깐 멈춰 타격감을 준다
    const back = anim(s, [{ transform: `translate(${dx}px,${dy * .3}px) rotate(${side * 9}deg)` }, { transform: `translate(${dx * .4}px,${dy * .1 - 22}px)` }, { transform: 'none' }], 300, hold);
    await wait(310); s.getAnimations().forEach(x => { if (!(x instanceof CSSAnimation)) x.cancel(); }); back?.cancel(); from.style.zIndex = '';
  }
  async function cast(from) {
    fx.sound('cast'); ring(from, 'mp'); arm(from, [0, -38, -30, 0], 620);
    anim(pic(from), [{ transform: 'none' }, { transform: 'translateY(-12px)' }, { transform: 'none' }], 480); await wait(300);
  }
  // skill 하나를 보여 준다. to = 대상 요소들
  fx.play = async (skill, from, to, impact) => {
    const first = to[0] || from;
    switch (skill) {
      case 'slash': case 'axe': return melee(from, first, false, () => { slash(first); impact(); });
      case 'smash': case 'crush': return melee(from, first, true, () => { slash(first, true); burst(first, 'dust', 9, 15); fx.shake(9); impact(); });
      case 'duo': fx.sound('duo'); ring(from, 'gold'); await wait(350); return melee(from, first, true, () => { slash(first, true); burst(first, 'gold', 18, 16); fx.shake(12); impact(); });
      case 'bite': fx.sound('growl'); return melee(from, first, from.classList.contains('troll'), () => { slash(first); if (from.classList.contains('troll')) fx.shake(9); impact(); });
      case 'sweep': fx.sound('taunt'); await anim(pic(from), [{ transform: 'none' }, { transform: 'translateY(-42px)' }, { transform: 'none' }], 460, { easing: 'ease-in-out' })?.finished; to.forEach(t => burst(t, 'dust', 7, 16)); fx.shake(13); impact(); return wait(250);
      case 'fire': await cast(from); await shoot(from, first, 'flame', 44, 330); fx.sound('fire'); burst(first, 'ember', 16, 18, 26); fx.shake(6); impact(); return wait(200);
      case 'spark': await cast(from); await shoot(from, first, 'orb', 22, 260); burst(first, 'orb', 8); impact(); return wait(150);
      case 'light': await cast(from); await shoot(from, first, 'glow', 26, 230); fx.sound('light'); burst(first, 'glow', 9); impact(); return wait(150);
      case 'freeze': await cast(from); await shoot(from, first, 'ice', 28, 280); fx.sound('ice'); burst(first, 'ice', 14, 16); impact(); return wait(200);
      case 'bolt': await cast(from); fx.sound('bolt'); to.forEach(strike); fx.shake(7); to.forEach(t => burst(t, 'orb', 8)); impact(); return wait(250);
      case 'heal': case 'healall': case 'potion': await cast(from); fx.sound('heal'); to.forEach(t => { ring(t, 'hp'); burst(t, 'leaf', 10, 11, 44); }); impact(); return wait(250);
      case 'guard': fx.sound('guard'); ring(from, 'mp'); impact(); return wait(250);
      case 'cover': fx.sound('guard'); anim(pic(from), [{ transform: 'none' }, { transform: `translateX(${(spot(first).x - spot(from).x) * .55}px)` }, { transform: 'none' }], 620); ring(first, 'gold'); impact(); return wait(450);
      case 'taunt': fx.sound('taunt'); ring(from, 'red'); arm(from, [0, -60, 0, -60, 0], 520); anim(pic(from), [{ transform: 'none' }, { transform: 'scale(1.12)' }, { transform: 'none' }], 480); impact(); return wait(400);
      default: impact(); return wait(350);
    }
  };
  fx.hurt = (e, side, big) => {
    anim(pic(e), [{ transform: 'none', filter: 'brightness(2.6)' }, { transform: `translateX(${side * (big ? 24 : 13)}px) rotate(${side * (big ? 8 : 4)}deg)`, filter: 'brightness(1)' }, { transform: 'none', filter: 'none' }], big ? 380 : 270);
    burst(e, 'spark', big ? 10 : 6, 9);
  };
  fx.wait = wait; fx.unlockAudio = audio; fx.state = () => ac && ac.state; fx.names = Object.keys(SOUNDS);
  return fx;
})();
