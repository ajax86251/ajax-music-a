/* ============================================================
   Ajax Music · 应用逻辑：路由 / 状态 / 交互 / 模拟播放器
   纯前端原型：所有数据存于内存 + localStorage，无任何网络请求。
   ============================================================ */

const App = {
  state: null,
  listContext: [],       // 当前列表页的播放上下文（歌曲 id 数组）
  listPlaylistId: null,  // 当前所在的歌单 id（供“从歌单移除”使用）
  promptCtx: {},         // 输入弹层的上下文
  storageKey: 'ajax-music-proto-v1',

  /* ---------- 默认状态 ---------- */
  defaults() {
    return {
      theme: 'dark',
      opts: { bgPlay: true, remember: true, earphone: true, fade: false, autoLyric: true, motion: true },
      fav: new Set(),
      recent: [],
      queue: SONGS.map(s => s.id),
      index: -1,
      playing: false,
      position: 0,
      shuffle: false,
      repeat: 'all',          // all | one | off
      songSort: 'id',         // id | title | artist | dur
      playlists: JSON.parse(JSON.stringify(PLAYLISTS_INIT)),
      folders: JSON.parse(JSON.stringify(FOLDERS_INIT)),
      searchHist: [],
      searchQuery: '',
      lyricResults: [],
      lyricSel: -1,
      lyricSaved: false,
      totalPlays: 0,
      libTab: 'songs',
    };
  },

  /* ---------- 持久化 ---------- */
  save() {
    const d = this.state;
    const data = {
      theme: d.theme, opts: d.opts, songSort: d.songSort,
      fav: [...d.fav], recent: d.recent, playlists: d.playlists, folders: d.folders,
      searchHist: d.searchHist, totalPlays: d.totalPlays,
    };
    try { localStorage.setItem(this.storageKey, JSON.stringify(data)); } catch (e) { /* 原型忽略 */ }
  },

  load() {
    const def = this.defaults();
    try {
      const raw = localStorage.getItem(this.storageKey);
      if (raw) {
        const d = JSON.parse(raw);
        def.theme = d.theme || def.theme;
        def.opts = { ...def.opts, ...d.opts };
        def.songSort = d.songSort || def.songSort;
        def.fav = new Set(d.fav || []);
        def.recent = (d.recent || []).filter(id => songById(id));
        def.playlists = d.playlists && d.playlists.length ? d.playlists : def.playlists;
        def.folders = d.folders && d.folders.length ? d.folders : def.folders;
        def.searchHist = d.searchHist || [];
        def.totalPlays = d.totalPlays || 0;
      }
    } catch (e) { /* 使用默认值 */ }
    this.state = def;
  },

  currentSong() {
    const q = this.state.queue;
    if (!q.length || this.state.index < 0) return null;
    return songById(q[this.state.index]);
  },

  /* ---------- 播放核心（模拟） ---------- */
  playAt(index) {
    const st = this.state;
    if (index < 0 || index >= st.queue.length) return;
    st.index = index;
    st.position = 0;
    st.playing = true;
    this.recordPlay();
    this.save();
    render();
  },

  playList(ids, startId) {
    const st = this.state;
    if (!ids.length) return;
    st.queue = [...ids];
    st.index = startId ? ids.indexOf(startId) : 0;
    if (st.index < 0) st.index = 0;
    st.position = 0;
    st.playing = true;
    this.recordPlay();
    this.save();
    render();
  },

  recordPlay() {
    const st = this.state;
    const s = this.currentSong();
    if (!s) return;
    st.totalPlays += 1;
    st.recent = [s.id, ...st.recent.filter(id => id !== s.id)].slice(0, 100);
  },

  nextIndex() {
    const st = this.state;
    if (!st.queue.length) return null;
    if (st.shuffle) {
      if (st.queue.length < 2) return st.index;
      let n = st.index;
      while (n === st.index) n = Math.floor(Math.random() * st.queue.length);
      return n;
    }
    const n = st.index + 1;
    return n < st.queue.length ? n : (st.repeat === 'all' ? 0 : null);
  },

  prevIndex() {
    const st = this.state;
    if (!st.queue.length) return null;
    if (st.position > 3) return st.index; // 已播超 3 秒则回到开头
    const n = st.index - 1;
    return n >= 0 ? n : (st.repeat === 'all' ? st.queue.length - 1 : 0);
  },

  goNext() {
    const st = this.state;
    const n = this.nextIndex();
    if (n == null) { st.playing = false; st.position = 0; toast('队列播放完毕'); this.save(); updateChrome(); return; }
    st.index = n; st.position = 0; st.playing = true;
    this.recordPlay(); this.save(); render();
  },

  goPrev() {
    const st = this.state;
    const n = this.prevIndex();
    if (n == null) return;
    st.index = n; st.position = 0; st.playing = true;
    this.recordPlay(); this.save(); render();
  },

  togglePlay() {
    const st = this.state;
    if (!this.currentSong()) { this.playList(this.listContext.length ? this.listContext : SONGS.map(s => s.id)); return; }
    st.playing = !st.playing;
    this.save();
    updateChrome();
    updatePlaybackUI();
  },

  toggleFav(id) {
    const st = this.state;
    const sid = Number(id);
    if (st.fav.has(sid)) { st.fav.delete(sid); toast('已取消喜欢'); }
    else { st.fav.add(sid); toast('已加入「我喜欢的音乐」'); }
    this.save();
    render();
  },

  /* ---------- 模拟播放进度（500ms tick） ---------- */
  tick() {
    const st = this.state;
    if (!st.playing) return;
    const s = this.currentSong();
    if (!s) { st.playing = false; return; }
    st.position += 0.5;
    if (st.position >= s.dur) {
      if (st.repeat === 'one') { st.position = 0; }
      else if (this.nextIndex() != null) {
        st.index = this.nextIndex();
        st.position = 0;
        this.recordPlay();
        this.save();
        render(); // 切歌时重绘页面（含黑胶唱片/歌词）
      } else {
        st.playing = false; st.position = 0; this.save();
        toast('播放完毕'); render();
      }
    }
    updatePlaybackUI();
  },
};

