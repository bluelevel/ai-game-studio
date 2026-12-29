// 저장: 이 브라우저 안에 보관한다. 다른 기기로 옮길 때는 저장 코드(글자)로 주고받는다.
window.Save = (() => {
  const KEY = 'party-save:';
  const SLOTS = { auto: '자동 저장', stage: '전투 시작 지점', 1: '슬롯 1', 2: '슬롯 2', 3: '슬롯 3' };
  function put(slot, data) {
    try { localStorage.setItem(KEY + slot, JSON.stringify({ v: 1, at: Date.now(), ...data })); return true; } catch { return false; }
  }
  // 읽은 것은 믿지 않는다. 규칙 쪽 restore가 아는 값만 골라 새로 만든다.
  function get(slot) { try { return check(JSON.parse(localStorage.getItem(KEY + slot))); } catch { return null; } }
  const remove = slot => { try { localStorage.removeItem(KEY + slot); } catch { /* 지울 것이 없다 */ } };
  function check(raw) {
    if (!raw || raw.v !== 1 || !['battle', 'camp', 'end'].includes(raw.phase)) return null;
    const S = Rules.restore(raw.S);
    return S && { S, phase: raw.phase, view: raw.view, camp: raw.camp, at: Number(raw.at) || 0 };
  }
  const encode = data => { let s = ''; for (const b of new TextEncoder().encode(JSON.stringify({ v: 1, at: Date.now(), ...data }))) s += String.fromCharCode(b); return btoa(s); };
  function decode(code) { try { return check(JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(code.replace(/\s/g, '')), c => c.charCodeAt(0))))); } catch { return null; } }
  return { SLOTS, put, get, remove, check, encode, decode };
})();
