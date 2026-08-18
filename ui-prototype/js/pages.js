/* ============================================================
   Ajax Music · 页面渲染（纯模板 + 事件委托，无框架）
   路由与交互逻辑在 app.js；本文件只负责产出页面 HTML。
   ============================================================ */

const Pages = (() => {

  /* ---------- 通用片段 ---------- */

  function pageHead(title, opts = {}) {
    const back = opts.back !== false
      ? `<button class="tbtn" data-action="back">${icon('chevronLeft')}</button>` : '';
    const right = opts.right || '';
    return `<header class="topbar">
      <div class="tb-left">${back}</div>
      <div class="tb-title">${esc(title)}</div>
      <div class="tb-right">${right}</div>
    </header>`;
  }

  function eqHtml() { return '<span class="eq"><i></i><i></i><i></i></span>'; }

  function songRow(s, o = {}) {
    const st = App.state;
    const current = App.currentSong() && App.currentSong().id === s.id;
    const fav = st.fav.has(s.id);
    const heart = fav ? icon('heartFill') : icon('heart');
    return `<div class="row ${current ? 'playing' : ''}" data-action="play-song" data-id="${s.id}">
      ${coverHtml(s, 'sm')}
      <div class="row-body">
        <div class="row-title">${esc(s.title)}${current ? eqHtml() : ''}${fav ? '<span class="fav">♥</span>' : ''}</div>
        <div class="row-meta">${esc(s.artist)} · ${esc(s.album)}</div>
      </div>
      <div class="row-side">
        <span class="dur">${fmtTime(s.dur)}</span>
        <button class="icon-btn ${fav ? 'on' : ''}" data-action="toggle-fav" data-id="${s.id}">${heart}</button>
        <button class="icon-btn" data-action="song-more" data-id="${s.id}">${icon('more')}</button>
      </div>
    </div>`;
  }

  function emptyState(ic, title, sub) {
    return `<div class="empty">${icon(ic)}<div class="e-title">${esc(title)}</div><div class="e-sub">${esc(sub)}</div></div>`;
  }

  function sortSongs(list) {
    const mode = App.state.songSort;
    const copy = [...list];
    if (mode === 'title') copy.sort((a, b) => a.title.localeCompare(b.title, 'zh'));
    else if (mode === 'artist') copy.sort((a, b) => a.artist.localeCompare(b.artist, 'zh'));
    else if (mode === 'dur') copy.sort((a, b) => a.dur - b.dur);
    return copy; // 默认：添加时间（id 顺序）
  }

  /* ---------- 首页 ---------- */

  function pageHome() {
    const st = App.state;
    const recent = st.recent.map(songById).filter(Boolean);
    const playlists = st.playlists;
    const qs = [
      { label: '全部歌曲', href: '#/songs', ic: 'music' },
      { label: '我喜欢', href: '#/favorites', ic: 'heartFill' },
      { label: '最近播放', href: '#/recent', ic: 'clock' },
      { label: '我的歌单', href: '#/playlists', ic: 'queue' },
      { label: '播放队列', href: '#/queue', ic: 'playCircle' },
      { label: '音乐文件夹', href: '#/folders', ic: 'folder' },
    ];
    const qHtml = qs.map(q => `
      <div class="qitem" data-action="nav" data-href="${q.href}">
        <div class="qic" style="background:${gradFor(q.label)}">${icon(q.ic)}</div>
        <div class="qlabel">${q.label}</div>
      </div>`).join('');

    const recentHtml = recent.length
      ? `<div class="hscroll">${recent.map(s => `
        <div class="hcard" data-action="play-song" data-id="${s.id}">
          ${coverHtml(s, '')}
          <div class="h-name">${esc(s.title)}</div>
          <div class="h-meta">${esc(s.artist)}</div>
        </div>`).join('')}</div>`
      : `<div class="hscroll" style="color:var(--text3);font-size:13px;padding:8px 18px">还没有播放记录，去“全部歌曲”听一首吧</div>`;

    const plHtml = playlists.length
      ? `<div class="hscroll">${playlists.map(p => `
        <div class="hcard playlist" data-action="nav" data-href="#/playlist/${p.id}">
          ${coverHtml(p.name, '')}
          <div class="h-name">${esc(p.name)}</div>
          <div class="h-meta">${p.songIds.length} 首</div>
        </div>`).join('')}</div>`
      : `<div class="hscroll" style="color:var(--text3);font-size:13px;padding:8px 18px">还没有歌单，去“我的歌单”创建一个吧</div>`;

    App.listContext = recent.map(s => s.id);

    return `
      <div class="home-head">
        <div>
          <div class="brand"><span class="logo">${icon('music')}</span>Ajax Music</div>
          <div class="home-sub">本地音乐播放器 · 离线优先 · UI 原型</div>
        </div>
      </div>
      <div class="hero" data-action="nav" data-href="#/stats">
        <div class="h-label">${icon('barChart')} 音乐库统计</div>
        <div class="h-nums"><b>${SONGS.length}</b> 首歌曲 · ${ALBUMS.length} 张专辑 · ${ARTISTS.length} 位歌手</div>
        <div class="h-foot">${icon('hardDrive')} ${fmtTotal(SONGS.reduce((a, s) => a + s.dur, 0))} · ${st.folders.length} 个文件夹 · 查看详情 ${icon('chevronRight')}</div>
      </div>
      <div class="sec" style="margin-top:16px">
        <div class="sec-head"><h3>快捷入口</h3></div>
        <div class="quick">${qHtml}</div>
      </div>
      <div class="sec">
        <div class="sec-head"><h3>最近播放</h3><span class="sec-more" data-action="nav" data-href="#/recent">更多 ${icon('chevronRight')}</span></div>
        ${recentHtml}
      </div>
      <div class="sec">
        <div class="sec-head"><h3>我的歌单</h3><span class="sec-more" data-action="nav" data-href="#/playlists">更多 ${icon('chevronRight')}</span></div>
        ${plHtml}
      </div>`;
  }

  /* ---------- 音乐库（页内 Tab） ---------- */

  function libSongsTab() {
    const list = sortSongs(SONGS);
    App.listContext = list.map(s => s.id);
    return `
      <div class="row" style="color:var(--text3);font-size:12.5px;padding:10px 16px 4px">
        <span style="flex:1">共 ${SONGS.length} 首歌曲</span>
        <button class="icon-btn" data-action="songs-sort" title="排序">${icon('barChart')}</button>
        <button class="icon-btn" data-action="nav" data-href="#/search" title="搜索">${icon('search')}</button>
      </div>
      ${list.map(s => songRow(s)).join('')}`;
  }

  function libAlbumsTab() {
    return `<div class="grid2">${ALBUMS.map(a => `
      <div class="grid-item" data-action="nav" data-href="#/album/${encodeURIComponent(a.name)}">
        <div class="cover g-cover">${esc(firstChar(a.name))}</div>
        <div class="g-name">${esc(a.name)}</div>
        <div class="g-meta">${esc(a.artist)} · ${a.count} 首</div>
      </div>`).join('')}</div>`;
  }

  function libArtistsTab() {
    return `<div class="grid3">${ARTISTS.map(a => `
      <div class="grid-item" data-action="nav" data-href="#/artist/${encodeURIComponent(a.name)}">
        ${avatarHtml(a.name, 'lg')}
        <div class="g-name">${esc(a.name)}</div>
        <div class="g-meta">${a.count} 首</div>
      </div>`).join('')}</div>`;
  }

  function libPlaylistsTab() {
    const st = App.state;
    const cards = st.playlists.map(p => `
      <div class="grid-item" data-action="nav" data-href="#/playlist/${p.id}">
        <div class="cover g-cover">${esc(firstChar(p.name))}</div>
        <div class="g-name">${esc(p.name)}</div>
        <div class="g-meta">${p.songIds.length} 首</div>
      </div>`).join('');
    const newCard = `
      <div class="grid-item" data-action="new-playlist">
        <div class="g-cover" style="width:100%;aspect-ratio:1;border-radius:16px;border:2px dashed var(--border);display:flex;align-items:center;justify-content:center;color:var(--text3)">${icon('plus')}</div>
        <div class="g-name" style="color:var(--text3)">新建歌单</div>
      </div>`;
    return `<div class="grid2">${cards}${newCard}</div>`;
  }

  function pageLibrary() {
    const tabs = [
      { key: 'songs', label: '歌曲' },
      { key: 'albums', label: '专辑' },
      { key: 'artists', label: '歌手' },
      { key: 'playlists', label: '歌单' },
    ];
    const cur = App.state.libTab;
    const seg = tabs.map(t =>
      `<button class="seg-item ${t.key === cur ? 'active' : ''}" data-action="lib-tab" data-tab="${t.key}">${t.label}</button>`).join('');
    const body = cur === 'albums' ? libAlbumsTab() : cur === 'artists' ? libArtistsTab() : cur === 'playlists' ? libPlaylistsTab() : libSongsTab();
    return `${pageHead('音乐库', { back: false })}
      <div class="seg">${seg}</div>${body}`;
  }

  /* ---------- 全部歌曲 ---------- */

  function pageSongs() {
    const list = sortSongs(SONGS);
    App.listContext = list.map(s => s.id);
    return `${pageHead('全部歌曲', {
      right: `<button class="tbtn" data-action="songs-sort">${icon('barChart')}</button>
              <button class="tbtn" data-action="nav" data-href="#/search">${icon('search')}</button>`,
    })}
      <div class="row" style="color:var(--text3);font-size:12.5px;padding:10px 16px 4px">共 ${SONGS.length} 首 · 双击收藏 · 更多菜单可加入歌单</div>
      ${list.map(s => songRow(s)).join('')}`;
  }

  /* ---------- 专辑 ---------- */

  function pageAlbums() {
    return `${pageHead('专辑', { back: false, right: `<button class="tbtn" data-action="nav" data-href="#/search">${icon('search')}</button>` })}
      <div class="grid2">${ALBUMS.map(a => `
        <div class="grid-item" data-action="nav" data-href="#/album/${encodeURIComponent(a.name)}">
          <div class="cover g-cover">${esc(firstChar(a.name))}</div>
          <div class="g-name">${esc(a.name)}</div>
          <div class="g-meta">${esc(a.artist)} · ${a.count} 首</div>
        </div>`).join('')}</div>`;
  }

  function pageAlbum(name) {
    const songs = songsOfAlbum(name);
    const album = ALBUMS.find(a => a.name === name);
    App.listContext = songs.map(s => s.id);
    const total = fmtTotal(songs.reduce((a, s) => a + s.dur, 0));
    return `<div class="grad-banner" style="background:${gradFor(name)}">
      <div class="album-head">
        ${coverHtml(name, 'xl')}
        <div class="ah-body">
          <div class="ah-title">${esc(name)}</div>
          <div class="ah-meta">${esc(album ? album.artist : '')} · ${album && album.year ? album.year : ''} · ${songs.length} 首 · ${total}</div>
          <div class="ah-actions">
            <button class="btn primary sm" data-action="play-album" data-name="${encodeURIComponent(name)}">${icon('play')} 播放全部</button>
            <button class="btn ghost sm" data-action="album-more" data-name="${encodeURIComponent(name)}">${icon('more')}</button>
          </div>
        </div>
      </div>
    </div>
    <div class="section-title">歌曲（${songs.length}）</div>
    ${songs.map(s => songRow(s)).join('')}`;
  }

  /* ---------- 歌手 ---------- */

  function pageArtists() {
    return `${pageHead('歌手', { back: false })}
      <div class="grid3">${ARTISTS.map(a => `
        <div class="grid-item" data-action="nav" data-href="#/artist/${encodeURIComponent(a.name)}">
          ${avatarHtml(a.name, 'lg')}
          <div class="g-name">${esc(a.name)}</div>
          <div class="g-meta">${a.count} 首</div>
        </div>`).join('')}</div>`;
  }

  function pageArtist(name) {
    const songs = songsOfArtist(name);
    const artist = ARTISTS.find(a => a.name === name);
    const albums = [...new Set(songs.map(s => s.album))];
    App.listContext = songs.map(s => s.id);
    return `
      <div class="artist-head">
        ${avatarHtml(name, 'lg')}
        <div class="an">${esc(name)}</div>
        <div class="am">${songs.length} 首歌曲 · ${albums.length} 张专辑</div>
        <div class="ah-actions">
          <button class="btn primary sm" data-action="play-artist" data-name="${encodeURIComponent(name)}">${icon('play')} 播放全部</button>
        </div>
      </div>
      <div class="section-title">热门歌曲</div>
      ${songs.map(s => songRow(s)).join('')}
      <div class="section-title">专辑（${albums.length}）</div>
      <div class="hscroll" style="padding-bottom:20px">${albums.map(al => `
        <div class="hcard" data-action="nav" data-href="#/album/${encodeURIComponent(al)}">
          ${coverHtml(al, '')}
          <div class="h-name">${esc(al)}</div>
        </div>`).join('')}</div>`;
  }

  /* ---------- 我的歌单 ---------- */

  function pagePlaylists() {
    const st = App.state;
    const cards = st.playlists.map(p => `
      <div class="grid-item" data-action="nav" data-href="#/playlist/${p.id}">
        <div class="cover g-cover">${esc(firstChar(p.name))}</div>
        <div class="g-name">${esc(p.name)}</div>
        <div class="g-meta">${p.songIds.length} 首</div>
      </div>`).join('');
    const newCard = `
      <div class="grid-item" data-action="new-playlist">
        <div class="g-cover" style="width:100%;aspect-ratio:1;border-radius:16px;border:2px dashed var(--border);display:flex;align-items:center;justify-content:center;color:var(--text3)">${icon('plus')}</div>
        <div class="g-name" style="color:var(--text3)">新建歌单</div>
      </div>`;
    return `${pageHead('我的歌单', { back: false })}
      <div class="grid2">${cards}${newCard}</div>`;
  }

  function pagePlaylist(id) {
    const st = App.state;
    const pl = st.playlists.find(p => p.id === id);
    if (!pl) return emptyState('music', '歌单不存在', '该歌单可能已被删除');
    const songs = pl.songIds.map(songById).filter(Boolean);
    App.listContext = songs.map(s => s.id);
    App.listPlaylistId = id; // 供“从歌单移除”菜单使用
    const total = fmtTotal(songs.reduce((a, s) => a + s.dur, 0));
    return `
      <div class="grad-banner" style="background:${gradFor(pl.name)}">
        <div class="album-head">
          ${coverHtml(pl.name, 'xl')}
          <div class="ah-body">
            <div class="ah-title">${esc(pl.name)}</div>
            <div class="ah-meta">${songs.length} 首 · ${total}</div>
            <div class="ah-actions">
              <button class="btn primary sm" data-action="play-playlist" data-id="${pl.id}">${icon('play')} 播放全部</button>
              <button class="btn ghost sm" data-action="shuffle-playlist" data-id="${pl.id}">${icon('shuffle')} 随机播放</button>
              <button class="icon-btn" data-action="playlist-more" data-id="${pl.id}">${icon('more')}</button>
            </div>
          </div>
        </div>
      </div>
      <div class="section-title">歌曲（${songs.length}）</div>
      ${songs.map(s => songRow(s, {})).join('')}
      ${songs.length ? '' : emptyState('music', '歌单还是空的', '从歌曲列表的“更多”菜单里把歌加进来吧')}`;
  }

  /* ---------- 我喜欢的音乐 ---------- */

  function pageFavorites() {
    const st = App.state;
    const favs = SONGS.filter(s => st.fav.has(s.id));
    App.listContext = favs.map(s => s.id);
    const body = favs.length
      ? `<div class="row" style="color:var(--text3);font-size:12.5px;padding:10px 16px 4px">共 ${favs.length} 首 · 收藏已持久化到本地数据库</div>
         ${favs.map(s => songRow(s)).join('')}`
      : emptyState('heart', '还没有喜欢的歌曲', '播放时点击歌曲右侧的 ♥，即可收藏到这里');
    return `${pageHead('我喜欢的音乐', { right: `<button class="tbtn" data-action="nav" data-href="#/search">${icon('search')}</button>` })}${body}`;
  }

  /* ---------- 最近播放 ---------- */

  function pageRecent() {
    const st = App.state;
    const rec = st.recent.map(songById).filter(Boolean);
    App.listContext = rec.map(s => s.id);
    const body = rec.length
      ? `<div class="row" style="color:var(--text3);font-size:12.5px;padding:10px 16px 4px">按最近播放时间排序（保留最近 100 首）</div>
         ${rec.map(s => songRow(s)).join('')}`
      : emptyState('clock', '暂无播放记录', '真实播放过的歌曲才会出现在这里（playCount + 1 并记录 lastPlayed）');
    return `${pageHead('最近播放')}${body}`;
  }

  /* ---------- 播放队列 ---------- */

  function pageQueue() {
    const st = App.state;
    const cur = App.currentSong();
    const rest = st.queue.filter(id => !cur || id !== cur.id);
    const rows = rest.map(id => {
      const s = songById(id);
      if (!s) return '';
      return `<div class="row" data-action="play-id" data-id="${s.id}">
        ${coverHtml(s, 'sm')}
        <div class="row-body">
          <div class="row-title">${esc(s.title)}</div>
          <div class="row-meta">${esc(s.artist)}</div>
        </div>
        <div class="row-side">
          <span class="grip">${icon('grip')}</span>
          <button class="icon-btn" data-action="queue-remove" data-id="${s.id}">${icon('trash')}</button>
        </div>
      </div>`;
    }).join('');
    const empty = st.queue.length === 0
      ? emptyState('queue', '队列为空', '从任意列表点击歌曲即可加入播放队列')
      : '';
    return `${pageHead('播放队列', {
      right: st.queue.length ? `<button class="tbtn" data-action="clear-queue" title="清空队列">${icon('trash')}</button>` : '',
    })}
      ${cur ? `
        <div class="queue-current">
        ${coverHtml(cur, 'sm')}
          <div class="row-body">
            <div class="row-title">${esc(cur.title)}${eqHtml()}</div>
            <div class="row-meta">${esc(cur.artist)}</div>
          </div>
          <span class="queue-tag">正在播放</span>
        </div>
        <div class="section-title" style="padding-top:6px">接下来（${rest.length}）</div>` : ''}
      ${rows}${empty}`;
  }

  /* ---------- 搜索 ---------- */

  // 搜索结果区（独立更新，避免输入框失焦）
  function searchResultsHTML(q) {
    const st = App.state;
    if (!q) {
      const hist = st.searchHist.length
        ? `<div class="chips">${st.searchHist.map(h => `<button class="chip" data-action="search-chip" data-q="${esc(h)}">${esc(h)}</button>`).join('')}
            <button class="chip" data-action="clear-history">${icon('trash')} 清空</button></div>`
        : `<div class="row" style="color:var(--text3);font-size:13px">暂无搜索历史</div>`;
      return `
        <div class="search-group-title">搜索历史</div>${hist}
        <div class="search-group-title">热门搜索</div>
        <div class="chips">${['周杰伦', 'Taylor Swift', '海阔天空', 'Shape of You', '陈奕迅', '后来'].map(h =>
          `<button class="chip hot" data-action="search-chip" data-q="${esc(h)}"><span class="fire">${icon('flame')}</span>${esc(h)}</button>`).join('')}</div>
        <div class="lyric-note" style="padding-top:18px">搜索基于本地数据库索引（Drift SQLite），不会重新扫描磁盘</div>`;
    }
    const songs = SONGS.filter(s =>
      s.title.toLowerCase().includes(q.toLowerCase()) ||
      s.artist.toLowerCase().includes(q.toLowerCase()) ||
      s.album.toLowerCase().includes(q.toLowerCase()));
    const albums = ALBUMS.filter(a => a.name.toLowerCase().includes(q.toLowerCase()) || a.artist.toLowerCase().includes(q.toLowerCase()));
    const artists = ARTISTS.filter(a => a.name.toLowerCase().includes(q.toLowerCase()));
    App.listContext = songs.map(s => s.id);
    return `
      ${songs.length ? `<div class="search-group-title">单曲（${songs.length}）</div>` + songs.map(s => songRow(s)).join('') : ''}
      ${albums.length ? `<div class="search-group-title">专辑（${albums.length}）</div><div class="hscroll" style="padding-bottom:8px">${albums.map(a => `
        <div class="hcard" data-action="nav" data-href="#/album/${encodeURIComponent(a.name)}">
          ${coverHtml(a.name, '')}
          <div class="h-name">${esc(a.name)}</div>
          <div class="h-meta">${esc(a.artist)}</div>
        </div>`).join('')}</div>` : ''}
      ${artists.length ? `<div class="search-group-title">歌手（${artists.length}）</div><div class="hscroll" style="padding-bottom:8px">${artists.map(a => `
        <div class="hcard" data-action="nav" data-href="#/artist/${encodeURIComponent(a.name)}">
          ${avatarHtml(a.name, 'lg')}
          <div class="h-name" style="text-align:center">${esc(a.name)}</div>
        </div>`).join('')}</div>` : ''}
      ${!songs.length && !albums.length && !artists.length ? emptyState('search', '没有找到相关结果', `换个关键词试试，比如“${'周杰伦'}”`) : ''}`;
  }

  function pageSearch() {
    const q = App.state.searchQuery || '';
    return `
      <div class="searchbar">
        <div class="search-input-wrap">
          ${icon('search')}
          <input data-role="search-input" placeholder="搜索歌曲 / 歌手 / 专辑" value="${esc(q)}" autocomplete="off">
          ${q ? `<button class="search-clear" data-action="search-clear">${icon('close')}</button>` : ''}
        </div>
        <button class="search-cancel" data-action="back">取消</button>
      </div>
      <div id="search-results">${searchResultsHTML(q)}</div>`;
  }

  /* ---------- 设置 ---------- */

  function setRow(ic, icBg, title, sub, trail) {
    return `<div class="set-row" ${trail && trail.startsWith('<button') ? '' : 'data-action="set-row"'}>
      <span class="set-ic" style="background:${icBg}">${icon(ic)}</span>
      <div class="set-label"><div class="s-title">${esc(title)}</div>${sub ? `<div class="s-sub">${esc(sub)}</div>` : ''}</div>
      <div class="set-trail">${trail || icon('chevronRight')}</div>
    </div>`;
  }

  function switchHtml(opt) {
    return `<label class="switch"><input type="checkbox" data-action="toggle-opt" data-opt="${opt}" ${App.state.opts[opt] ? 'checked' : ''}><span class="track"></span></label>`;
  }

  function pageSettings() {
    const st = App.state;
    const themes = [
      { key: 'dark', name: '深色主题', desc: '默认 · 夜间友好', sw: 'linear-gradient(135deg,#1a1e26,#2b3242)' },
      { key: 'darker', name: '暗色主题', desc: 'AMOLED 纯黑', sw: 'linear-gradient(135deg,#000,#16161b)' },
      { key: 'light', name: '浅色主题', desc: '明亮清爽', sw: 'linear-gradient(135deg,#fff,#e3e7ef)' },
    ];
    const themeOpts = themes.map(t => `
      <div class="theme-opt ${st.theme === t.key ? 'active' : ''}" data-action="set-theme" data-theme="${t.key}">
        <div class="t-swatch" style="background:${t.sw}"></div>
        <div class="t-name">${t.name}</div>
        <div class="t-desc">${t.desc}</div>
      </div>`).join('');

    return `${pageHead('设置', { back: false })}
      <div class="set-group">
        <div class="set-group-title">外观</div>
        <div class="theme-opts">${themeOpts}</div>
        <div class="set-card">
          ${setRow('headphones', 'linear-gradient(135deg,#f857a6,#ff5858)', '界面动效', '页面切换动画 · 黑胶旋转', switchHtml('motion'))}
        </div>
      </div>
      <div class="set-group">
        <div class="set-group-title">播放</div>
        <div class="set-card">
          ${setRow('zap', 'linear-gradient(135deg,#f2994a,#f2c94c)', '后台播放', '离开应用后音乐继续播放', switchHtml('bgPlay'))}
          ${setRow('refresh', 'linear-gradient(135deg,#00c6ff,#0072ff)', '记忆播放位置', '下次播放从上次进度继续', switchHtml('remember'))}
          ${setRow('headphones', 'linear-gradient(135deg,#8e2de2,#4a00e0)', '耳机线控', '支持播放/暂停/切歌', switchHtml('earphone'))}
          ${setRow('music', 'linear-gradient(135deg,#11998e,#38ef7d)', '淡入淡出', '歌曲切换时平滑过渡', switchHtml('fade'))}
        </div>
      </div>
      <div class="set-group">
        <div class="set-group-title">歌词</div>
        <div class="set-card">
          ${setRow('lyrics', 'linear-gradient(135deg,#6441a5,#2a0845)', '自动搜索歌词', '根据 歌名+歌手+专辑 在线匹配', switchHtml('autoLyric'))}
          ${setRow('edit', 'linear-gradient(135deg,#396afc,#2948ff)', '歌词来源优先级', '手动选择 > 本地文件 > 自动搜索', '')}
          ${setRow('disc', 'linear-gradient(135deg,#232526,#414345)', '歌词字号', '默认 15px', '')}
        </div>
      </div>
      <div class="set-group">
        <div class="set-group-title">音乐库</div>
        <div class="set-card">
          ${setRow('folder', 'linear-gradient(135deg,#f953c6,#b91d73)', '已添加文件夹', `${st.folders.length} 个文件夹 · 仅扫描用户选择目录`, '<a style="color:inherit" data-action="nav" data-href="#/folders">管理</a>')}
          ${setRow('barChart', 'linear-gradient(135deg,#4568dc,#b06ab3)', '音乐库统计', '歌曲 / 专辑 / 歌手 / 总时长 / 占用空间', '<a style="color:inherit" data-action="nav" data-href="#/stats">查看</a>')}
          ${setRow('refresh', 'linear-gradient(135deg,#00b09b,#96c93d)', '重新扫描全部', '增量扫描，不重建索引', '<a style="color:inherit" data-action="rescan-all">执行</a>')}
        </div>
      </div>
      <div class="set-group">
        <div class="set-group-title">关于</div>
        <div class="about-card">
          <div class="about-logo">${icon('music')}</div>
          <div class="about-name">Ajax Music</div>
          <div class="about-ver">v0.1.0 · UI 原型 · Local-first 本地音乐播放器</div>
          <div style="margin-top:10px">
            <button class="btn ghost sm" data-action="nav" data-href="#/stats">${icon('info')} 查看统计</button>
          </div>
        </div>
      </div>`;
  }

  /* ---------- 已添加文件夹 ---------- */

  function pageFolders() {
    const st = App.state;
    const rows = st.folders.map(f => `
      <div class="folder-row">
        <div class="folder-ic">${icon('folder')}</div>
        <div class="folder-body">
          <div class="folder-name">${esc(f.name)}</div>
          <div class="folder-path">${esc(f.path)}</div>
          <div class="folder-count">${f.songCount} 首歌曲</div>
        </div>
        <button class="icon-btn" data-action="rescan-folder" data-id="${f.id}" title="重新扫描">${icon('refresh')}</button>
        <button class="icon-btn" data-action="folder-more" data-id="${f.id}" title="更多">${icon('more')}</button>
      </div>`).join('');
    return `${pageHead('已添加文件夹')}
      <div style="padding:14px 16px 8px">
        <button class="btn primary block big" data-action="add-folder">${icon('plus')} 添加音乐文件夹</button>
      </div>
      <div class="row" style="color:var(--text3);font-size:12.5px;padding:10px 16px 6px">仅扫描你主动添加的文件夹，不会全盘扫描</div>
      ${rows}
      <div class="note">移除文件夹只会从音乐库中移除数据，<b>不会删除设备上的音乐文件</b>。</div>`;
  }

  /* ---------- 音乐库统计 ---------- */

  function pageStats() {
    const st = App.state;
    const totalDur = SONGS.reduce((a, s) => a + s.dur, 0);
    const size = '8.64 GB';
    return `${pageHead('音乐库统计')}
      <div class="stat-hero">
        <div class="big">${SONGS.length}</div>
        <div class="cap">首歌曲 · 当前演示数据</div>
      </div>
      <div class="stat-grid">
        <div class="stat-cell"><div class="n">${ALBUMS.length}</div><div class="c">张专辑</div></div>
        <div class="stat-cell"><div class="n">${ARTISTS.length}</div><div class="c">位歌手</div></div>
        <div class="stat-cell"><div class="n">${st.folders.length}</div><div class="c">个文件夹</div></div>
      </div>
      <div class="stat-rows">
        <div class="stat-row"><span class="sr-label">${icon('clock')} 累计播放时长</span><span class="sr-val">${fmtTotal(totalDur)}</span></div>
        <div class="stat-row"><span class="sr-label">${icon('hardDrive')} 音乐文件占用空间</span><span class="sr-val">${size}</span></div>
        <div class="stat-row"><span class="sr-label">${icon('zap')} 累计播放次数</span><span class="sr-val">${st.totalPlays.toLocaleString()}</span></div>
        <div class="stat-row"><span class="sr-label">${icon('heartFill')} 收藏歌曲</span><span class="sr-val">${st.fav.size}</span></div>
      </div>
      <div class="note">统计数据来自本地数据库（Drift SQLite），打开页面不会重新扫描文件系统。真实库示例：1,286 首歌曲 · 126 张专辑 · 87 位歌手 · 86 小时 42 分钟 · 8.64 GB。</div>`;
  }

  /* ---------- 歌词生成（模拟 LRC） ---------- */

  function genLyrics(song) {
    const n = Math.max(8, Math.floor(song.dur / 14));
    const start = hashStr(song.title) % LYRICS_POOL.length;
    const step = song.dur / n;
    const lines = [];
    for (let i = 0; i < n; i++) {
      const t = Math.floor(i * step);
      const text = LYRICS_POOL[(start + i) % LYRICS_POOL.length];
      lines.push({ t, text });
    }
    lines.push({ t: song.dur, text: '' });
    return lines;
  }

  /* ---------- 播放页 ---------- */

  function pagePlayer() {
    const st = App.state;
    const s = App.currentSong();
    if (!s) return `${pageHead('正在播放')}${emptyState('music', '暂无播放内容', '去“全部歌曲”或“音乐库”选择一首歌吧')}`;
    const fav = st.fav.has(s.id);
    const playing = st.playing;
    const lyrics = genLyrics(s);
    const linesHtml = lyrics.map((l, i) =>
      `<div class="l-line ${i === 0 ? 'cur' : ''}" data-t="${l.t}">${esc(l.text) || '&nbsp;'}</div>`).join('');

    return `
    <div class="player">
      <div class="player-bg" style="background:${gradFor(s.album)}"></div>
      <div class="player-top">
        <button class="tbtn" data-action="back">${icon('chevronDown')}</button>
        <span class="pt-title">正在播放</span>
        <button class="tbtn" data-action="song-more" data-id="${s.id}">${icon('more')}</button>
      </div>
      <div class="player-stage" data-action="toggle-mode">
        <div class="vinyl-wrap">
          <div class="tonearm ${playing ? 'down' : ''}"><div class="ta-base"></div><div class="ta-arm"></div><div class="ta-head"></div></div>
          <div class="disc ${playing ? 'playing' : 'paused'}">
            <div class="disc-label" style="background:${gradFor(s.album)}"><span>${esc(firstChar(s.album))}</span></div>
            <div class="disc-hole"></div>
          </div>
        </div>
        <div class="lyrics-view"><div class="lines">${linesHtml}</div></div>
      </div>
      <div class="player-info">
        <div class="pi-title">${esc(s.title)}</div>
        <div class="pi-meta">${esc(s.artist)}</div>
        <div class="pi-album">${esc(s.album)}${s.year ? ' · ' + s.year : ''}</div>
      </div>
      <div class="player-progress">
        <div class="progress">
          <span class="time" id="pt-cur">${fmtTime(st.position)}</span>
          <div class="bar" data-action="seek"><div class="track"><div class="fill" id="pt-fill" style="width:0%"></div><div class="thumb" id="pt-thumb" style="left:0%"></div></div></div>
          <span class="time r" id="pt-total">${fmtTime(s.dur)}</span>
        </div>
      </div>
      <div class="player-controls">
        <button class="pc-btn ${st.shuffle ? 'on' : ''}" data-action="toggle-shuffle" title="随机播放">${icon('shuffle')}</button>
        <button class="pc-btn" data-action="prev" title="上一首">${icon('prev')}</button>
        <button class="pc-btn play" data-action="toggle-play" title="播放/暂停">${playing ? icon('pause') : icon('play')}</button>
        <button class="pc-btn" data-action="next" title="下一首">${icon('next')}</button>
        <button class="pc-btn ${st.repeat !== 'off' ? 'on' : ''}" data-action="cycle-repeat" title="循环模式：${st.repeat === 'all' ? '列表循环' : st.repeat === 'one' ? '单曲循环' : '顺序播放'}">${icon(st.repeat === 'one' ? 'repeatOne' : 'repeat')}</button>
      </div>
      <div class="player-sub">
        <button class="ps-btn ${fav ? 'on' : ''}" data-action="toggle-fav" data-id="${s.id}" title="收藏">${icon(fav ? 'heartFill' : 'heart')}</button>
        <button class="ps-btn" data-action="nav" data-href="#/queue" title="播放队列">${icon('queue')}</button>
        <button class="ps-btn" data-action="nav" data-href="#/lyrics-search" title="搜索歌词">${icon('lyrics')}</button>
        <button class="ps-btn" data-action="song-more" data-id="${s.id}" title="更多">${icon('more')}</button>
      </div>
    </div>`;
  }

  /* ---------- 歌词搜索 ---------- */

  function pageLyricSearch() {
    const st = App.state;
    const s = App.currentSong();
    if (!s) return `${pageHead('搜索歌词')}${emptyState('lyrics', '暂无播放内容', '先播放一首歌再搜索歌词')}`;
    const results = st.lyricResults || [];
    const sel = st.lyricSel;
    const resultsHtml = results.length ? `
      <div class="search-group-title">搜索结果（${results.length}）</div>
      ${results.map((r, i) => `
        <div class="lyric-result" data-action="lyric-pick" data-i="${i}">
          <div class="lr-radio ${sel === i ? 'sel' : ''}"></div>
          <div class="lr-body">
            <div class="lr-title">${esc(r.title)}</div>
            <div class="lr-meta">${esc(r.meta)}</div>
          </div>
        </div>`).join('')}
      <div style="padding:16px">
        <button class="btn primary block" data-action="lyric-save" ${sel < 0 ? 'disabled' : ''}>${icon('check')} 保存歌词</button>
      </div>`
      : `<div class="empty">${icon('lyrics')}<div class="e-title">未找到歌词</div><div class="e-sub">点击下方按钮自动搜索，或输入关键词后搜索</div></div>`;

    return `${pageHead('搜索歌词')}
      <div class="row" style="background:var(--card);margin:12px 16px;border-radius:14px;border:1px solid var(--border)">
        ${coverHtml(s, 'sm')}
        <div class="row-body">
          <div class="row-title">${esc(s.title)}</div>
          <div class="row-meta">${esc(s.artist)} · ${esc(s.album)}</div>
        </div>
        <span class="queue-tag">当前歌曲</span>
      </div>
      <div class="searchbar" style="position:static">
        <div class="search-input-wrap">
          ${icon('search')}
          <input id="lyric-keyword" placeholder="歌名 + 歌手" value="${esc(s.title + ' ' + s.artist)}" autocomplete="off">
        </div>
        <button class="btn primary sm" data-action="lyric-run">搜索</button>
      </div>
      ${resultsHtml}
      <div class="lyric-note">歌词搜索需要联网，其余所有功能完全离线。<br>歌词优先级：手动选择 > 本地 LRC 文件 > 自动搜索。选择保存后自动搜索不会覆盖你的选择。</div>`;
  }

  /* ---------- 路由表 ---------- */

  return {
    home: () => pageHome(),
    library: () => pageLibrary(),
    songs: () => pageSongs(),
    albums: () => pageAlbums(),
    album: p => pageAlbum(decodeURIComponent(p[0])),
    artists: () => pageArtists(),
    artist: p => pageArtist(decodeURIComponent(p[0])),
    playlists: () => pagePlaylists(),
    playlist: p => pagePlaylist(p[0]),
    favorites: () => pageFavorites(),
    recent: () => pageRecent(),
    queue: () => pageQueue(),
    search: () => pageSearch(),
    searchResults: q => searchResultsHTML(q),
    settings: () => pageSettings(),
    folders: () => pageFolders(),
    stats: () => pageStats(),
    player: () => pagePlayer(),
    'lyrics-search': () => pageLyricSearch(),
  };
})();
