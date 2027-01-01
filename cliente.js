/* Menú digital de Sal y Mar — página para los clientes.
   Se abre desde el QR de la mesa: …/#CLAVE.MESA
   El pedido viaja cifrado a la app de la caja; el mesero lo acepta y lo manda a cocina. */
'use strict';
const $ = s => document.querySelector(s);
const esc = s => String(s == null ? '' : s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
const money = n => '$' + Number(n || 0).toLocaleString('es-MX', { minimumFractionDigits: 0, maximumFractionDigits: 2 });
const rid = () => Array.from(crypto.getRandomValues(new Uint8Array(16)), x => 'abcdefghijkmnpqrstuvwxyz23456789'[x % 32]).join('');

const H = decodeURIComponent(location.hash.slice(1)).split('.');
const KEY = rmNormCode(H[0] || ''), TABLE = parseInt(H[1]) || 0;
const LS = 'sym_menu_' + KEY.slice(0, 6) + '_' + TABLE;
const C = { keys: null, conns: [], menu: null, beat: 0, cat: 'all', sheet: null, gone: false };
let cart = load('cart', []), mine = load('orders', []);
function load(k, d) { try { const v = JSON.parse(localStorage.getItem(LS + k)); return v == null ? d : v; } catch (e) { return d; } }
function save() { try { localStorage.setItem(LS + 'cart', JSON.stringify(cart)); localStorage.setItem(LS + 'orders', JSON.stringify(mine.slice(-20))); } catch (e) { } }
function toast(t, ms = 2200) { const e = document.createElement('div'); e.className = 'toast'; e.textContent = t; document.body.appendChild(e); setTimeout(() => e.remove(), ms); }

const item = id => C.menu && C.menu.items.find(i => i.id === id);
const catOf = id => (C.menu.cats.find(c => c.id === id) || { i: '🍽️', n: '' });
const priceOf = (it, v) => { if (it.vs) { const x = it.vs.find(a => a[0] === v); return x ? x[1] : null; } return it.open ? null : it.p; };
const priceTxt = it => it.vs ? it.vs.map(v => `${esc(v[0])} ${money(v[1])}`).join(' · ') : it.open ? 'Precio según tamaño' : money(it.p);
const cartN = () => cart.reduce((a, c) => a + c.q, 0);
const cartTotal = () => cart.reduce((a, c) => { const it = item(c.id); const p = it ? priceOf(it, c.v) : null; return a + (p == null ? 0 : p * c.q); }, 0);
const cartOpen = () => cart.some(c => { const it = item(c.id); return it && priceOf(it, c.v) == null; });

/* ---------------- Conexión ---------------- */
async function start() {
  if (!KEY || KEY.length < 12 || !TABLE) { $('#main').innerHTML = `<div class="center"><div class="big">📷</div><b>Escanea el código QR de tu mesa</b><br>para ver el menú y hacer tu pedido.</div>`; return; }
  $('#mesa').hidden = false; $('#mesa').innerHTML = `<span>MESA</span>${TABLE}`;
  if (!window.crypto || !crypto.subtle || !window.WebSocket) { $('#main').innerHTML = `<div class="center"><div class="big">⚠️</div>Tu navegador no es compatible.<br>Pide tu orden con el mesero.</div>`; return; }
  C.keys = await mdDerive(KEY);
  C.conns = rmBrokers().map(u => { const c = new MiniMqtt(u); c.onMessage = onMsg; c.subscribe(C.keys.topic + '/m'); c.subscribe(C.keys.topic + '/t'); mine.forEach(o => { if (!done(o)) c.subscribe(C.keys.topic + '/a/' + o.id); }); c.start(); return c; });
  setTimeout(() => { if (!C.menu && !C.gone) $('#main').innerHTML = `<div class="center"><div class="spin"></div>Sigue cargando…<br><small>Revisa tu internet. Si no carga, pide con tu mesero.</small></div>`; }, 12000);
  setInterval(tick, 5000);
}
const done = o => ['aceptado', 'rechazado', 'invalido'].includes(o.st);
async function onMsg(topic, p) {
  const T = C.keys.topic;
  if (topic === T + '/m') {
    if (!p.length) { C.gone = true; C.menu = null; $('#chips').hidden = true; $('#main').innerHTML = `<div class="center"><div class="big">🌊</div><b>El menú digital no está disponible en este momento.</b><br>Pide con tu mesero, con gusto te atiende.</div>`; paintBar(); return; }
    try { const m = await rmDecrypt(C.keys.key, p); if (!m || !Array.isArray(m.items)) return; C.menu = m; C.gone = false; if (!C.menu.beat) C.menu.beat = 0; cart = cart.filter(c => item(c.id)); save(); render(); } catch (e) { }
  } else if (topic === T + '/t') {
    if (!p.length) return; try { const b = await rmDecrypt(C.keys.key, p); C.beat = Date.parse(b.now) || 0; paintWarn(); } catch (e) { }
  } else if (topic.startsWith(T + '/a/')) {
    if (!p.length) return;
    const id = topic.slice(T.length + 3), o = mine.find(x => x.id === id); if (!o) return;
    try { const a = await rmDecrypt(C.keys.key, p); if (a.st && a.st !== o.st) { o.st = a.st; save(); paintBar(); if (C.sheet === 'status') statusSheet(); if (a.st === 'aceptado') toast('✅ ¡Tu pedido ya se está preparando!', 3500); } } catch (e) { }
  }
}
function tick() {
  paintWarn();
  // reenviar los pedidos que aún no confirma la caja
  mine.filter(o => o.st === 'enviando' && o.payload).forEach(o => { if (Date.now() - (o.last || 0) > 15000) { o.last = Date.now(); const b = Uint8Array.from(atob(o.payload), c => c.charCodeAt(0)); C.conns.forEach(c => c.publish(C.keys.topic + '/o/' + o.id, b, true)); } });
  if (C.sheet === 'status') statusSheet();
}
function paintWarn() {
  const off = C.menu && C.beat && Date.now() - C.beat > 180000;
  $('#warn').innerHTML = off ? `<div class="warn">⚠️ La caja del restaurante no está conectada ahora. Tu pedido le llegará cuando se conecte; si tienes prisa, avísale al mesero.</div>` : '';
}

/* ---------------- Menú ---------------- */
function render() {
  const m = C.menu; if (!m) return;
  const chips = $('#chips'); chips.hidden = false;
  chips.innerHTML = `<button class="chip ${C.cat === 'all' ? 'on' : ''}" data-c="all">⭐ Todo</button>` + m.cats.map(c => `<button class="chip ${C.cat === c.id ? 'on' : ''}" data-c="${esc(c.id)}">${esc(c.i)} ${esc(c.n)}</button>`).join('');
  const inCart = {}; cart.forEach(c => inCart[c.id] = (inCart[c.id] || 0) + c.q);
  $('#main').innerHTML = m.cats.filter(c => C.cat === 'all' || C.cat === c.id).map(c => {
    const its = m.items.filter(i => i.c === c.id); if (!its.length) return '';
    return `<div class="sec">${esc(c.i)} ${esc(c.n)}</div>` + its.map(i => `<div class="it">${i.img ? `<img class="ph" loading="lazy" src="photos/${esc(i.img)}.jpg" alt="">` : `<div class="ph">${esc(c.i)}</div>`}
      <div class="in"><div class="nm">${esc(i.n)}${inCart[i.id] ? `<span class="qty">${inCart[i.id]}</span>` : ''}</div>${i.d ? `<div class="ds">${esc(i.d)}</div>` : ''}<div class="pr">${priceTxt(i)}</div></div>
      <button class="add" data-add="${esc(i.id)}" aria-label="Agregar">+</button></div>`).join('');
  }).join('');
  paintBar(); paintWarn();
}
function paintBar() {
  const b = $('#bar'), n = cartN(), act = mine.filter(o => !done(o)).length;
  if (n && C.menu) { b.className = 'bar'; b.dataset.go = 'cart'; b.innerHTML = `<span>🛒 Ver mi pedido (${n})</span><span>${money(cartTotal())}${cartOpen() ? ' +' : ''}</span>`; }
  else if (mine.length) { b.className = 'bar st'; b.dataset.go = 'status'; b.innerHTML = `<span>📋 Mis pedidos${act ? ' (' + act + ' en proceso)' : ''}</span><span>Ver ›</span>`; }
  else b.className = 'bar hide';
}

/* ---------------- Hojas ---------------- */
function openSheet(html) { closeSheet(); const o = document.createElement('div'); o.className = 'ov'; o.id = 'ov'; o.innerHTML = `<div class="sh">${html}</div>`; o.addEventListener('click', e => { if (e.target === o) closeSheet(); }); document.body.appendChild(o); }
function closeSheet() { const o = $('#ov'); if (o) o.remove(); C.sheet = null; }
function addSheet(id) {
  const it = item(id); if (!it) return;
  C.pick = { id, v: it.vs ? it.vs[0][0] : '', q: 1 };
  C.sheet = 'add';
  const draw = () => openSheet(`<h2>${esc(it.n)}<button class="x" data-x>✕</button></h2>${it.d ? `<p class="note">${esc(it.d)}</p>` : ''}
    ${it.vs ? it.vs.map(v => `<button class="opt ${C.pick.v === v[0] ? 'on' : ''}" data-v="${esc(v[0])}"><span>${esc(v[0])}</span><span>${money(v[1])}</span></button>`).join('') : it.open ? '<p class="note">💬 El precio depende del tamaño de la mojarra; el mesero te lo confirma.</p>' : `<div class="pr" style="font-size:20px">${money(it.p)}</div>`}
    <div class="stp"><button data-q="-1">−</button><b>${C.pick.q}</b><button data-q="1">+</button></div>
    <label>Indicaciones (opcional)</label><input id="nt" maxlength="120" placeholder="Ej. sin cebolla, poco picante" value="${esc(C.pick.nt || '')}">
    <button class="btn" data-ok>Agregar al pedido${priceOf(it, C.pick.v) != null ? ' · ' + money(priceOf(it, C.pick.v) * C.pick.q) : ''}</button>`);
  C.redraw = () => { C.pick.nt = ($('#nt') || {}).value || ''; draw(); C.sheet = 'add'; };
  draw(); C.sheet = 'add';
}
function cartSheet() {
  C.sheet = 'cart';
  if (!cart.length) { closeSheet(); paintBar(); return; }
  openSheet(`<h2>🛒 Mi pedido · Mesa ${TABLE}<button class="x" data-x>✕</button></h2>
    ${cart.map((c, k) => { const it = item(c.id); const p = it ? priceOf(it, c.v) : null; return `<div class="ci"><div class="in"><b>${esc(it ? it.n : '?')}</b>${c.v ? ` <span class="note">(${esc(c.v)})</span>` : ''}${c.nt ? `<div class="note">📝 ${esc(c.nt)}</div>` : ''}<div class="pr">${p == null ? 'según tamaño' : money(p * c.q)}</div></div>
      <div class="mini"><button data-cq="${k}" data-d="-1">−</button><b>${c.q}</b><button data-cq="${k}" data-d="1">+</button></div></div>`; }).join('')}
    <div class="tot"><span>Total${cartOpen() ? ' *' : ''}</span><span>${money(cartTotal())}</span></div>
    ${cartOpen() ? '<div class="note">* Sin contar lo que tiene precio según tamaño.</div>' : ''}
    <label>Tu nombre (opcional)</label><input id="nm" maxlength="40" value="${esc(load('name', ''))}" placeholder="Para que el mesero te ubique">
    <label>Comentario para el mesero (opcional)</label><textarea id="on" rows="2" maxlength="200" placeholder="Ej. traer todo al mismo tiempo"></textarea>
    <button class="btn" data-send>📨 Enviar pedido al mesero</button>
    <button class="btn g" data-x>Seguir viendo el menú</button>`);
  C.sheet = 'cart';
}
function statusSheet() {
  C.sheet = 'status';
  const S = { enviando: ['⏳ Enviando tu pedido…', 'wait'], recibido: ['📥 El mesero ya recibió tu pedido y lo está revisando', 'wait'], aceptado: ['✅ ¡Pedido aceptado! Ya se está preparando', 'ok'], rechazado: ['❌ Tu pedido no fue aceptado. Pregúntale a tu mesero', 'no'], invalido: ['❌ No se pudo leer tu pedido. Pide con tu mesero', 'no'] };
  const html = `<h2>📋 Mis pedidos · Mesa ${TABLE}<button class="x" data-x>✕</button></h2>` + mine.slice().reverse().map(o => {
    const [t, cl] = S[o.st] || S.enviando; const late = o.st === 'enviando' && Date.now() - o.at > 60000;
    return `<div class="ord"><div class="s ${cl}">${t}</div>${late ? '<div class="note">Tarda más de lo normal. Si pasa más tiempo, avísale al mesero.</div>' : ''}<div class="note">${new Date(o.at).toLocaleTimeString('es-MX', { hour: '2-digit', minute: '2-digit' })} · ${o.items.map(i => `${i.q} × ${esc(i.n)}${i.v ? ' (' + esc(i.v) + ')' : ''}`).join(', ')}</div></div>`;
  }).join('') + `<button class="btn g" data-x>Volver al menú</button>`;
  const sh = $('#ov .sh'); if (sh && $('#ov').dataset.k === 'status') sh.innerHTML = html; else { openSheet(html); $('#ov').dataset.k = 'status'; C.sheet = 'status'; }
}
async function send() {
  if (!cart.length || !C.keys) return;
  const last = mine[mine.length - 1];
  if (last && Date.now() - last.at < 15000) { toast('Espera unos segundos para enviar otro pedido'); return; }
  const name = ($('#nm') || {}).value || '', note = ($('#on') || {}).value || '';
  try { localStorage.setItem(LS + 'name', JSON.stringify(name.trim())); } catch (e) { }
  const id = rid();
  const body = { table: TABLE, t: new Date().toISOString(), name: name.trim(), note: note.trim(), items: cart.map(c => ({ id: c.id, v: c.v || '', q: c.q, nt: c.nt || '' })) };
  const p = await rmEncrypt(C.keys.key, body, false);
  C.conns.forEach(c => { c.subscribe(C.keys.topic + '/a/' + id); c.publish(C.keys.topic + '/o/' + id, p, true); });
  mine.push({ id, at: Date.now(), last: Date.now(), st: 'enviando', payload: btoa(String.fromCharCode(...p)), items: cart.map(c => { const it = item(c.id); return { n: it ? it.n : '?', v: c.v, q: c.q }; }) });
  cart = []; save(); render(); statusSheet();
}

/* ---------------- Eventos ---------------- */
document.addEventListener('click', e => {
  const t = e.target.closest('button'); if (!t) return;
  if (t.dataset.c) { C.cat = t.dataset.c; render(); window.scrollTo({ top: $('#chips').offsetTop, behavior: 'smooth' }); }
  else if (t.dataset.add) addSheet(t.dataset.add);
  else if (t.dataset.v !== undefined && C.sheet === 'add') { C.pick.v = t.dataset.v; C.redraw(); }
  else if (t.dataset.q && C.sheet === 'add') { C.pick.q = Math.max(1, Math.min(30, C.pick.q + +t.dataset.q)); C.redraw(); }
  else if (t.dataset.ok !== undefined) {
    const p = C.pick, nt = (($('#nt') || {}).value || '').trim();
    const ex = cart.find(c => c.id === p.id && c.v === p.v && (c.nt || '') === nt);
    if (ex) ex.q = Math.min(30, ex.q + p.q); else cart.push({ id: p.id, v: p.v, q: p.q, nt });
    save(); closeSheet(); render(); toast('✔ Agregado a tu pedido');
  }
  else if (t.dataset.cq !== undefined) { const c = cart[+t.dataset.cq]; if (c) { c.q += +t.dataset.d; if (c.q <= 0) cart.splice(+t.dataset.cq, 1); save(); render(); cartSheet(); } }
  else if (t.dataset.send !== undefined) send();
  else if (t.dataset.x !== undefined) { closeSheet(); paintBar(); }
  else if (t.id === 'bar') { if (t.dataset.go === 'cart') cartSheet(); else statusSheet(); }
});
start().catch(e => { $('#main').innerHTML = `<div class="center"><div class="big">⚠️</div>No se pudo abrir el menú.<br>Pide con tu mesero.</div>`; });
