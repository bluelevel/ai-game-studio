// 화면과 진행 순서. 한 라운드: 카이(플레이어) → 리나 → 보른 → 세라 → 적
{
  const R = Rules, $ = id => document.getElementById(id);
  const esc = t => String(t).replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
  const FAST = new URLSearchParams(location.search).has('fast');
  if (FAST) FX.speed = 60;
  const wait = FX.wait;
  const MATES = ['rina', 'born', 'sera'];
  const TIPS = { slash: '기본 공격', smash: '큰 피해', cover: '동료가 맞을 공격을 대신 받음', potion: 'HP 40 회복', guard: '피해 절반, MP 4 회복' };
  const ORDERS = ['알아서 해', '한 놈만 집중 공격해', '치료를 우선해', '방어하면서 버텨'];

  let S, phase = 'title', turn = null, saved = null, view = {}, camp = null, run = 0;

  // ---- 배경 ----
  const tree = (x, y, h, c) => `<path fill="${c}" d="M${x} ${y - h}q${h * .1} ${h * .3} ${h * .24} ${h * .42}l-${h * .1}-${h * .02}q${h * .06} ${h * .22} ${h * .22} ${h * .36}h-${h * .3}V${y}h-${h * .1}v-${h * .24}h-${h * .3}q${h * .16}-${h * .14} ${h * .22}-${h * .36}l-${h * .1} ${h * .02}q${h * .14}-${h * .12} ${h * .22}-${h * .42}z"/>`;
  const PHONE = matchMedia('(max-width:700px) and (orientation:portrait)');
  let sceneNow = [false, false];
  function scene(night, bridge) {
    sceneNow = [night, bridge]; $('scene').setAttribute('viewBox', PHONE.matches ? innerHeight > 660 ? '330 0 560 620' : '420 90 600 330' : '0 0 1200 420');
    const c = night ? ['#0b1730', '#27436a', '#1d3350', '#152842', '#0f1f33', '#1c3338', '#12272b'] : ['#4a3a6b', '#ffa06b', '#b55a5c', '#7b3f55', '#4b2d47', '#38504a', '#263b38'];
    const row = (n, y, h, col, o) => Array.from({ length: n }, (_, i) => tree(o + i * 1250 / n, y + (i * 37 % 14), h + (i * 53 % 50), col)).join('');
    $('scene').innerHTML = `<defs><linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop stop-color="${c[0]}"/><stop offset=".72" stop-color="${c[1]}"/></linearGradient></defs>
      <rect width="1200" height="420" fill="url(#sky)"/><circle cx="820" cy="${night ? 135 : 190}" r="${night ? 34 : 62}" fill="${night ? '#eef3ff' : '#ffe2a6'}"/>
      <path d="M0 230q160-90 330-30t330-40 300 30 240-30v260H0z" fill="${c[2]}"/>${row(15, 300, 120, c[3], 10)}${row(9, 325, 190, c[4], -30)}
      ${bridge ? `<path d="M560 420V285q50-55 100 0v135zM1010 420V270q50-55 100 0v150z" fill="#5d5566"/><path d="M430 262h330l22 26-30 14H430zM960 258h240v44H985l-18-18z" fill="#857b8c"/><path d="M430 262h330l8 9H430zM960 258h240v9H957z" fill="#b5a9b4"/>` : ''}
      <path d="M0 312q300-26 620-8t580-10v126H0z" fill="${c[5]}"/><path d="M0 372q340-20 700-4t500-8v60H0z" fill="${c[6]}"/>${PHONE.matches ? `<path d="M0 416h1200v220H0z" fill="${c[6]}"/><path d="M0 500q300-34 620-10t580-14v160H0z" fill="#0a1c20" opacity=".35"/>` : ''}`;
  }

  // ---- 그리기 ----
  const bar = (n, m, cls) => `<span class="bar ${cls || ''}"><i style="width:${n / m * 100}%"></i></span>`;
  const status = u => u.side === 'foe'
    ? (u.hp <= 0 ? '' : u.frozen ? '얼어붙음' : plotting ? '작전 짜는 중' : u.intent.sweep ? '전체 공격 준비' : `${R.realTarget(S, u)?.name || ''} 노림`)
    : [u.taunt && '도발', u.guard && '방어', u.coverBy && '보호받음'].filter(Boolean).join(' ');
  const unitHtml = u => `<button type="button" class="unit ${u.kind || ''}" data-id="${u.id}" tabindex="-1">${Sprites.svg(u.kind || u.id)}<span class="tag"><b>${u.name}</b><span class="hp"></span>${bar(u.hp, u.max)}${u.mmax ? bar(u.mp, u.mmax, 'mp') : ''}<span class="aim"></span></span></button>`;
  const el = id => document.querySelector(`.unit[data-id="${id}"]`);
  function drawUnits() {
    document.body.dataset.phase = phase; drawPlots();
    const foes = phase === 'camp' || phase === 'end' ? [] : S.foes;
    for (const [box, list] of [['allies', S.party], ['foes', foes]]) {
      const key = list.map(u => u.id).join();
      if ($(box).dataset.key !== key) { $(box).dataset.key = key; $(box).innerHTML = list.map(unitHtml).join(''); }
      for (const u of list) {
        const e = el(u.id), [hp, mp] = e.querySelectorAll('.bar i'), st = status(u);
        e.classList.toggle('down', u.hp <= 0); e.classList.toggle('frozen', !!u.frozen); e.classList.toggle('low', u.hp > 0 && u.hp / u.max < .3);
        e.querySelector('.hp').textContent = `${u.hp}/${u.max}`; e.querySelector('.aim').textContent = st || '\u00a0';
        hp.style.width = u.hp / u.max * 100 + '%'; if (mp) mp.style.width = u.mp / u.mmax * 100 + '%';
        e.setAttribute('aria-label', `${u.name} 체력 ${u.hp}/${u.max} ${st}`);
      }
    }
    $('place').textContent = phase === 'camp' ? '모닥불' : `${R.STAGES[S.stage].name}, ${S.round}라운드${S.journey > 1 ? `, ${S.journey}번째 여행` : ''}`;
    drawTurns();
  }
  function drawTurns() { // 행동 순서
    const show = phase === 'battle'; $('turns').hidden = !show; if (!show) return;
    $('turns').innerHTML = [...S.party, { id: 'foes', name: '적', hp: 1 }].map(u => `<li class="${turn === u.id ? 'now' : ''} ${u.hp <= 0 ? 'out' : ''}">${u.name}</li>`).join('');
  }
  // 말풍선과 생각 풍선
  function bubble(id, text, think) {
    hush(); const e = el(id); if (!e) return;
    const b = document.createElement('div'); b.className = 'bubble' + (think ? ' think' : ''); b.id = 'bubble'; b.textContent = text; $('stage').append(b);
    const s = $('stage').getBoundingClientRect(), p = e.querySelector('svg').getBoundingClientRect(), x = p.left - s.left + p.width / 2;
    b.style.left = R.clamp(x - b.offsetWidth / 2, 8, s.width - b.offsetWidth - 8) + 'px';
    b.style.top = Math.max(50, p.top - s.top - b.offsetHeight - 6) + 'px';
  }
  const hush = () => $('bubble')?.remove();
  // 기술별 쿨타임 칩
  const chips = u => `<div class="cds" aria-label="기술 쿨타임">${u.skills.map(k => {
    const sk = R.SKILLS[k], n = R.cooling(u, k), locked = !R.duoReady(S, u, k), poor = u.mp < sk.cost;
    if (!sk.cd) return '';
    const why = locked ? (R.get(S, sk.with).hp > 0 ? `리나 호감 ${sk.trust}부터` : '리나가 쓰러짐') : n ? `${n}라운드 뒤` : poor ? 'MP 부족' : '준비됨';
    return `<span class="${locked ? 'lock' : n ? 'cool' : poor ? 'poor' : 'ready'}" title="${sk.name}: ${why}">${sk.name.replace('합동기 ', '')}${locked ? `: ${why}` : n ? ` <b>${n}</b>` : ''}</span>`;
  }).join('')}</div>`;
  const memLi = (u, m) => `<li class="${R.precious(m) ? 'gem' : ''}">${esc(R.recall(u, m))}</li>`;
  function memHtml(u, a, b) { // 카드에는 새로 생긴 소중한 추억과 최근 기억만 조금 보인다
    const { treasures, recent } = R.memories(u), fresh = [...treasures].sort((x, y) => !!x.core - !!y.core || u.mem.indexOf(y) - u.mem.indexOf(x));
    return `<ul class="mem" aria-label="기억">${[...fresh.slice(0, a), ...recent.slice(0, b)].map(m => memLi(u, m)).join('')}</ul>`;
  }
  function openAlbum(id) {
    const u = R.get(S, id), { treasures, recent } = R.memories(u);
    const row = m => `<li class="${R.precious(m) ? 'gem' : ''}">${esc(R.recall(u, m))}<small>${m.core ? '여행 전부터' : m.j === 1 ? '첫 여행' : `${m.j}번째 여행`}</small></li>`;
    $('albumbody').innerHTML = `<h2 id="albumtitle">${u.name}의 추억 수첩</h2><h3>소중한 추억</h3><ul class="memlist">${treasures.map(row).join('')}</ul><h3>최근 기억</h3>${recent.length ? `<ul class="memlist">${recent.map(row).join('')}</ul>` : '<p class="thought">아직 없다.</p>'}<p class="thought">소중한 추억은 다음 여행에도 남는다. 최근 기억은 사소한 것부터 잊는다.</p>`;
    $('album').showModal();
  }
  $('minds').addEventListener('click', e => { const b = e.target.closest('[data-album]'); if (b) { FX.sound('click'); openAlbum(b.dataset.album); } });
  $('albumclose').addEventListener('click', () => $('album').close());
  function drawMinds() {
    const at = [$('minds').scrollLeft, ...[...$('minds').children].map(c => c.scrollTop)];
    $('minds').innerHTML = MATES.map(id => {
      const u = R.get(S, id), v = view[id] || {}, name = k => R.get(S, k).name;
      return `<article class="mind ${turn === id ? 'now' : ''} ${camp && camp.who === id ? 'sel' : ''}" id="mind-${id}"><header>${Sprites.face(id)}<h3>${u.name}<small>${u.job}${u.hp <= 0 ? ', 쓰러짐' : ''}</small></h3></header>
        ${v.busy ? '<p class="thought dots">생각하는 중</p>' : v.line ? `<p class="line">“${esc(v.line)}”</p>` : '<p class="thought">차례를 기다리고 있다.</p>'}
        ${v.thought && !v.busy ? `<p class="thought">속마음: ${esc(v.thought)}</p>` : ''}
        ${v.by && !v.busy ? `<div class="meta"><span class="${v.by}">${v.by === 'ai' ? 'AI 판단' : '기본 행동'}</span>${v.label ? `<span>${esc(v.label)}</span>` : ''}${v.refuse ? '<span class="no">명령 거부</span>' : ''}${v.ms ? `<span>${(v.ms / 1000).toFixed(1)}초</span>` : ''}${v.error ? `<span>${esc(v.error)}</span>` : ''}${v.delta ? `<span>호감 ${v.delta > 0 ? '+' : ''}${v.delta}</span>` : ''}</div>` : ''}
        ${phase === 'battle' || phase === 'title' ? chips(u) : ''}
        <div class="rel">${Object.entries(u.rel).map(([k, n]) => `<span>${name(k)}</span>${bar(n, 100)}<span>${Brain.relWord(n)} ${n}${gain[id + '>' + k] ? ` <b class="up">+${gain[id + '>' + k]}</b>` : ''}</span>`).join('')}</div>
        ${memHtml(u, 2, 1)}<button type="button" class="album" data-album="${id}">추억 수첩 (${R.memories(u).treasures.length})</button></article>`;
    }).join('');
    $('minds').scrollLeft = at[0]; [...$('minds').children].forEach((c, i) => { c.scrollTop = at[i + 1] || 0; }); // 다시 그려도 보던 자리를 지킨다
  }
  const WEB = location.protocol === 'https:' && !window.claude; // 인터넷에 올린 폰 버전. 연결할 AI가 없다
  function drawBrain() {
    const l = Brain.link, on = l.on && l.use;
    $('brain').className = on ? 'on' : '';
    $('brain').textContent = l.on ? (l.use ? `AI 켜짐: ${l.model}` : 'AI 꺼짐 (기본 행동)') : WEB ? '동료 판단: 기본 행동' : 'AI 연결 안 됨, 다시 찾기'; $('brain').disabled = WEB && !l.on;
  }
  const say = html => { $('ticker').innerHTML = html; };
  function log(text) { const li = document.createElement('li'); li.textContent = text; $('log').append(li); $('log').scrollTop = 1e6; }

  function pop(e, u) {
    const p = document.createElement('span');
    p.className = `pop ${e.type === 'heal' ? 'heal' : ''} ${e.crit ? 'crit' : ''}`;
    p.innerHTML = `${e.type === 'heal' ? '+' : ''}${e.n}${e.crit ? '<small>치명타!</small>' : e.block ? '<small>막음</small>' : ''}`;
    u.append(p); setTimeout(() => p.remove(), 1100);
  }
  // 규칙이 만든 사건 목록을 움직임, 소리, 숫자로 보여 준다
  const STALE = Symbol('다른 게임을 불러옴');
  const alive = me => { if (me !== run) throw STALE; };
  // 진행 중에 다른 저장을 불러오면 옛 진행은 여기서 조용히 멈춘다
  const go = job => job.catch(e => { if (e !== STALE) throw e; });
  async function show(ev, line) {
    const me = run;
    const act = ev.find(e => e.type === 'act'), hits = ev.filter(e => e.n), foe = S.foes.some(f => f.id === act.from);
    log(act.text + (line ? ` “${line}”` : '')); say(esc(act.text));
    if (line) { bubble(act.from, line); await wait(Math.min(2200, 700 + line.length * 38)); alive(me); }
    const ids = [...new Set(hits.filter(e => !e.recoil && (act.skill !== 'duo' || e.type === 'dmg')).map(e => e.to))];
    if (!ids.length && act.to) ids.push(act.to);
    await FX.play(act.skill, el(act.from), ids.map(el), () => {
      alive(me);
      drawUnits(); let loud = '';
      for (const e of hits) {
        const u = el(e.to), big = e.crit || ['smash', 'crush', 'duo', 'fire'].includes(act.skill) || act.from === 'troll';
        pop(e, u);
        if (e.type === 'dmg') { FX.hurt(u, foe ? -1 : 1, big); if (e.crit) FX.sound('crit'); loud = e.block ? 'clang' : loud === 'clang' ? loud : big ? 'heavy' : 'hit'; }
        log(`  ${R.get(S, e.to).name} ${e.type === 'heal' ? '회복' : '피해'} ${e.n}${e.crit ? ' (치명타)' : ''}`);
      }
      if (loud && !['bolt', 'freeze', 'light'].includes(act.skill)) FX.sound(loud); else if (loud) FX.sound('hit');
      if (act.skill === 'duo') FX.sound('heal');
      for (const e of ev) if (e.type === 'down') { log(e.text); say(`<b>${esc(e.text)}</b>`); FX.sound('down'); }
    });
    alive(me);
    const felt = ev.filter(e => e.type === 'feel');
    for (const e of felt) {
      const key = e.who + '>' + e.about, who = R.get(S, e.who).name, about = R.get(S, e.about).name;
      gain[key] = (gain[key] || 0) + e.d; log(`  ${who}의 ${about} 호감도 +${e.d}`);
    }
    drawMinds(); await wait(420); alive(me); hush();
    if (felt.length) {
      FX.sound('bond');
      const e = felt[0], u = R.get(S, e.who), now = Brain.relWord(u.rel[e.about]);
      const rose = now !== Brain.relWord(u.rel[e.about] - e.d) ? `, 이제 “${now}”` : '';
      say(`<b>${R.josa(u.name, '이가')}</b> ${R.josa(R.get(S, e.about).name, '을를')} 다시 보게 됐다 (호감 +${e.d}${rose})`); await wait(1300); alive(me);
    }
    const gem = ev.filter(e => e.type === 'treasure');
    for (const e of gem) log(`  ${R.get(S, e.who).name}의 소중한 추억: ${e.text}`);
    if (gem.length) { say(`<b>${[...new Set(gem.map(e => R.get(S, e.who).name))].join(', ')}</b>의 소중한 추억이 되었다<br>“${esc(gem[0].text)}”`); FX.sound('bond'); await wait(1800); alive(me); }
    const un = ev.find(e => e.type === 'unlock');
    if (un) { log(un.text); say(`<b>${un.text}</b>`); FX.sound('duo'); await wait(2400); alive(me); }
  }

  // ---- 적의 속셈 ----
  let plots = {}, plotting = null;
  function drawPlots() {
    const box = $('plots'); box.hidden = phase !== 'battle'; if (box.hidden) { box.innerHTML = ''; return; }
    box.innerHTML = `<h3>적의 속셈</h3>` + (plotting ? '<p class="thought dots">적들이 작전을 짜는 중</p>' : R.live(S.foes).map(f => {
      const p = plots[f.id] || {};
      return `<p><b>${f.name}</b> → ${f.intent.sweep ? '전체 공격' : R.get(S, f.intent.target).name} <span class="by ${p.by}">${p.by === 'ai' ? 'AI 판단' : '기본 행동'}</span><br><span class="thought">${esc(p.thought || '')}</span></p>`;
    }).join(''));
  }
  // 플레이어가 고민하는 동안 적도 생각한다. 끝나면 노리는 대상이 화면에 나온다.
  function startPlot(me) {
    if (S.plotted === S.round) return;
    const job = Brain.plot(S).then(p => { if (me !== run) return; plots = S.plots = p; S.plotted = S.round; plotting = null; drawUnits(); drawPlots(); if (resolveTurn) checkpoint(); });
    if (Brain.link.on && Brain.link.use) plotting = job;
    return job;
  }

  // ---- 플레이어 차례 ----
  const orderHtml = () => `<label for="order">동료에게 내릴 명령 (자유롭게 입력)</label><div class="say"><input id="order" maxlength="60" autocomplete="off" value="${esc(S.order)}" placeholder="예: 보른, 리나를 지켜 줘"></div>
    <div class="chips">${ORDERS.map((o, i) => `<button type="button" data-order="${i}" aria-pressed="${i ? S.order === o : !S.order}">${o}</button>`).join('')}</div>`;
  const setOrder = v => { S.order = v.trim() === ORDERS[0] ? '' : v.trim(); document.querySelectorAll('[data-order]').forEach((b, i) => b.setAttribute('aria-pressed', i ? S.order === ORDERS[i] : !S.order)); };

  let hadDuo = false;
  let gain = {}; // 이번 라운드의 호감도 변화, 예: { 'rina>born': 10 }
  let chosen = null, resolveTurn = null;
  function drawPlay() {
    const acts = R.legal(S, 'kai'), k = R.get(S, 'kai');
    const skills = k.skills.map((id, i) => {
      const s = R.SKILLS[id], n = R.cooling(k, id), ok = acts.some(a => a.skill === id);
      const info = n ? `${n}라운드 뒤 사용 가능` : !ok && k.mp < s.cost ? 'MP 부족' : TIPS[id] + (s.cost ? `, MP ${s.cost}` : '') + (s.cd ? `, 쿨타임 ${s.cd}` : '');
      return `<button type="button" class="skill" data-skill="${id}" ${ok ? '' : 'disabled'}>${n ? `<i class="shade" style="height:${n / s.cd * 100}%"></i><b class="cd">${n}</b>` : ''}<kbd>${i + 1}</kbd>${s.name}${s.item ? ` ${S.potions}개` : ''}<small>${info}</small></button>`;
    });
    $('play').innerHTML = chosen
      ? `<h2>${R.SKILLS[chosen].name}, 누구에게?</h2><div class="keys">${acts.filter(a => a.skill === chosen).map((a, i) => `<button type="button" data-act="${a.id}"><kbd>${i + 1}</kbd>${a.label.split(' → ')[1]}<small>${a.hint}</small></button>`).join('')}<button type="button" data-back><kbd>Esc</kbd>뒤로</button></div>${orderHtml()}`
      : `<h2>카이의 차례</h2><div class="keys">${skills.join('')}</div>${orderHtml()}`;
    document.querySelectorAll('.unit').forEach(u => { const a = chosen && acts.find(x => x.skill === chosen && x.target === u.dataset.id); u.classList.toggle('pick', !!a); u.tabIndex = a ? 0 : -1; });
  }
  const doAct = id => { if (!resolveTurn) return; const f = resolveTurn; resolveTurn = null; chosen = null; document.querySelectorAll('.pick').forEach(u => { u.classList.remove('pick'); u.tabIndex = -1; }); f(id); };
  $('play').addEventListener('input', e => { if (e.target.id === 'order') setOrder(e.target.value); });
  $('play').addEventListener('click', e => {
    const b = e.target.closest('button'); if (!b) return;
    const d = b.dataset; FX.sound('click');
    if ('order' in d) { setOrder(ORDERS[d.order]); $('order').value = S.order; }
    else if (d.skill) { const only = R.legal(S, 'kai').find(a => a.skill === d.skill && !a.target); if (only) doAct(only.id); else { chosen = d.skill; drawPlay(); $('play').querySelector('[data-act]').focus({ preventScroll: true }); } }
    else if ('back' in d) { chosen = null; drawPlay(); }
    else if (d.act) doAct(d.act);
    else if (b.id === 'start') { if (sure(b, phase === 'title' && !!Save.get('auto'), '자동 저장이 지워집니다. 시작할까요?')) go(start(R.newGame(Date.now() % 1e9))); }
    else if (b.id === 'resume') load(Save.get('auto'));
    else if (b.id === 'retry') load(Save.get('stage'));
    else if (b.id === 'again') go(start(R.nextJourney(S, Date.now() % 1e9)));
    else if (b.id === 'leave') leaveCamp();
    else if (d.talk) { camp.who = d.talk; drawCamp(); drawMinds(); if (!PHONE.matches) $('talk').focus(); }
  });
  $('foes').parentElement.addEventListener('click', e => {
    const u = e.target.closest('.unit.pick'); if (!u) return peek(e.target.closest('.unit')?.dataset.id);
    const a = R.legal(S, 'kai').find(x => x.skill === chosen && x.target === u.dataset.id); if (a) doAct(a.id);
  });

  // 숫자 키로 고르고 Esc로 되돌린다
  addEventListener('keydown', e => {
    if (!resolveTurn || $('savebox').open || $('album').open || e.target.tagName === 'INPUT' || e.ctrlKey || e.metaKey || e.altKey) return;
    if (e.key === 'Escape') return void $('play').querySelector('[data-back]')?.click();
    if (/^[1-9]$/.test(e.key)) $('play').querySelectorAll(chosen ? '[data-act]' : '[data-skill]')[e.key - 1]?.click();
  });
  // ---- 폰 화면: 아래쪽 탭으로 한 화면씩 본다. PC에서는 모두 함께 보인다 ----
  let touched = false; // 플레이어가 직접 탭을 골랐으면 카이의 차례까지 바꾸지 않는다
  function tab(name, id) {
    document.body.dataset.tab = name; if (PHONE.matches) $('logbox').open = name === 'log';
    document.querySelectorAll('#tabs button').forEach(b => b.setAttribute('aria-pressed', b.dataset.tab === name));
    const card = id && $('mind-' + id); if (card && PHONE.matches) $('minds').scrollTo({ left: card.offsetLeft - 12, behavior: FAST ? 'auto' : 'smooth' });
  }
  const follow = (name, id) => { if (name === 'play') touched = false; if (!touched) tab(name, id); };
  const peek = id => { if (!PHONE.matches || !id || id === 'kai') return; touched = true; if (MATES.includes(id)) tab('minds', id); else tab('foes'); };
  $('tabs').addEventListener('click', e => { const b = e.target.closest('button'); if (!b) return; FX.sound('click'); touched = true; tab(b.dataset.tab); });
  const menu = open => { $('tools').classList.toggle('open', open); $('menu').setAttribute('aria-expanded', open); };
  $('menu').addEventListener('click', () => menu(!$('tools').classList.contains('open')));
  document.addEventListener('click', e => { if (!e.target.closest('#menu,#tools') || e.target.id === 'saves') menu(false); });
  PHONE.addEventListener('change', () => { scene(...sceneNow); tab('play'); });
  const keep = (k, v) => { try { return v === undefined ? localStorage.getItem(k) : localStorage.setItem(k, v); } catch { return null; } };
  function drawOptions() { $('volume').value = Math.round(FX.volume * 100); $('speed').textContent = `속도 ${FX.speed === 2 ? 2 : 1}배`; }
  $('volume').addEventListener('input', e => { FX.setVolume(e.target.value / 100); keep('party-volume', e.target.value); });
  $('volume').addEventListener('change', () => FX.sound('hit')); // 놓으면 타격음으로 크기를 들려준다
  $('speed').addEventListener('click', () => { FX.speed = FX.speed === 2 ? 1 : 2; keep('party-speed', FX.speed); drawOptions(); FX.sound('click'); });
  if (keep('party-mute')) FX.setVolume(0);
  if (keep('party-volume') !== null && keep('party-volume') !== undefined) FX.setVolume(Number(keep('party-volume')) / 100); if (!FAST && keep('party-speed') === '2') FX.speed = 2; drawOptions();

  // ---- 진행 ----
  // 안전한 시점(카이의 차례 시작, 모닥불, 여행 끝)에만 부른다. 그래서 저장은 늘 이 시점으로 돌아간다.
  function checkpoint() {
    saved = JSON.parse(JSON.stringify({ S, phase, view, camp })); window.claude?.hot?.snapshot?.(() => saved);
    if (phase === 'end' && !R.live(S.foes).length || phase !== 'end') Save.put('auto', saved); // 진 판은 자동 저장하지 않는다
    if (phase === 'battle' && S.round === 1) Save.put('stage', saved);
  }
  function reset() { // 화면과 진행을 비운다
    hush(); chosen = null; resolveTurn = null; plotting = null; turn = null; gain = {}; $('fx').innerHTML = '';
    $('foes').dataset.key = $('allies').dataset.key = '-'; // 빈 목록('')과 달라야 옛 그림이 지워진다
    $('log').innerHTML = ''; $('fire').hidden = true;
    return ++run;
  }
  async function start(s) {
    const me = reset(); S = s; plots = {}; gain = {}; view = {}; camp = null; phase = 'battle'; $('log').innerHTML = '';
    await battle(me);
  }
  async function battle(me) {
    phase = 'battle'; gain = {}; $('fire').hidden = true; scene(false, S.stage === 1);
    for (;;) {
      turn = 'kai'; follow('play'); hush(); plots = S.plots || {}; plotting = null; const plan = startPlot(me); drawUnits(); drawMinds(); checkpoint();
      if (R.get(S, 'kai').hp > 0) {
        say(S.round === 1 ? `<b>${R.STAGES[S.stage].name}</b> 적이 길을 막았다.` : '');
        drawPlay();
        const id = await new Promise(r => { resolveTurn = r; });
        if (me !== run) return;
        gain = {};
        const text = $('order').value; setOrder(text);
        $('play').innerHTML = `<h2>동료들의 차례</h2><p>명령: ${S.order ? `“${esc(S.order)}”` : '알아서 판단'}</p>`;
        await show(R.perform(S, 'kai', id));
      } else $('play').innerHTML = '<h2>카이가 쓰러졌다</h2><p>동료들이 스스로 싸운다.</p>';
      if (plotting) { say('적들이 작전을 짜는 중이다.'); for (const f of R.live(S.foes).slice(0, 1)) bubble(f.id, '음', true); }
      await plan; if (me !== run) return; hush();
      for (const id of MATES) {
        if (R.outcome(S) || R.get(S, id).hp <= 0) continue;
        turn = id; view[id] = { busy: true }; drawMinds(); follow('minds', id); drawTurns(); if (Brain.link.on && Brain.link.use) bubble(id, '음', true);
        const d = await Brain.decide(S, id);
        if (me !== run) return;
        view[id] = d; drawMinds(); drawBrain();
        if (d.refuse) { R.remember(R.get(S, id), `카이의 "${S.order}" 명령을 거부했다`, 1, 'refuse'); log(`${R.get(S, id).name}: 명령 거부`); }
        await show(R.perform(S, id, d.action), d.line);
      }
      turn = 'foes'; drawMinds(); drawTurns();
      if (!R.outcome(S)) { say('적의 차례'); await wait(500); alive(me); }
      for (const f of S.foes) { if (me !== run) return; if (!R.outcome(S) && f.hp > 0) {
        // 도발이나 감싸기로 대상이 바뀌었거나 얼었다면 준비한 말은 하지 않는다
        const own = !f.frozen && (f.intent.sweep || R.realTarget(S, f)?.id === f.intent.target);
        await show(R.foeAct(S, f.id), own ? plots[f.id]?.line : undefined);
      } }
      const o = R.outcome(S);
      if (o === 'lose') return finish(me, false);
      if (o === 'win') { hadDuo = !!S.duo; R.cheer(S); }
      if (o === 'win') return S.stage === 0 ? enterCamp(me) : finish(me, true);
      R.startRound(S);
    }
  }

  const FIRE = `<svg viewBox="0 0 120 110"><ellipse cx="60" cy="98" rx="56" ry="11" fill="#0b191c"/><path d="M14 90l88-14 4 10-88 14zM18 76l88 14-4 10-88-14z" fill="#6d4428"/><path d="M60 4q30 32 26 56-3 24-26 24T34 60q0-16 14-28 2 10 8 12 8-18 4-40z" fill="#ff7d54"/><path d="M61 36q16 18 13 32-3 14-14 14T46 68q0-9 8-16 2 6 5 6 4-10 2-22z" fill="#ffd98a"/></svg>`;
  async function enterCamp(me) {
    for (const id of MATES) R.remember(R.get(S, id), S.party.some(p => p.hp <= 0) ? '어스름 숲길에서 누군가 쓰러졌지만 겨우 이겼다' : '어스름 숲길 전투에서 모두 살아서 이겼다', 2, 'win');
    R.rest(S); turn = null; hush(); FX.sound('win'); phase = 'camp'; camp = { who: 'rina', talks: { rina: [], born: [], sera: [] } }; view = {}; checkpoint();
    drawCampScene(); say(`모두 상처를 돌보고 물약 하나를 얻었다. 함께 이겨 서로 호감 +5${S.duo && !hadDuo ? '<br><b>리나가 보른에게 호감을 느낀다. 합동기 “방패와 빛”을 쓸 수 있다!</b>' : ''}`);
    for (const id of MATES) {
      view[id] = { busy: true }; drawMinds();
      const r = await Brain.campLine(S, id); if (me !== run || phase !== 'camp') return;
      view[id] = r; camp.talks[id].push({ who: R.get(S, id).name, text: r.line }); drawCampLog(); drawMinds();
    }
    checkpoint();
  }
  function drawCampScene() { follow('play'); scene(true); $('fire').innerHTML = FIRE; $('fire').hidden = false; drawUnits(); drawCamp(); drawMinds(); }
  function drawCamp() {
    $('play').innerHTML = `<h2>모닥불 앞에서</h2><div class="chips" style="margin:0 0 8px">${MATES.map(id => `<button type="button" data-talk="${id}" aria-pressed="${camp.who === id}">${R.get(S, id).name}</button>`).join('')}</div>
      <ul class="chat" id="chat"></ul><form id="talkform"><label for="talk">${R.get(S, camp.who).name}에게 할 말</label><div class="say"><input id="talk" maxlength="80" autocomplete="off" placeholder="예: 아까는 고마웠어"><button>말하기</button></div></form>
      <p style="margin-top:12px"><button type="button" class="go" id="leave">무너진 다리로 출발</button></p>`;
    drawCampLog();
    $('talkform').addEventListener('submit', talk);
  }
  function drawCampLog() { const c = $('chat'); if (!c) return; c.innerHTML = camp.talks[camp.who].map(t => `<li><b>${esc(t.who)}</b> ${esc(t.text)}</li>`).join(''); c.scrollTop = 1e6; }
  async function talk(e) {
    e.preventDefault();
    const text = $('talk').value.trim(), id = camp.who, me = run; if (!text || view[id]?.busy) return;
    $('talk').value = ''; const h = camp.talks[id], before = [...h]; h.push({ who: '카이', text }); view[id] = { busy: true }; drawCampLog(); drawMinds();
    const r = await Brain.campReply(S, id, text, before); if (me !== run || !camp) return;
    const delta = R.talkFeel(S, id, r.feeling);
    R.remember(R.get(S, id), `모닥불에서 카이가 "${text}"라고 말했다`, Math.abs(r.feeling) >= 4 ? 4 : Math.abs(r.feeling) >= 3 ? 3 : 1);
    h.push({ who: R.get(S, id).name, text: r.line }); view[id] = { ...r, delta }; if (phase === 'camp') { drawCampLog(); drawMinds(); checkpoint(); }
  }
  function leaveCamp() { const me = ++run; camp = null; view = {}; S.order = ''; R.startStage(S, 1); S.plotted = 0; go(battle(me)); }

  async function finish(me, won, loaded) {
    phase = 'end'; follow('play'); camp = null; turn = null; hush(); if (!loaded) FX.sound(won ? 'win' : 'lose'); if (won && !loaded) R.rest(S);
    scene(won); $('fire').innerHTML = FIRE; $('fire').hidden = !won; drawUnits();
    say(won ? '<b>승리</b> 다리를 되찾았다.' : '<b>패배</b> 일행이 모두 쓰러졌다.');
    $('play').innerHTML = `<h2>${won ? '여행이 끝났다' : '다시 도전할까?'}</h2><p>${won ? '동료들이 이번 여행을 돌아본다.' : '다른 명령을 내리거나 모닥불에서 다른 말을 건네 보자.'}</p>${won ? '<button type="button" class="go" id="again">기억을 안고 다시 떠나기</button> ' : Save.get('stage') ? '<button type="button" class="go" id="retry">이 전투 다시 하기</button> ' : ''}<button type="button" id="start">처음부터 다시</button>${won ? '<p class="thought" style="margin-top:8px">다시 떠나면 동료의 기억, 호감도, 합동기가 이어진다.</p>' : ''}`;
    if (!loaded) view = {}; drawMinds(); checkpoint();
    if (won) for (const id of MATES) { if (view[id]?.line) continue; view[id] = { busy: true }; drawMinds(); const r = await Brain.campLine(S, id, true); if (me !== run) return; view[id] = r; drawMinds(); checkpoint(); }
  }

  function title() {
    const old = Save.get('auto');
    follow('play'); S = R.newGame(7); scene(false); drawUnits(); drawMinds();
    $('play').innerHTML = `<h2>카이가 되어 일행을 이끈다</h2><p>카이만 직접 조종한다. 동료 셋은 성격, 관계, 기억을 보고 스스로 행동하고, 명령을 거부하기도 한다. 전투에서 겪은 일은 기억에 남는다.</p>${old ? `<button type="button" class="go" id="resume">이어하기</button> <button type="button" id="start">새로 시작</button><p class="thought" style="margin-top:8px">${summary(old)}</p>` : '<button type="button" class="go" id="start">전투 시작</button>'}`;
  }
  // ---- 저장과 불러오기 ----
  const str = (v, n) => typeof v === 'string' ? v.slice(0, n) : '';
  function load(d) { // d는 Save.check를 통과한 것
    if (!d) return false;
    const me = reset(); S = d.S; phase = d.phase; view = {}; camp = null; plots = S.plots || {};
    for (const id of MATES) {
      const v = d.view?.[id]; if (!v || !v.line) continue;
      view[id] = { line: str(v.line, 200), thought: str(v.thought, 200), label: str(v.label, 60), by: v.by === 'ai' ? 'ai' : 'rule', refuse: v.refuse === true };
    }
    if (phase === 'camp') {
      camp = { who: MATES.includes(d.camp?.who) ? d.camp.who : 'rina', talks: {} };
      for (const id of MATES) camp.talks[id] = (Array.isArray(d.camp?.talks?.[id]) ? d.camp.talks[id] : []).slice(-40).map(t => ({ who: str(t?.who, 10), text: str(t?.text, 200) }));
      drawCampScene(); say('모닥불 앞이다.'); checkpoint();
    } else go(phase === 'battle' ? battle(me) : finish(me, !R.live(S.foes).length, true));
    return true;
  }
  const place = d => d.phase === 'camp' ? '모닥불' : d.phase === 'end' ? '여행 끝' : `${R.STAGES[d.S.stage].name} ${d.S.round}라운드`;
  const summary = d => `${d.S.journey > 1 ? `${d.S.journey}번째 여행, ` : ''}${place(d)}, 카이를 향한 호감 ${MATES.map(id => `${R.get(d.S, id).name} ${R.get(d.S, id).rel.kai}`).join(' ')}${d.at ? ` (${new Date(d.at).toLocaleString('ko-KR', { month: 'long', day: 'numeric', hour: 'numeric', minute: '2-digit' })})` : ''}`;
  // 되돌릴 수 없는 버튼은 한 번 더 눌러야 실행된다
  function sure(b, need, ask) {
    if (!need || b.dataset.sure) return true;
    const old = b.textContent; b.dataset.sure = '1'; b.textContent = ask;
    setTimeout(() => { if (b.isConnected) { delete b.dataset.sure; b.textContent = old; } }, 4000);
    return false;
  }
  const note = t => { $('savemsg').textContent = t; };
  // 카이의 차례나 모닥불이면 지금 상태를, 동료나 적이 움직이는 중이면 이번 라운드 시작을 저장한다
  function current() { if (resolveTurn || phase === 'camp' && camp && !MATES.some(id => view[id]?.busy)) checkpoint(); return saved; }
  function drawSlots() {
    $('slots').innerHTML = ['auto', 'stage', '1', '2', '3'].map(k => {
      const name = Save.SLOTS[k], d = Save.get(k), hand = /\d/.test(k); if (!d && !hand) return '';
      return `<div class="slot"><div><b>${name}</b><small>${d ? summary(d) : '비어 있음'}</small></div><div class="row">${hand ? `<button type="button" data-save="${k}" ${saved ? '' : 'disabled'}>저장</button>` : ''}${d ? `<button type="button" data-load="${k}">불러오기</button>` : ''}${d && hand ? `<button type="button" data-del="${k}">지우기</button>` : ''}</div></div>`;
    }).join('');
    $('codeout').disabled = !saved;
  }
  $('saves').addEventListener('click', () => { FX.sound('click'); note(saved ? '게임은 라운드마다 자동으로 저장됩니다.' : '저장은 게임을 시작한 뒤에 할 수 있습니다.'); drawSlots(); $('savebox').showModal(); });
  $('saveclose').addEventListener('click', () => $('savebox').close());
  $('slots').addEventListener('click', e => {
    const b = e.target.closest('button'); if (!b) return;
    const { save, load: from, del } = b.dataset;
    if (save) { if (!sure(b, !!Save.get(save), '덮어쓸까요?')) return; const ok = Save.put(save, current()); drawSlots(); note(ok ? `${Save.SLOTS[save]}에 저장했습니다.` : '이 브라우저가 저장을 막고 있습니다. 아래의 저장 코드를 이용하세요.'); if (ok) FX.sound('bond'); }
    if (from) { const d = Save.get(from); $('savebox').close(); load(d); }
    if (del && sure(b, true, '정말 지울까요?')) { Save.remove(del); drawSlots(); note('지웠습니다.'); }
  });
  $('codeout').addEventListener('click', async () => {
    $('code').value = Save.encode(current()); $('code').select();
    try { await navigator.clipboard.writeText($('code').value); note('저장 코드를 복사했습니다. 다른 기기에서 붙여넣으세요.'); } catch { note('위 칸의 코드를 직접 복사하세요.'); }
  });
  $('codein').addEventListener('click', () => { const d = Save.decode($('code').value); if (!d) return note('올바른 저장 코드가 아닙니다. 빠진 글자가 없는지 확인하세요.'); $('savebox').close(); load(d); });

  function boot(d) { if (!load(d && Save.check({ v: 1, ...d }))) title(); }
  $('brain').addEventListener('click', async () => {
    if (Brain.link.on) Brain.link.use = !Brain.link.use;
    else { $('brain').textContent = 'AI 찾는 중'; await Brain.connect() || await Brain.connectClaude(); }
    drawBrain();
  });
  drawBrain();
  const hot = window.claude?.hot;
  if (hot?.ready) hot.ready(boot); else boot(hot?.data);
  (async () => { await Brain.connect() || await Brain.connectClaude(); drawBrain(); })();
  // 홈 화면에 설치하고 인터넷 없이도 열 수 있게 한다
  if (WEB && 'serviceWorker' in navigator) navigator.serviceWorker.register('sw.js').catch(() => {});
}
