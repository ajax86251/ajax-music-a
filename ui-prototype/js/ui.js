/* ============================================================
   Ajax Music · UI 基础组件：图标 / 封面 / 弹层 / Toast
   ============================================================ */

/* ---------- 图标库（Feather 风格线性图标，随主题颜色） ---------- */
const ICONS = {
  play: '<polygon points="7 4 20 12 7 20 7 4" fill="currentColor" stroke="none"/>',
  pause: '<line x1="8" y1="5" x2="8" y2="19"/><line x1="16" y1="5" x2="16" y2="19"/>',
  prev: '<polygon points="19 20 9 12 19 4 19 20" fill="currentColor" stroke="none"/><line x1="5" y1="19" x2="5" y2="5"/>',
  next: '<polygon points="5 4 15 12 5 20 5 4" fill="currentColor" stroke="none"/><line x1="19" y1="5" x2="19" y2="19"/>',
  shuffle: '<polyline points="16 3 21 3 21 8"/><line x1="4" y1="20" x2="21" y2="3"/><polyline points="21 16 21 21 16 21"/><line x1="15" y1="15" x2="21" y2="21"/><line x1="4" y1="4" x2="9" y2="9"/>',
  repeat: '<polyline points="17 1 21 5 17 9"/><path d="M3 11V9a4 4 0 0 1 4-4h14"/><polyline points="7 23 3 19 7 15"/><path d="M21 13v2a4 4 0 0 1-4 4H3"/>',
  repeatOne: '<polyline points="17 1 21 5 17 9"/><path d="M3 11V9a4 4 0 0 1 4-4h14"/><polyline points="7 23 3 19 7 15"/><path d="M21 13v2a4 4 0 0 1-4 4H3"/><text x="12" y="14.5" font-size="8" text-anchor="middle" fill="currentColor" stroke="none" font-family="Arial" font-weight="bold">1</text>',
  heart: '<path d="M20.84 4.61a5.5 5.5 0 0 0-7.78 0L12 5.67l-1.06-1.06a5.5 5.5 0 0 0-7.78 7.78l1.06 1.06L12 21.23l7.78-7.78 1.06-1.06a5.5 5.5 0 0 0 0-7.78z"/>',
  heartFill: '<path d="M20.84 4.61a5.5 5.5 0 0 0-7.78 0L12 5.67l-1.06-1.06a5.5 5.5 0 0 0-7.78 7.78l1.06 1.06L12 21.23l7.78-7.78 1.06-1.06a5.5 5.5 0 0 0 0-7.78z" fill="currentColor" stroke="none"/>',
  music: '<path d="M9 18V5l12-2v13"/><circle cx="6" cy="18" r="3"/><circle cx="18" cy="16" r="3"/>',
  home: '<path d="M3 9l9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><polyline points="9 22 9 12 15 12 15 22"/>',
  library: '<path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20"/><path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z"/>',
  search: '<circle cx="11" cy="11" r="8"/><line x1="21" y1="21" x2="16.65" y2="16.65"/>',
  settings: '<line x1="4" y1="21" x2="4" y2="14"/><line x1="4" y1="10" x2="4" y2="3"/><line x1="12" y1="21" x2="12" y2="12"/><line x1="12" y1="8" x2="12" y2="3"/><line x1="20" y1="21" x2="20" y2="16"/><line x1="20" y1="12" x2="20" y2="3"/><line x1="1" y1="14" x2="7" y2="14"/><line x1="9" y1="8" x2="15" y2="8"/><line x1="17" y1="16" x2="23" y2="16"/>',
  more: '<circle cx="12" cy="12" r="1.5" fill="currentColor" stroke="none"/><circle cx="5" cy="12" r="1.5" fill="currentColor" stroke="none"/><circle cx="19" cy="12" r="1.5" fill="currentColor" stroke="none"/>',
  queue: '<line x1="8" y1="6" x2="21" y2="6"/><line x1="8" y1="12" x2="21" y2="12"/><line x1="8" y1="18" x2="21" y2="18"/><line x1="3" y1="6" x2="3.01" y2="6"/><line x1="3" y1="12" x2="3.01" y2="12"/><line x1="3" y1="18" x2="3.01" y2="18"/>',
  folder: '<path d="M22 19a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h5l2 3h9a2 2 0 0 1 2 2z"/>',
  plus: '<line x1="12" y1="5" x2="12" y2="19"/><line x1="5" y1="12" x2="19" y2="12"/>',
  trash: '<polyline points="3 6 5 6 21 6"/><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"/>',
  refresh: '<polyline points="1 4 1 10 7 10"/><path d="M3.51 15a9 9 0 1 0 2.13-9.36L1 10"/>',
  clock: '<circle cx="12" cy="12" r="10"/><polyline points="12 6 12 12 16 14"/>',
  chevronLeft: '<polyline points="15 18 9 12 15 6"/>',
  chevronRight: '<polyline points="9 18 15 12 9 6"/>',
  chevronDown: '<polyline points="6 9 12 15 18 9"/>',
  close: '<line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/>',
  check: '<polyline points="20 6 9 17 4 12"/>',
  edit: '<path d="M11 4H4a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-7"/><path d="M18.5 2.5a2.121 2.121 0 0 1 3 3L12 15l-4 1 1-4 9.5-9.5z"/>',
  disc: '<circle cx="12" cy="12" r="10"/><circle cx="12" cy="12" r="3" fill="currentColor" stroke="none"/>',
  user: '<path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2"/><circle cx="12" cy="7" r="4"/>',
  lyrics: '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><polyline points="14 2 14 8 20 8"/><line x1="16" y1="13" x2="8" y2="13"/><line x1="16" y1="17" x2="8" y2="17"/>',
  headphones: '<path d="M3 18v-6a9 9 0 0 1 18 0v6"/><path d="M21 19a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h3zM3 19a2 2 0 0 0 2 2h1a2 2 0 0 0 2-2v-3a2 2 0 0 0-2-2H3z"/>',
  zap: '<polygon points="13 2 3 14 12 14 11 22 21 10 12 10 13 2"/>',
  barChart: '<line x1="12" y1="20" x2="12" y2="10"/><line x1="18" y1="20" x2="18" y2="4"/><line x1="6" y1="20" x2="6" y2="16"/>',
  hardDrive: '<line x1="22" y1="12" x2="2" y2="12"/><path d="M5.45 5.11 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z"/><line x1="6" y1="16" x2="6.01" y2="16"/><line x1="10" y1="16" x2="10.01" y2="16"/>',
  info: '<circle cx="12" cy="12" r="10"/><line x1="12" y1="16" x2="12" y2="12"/><line x1="12" y1="8" x2="12.01" y2="8"/>',
  moon: '<path d="M21 12.79A9 9 0 1 1 11.21 3 7 7 0 0 0 21 12.79z"/>',
  sun: '<circle cx="12" cy="12" r="5"/><line x1="12" y1="1" x2="12" y2="3"/><line x1="12" y1="21" x2="12" y2="23"/><line x1="4.22" y1="4.22" x2="5.64" y2="5.64"/><line x1="18.36" y1="18.36" x2="19.78" y2="19.78"/><line x1="1" y1="12" x2="3" y2="12"/><line x1="21" y1="12" x2="23" y2="12"/><line x1="4.22" y1="19.78" x2="5.64" y2="18.36"/><line x1="18.36" y1="5.64" x2="19.78" y2="4.22"/>',
  download: '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/>',
  grip: '<circle cx="9" cy="5" r="1.4" fill="currentColor" stroke="none"/><circle cx="9" cy="12" r="1.4" fill="currentColor" stroke="none"/><circle cx="9" cy="19" r="1.4" fill="currentColor" stroke="none"/><circle cx="15" cy="5" r="1.4" fill="currentColor" stroke="none"/><circle cx="15" cy="12" r="1.4" fill="currentColor" stroke="none"/><circle cx="15" cy="19" r="1.4" fill="currentColor" stroke="none"/>',
  flame: '<path d="M8.5 14.5A2.5 2.5 0 0 0 11 12c0-1.38-.5-2-1-3-1.072-2.143-.224-4.054 2-6 .5 2.5 2 4.9 4 6.5 2 1.6 3 3.5 3 5.5a7 7 0 1 1-14 0c0-1.153.433-2.294 1-3a2.5 2.5 0 0 0 2.5 2.5z"/>',
  playCircle: '<circle cx="12" cy="12" r="10"/><polygon points="10 8 16 12 10 16 10 8" fill="currentColor" stroke="none"/>',
};

