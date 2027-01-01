/* =====================================================================
   Conexión remota Sal y Mar (compartido por la caja y el Servidor).
   - Cliente MQTT 3.1.1 mínimo sobre WebSocket seguro (sin librerías).
   - Se usan 3 servidores públicos MQTT a la vez; si uno falla, sigue el otro.
   - Todo viaja CIFRADO (AES-256-GCM) con una llave que sale del código de la
     caja (12 caracteres). Sin el código nadie puede leer ni encontrar los datos.
   ===================================================================== */
'use strict';
const RM_BROKERS_DEFAULT = ['wss://broker.emqx.io:8084/mqtt', 'wss://broker.hivemq.com:8884/mqtt', 'wss://test.mosquitto.org:8081/mqtt'];
function rmBrokers() { try { const t = JSON.parse(localStorage.getItem('sym_test_brokers') || 'null'); if (Array.isArray(t) && t.length) return t; } catch (e) { } return RM_BROKERS_DEFAULT; }
const RM_ALPHA = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

class MiniMqtt {
  constructor(url) { this.url = url; this.subs = []; this.last = {}; this.ws = null; this.up = false; this.buf = new Uint8Array(0); this.pid = 1; this.fails = 0; this.stopped = true; this.onMessage = null; this.onStatus = null; this.pong = 0; }
  start() { if (!this.stopped) return; this.stopped = false; this._open(); }
  stop() {
    this.stopped = true; clearTimeout(this.rt); clearInterval(this.pt);
    const ws = this.ws; this.ws = null; this.up = false;
    if (ws) { try { if (ws.readyState === 1) ws.send(new Uint8Array([0xE0, 0])); ws.close(); } catch (e) { } }
  }
  subscribe(topic) { if (!this.subs.includes(topic)) this.subs.push(topic); if (this.up) this._sub(topic); }
  publish(topic, payload, retain = true) {
    const p = typeof payload === 'string' ? new TextEncoder().encode(payload) : payload;
    if (retain) this.last[topic] = p;
    if (this.up) this._pub(topic, p, retain);
  }
  _status(up) { if (this.onStatus) try { this.onStatus(up, this); } catch (e) { } }
  _open() {
    if (this.stopped) return;
    let ws;
    try { ws = new WebSocket(this.url, ['mqtt']); } catch (e) { this._retry(); return; }
    ws.binaryType = 'arraybuffer'; this.ws = ws; this.buf = new Uint8Array(0);
    let dead = false;
    const to = setTimeout(() => { if (!this.up && this.ws === ws) try { ws.close(); } catch (e) { } }, 12000);
    const down = () => {
      if (dead) return; dead = true; clearTimeout(to);
      if (this.ws !== ws) return;
      this.ws = null; this.up = false; clearInterval(this.pt); this._status(false); this._retry();
    };
    ws.onopen = () => {
      const id = 'sym' + Array.from(crypto.getRandomValues(new Uint8Array(10)), x => RM_ALPHA[x % RM_ALPHA.length]).join('');
      this._send(this._pkt(0x10, [0, 4, 77, 81, 84, 84, 4, 0x02, 0, 60], this._str(id)));
    };
    ws.onmessage = ev => { if (this.ws === ws && ev.data instanceof ArrayBuffer) this._feed(new Uint8Array(ev.data)); };
    ws.onclose = down; ws.onerror = down;
  }
  _retry() {
    if (this.stopped) return;
    this.fails++;
    clearTimeout(this.rt);
    this.rt = setTimeout(() => this._open(), Math.min(30000, 1000 * Math.pow(2, Math.min(this.fails, 5))));
  }
  _send(bytes) { try { if (this.ws && this.ws.readyState === 1) this.ws.send(bytes); } catch (e) { } }
  _str(s) { const b = new TextEncoder().encode(s); return [b.length >> 8, b.length & 255, ...b]; }
  _pkt(head, ...parts) {
    let n = 0; parts.forEach(p => n += p.length);
    const len = []; let x = n; do { let d = x % 128; x = Math.floor(x / 128); if (x > 0) d |= 128; len.push(d); } while (x > 0);
    const out = new Uint8Array(1 + len.length + n); out[0] = head; out.set(len, 1);
    let o = 1 + len.length; parts.forEach(p => { out.set(p, o); o += p.length; });
    return out;
  }
  _sub(topic) { const id = this.pid = (this.pid % 65000) + 1; this._send(this._pkt(0x82, [id >> 8, id & 255], this._str(topic), [0])); }
  _pub(topic, p, retain) { this._send(this._pkt(0x30 | (retain ? 1 : 0), this._str(topic), p)); }
  _feed(chunk) {
    const b = new Uint8Array(this.buf.length + chunk.length); b.set(this.buf); b.set(chunk, this.buf.length); this.buf = b;
    while (this.buf.length >= 2) {
      let mult = 1, rem = 0, i = 1, d;
      do { if (i >= this.buf.length) return; d = this.buf[i++]; rem += (d & 127) * mult; mult *= 128; if (i > 5) { try { this.ws.close(); } catch (e) { } return; } } while (d & 128);
      if (this.buf.length < i + rem) return;
      const head = this.buf[0], body = this.buf.slice(i, i + rem);
      this.buf = this.buf.slice(i + rem);
      this._handle(head, body);
    }
  }
  _handle(head, b) {
    const type = head >> 4;
    if (type === 2) { // CONNACK
      if (b[1] !== 0) { try { this.ws.close(); } catch (e) { } return; }
      this.up = true; this.fails = 0; this.pong = Date.now();
      this.subs.forEach(t => this._sub(t));
      Object.keys(this.last).forEach(t => this._pub(t, this.last[t], true));
      clearInterval(this.pt);
      this.pt = setInterval(() => {
        if (Date.now() - this.pong > 70000) { try { this.ws.close(); } catch (e) { } return; }
        this._send(new Uint8Array([0xC0, 0]));
      }, 25000);
      this._status(true);
    } else if (type === 3) { // PUBLISH
      const qos = (head >> 1) & 3, tl = (b[0] << 8) | b[1];
      const topic = new TextDecoder().decode(b.subarray(2, 2 + tl));
      let i = 2 + tl;
      if (qos > 0) { const id = [b[i], b[i + 1]]; i += 2; if (qos === 1) this._send(new Uint8Array([0x40, 2, id[0], id[1]])); }
      if (this.onMessage) try { this.onMessage(topic, b.subarray(i), this); } catch (e) { }
    } else if (type === 13) { this.pong = Date.now(); } // PINGRESP
  }
}

