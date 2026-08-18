/* ============================================================
   Ajax Music · UI 原型模拟数据
   说明：以下为 UI 演示用的模拟本地音乐库数据。
   真实 App 中这些数据来自 Drift(SQLite) 本地数据库，
   由用户主动选择音乐文件夹后扫描生成，不依赖网络。
   ============================================================ */

// 专辑年份（仅用于展示）
const ALBUM_YEAR = {
  '叶惠美': 2003, '七里香': 2004, '十一月的萧邦': 2005, '魔杰座': 2008, '范特西': 2001,
  'Fearless': 2008, '1989': 2014, '÷ (Divide)': 2017,
  '命运派对': 1990, '乐与怒': 1993,
  "What's Going On…?": 2006, 'Black, White & Grey': 2003,
  '绅士': 2015, '意外': 2013, '猎户星座': 2017, '无法长大': 2016,
  '起风了': 2018, '同桌的你': 1995, '童话': 2005, '我等你': 2000,
};

// 歌曲（对应 CLAUDE.md 中的 Song 模型简化版）
let SONGS = [
  { id: 1,  title: '晴天',       artist: '周杰伦',      album: '叶惠美',              dur: 269 },
  { id: 2,  title: '七里香',     artist: '周杰伦',      album: '七里香',              dur: 299 },
  { id: 3,  title: '稻香',       artist: '周杰伦',      album: '魔杰座',              dur: 223 },
  { id: 4,  title: '夜曲',       artist: '周杰伦',      album: '十一月的萧邦',        dur: 225 },
  { id: 5,  title: '搁浅',       artist: '周杰伦',      album: '七里香',              dur: 238 },
  { id: 6,  title: '爱在西元前', artist: '周杰伦',      album: '范特西',              dur: 232 },
  { id: 7,  title: 'Love Story', artist: 'Taylor Swift', album: 'Fearless',           dur: 235 },
  { id: 8,  title: 'Blank Space', artist: 'Taylor Swift', album: '1989',              dur: 231 },
  { id: 9,  title: 'Shape of You', artist: 'Ed Sheeran', album: '÷ (Divide)',         dur: 233 },
  { id: 10, title: 'Perfect',    artist: 'Ed Sheeran',  album: '÷ (Divide)',          dur: 263 },
  { id: 11, title: '光辉岁月',   artist: 'Beyond',      album: '命运派对',            dur: 291 },
  { id: 12, title: '海阔天空',   artist: 'Beyond',      album: '乐与怒',              dur: 325 },
  { id: 13, title: '富士山下',   artist: '陈奕迅',      album: "What's Going On…?",   dur: 258 },
  { id: 14, title: '十年',       artist: '陈奕迅',      album: 'Black, White & Grey', dur: 205 },
  { id: 15, title: '演员',       artist: '薛之谦',      album: '绅士',                dur: 261 },
  { id: 16, title: '丑八怪',     artist: '薛之谦',      album: '意外',                dur: 249 },
  { id: 17, title: '平凡之路',   artist: '朴树',        album: '猎户星座',            dur: 302 },
  { id: 18, title: '成都',       artist: '赵雷',        album: '无法长大',            dur: 328 },
  { id: 19, title: '起风了',     artist: '买辣椒也用券', album: '起风了',              dur: 325 },
  { id: 20, title: '同桌的你',   artist: '老狼',        album: '同桌的你',            dur: 217 },
  { id: 21, title: '童话',       artist: '光良',        album: '童话',                dur: 244 },
  { id: 22, title: '后来',       artist: '刘若英',      album: '我等你',              dur: 275 },
].map(s => ({ year: ALBUM_YEAR[s.album] || 0, ...s }));

const songById = id => SONGS.find(s => s.id === Number(id)) || null;

// 专辑（由歌曲派生）
const ALBUMS = (() => {
  const map = new Map();
  SONGS.forEach(s => {
    if (!map.has(s.album)) map.set(s.album, { name: s.album, artist: s.artist, year: s.year, songIds: [] });
    map.get(s.album).songIds.push(s.id);
  });
  return [...map.values()].map(a => ({ ...a, count: a.songIds.length }));
})();

// 歌手（由歌曲派生）
const ARTISTS = (() => {
  const map = new Map();
  SONGS.forEach(s => {
    if (!map.has(s.artist)) map.set(s.artist, { name: s.artist, songIds: [] });
    map.get(s.artist).songIds.push(s.id);
  });
  return [...map.values()].map(a => ({ ...a, count: a.songIds.length }));
})();

const songsOfAlbum = name => SONGS.filter(s => s.album === name);
const songsOfArtist = name => SONGS.filter(s => s.artist === name);

// 初始歌单（对应 Playlist / PlaylistSong 模型）
const PLAYLISTS_INIT = [
  { id: 'p1', name: '深夜 emo',    songIds: [13, 14, 15, 16, 5, 19] },
  { id: 'p2', name: '华语经典',    songIds: [1, 11, 12, 17, 20, 21, 22, 18] },
  { id: 'p3', name: '跑步进行时',  songIds: [7, 8, 9, 10, 6, 3] },
  { id: 'p4', name: '我的最爱',    songIds: [1, 9, 17] },
];

// 初始已添加文件夹（对应 Folder 模型）
const FOLDERS_INIT = [
  { id: 'f1', name: 'Music',         path: '/storage/emulated/0/Music',            songCount: 14 },
  { id: 'f2', name: 'Download Music', path: '/storage/emulated/0/Download/Music',  songCount: 8 },
];

// 歌词占位文本池（原型演示用；真实 App 由 LRC Parser 解析 + 在线搜索）
const LYRICS_POOL = [
  '（前奏）', '回忆的画面 在脑海里浮现', '那一年的夏天 蝉鸣和晚风',
  '我们走很远 去看海平线', '时间 是一首写不完的歌', '把心事 藏进音符里面',
  '曾以为 永远会很远', '后来发现 只是转身瞬间', '故事的最后 我们都没变',
  '只是学会 笑着说再见', '月光 洒在老街的屋檐', '脚步声 落在梦的背面',
  '如果明天 会晚一点到来', '我想把此刻 再唱一遍', '（间奏）',
  '风吹过 麦田和旧唱片', '旋律 在指尖绕成圈', '那些 没有说完的话',
  '都交给 琴弦去表达', '远方 有诗和未拆的信', '此刻 有你和这首歌',
  '当星光 落满整个夜晚', '我们 就唱到天亮', '（尾奏）',
];

// 从音乐库移除记录（只删索引，不删设备文件）
function removeSong(id) {
  SONGS = SONGS.filter(s => s.id !== id);
}

// 歌词搜索模拟结果
function fakeLyricResults(song) {
  return [
    { title: `${song.title} - ${song.artist}`, meta: '官方歌词 · 时长匹配 100%' },
    { title: `${song.title} - ${song.artist} (Live)`, meta: '现场版 · 时长匹配 92%' },
    { title: `${song.title} - ${song.artist} (Acoustic)`, meta: '不插电版 · 时长匹配 88%' },
    { title: `${song.title}（伴奏版）`, meta: '纯音乐 · 时长匹配 95%' },
  ];
}