/* ============================================================
   路由
   ============================================================ */

function parseRoute() {
  return location.hash.replace(/^#\/?/, '').split('/').filter(Boolean);
}

const LIB_FAMILY = ['library', 'songs', 'albums', 'album', 'artists', 'artist', 'playlists', 'playlist', 'favorites', 'recent', 'queue', 'folders', 'stats'];

function activeTab(name) {
  if (name === 'search' || name === 'lyrics-search') return 'search';
  if (name === 'settings') return 'settings';
  if (LIB_FAMILY.includes(name)) return 'library';
  return 'home';
}

function tabbarHtml(active) {
  const tabs = [
    { key: 'home', label: '首页', ic: 'home' },
    { key: 'library', label: '音乐库', ic: 'library' },
    { key: 'search', label: '搜索', ic: 'search' },
    { key: 'settings', label: '设置', ic: 'settings' },
  ];
  return tabs.map(t =>
    `<button class="tab ${t.key === active ? 'active' : ''}" data-action="nav" data-href="#/${t.key}">${icon(t.ic)}<span>${t.label}</span></button>`).join('');
}

function render() {
  const segs = parseRoute();
  const name = segs[0] || 'home';
  const fn = Pages[name] || Pages.home;
  let html;
  try {
    App.listContext = [];
    App.listPlaylistId = null;
    html = fn(segs.slice(1));
  } catch (err) {
    console.error(err);
    html = `<div class="empty">${icon('info')}<div class="e-title">页面渲染出错</div><div class="e-sub">${esc(err.message)}</div></div>`;
  }
  document.getElementById('view').innerHTML = html;
  document.querySelector('.app').scrollTop = 0;
  window.scrollTo(0, 0);
  updateChrome(name);
}

function updateChrome(name) {
  const segs = parseRoute();
  const route = name || segs[0] || 'home';
  document.body.className = '';
  document.body.classList.add('route-' + route);
  document.body.dataset.theme = App.state.theme;

  const tab = document.getElementById('tabbar');
  tab.innerHTML = tabbarHtml(activeTab(route));

  updateMini();
}

function updateMini() {
  const el = document.getElementById('miniplayer');
  const st = App.state;
  const s = App.currentSong();
  const route = parseRoute()[0];
  if (!s || route === 'player') { el.classList.add('hidden'); return; }
  el.classList.remove('hidden');
  const fav = st.fav.has(s.id);
  el.innerHTML = `
    ${coverHtml(s, '')}
    <div class="mini-body">
      <div class="mini-title">${esc(s.title)}</div>
      <div class="mini-meta">${esc(s.artist)}</div>
    </div>
    <button class="mini-btn" data-action="toggle-fav" data-id="${s.id}">${icon(fav ? 'heartFill' : 'heart')}</button>
    <button class="mini-btn play" data-action="toggle-play">${st.playing ? icon('pause') : icon('play')}</button>`;
}

/* ---------- 播放页高频 UI 更新（不进 render，避免整页重建） ---------- */
function updatePlaybackUI() {
  const st = App.state;
  const route = parseRoute()[0];
  if (route === 'player') {
    const s = App.currentSong();
    const view = document.getElementById('view');
    if (!s) return;
    const pct = Math.min(100, (st.position / s.dur) * 100);
    const cur = document.getElementById('pt-cur'); if (cur) cur.textContent = fmtTime(st.position);
    const fill = document.getElementById('pt-fill'); if (fill) fill.style.width = pct + '%';
    const thumb = document.getElementById('pt-thumb'); if (thumb) thumb.style.left = pct + '%';
    const lines = view.querySelectorAll('.l-line');
    let active = 0;
    lines.forEach(ln => { if (st.position >= Number(ln.dataset.t)) active = ln; });
    lines.forEach(ln => ln.classList.toggle('active', ln === active));
    const act = view.querySelector('.l-line.active');
    if (act && view.querySelector('.player').classList.contains('mode-lyrics')) {
      act.scrollIntoView({ block: 'center', behavior: 'smooth' });
    }
    const pb = view.querySelector('.pc-btn.play'); if (pb) pb.innerHTML = st.playing ? icon('pause') : icon('play');
    const disc = view.querySelector('.disc'); if (disc) disc.classList.toggle('playing', st.playing);
    const ta = view.querySelector('.tonearm'); if (ta) ta.classList.toggle('down', st.playing);
  }
  updateMini();
}

/* ============================================================
   事件委托
   ============================================================ */

function goBack() {
  if (window.history.length > 1) history.back();
  else location.hash = '#/home';
}

document.addEventListener('click', e => {
  const el = e.target.closest('[data-action]');
  if (!el) return;
  const action = el.dataset.action;
  const st = App.state;

  switch (action) {

    case 'nav':
      location.hash = el.dataset.href;
      break;

    case 'back':
      goBack();
      break;

    case 'lib-tab':
      st.libTab = el.dataset.tab;
      render();
      break;

    /* ---------- 播放 ---------- */
    case 'play-song':
      App.playList(App.listContext.length ? App.listContext : SONGS.map(s => s.id), Number(el.dataset.id));
      location.hash = '#/player';
      break;

    case 'play-id':
      App.playAt(st.queue.indexOf(Number(el.dataset.id)));
      break;

    case 'play-album':
      App.playList(songsOfAlbum(decodeURIComponent(el.dataset.name)).map(s => s.id));
      break;

    case 'play-artist':
      App.playList(songsOfArtist(decodeURIComponent(el.dataset.name)).map(s => s.id));
      break;

    case 'play-playlist': {
      const pl = st.playlists.find(p => p.id === el.dataset.id);
      if (pl) App.playList(pl.songIds);
      break;
    }

    case 'shuffle-playlist': {
      const pl = st.playlists.find(p => p.id === el.dataset.id);
      if (pl) {
        const ids = [...pl.songIds];
        for (let i = ids.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [ids[i], ids[j]] = [ids[j], ids[i]]; }
        App.playList(ids);
      }
      break;
    }

    case 'toggle-play':
      App.togglePlay();
      break;

    case 'prev':
      App.goPrev();
      break;

    case 'next':
      App.goNext();
      break;

    case 'toggle-shuffle':
      st.shuffle = !st.shuffle;
      App.save();
      toast(st.shuffle ? '已开启随机播放' : '已关闭随机播放');
      render();
      break;

    case 'cycle-repeat':
      st.repeat = st.repeat === 'all' ? 'one' : st.repeat === 'one' ? 'off' : 'all';
      App.save();
      toast({ all: '列表循环', one: '单曲循环', off: '顺序播放' }[st.repeat]);
      render();
      break;

    case 'seek': {
      const s = App.currentSong();
      if (!s) break;
      const bar = el.closest('.bar');
      const rect = bar.getBoundingClientRect();
      const ratio = Math.min(1, Math.max(0, (e.clientX - rect.left) / rect.width));
      st.position = Math.floor(ratio * s.dur);
      App.save();
      updatePlaybackUI();
      break;
    }

    case 'toggle-mode':
      el.closest('.player').classList.toggle('mode-lyrics');
      break;

    case 'open-player':
      location.hash = '#/player';
      break;

    /* ---------- 收藏 ---------- */
    case 'toggle-fav':
      App.toggleFav(el.dataset.id);
      break;

    /* ---------- 歌曲更多菜单 ---------- */
    case 'song-more': {
      const s = songById(el.dataset.id);
      if (!s) break;
      const inPl = App.listPlaylistId ? st.playlists.find(p => p.id === App.listPlaylistId) : null;
      const fav = st.fav.has(s.id);
      openSheet(`
        <div class="sheet-title">${esc(s.title)}</div>
        <div class="sheet-sub">${esc(s.artist)} · ${esc(s.album)}</div>
        ${sheetItem('play-song', '立即播放', 'play', `data-id="${s.id}"`)}
        ${sheetItem('play-next-queue', '下一首播放', 'next', `data-id="${s.id}"`)}
        ${sheetItem('add-to-playlist', '加入歌单', 'plus', `data-id="${s.id}"`)}
        ${sheetItem('toggle-fav', fav ? '取消喜欢' : '喜欢', fav ? 'heartFill' : 'heart', `data-id="${s.id}"`)}
        ${sheetItem('go-album', '查看专辑', 'disc', `data-name="${encodeURIComponent(s.album)}"`)}
        ${sheetItem('go-artist', '查看歌手', 'user', `data-name="${encodeURIComponent(s.artist)}"`)}
        ${inPl ? sheetItem('pl-remove', '从歌单移除', 'trash', `data-id="${s.id}"`, { danger: true }) : ''}
        ${sheetItem('remove-library', '从音乐库移除', 'trash', `data-id="${s.id}"`, { danger: true })}
      `);
      break;
    }

    case 'play-next-queue': {
      const st2 = App.state;
      const sid = Number(el.dataset.id);
      const idx = st2.queue.indexOf(sid);
      if (idx > -1) st2.queue.splice(idx, 1);
      const insertAt = st2.index + 1;
      st2.queue.splice(insertAt, 0, sid);
      if (st2.index >= insertAt) st2.index += 1;
      App.save();
      closeSheet();
      toast('已加入「下一首播放」');
      render();
      break;
    }

    case 'add-to-playlist': {
      const sid = Number(el.dataset.id);
      const items = st.playlists.map(p =>
        sheetItem('pl-add', p.name, 'queue', `data-pid="${p.id}" data-sid="${sid}"`)).join('');
      openSheet(`
        <div class="sheet-title">加入歌单</div>
        ${items}
        ${sheetItem('new-pl-with', '新建歌单并加入', 'plus', `data-sid="${sid}"`)}
      `);
      break;
    }

    case 'pl-add': {
      const pl = st.playlists.find(p => p.id === el.dataset.pid);
      const sid = Number(el.dataset.sid);
      if (pl && !pl.songIds.includes(sid)) pl.songIds.push(sid);
      App.save();
      closeSheet();
      toast(`已加入歌单「${pl ? pl.name : ''}」`);
      render();
      break;
    }

    case 'new-pl-with':
      closeSheet();
      App.promptCtx = { createWith: Number(el.dataset.sid) };
      promptSheet('新建歌单', '歌单名称', '', 'prompt-confirm');
      break;

    case 'new-playlist':
      App.promptCtx = {};
      promptSheet('新建歌单', '歌单名称', '', 'prompt-confirm');
      break;

    case 'prompt-confirm': {
      const inp = document.getElementById('prompt-input');
      const val = (inp ? inp.value : '').trim();
      closeSheet();
      if (!val) { toast('名称不能为空'); return; }
      if (App.promptCtx.renameId) {
        const pl = st.playlists.find(p => p.id === App.promptCtx.renameId);
        if (pl) { pl.name = val; toast('歌单已重命名'); }
      } else {
        const id = 'p' + Date.now();
        st.playlists.push({ id, name: val, songIds: App.promptCtx.createWith ? [App.promptCtx.createWith] : [] });
        toast(App.promptCtx.createWith ? '歌单已创建，歌曲已加入' : '歌单已创建');
      }
      App.promptCtx = {};
      App.save();
      render();
      break;
    }

    case 'playlist-more': {
      const pl = st.playlists.find(p => p.id === el.dataset.id);
      if (!pl) break;
      openSheet(`
        <div class="sheet-title">${esc(pl.name)}</div>
        ${sheetItem('rename-playlist', '重命名歌单', 'edit', `data-id="${pl.id}"`)}
        ${sheetItem('delete-playlist', '删除歌单', 'trash', `data-id="${pl.id}"`, { danger: true })}
      `);
      break;
    }

    case 'rename-playlist':
      closeSheet();
      {
        const pl = st.playlists.find(p => p.id === el.dataset.id);
        if (pl) { App.promptCtx = { renameId: pl.id }; promptSheet('重命名歌单', '歌单名称', pl.name, 'prompt-confirm'); }
      }
      break;

    case 'delete-playlist':
      confirmSheet('删除歌单', '仅删除歌单本身，不会删除任何音乐文件。', '删除', 'delete-playlist-confirm', 'danger', { id: el.dataset.id });
      break;

    case 'delete-playlist-confirm': {
      const pid = Sheet.cbData && Sheet.cbData.id;
      st.playlists = st.playlists.filter(p => p.id !== pid);
      App.save();
      closeSheet();
      toast('歌单已删除（音乐文件不受影响）');
      render();
      break;
    }

    case 'pl-remove': {
      const sid = Number(el.dataset.id);
      const pl = st.playlists.find(p => p.id === App.listPlaylistId);
      if (pl) { pl.songIds = pl.songIds.filter(id => id !== sid); toast('已从歌单移除'); }
      App.save();
      closeSheet();
      render();
      break;
    }

    case 'album-more': {
      const name = decodeURIComponent(el.dataset.name);
      const ids = songsOfAlbum(name).map(s => s.id);
      openSheet(`
        <div class="sheet-title">${esc(name)}</div>
        ${sheetItem('play-album', '播放全部', 'play', `data-name="${encodeURIComponent(name)}"`)}
        ${sheetItem('queue-append-album', '加入播放队列', 'plus', `data-name="${encodeURIComponent(name)}"`)}
        ${sheetItem('go-artist', '查看歌手', 'user', `data-name="${encodeURIComponent(songsOfAlbum(name)[0].artist)}"`)}
      `);
      App.pendingIds = ids;
      break;
    }

    case 'queue-append-album': {
      const ids = App.pendingIds || [];
      st.queue = [...st.queue, ...ids];
      App.save();
      closeSheet();
      toast(`已添加 ${ids.length} 首到播放队列`);
      break;
    }

    case 'go-album':
      closeSheet();
      location.hash = '#/album/' + el.dataset.name;
      break;

    case 'go-artist':
      closeSheet();
      location.hash = '#/artist/' + el.dataset.name;
      break;

    case 'remove-library':
      confirmSheet('从音乐库移除', '仅移除音乐库中的记录，不会删除设备上的音乐文件。', '移除', 'remove-library-confirm', 'danger', { id: el.dataset.id });
      break;

    case 'remove-library-confirm': {
      const sid = Number(Sheet.cbData && Sheet.cbData.id);
      removeSong(sid);
      st.fav.delete(sid);
      st.recent = st.recent.filter(id => id !== sid);
      st.playlists.forEach(p => { p.songIds = p.songIds.filter(id => id !== sid); });
      st.queue = st.queue.filter(id => id !== sid);
      if (st.index >= st.queue.length) st.index = st.queue.length - 1;
      App.save();
      closeSheet();
      toast('已从音乐库移除（未删除文件）');
      render();
      break;
    }

    /* ---------- 排序 ---------- */
    case 'songs-sort': {
      const opts = [
        { key: 'id', label: '按添加时间' },
        { key: 'title', label: '按标题 A-Z' },
        { key: 'artist', label: '按歌手' },
        { key: 'dur', label: '按时长' },
      ];
      openSheet(`
        <div class="sheet-title">排序方式</div>
        ${opts.map(o => `
          <button class="sheet-item" data-action="set-sort" data-key="${o.key}">
            ${icon('barChart')}<span>${o.label}</span>
            ${st.songSort === o.key ? `<span class="si-check">${icon('check')}</span>` : ''}
          </button>`).join('')}
      `);
      break;
    }

    case 'set-sort':
      st.songSort = el.dataset.key;
      App.save();
      closeSheet();
      render();
      break;

    /* ---------- 文件夹 ---------- */
    case 'add-folder': {
      const candidates = [
        { name: 'MyMusic', path: '/storage/emulated/0/MyMusic', songCount: 26 },
        { name: 'Podcasts', path: '/storage/emulated/0/Podcasts', songCount: 4 },
        { name: 'Bluetooth', path: '/storage/emulated/0/Bluetooth', songCount: 3 },
      ];
      openSheet(`
        <div class="sheet-title">选择音乐文件夹</div>
        <div class="sheet-sub">模拟 Android 系统文件夹选择器 · 仅扫描所选目录</div>
        ${candidates.map(c => `
          <button class="sheet-item" data-action="pick-folder" data-name="${esc(c.name)}" data-path="${esc(c.path)}" data-count="${c.songCount}">
            ${icon('folder')}<span>${esc(c.name)}</span><span class="si-check" style="color:var(--text3)">${c.songCount} 首</span>
          </button>`).join('')}
      `);
      break;
    }

    case 'pick-folder': {
      if (!st.folders.find(f => f.path === el.dataset.path)) {
        st.folders.push({ id: 'f' + Date.now(), name: el.dataset.name, path: el.dataset.path, songCount: Number(el.dataset.count) });
        toast(`已添加「${el.dataset.name}」并完成增量扫描`);
      } else {
        toast('该文件夹已在音乐库中');
      }
      App.save();
      closeSheet();
      render();
      break;
    }

    case 'rescan-folder': {
      const f = st.folders.find(x => x.id === el.dataset.id);
      if (f) { f.lastScanned = new Date(); toast(`正在增量扫描「${f.name}」… 完成`); }
      App.save();
      render();
      break;
    }

    case 'rescan-all':
      toast('已增量扫描全部文件夹 · 索引无变化');
      break;

    case 'folder-more': {
      const f = st.folders.find(x => x.id === el.dataset.id);
      if (!f) break;
      openSheet(`
        <div class="sheet-title">${esc(f.name)}</div>
        <div class="sheet-sub mono">${esc(f.path)}</div>
        ${sheetItem('rescan-folder', '重新扫描', 'refresh', `data-id="${f.id}"`)}
        ${sheetItem('remove-folder', '从音乐库移除', 'trash', `data-id="${f.id}"`, { danger: true })}
      `);
      break;
    }

    case 'remove-folder':
      confirmSheet('从音乐库移除文件夹', '仅移除该文件夹在音乐库中的索引数据，不会删除设备上的任何文件。', '移除', 'remove-folder-confirm', 'danger', { id: el.dataset.id });
      break;

    case 'remove-folder-confirm': {
      const fid = Sheet.cbData && Sheet.cbData.id;
      st.folders = st.folders.filter(f => f.id !== fid);
      App.save();
      closeSheet();
      toast('已从音乐库移除（设备文件不受影响）');
      render();
      break;
    }

    /* ---------- 队列 ---------- */
    case 'queue-remove': {
      const sid = Number(el.dataset.id);
      const idx = st.queue.indexOf(sid);
      if (idx > -1) st.queue.splice(idx, 1);
      if (idx < st.index) st.index -= 1;
      if (st.queue.length === 0) { st.index = -1; st.playing = false; }
      App.save();
      toast('已从队列移除');
      render();
      break;
    }

    case 'clear-queue':
      confirmSheet('清空播放队列', '将清空队列中的所有歌曲。', '清空', 'clear-queue-confirm', 'danger');
      break;
    case 'clear-queue-confirm':
      st.queue = [];
      st.index = -1;
      st.playing = false;
      st.position = 0;
      App.save();
      closeSheet();
      toast('播放队列已清空');
      render();
      break;

    /* ---------- 搜索 ---------- */
    case 'search-clear':
      st.searchQuery = '';
      render();
      break;

    case 'search-chip':
      st.searchQuery = el.dataset.q;
      if (!st.searchHist.includes(el.dataset.q)) st.searchHist = [el.dataset.q, ...st.searchHist].slice(0, 12);
      App.save();
      render();
      break;

    case 'clear-history':
      st.searchHist = [];
      App.save();
      render();
      break;

    /* ---------- 设置 ---------- */
    case 'set-theme':
      st.theme = el.dataset.theme;
      App.save();
      render();
      toast({ dark: '已切换为深色主题', darker: '已切换为暗色（AMOLED）主题', light: '已切换为浅色主题' }[st.theme]);
      break;

    case 'toggle-opt': {
      const opt = el.dataset.opt;
      st.opts[opt] = !st.opts[opt];
      App.save();
      break;
    }

    case 'set-row':
      toast('原型演示：该设置在 Flutter 正式版实现');
      break;

    /* ---------- 歌词搜索 ---------- */
    case 'lyric-run': {
      const s = App.currentSong();
      const kw = document.getElementById('lyric-keyword');
      if (s) {
        st.lyricResults = fakeLyricResults(s);
        st.lyricSel = 0;
        if (kw && kw.value.trim() !== s.title + ' ' + s.artist) {
          st.lyricResults = [{ title: `${s.title} - ${s.artist}`, meta: '官方歌词 · 匹配 100%' }];
          st.lyricSel = 0;
        }
        toast('正在搜索歌词… 已返回结果');
        render();
      }
      break;
    }

    case 'lyric-pick':
      st.lyricSel = Number(el.dataset.i);
      render();
      break;

    case 'lyric-save':
      if (st.lyricSel >= 0) {
        st.lyricSaved = true;
        toast('歌词已保存，后续优先使用你选择的歌词');
        goBack();
      }
      break;

    /* ---------- 弹层 ---------- */
    case 'sheet-cancel':
      closeSheet();
      break;

    default:
      break;
  }
});

/* 搜索框输入：只更新结果区，避免输入框失焦 */
document.addEventListener('input', e => {
  const inp = e.target.closest('[data-role="search-input"]');
  if (!inp) return;
  App.state.searchQuery = inp.value;
  const res = document.getElementById('search-results');
  if (res && parseRoute()[0] === 'search') {
    res.innerHTML = Pages.searchResults(App.state.searchQuery);
  }
});

/* ============================================================
   启动
   ============================================================ */

document.addEventListener('DOMContentLoaded', () => {
  App.load();
  if (!location.hash) history.replaceState(null, '', '#/home');
  render();
  window.addEventListener('hashchange', render);
  setInterval(() => App.tick(), 500);
});