/* ------------------------ Código y cifrado ------------------------ */
function rmNormCode(s) { return String(s || '').toUpperCase().replace(/[^A-Z0-9]/g, '').split('').filter(c => RM_ALPHA.includes(c)).join(''); }
function rmFmtCode(c) { c = rmNormCode(c); return c.replace(/(.{4})(?=.)/g, '$1-'); }
function rmNewCode() { return Array.from(crypto.getRandomValues(new Uint8Array(12)), x => RM_ALPHA[x % RM_ALPHA.length]).join(''); }
async function rmDerive(code) {
  code = rmNormCode(code);
  const base = await crypto.subtle.importKey('raw', new TextEncoder().encode(code), 'PBKDF2', false, ['deriveBits']);
  const bits = new Uint8Array(await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: new TextEncoder().encode('salymar-remoto-v1'), iterations: 120000 }, base, 512));
  const key = await crypto.subtle.importKey('raw', bits.slice(0, 32), { name: 'AES-GCM' }, false, ['encrypt', 'decrypt']);
  const hex = Array.from(bits.slice(32, 48), x => x.toString(16).padStart(2, '0')).join('');
  return { key, topic: 'sym1/' + hex };
}
/* Menú digital: clave propia (la de los QR), distinta del código de "Ver desde casa" */
async function mdDerive(code) {
  code = rmNormCode(code);
  const base = await crypto.subtle.importKey('raw', new TextEncoder().encode(code), 'PBKDF2', false, ['deriveBits']);
  const bits = new Uint8Array(await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: new TextEncoder().encode('salymar-menu-v1'), iterations: 40000 }, base, 512));
  const key = await crypto.subtle.importKey('raw', bits.slice(0, 32), { name: 'AES-GCM' }, false, ['encrypt', 'decrypt']);
  const hex = Array.from(bits.slice(32, 48), x => x.toString(16).padStart(2, '0')).join('');
  return { key, topic: 'symm/' + hex };
}
async function rmGz(bytes, dir) {
  const s = new Blob([bytes]).stream().pipeThrough(dir ? new CompressionStream('gzip') : new DecompressionStream('gzip'));
  return new Uint8Array(await new Response(s).arrayBuffer());
}
/* Formato: [1 byte versión/compresión][12 bytes IV][datos cifrados] */
async function rmEncrypt(key, obj, gz = true) {
  let bytes = new TextEncoder().encode(JSON.stringify(obj)), z = 0;
  if (gz && window.CompressionStream) { try { bytes = await rmGz(bytes, true); z = 1; } catch (e) { bytes = new TextEncoder().encode(JSON.stringify(obj)); } }
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const c = new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, bytes));
  const out = new Uint8Array(13 + c.length); out[0] = z ? 2 : 1; out.set(iv, 1); out.set(c, 13);
  return out;
}
async function rmDecrypt(key, p) {
  if (!p || p.length < 30 || (p[0] !== 1 && p[0] !== 2)) throw new Error('formato');
  let bytes = new Uint8Array(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: p.slice(1, 13) }, key, p.slice(13)));
  if (p[0] === 2) bytes = await rmGz(bytes, false);
  return JSON.parse(new TextDecoder().decode(bytes));
}