function icon(name, cls = '') {
  const body = ICONS[name] || ICONS.music;
  return `<svg class="ic ${cls}" viewBox="0 0 24 24" aria-hidden="true">${body}</svg>`;
}

/* ---------- 工具函数 ---------- */
function esc(s) {
  return String(s == null ? '' : s)
    .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
}

function fmtTime(sec) {
  sec = Math.max(0, Math.floor(sec || 0));
  const m = Math.floor(sec / 60), s = sec % 60;
  return `${m}:${String(s).padStart(2, '0')}`;
}

function fmtTotal(sec) {
  const h = Math.floor(sec / 3600), m = Math.floor((sec % 3600) / 60);
  return h > 0 ? `${h} 小时 ${m} 分钟` : `${m} 分钟`;
}

function hashStr(str) {
  let h = 5381;
  for (let i = 0; i < str.length; i++) h = ((h << 5) + h + str.charCodeAt(i)) | 0;
  return Math.abs(h);
}

/* ---------- 封面生成：有本地封面优先显示，否则渐变 + 首字 ---------- */
const GRADS = [
  ['#4568dc', '#b06ab3'], ['#f857a6', '#ff5858'], ['#11998e', '#38ef7d'],
  ['#f2994a', '#f2c94c'], ['#00c6ff', '#0072ff'], ['#6441a5', '#2a0845'],
  ['#232526', '#414345'], ['#fc4a1a', '#f7b733'], ['#396afc', '#2948ff'],
  ['#8e2de2', '#4a00e0'], ['#00b09b', '#96c93d'], ['#f953c6', '#b91d73'],
];

function gradFor(name) {
  const g = GRADS[hashStr(name || '♪') % GRADS.length];
  return `linear-gradient(135deg, ${g[0]}, ${g[1]})`;
}

function firstChar(name) {
  const t = (name || '').trim().replace(/^[《「(（\[【]+/, '');
  return Array.from(t)[0] || '♪';
}

function coverData(input) {
  if (input && typeof input === 'object') {
    const name = input.album || input.title || input.name || '♪';
    return {
      name,
      artwork: input.artwork || input.artworkPath || input.cover || input.coverUrl || '',
    };
  }
  return { name: input || '♪', artwork: '' };
}

// 通用封面元素：歌曲对象可带 artwork/artworkPath/cover/coverUrl
function coverHtml(input, cls = '') {
  const { name, artwork } = coverData(input);
  const bg = artwork
    ? `background-image:url("${esc(artwork)}");background-size:cover;background-position:center`
    : `background:${gradFor(name)}`;
  return `<div class="cover ${cls}" style="${bg}">${artwork ? '' : `<span>${esc(firstChar(name))}</span>`}</div>`;
}

// 歌手圆形头像
function avatarHtml(name, cls = 'lg') {
  return `<div class="avatar ${cls}" style="background:${gradFor(name)}"><span>${esc(firstChar(name))}</span></div>`;
}

/* ---------- Toast ---------- */
let _toastTimer = null;
function toast(msg) {
  const root = document.getElementById('toast-root');
  const el = document.createElement('div');
  el.className = 'toast show';
  el.textContent = msg;
  root.appendChild(el);
  setTimeout(() => { el.classList.remove('show'); }, 1600);
  setTimeout(() => el.remove(), 1900);
  clearTimeout(_toastTimer);
}

/* ---------- 底部弹层 ---------- */
let Sheet = { cb: null, cbData: null };

function openSheet(html, cb) {
  Sheet.cb = cb || null;
  Sheet.cbData = null;
  const root = document.getElementById('sheet-root');
  root.innerHTML = `<div class="sheet-backdrop" data-action="sheet-cancel"></div>
    <div class="sheet"><div class="grab"></div>${html}</div>`;
}

function closeSheet() {
  const root = document.getElementById('sheet-root');
  root.innerHTML = '';
  Sheet.cb = null;
  Sheet.cbData = null;
}

function sheetItem(action, label, iconName = '', extra = '', opts = {}) {
  const cls = opts.danger ? 'sheet-item danger' : 'sheet-item';
  return `<button class="${cls}" data-action="${action}" ${extra}>${iconName ? icon(iconName) : ''}<span>${esc(label)}</span></button>`;
}

// 确认弹层（data 为确认时需要的上下文，如歌曲/歌单/文件夹 id）
function confirmSheet(title, text, okLabel, action, okCls = '', data = null) {
  openSheet(`
    <div class="sheet-title">${esc(title)}</div>
    <div class="sheet-sub">${esc(text)}</div>
    <div class="sheet-row" style="margin-top:14px">
      <button class="btn ghost block" data-action="sheet-cancel">取消</button>
      <button class="btn ${okCls} block" data-action="${action}">${esc(okLabel)}</button>
    </div>
  `);
  Sheet.cbData = data; // openSheet 会清空，需在之后赋值
}

// 输入弹层（新建/重命名歌单）
function promptSheet(title, placeholder, initial, action) {
  openSheet(`
    <div class="sheet-title">${esc(title)}</div>
    <div class="sheet-row">
      <input class="sheet-input" id="prompt-input" placeholder="${esc(placeholder)}" value="${esc(initial)}" maxlength="24">
    </div>
    <div class="sheet-row" style="margin-top:12px">
      <button class="btn ghost block" data-action="sheet-cancel">取消</button>
      <button class="btn primary block" data-action="${action}">确定</button>
    </div>
  `);
  setTimeout(() => { const el = document.getElementById('prompt-input'); if (el) { el.focus(); el.select(); } }, 60);
}
