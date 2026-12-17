'use strict';

/* ==========================================================================
   Not Defteri — çekirdek: yardımcılar, IPC, tema, Markdown çevirici
   ========================================================================== */

const $ = (secici, kok = document) => kok.querySelector(secici);
const $$ = (secici, kok = document) => Array.from(kok.querySelectorAll(secici));

function kac(metin) {
  return String(metin)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

function nitelik(metin) {
  return kac(metin).replace(/\n/g, ' ');
}

const IKON = {
  panel: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><rect x="3.2" y="4.2" width="17.6" height="15.6" rx="2.6"/><line x1="9.2" y1="4.2" x2="9.2" y2="19.8"/></svg>',
  yeni: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M14 3.5H7.5A2 2 0 0 0 5.5 5.5v13A2 2 0 0 0 7.5 20.5h6"/><path d="M14 3.5 18.5 8v4"/><path d="M14 3.5V8h4.5"/><path d="M16.5 14.5v5M14 17h5"/></svg>',
  geri: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8"/><path d="M3 3v5h5"/></svg>',
  ileri: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12a9 9 0 1 1-9-9c2.52 0 4.93 1 6.74 2.74L21 8"/><path d="M21 3v5h-5"/></svg>',
  tamEkran: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><path d="M8 4H4v4M16 4h4v4M8 20H4v-4M16 20h4v-4"/></svg>',
  sabitle: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="m9 4 6 0-1 1v4l2 2v2H8v-2l2-2V5L9 4Z"/><path d="M12 13v7"/></svg>',
  arkaya: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round"><line x1="5" y1="12" x2="19" y2="12"/></svg>',
  kapat: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M6 6l12 12M18 6 6 18"/></svg>',
  ara: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="11" cy="11" r="6.2"/><path d="m16 16 4 4"/></svg>',
  ev: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="m4 10 8-6 8 6"/><path d="M7 9.5V20h10V9.5"/></svg>',
  cop: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M5 7h14"/><path d="M9 7V5h6v2"/><path d="M7 7l1 12h8l1-12"/><path d="M10 11v5M14 11v5"/></svg>',
  sayfa: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"><path d="M7 3.8h7l3 3V20H7z"/><path d="M14 3.8V7h3"/></svg>',
  doc: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"><path d="M7 3.8h7l3 3V20H7z"/><path d="M14 3.8V7h3"/><path d="M9.2 11h5.6M9.2 14.5h5.6"/></svg>',
  klasor: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"><path d="M3.5 7.5a2 2 0 0 1 2-2H9l2 2h7.5a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z"/></svg>',
  arti: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>',
  saat: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="7.2"/><path d="M12 7.8v4.4l3 1.8"/></svg>',
  yildiz: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 4.5 14.8 9l5 .7-3.7 3.7.9 5.1-5-2.7-5 2.7.9-5.1L2.2 9.7 7.2 9z"/></svg>',
  tema: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3a9 9 0 1 0 0 18h1.2a2.3 2.3 0 0 0 0-4.6H12a2 2 0 1 1 0-4h1.5A3.5 3.5 0 0 0 17 8.9 5.9 5.9 0 0 0 12 3Z"/><circle cx="7.7" cy="9" r=".8" fill="currentColor" stroke="none"/><circle cx="9.8" cy="6.6" r=".8" fill="currentColor" stroke="none"/><circle cx="13.2" cy="6.4" r=".8" fill="currentColor" stroke="none"/></svg>',
  kalem: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="m4 20 3.2-.8L19 7.4 16.6 5 4.8 16.8 4 20Z"/><path d="m14.8 6.8 2.4 2.4"/></svg>',
  disari: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M14 4h6v6"/><path d="M20 4 11 13"/><path d="M20 14v2a4 4 0 0 1-4 4H8a4 4 0 0 1-4-4V8a4 4 0 0 1 4-4h2"/></svg>',
  nokta: '<svg viewBox="0 0 24 24" fill="currentColor"><circle cx="9" cy="7" r="1.2"/><circle cx="15" cy="7" r="1.2"/><circle cx="9" cy="12" r="1.2"/><circle cx="15" cy="12" r="1.2"/><circle cx="9" cy="17" r="1.2"/><circle cx="15" cy="17" r="1.2"/></svg>'
};

function ikonalariYerle(kok = document) {
  $$('[data-ikon]', kok).forEach((el) => {
    const ad = el.dataset.ikon;
    if (IKON[ad] && !el.querySelector('svg')) el.innerHTML = IKON[ad];
  });
}

/* ----------------------------------- IPC --------------------------------- */

let ipcSayac = 0;
const ipcBekleyen = new Map();

window.__ndYanit = (yanit) => {
  const kayit = ipcBekleyen.get(yanit.id);
  if (!kayit) return;
  ipcBekleyen.delete(yanit.id);
  clearTimeout(kayit.zamanlayici);
  if (yanit.ok) kayit.coz(yanit.veri);
  else kayit.red(new Error(yanit.hata || 'Bilinmeyen hata'));
};

function cagir(cmd, args = {}) {
  return new Promise((coz, red) => {
    const id = ++ipcSayac;
    const kayit = { coz, red, zamanlayici: null };
    ipcBekleyen.set(id, kayit);
    kayit.zamanlayici = setTimeout(() => {
      if (ipcBekleyen.has(id)) {
        ipcBekleyen.delete(id);
        red(new Error('İşlem zaman aşımına uğradı.'));
      }
    }, 30000);
    try {
      window.ipc.postMessage(JSON.stringify({ id, cmd, args }));
    } catch (hata) {
      ipcBekleyen.delete(id);
      clearTimeout(kayit.zamanlayici);
      red(hata);
    }
  });
}

function pencereGonder(eylem, ek = {}) {
  try {
    window.ipc.postMessage(JSON.stringify({
      id: ++ipcSayac,
      cmd: 'pencere',
      args: Object.assign({ eylem }, ek)
    }));
  } catch (_) { /* yok say */ }
}

function hataBildir(kaynak, mesaj, satir = 0, sutun = 0) {
  try {
    window.ipc.postMessage(JSON.stringify({
      id: ++ipcSayac,
      cmd: 'hataBildir',
      args: { kaynak: String(kaynak || ''), mesaj: String(mesaj || ''), satir, sutun }
    }));
  } catch (_) { /* yok say */ }
}

window.addEventListener('error', (e) => {
  hataBildir(e.filename || 'app', e.message || 'Bilinmeyen hata', e.lineno || 0, e.colno || 0);
});
window.addEventListener('unhandledrejection', (e) => {
  const sebep = e.reason && e.reason.message ? e.reason.message : String(e.reason || 'Yakalanmamış red');
  hataBildir('promise', sebep);
});

/* ---------------------------------- tema --------------------------------- */

function temaListesi() {
  const zemin = (r, g, b, oran = 0.87) => ({ r: r * oran, g: g * oran, b: b * oran });
  const cerceve = (r, g, b) => zemin(r, g, b, 0.87 * 0.92);
  return [
    {
      ad: 'Sepya',
      arka: zemin(0.84, 0.81, 0.73),
      baslik: cerceve(0.78, 0.74, 0.65),
      panel: cerceve(0.80, 0.77, 0.69),
      metin: { r: 0, g: 0, b: 0 }
    },
    {
      ad: 'Terminal',
      arka: zemin(23 / 255, 20 / 255, 33 / 255),
      baslik: zemin(16 / 255, 14 / 255, 24 / 255),
      panel: zemin(33 / 255, 29 / 255, 43 / 255),
      metin: { r: 0.95, g: 0.94, b: 0.97 }
    },
    {
      ad: 'Yeşilimsi Kağıt',
      arka: zemin(0.79, 0.83, 0.76),
      baslik: cerceve(0.72, 0.77, 0.70),
      panel: cerceve(0.75, 0.80, 0.73),
      metin: { r: 0, g: 0, b: 0 }
    },
    {
      ad: 'Gri Kağıt',
      arka: zemin(0.80, 0.80, 0.80),
      baslik: cerceve(0.73, 0.73, 0.73),
      panel: cerceve(0.76, 0.76, 0.76),
      metin: { r: 0, g: 0, b: 0 }
    }
  ];
}

/* macOS `kUyariRenkTanimlari`: ekran tonu ve HTML dışa aktarma tonu ayrıdır. */
const UYARI_RENKLERI = {
  gri: { r: 0.42, g: 0.42, b: 0.44, html: '128,128,128', ad: 'gri' },
  mavi: { r: 0.24, g: 0.40, b: 0.62, html: '40,120,220', ad: 'mavi' },
  'sarı': { r: 0.62, g: 0.47, b: 0.10, html: '230,180,20', ad: 'sarı' },
  'kırmızı': { r: 0.64, g: 0.26, b: 0.24, html: '220,60,60', ad: 'kırmızı' },
  'yeşil': { r: 0.24, g: 0.48, b: 0.31, html: '40,160,80', ad: 'yeşil' }
};

function uyariRengi(ad) {
  const sade = sadelestir(ad || '');
  if (sade === 'gray') return UYARI_RENKLERI.gri;
  if (sade === 'blue') return UYARI_RENKLERI.mavi;
  if (sade === 'yellow') return UYARI_RENKLERI['sarı'];
  if (sade === 'red') return UYARI_RENKLERI['kırmızı'];
  if (sade === 'green' || sade === 'info') return UYARI_RENKLERI['yeşil'];
  for (const anahtar of Object.keys(UYARI_RENKLERI)) {
    if (sadelestir(anahtar) === sade) return UYARI_RENKLERI[anahtar];
  }
  return UYARI_RENKLERI['sarı'];
}

function rgbYazi(renk) {
  return `rgb(${Math.round(renk.r * 255)}, ${Math.round(renk.g * 255)}, ${Math.round(renk.b * 255)})`;
}
function rgbaYazi(renk, alfa) {
  return `rgba(${Math.round(renk.r * 255)}, ${Math.round(renk.g * 255)}, ${Math.round(renk.b * 255)}, ${alfa})`;
}

/* ------------------------------ kod renkleri ------------------------------ */
/* macOS `KodRenkleri.swift` değerleri; sıra `kodVurgula` gruplarıyla aynıdır. */
const KOD_RENKLERI = {
  yorum: { acik: '#66727F', koyu: '#8B949E' },
  metin: { acik: '#A52A2A', koyu: '#A8CC8C' },
  sayi: { acik: '#1769AA', koyu: '#D9C97C' },
  anahtarKelime: { acik: '#8E2CB1', koyu: '#FF7AB2' },
  tur: { acik: '#087A8C', koyu: '#6BDFFF' },
  fonksiyon: { acik: '#1769AA', koyu: '#79C0FF' },
  operator: { acik: '#7A3FA3', koyu: '#D2A8FF' }
};
const KOD_TURLERI = ['yorum', 'metin', 'sayi', 'anahtarKelime', 'tur', 'fonksiyon', 'operator'];

function kodRengi(tur) {
  const renk = KOD_RENKLERI[tur] || KOD_RENKLERI.yorum;
  return durum.koyuTema ? renk.koyu : renk.acik;
}

const KOD_KELIMELER = {
  swift: 'actor associatedtype async await break case catch class continue default defer deinit do else enum extension fallthrough false fileprivate for func guard if import in init inout internal is let nil nonisolated open operator private protocol public repeat rethrows return self Self some static struct subscript super switch throw throws true try typealias var weak where while',
  go: 'break case chan const continue default defer else fallthrough for func go goto if import interface map package range return select struct switch type var true false nil iota',
  python: 'and as assert async await break class continue def del elif else except False finally for from global if import in is lambda None nonlocal not or pass raise return True try while with yield',
  javascript: 'async await break case catch class const continue debugger default delete do else export extends false finally for from function if import in instanceof let new null of return static super switch this throw true try typeof undefined var void while with yield',
  typescript: 'abstract any as async await boolean break case catch class const continue declare default delete do else enum export extends false finally for from function if implements import in infer instanceof interface keyof let namespace never new null number of private protected public readonly return static string super switch this throw true try type typeof undefined unknown var void while yield',
  bash: 'if then else elif fi for while until do done case esac in function select time export local readonly declare return break continue shift source',
  json: 'true false null',
  sql: 'select from where join inner outer left right full on as insert into values update set delete create table index view drop alter add primary key foreign references constraint not null distinct group by order having limit offset union all and or in is like between exists case when then else end begin commit rollback asc desc count sum avg min max true false',
  html: 'html head body title meta link script style div span p a img ul ol li table tr td th form input button section header footer main nav class id href src',
  css: 'important inherit initial unset revert none auto block inline flex grid solid relative absolute fixed sticky',
  genel: 'and as async await break case catch class const continue def default defer do else elseif elif enum export extends false finally for from func function guard if import in init interface let local nil null package private protected public return self static struct switch then this throw throws true try type var void while with yield'
};

function dilAdiniNormallestir(etiket) {
  const ad = String(etiket || '').trim().toLowerCase();
  if (['swift', 'json', 'sql', 'html', 'css'].includes(ad)) return ad;
  if (ad === 'go' || ad === 'golang') return 'go';
  if (ad === 'python' || ad === 'py') return 'python';
  if (ad === 'javascript' || ad === 'js') return 'javascript';
  if (ad === 'typescript' || ad === 'ts') return 'typescript';
  if (['bash', 'sh', 'zsh', 'shell'].includes(ad)) return 'bash';
  return null;
}

const KOD_DESIENLERI = {};
function kodDeseni(ad) {
  if (KOD_DESIENLERI[ad]) return KOD_DESIENLERI[ad];
  const kelimeler = KOD_KELIMELER[ad];
  if (!kelimeler) return null;
  const yorum = String.raw`/\*[\s\S]*?(?:\*/|$)|(?<!:)//[^\r\n]*`;
  const tirnak = String.raw`"(?:\\[\s\S]|[^"\\])*"|(?<![\p{L}\p{N}])'(?:\\[\s\S]|[^'\\])*'`;
  const ucTirnak = String.raw`"""[\s\S]*?(?:"""|$)`;
  const tersTirnak = '`(?:\\\\[\\s\\S]|[^`\\\\])*`';
  let yorumDeseni = yorum;
  let metinDeseni = String.raw`"""`;
  if (ad === 'python') {
    yorumDeseni = String.raw`#[^\r\n]*`;
    metinDeseni = ucTirnak + '|' + String.raw`'''[\s\S]*?(?:'''|$)` + '|' + tirnak;
  } else if (ad === 'bash') {
    yorumDeseni = String.raw`#[^\r\n]*`;
    metinDeseni = tirnak;
  } else if (ad === 'sql') {
    yorumDeseni = String.raw`/\*[\s\S]*?(?:\*/|$)|--[^\r\n]*`;
    metinDeseni = tirnak;
  } else if (ad === 'html') {
    yorumDeseni = String.raw`<!--[\s\S]*?(?:-->|$)`;
    metinDeseni = tirnak;
  } else if (ad === 'css') {
    metinDeseni = tirnak;
  } else if (ad === 'json') {
    yorumDeseni = String.raw`(?!)`;
    metinDeseni = String.raw`"(?:\\[\s\S]|[^"\\])*"`;
  } else {
    metinDeseni = ucTirnak + '|' + tersTirnak + '|' + tirnak;
  }
  const anahtarlar = kelimeler.trim().split(/\s+/).join('|');
  const sayi = String.raw`\b(?:0[xX][\da-fA-F_]+|\d[\d_]*(?:\.\d[\d_]*)?(?:[eE][+-]?\d+)?)\b`;
  const tur = String.raw`\b[A-Z][A-Za-z0-9_]*\b`;
  const fonksiyon = String.raw`\b[A-Za-z_][A-Za-z0-9_]*(?=\s*\()`;
  const islec = String.raw`===?|!==?|=>|->|<-|&&|\|\||\?\?|\.\.\.?|[+\-*/%<>!&|=?:]`;
  const desen = `(${yorumDeseni})|(${metinDeseni})|(${sayi})|(\\b(?:${anahtarlar})\\b)|(${tur})|(${fonksiyon})|(${islec})`;
  let yeniden;
  try { yeniden = new RegExp(desen, ad === 'sql' ? 'giu' : 'gu'); }
  catch (_) { return null; }
  KOD_DESIENLERI[ad] = yeniden;
  return yeniden;
}

function kodVurgula(kod, dil) {
  const ad = dilAdiniNormallestir(dil) || 'genel';
  const desen = kodDeseni(ad);
  const sonuc = [];
  if (!desen) return sonuc;
  desen.lastIndex = 0;
  let eslesme;
  while ((eslesme = desen.exec(kod))) {
    if (!eslesme[0]) { desen.lastIndex++; continue; }
    const grup = KOD_TURLERI.findIndex((_, i) => eslesme[i + 1] !== undefined);
    if (grup >= 0) {
      sonuc.push({
        bas: eslesme.index,
        son: eslesme.index + eslesme[0].length,
        tur: KOD_TURLERI[grup]
      });
    }
  }
  return sonuc;
}

function tonFarki(renk, miktar, koyu) {
  const ayarla = (bilesen) => koyu
    ? Math.min(bilesen + miktar, 1)
    : Math.max(bilesen - miktar, 0);
  return { r: ayarla(renk.r), g: ayarla(renk.g), b: ayarla(renk.b) };
}
function parlaklik(renk) {
  return 0.2126 * renk.r + 0.7152 * renk.g + 0.0722 * renk.b;
}

function temayiUygula() {
  const liste = temaListesi();
  let indeks = Number(durum.ayarlar.temaIndex);
  if (!Number.isFinite(indeks) || indeks < 0 || indeks >= liste.length) indeks = 0;
  const tema = liste[indeks];
  const koyu = parlaklik(tema.arka) < 0.45;
  const kok = document.documentElement.style;
  kok.setProperty('--arka', rgbYazi(tema.arka));
  kok.setProperty('--baslik', rgbYazi(tema.baslik));
  kok.setProperty('--panel', rgbYazi(tema.panel));
  kok.setProperty('--metin', rgbYazi(tema.metin));
  kok.setProperty('--secim', rgbYazi(tonFarki(tema.panel, 0.14, koyu)));
  kok.setProperty('--arama', rgbYazi(tonFarki(tema.panel, 0.07, koyu)));
  kok.setProperty('--aramaOdak', rgbYazi(tonFarki(tema.panel, 0.16, koyu)));
  kok.setProperty('--menuZemin', rgbaYazi(tema.panel, 0.97));
  kok.setProperty('--bag', koyu ? 'rgb(143, 184, 235)' : 'rgb(46, 94, 128)');
  kok.setProperty('--tamam', 'rgb(64, 107, 69)');
  kok.setProperty('--simge', koyu ? rgbaYazi(tema.metin, 0.72) : 'rgb(51, 51, 51)');
  // macOS NSTextTable renkleri: metin renginin alfa tonları.
  kok.setProperty('--tabloCizgi', rgbaYazi(tema.metin, 0.35));
  kok.setProperty('--tabloBaslik', rgbaYazi(tema.metin, 0.10));
  kok.setProperty('--tabloSatir', rgbaYazi(tema.metin, 0.045));
  document.documentElement.style.colorScheme = koyu ? 'dark' : 'light';
  document.body.classList.toggle('koyu', koyu);
  durum.tema = indeks;
  durum.koyuTema = koyu;
  for (const pre of $$('#editor pre.kodIcerik')) kodVurgulaUygula(pre, false);
  pencereGonder('arkaRenk', { renk: rgbYazi(tema.arka) });
}

function temaDegistir(yeni) {
  const liste = temaListesi();
  durum.ayarlar.temaIndex = ((yeni % liste.length) + liste.length) % liste.length;
  temayiUygula();
  cagir('ayarYaz', { anahtar: 'temaIndex', deger: durum.ayarlar.temaIndex }).catch(() => {});
  toast(liste[durum.ayarlar.temaIndex].ad);
}

/* --------------------------------- durum --------------------------------- */

const durum = {
  ayarlar: {},
  agac: [],
  sonAcilanlar: [],
  favoriler: [],
  cop: [],
  sayfaListesi: [],
  aktifId: null,
  sayfa: null,
  ustbilgi: {},
  bloklar: [],
  kirli: false,
  surumSayaci: 0,
  mod: 'ana',
  tema: 0,
  koyuTema: false,
  acikKlasorler: new Set(),
  geriBaglantilar: [],
  geri: [],
  ileri: [],
  sonAnlik: 0,
  kaydetZamanlayici: null,
  kaydetKuyrugu: Promise.resolve(),
  // Arka planda otomatik adlandırılan sayfaların eski kimliği -> yeni kimliği.
  idEsleri: new Map(),
  aramaMetni: '',
  bul: { sorgu: '', araliklar: [], sira: 0 },
  aktifModal: null,
  seciliBlok: null
};

/** Eski sayfa kimliğini, otomatik adlandırma sonrası güncel kimliğe çevirir. */
function kimlikCoz(id) {
  let son = id;
  const gorulen = new Set();
  while (son && durum.idEsleri.has(son) && !gorulen.has(son)) {
    gorulen.add(son);
    son = durum.idEsleri.get(son);
  }
  return son || id;
}

/** Zincir halindeki eski kimlikleri de yeni kimliğe bağlar. */
function kimlikEsle(eski, yeni) {
  if (!eski || !yeni || eski === yeni) return;
  durum.idEsleri.set(eski, yeni);
  for (const [anahtar, deger] of durum.idEsleri) {
    if (deger === eski && anahtar !== eski) durum.idEsleri.set(anahtar, yeni);
  }
}

/** Silinen kimliğe işaret eden eşlemeleri kaldırır. */
function kimlikKaldir(id) {
  if (!id) return;
  durum.idEsleri.delete(id);
  for (const [anahtar, deger] of durum.idEsleri) {
    if (deger === id) durum.idEsleri.delete(anahtar);
  }
}

/* ------------------------------ metin işleri ----------------------------- */

function sadelestir(metin) {
  let cikti = '';
  for (const c of String(metin || '')) {
    switch (c) {
      case 'İ': case 'I': case 'ı': case 'i': cikti += 'i'; break;
      case 'Ş': case 'ş': cikti += 's'; break;
      case 'Ğ': case 'ğ': cikti += 'g'; break;
      case 'Ü': case 'ü': cikti += 'u'; break;
      case 'Ö': case 'ö': cikti += 'o'; break;
      case 'Ç': case 'ç': cikti += 'c'; break;
      default: cikti += c.toLocaleLowerCase('tr-TR');
    }
  }
  return cikti.trim();
}

function duzMetin(html) {
  const kutu = document.createElement('div');
  kutu.innerHTML = html || '';
  return kutu.textContent || '';
}

function zamanYazi(ms) {
  if (!ms) return '';
  const fark = Date.now() - ms;
  if (fark < 60000) return 'az önce';
  if (fark < 3600000) return `${Math.floor(fark / 60000)} dk önce`;
  if (fark < 86400000) return `${Math.floor(fark / 3600000)} sa önce`;
  const gun = Math.floor(fark / 86400000);
  if (gun === 1) return 'dün';
  if (gun < 7) return `${gun} gün önce`;
  const d = new Date(ms);
  return d.toLocaleDateString('tr-TR', { day: 'numeric', month: 'short' });
}

function tarihYazi(tarih = new Date()) {
  const parca = tarih.toLocaleDateString('tr-TR', { day: 'numeric', month: 'long', year: 'numeric' });
  const gun = tarih.toLocaleDateString('tr-TR', { weekday: 'long' });
  return `${parca}, ${gun}`;
}

function saatYazi(tarih = new Date()) {
  return tarih.toLocaleTimeString('tr-TR', { hour: '2-digit', minute: '2-digit', second: '2-digit', hour12: false });
}

function selamYazi(tarih = new Date()) {
  const saat = tarih.getHours();
  return saat < 12 ? 'Günaydın' : saat < 18 ? 'İyi günler' : 'İyi akşamlar';
}

function urlKodla(metin) {
  // Rust `depo::url_kodla` ile aynı küme: `/` ayırıcı, geri kalan her bayt kaçışlı.
  return String(metin)
    .split('/')
    .map((parca) => encodeURIComponent(parca).replace(/[!'()*]/g, (c) => `%${c.charCodeAt(0).toString(16).toUpperCase()}`))
    .join('/');
}

const UYGULAMA_GORSEL_ONEK = /^(?:nd:\/\/dosya\/|https?:\/\/(?:nd\.dosya|nd\.localhost)\/)/i;

/** Uygulama adresindeki not köküne göreli yolu çözümler; dış adreslerde null döner. */
function uygulamaGorselYolu(yol) {
  const eşleşme = String(yol || '').match(UYGULAMA_GORSEL_ONEK);
  if (!eşleşme) return null;
  const yolParcasi = String(yol).slice(eşleşme[0].length).split(/[?#]/)[0];
  try { return decodeURIComponent(yolParcasi); } catch (_) { return yolParcasi; }
}

function urlCoz(metin) {
  try { return decodeURIComponent(String(metin)); } catch (_) { return String(metin); }
}

/** Markdown alt metnindeki kaçışları geri çözler. */
function altCoz(metin) {
  return String(metin || '').replace(/\\([\]()\\])/g, '$1');
}

/** IPC `gorselOku` için not köküne göreli yol üretir. */
function gorselOkuYolu(yol) {
  const uygulamaYolu = uygulamaGorselYolu(yol);
  if (uygulamaYolu != null) return uygulamaYolu;
  // Markdown'a yazarken boşluk ve özel karakterler kodlanır; okurken geri çöz.
  const sade = urlCoz(String(yol || '').replace(/^\.\//, ''));
  if (!sade || /^(?:data:|blob:|https?:)/i.test(sade)) return null;
  const klasor = ((durum.sayfa && durum.sayfa.klasor) || '').replace(/\/+$/, '');
  if (!klasor || sade === klasor || sade.startsWith(`${klasor}/`)) return sade;
  return `${klasor}/${sade}`;
}

/** Markdown için sayfa klasörüne göreli görsel yolu üretir. */
function gorselIcYolu(yol) {
  const uygulamaYolu = uygulamaGorselYolu(yol);
  // Düz dosya yolları zaten çözülmüştür; yalnızca uygulama URL'si çözülür.
  const sade = uygulamaYolu == null ? String(yol || '').replace(/^\.\//, '') : uygulamaYolu;
  if (!sade || /^(?:data:|blob:|https?:)/i.test(sade)) return sade;
  const klasor = ((durum.sayfa && durum.sayfa.klasor) || '').replace(/\/+$/, '');
  const onek = klasor ? `${klasor}/` : '';
  return onek && sade.startsWith(onek) ? sade.slice(onek.length) : sade;
}

/** Markdown içine yazılacak görsel adresi: yalnızca ayrıştırıcıyı bozan karakterler kaçışlı. */
function gorselMarkdownYolu(yol) {
  const sade = gorselIcYolu(yol);
  if (!sade || /^(?:data:|blob:|https?:)/i.test(sade)) return sade;
  // Unicode karakterler olduğu gibi kalır; ayrıştırıcıyı bozan karakterler
  // kaçışlanır, aksi hâlde yol bölünür veya iki kez çözülür.
  return sade
    .replace(/%/g, '%25')
    .replace(/ /g, '%20')
    .replace(/\(/g, '%28')
    .replace(/\)/g, '%29');
}

function gorselUrl(yol) {
  if (!yol) return '';
  const cozulen = gorselOkuYolu(yol);
  if (!cozulen) return yol;
  // wry, nd:// şemasını WebView2 için http://nd.dosya çalışma alanı adresine çevirir.
  return 'http://nd.dosya/' + urlKodla(cozulen);
}

/**
 * Markdown dışa aktarımında kopyalanacak görselleri listeler.
 * `yol` dışa aktarma klasörüne göredir, `kaynak` not köküne göre okunur.
 */
function markdownGorselKaynaklari(metin) {
  const sonuc = [];
  const gorulen = new Set();
  // `alt` içindeki \] kaçışları ve kodlanmış yol boşlukları eşleşmeyi bozmasın.
  // 1. grup alt metin, 2. grup görsel yoludur. Yol iki kez çözülmemeli.
  for (const eslesme of String(metin || '').matchAll(/!\[((?:[^\]]|\\\])*)\]\(([^)\s]+)\)/g)) {
    const kaynak = gorselOkuYolu(eslesme[2]);
    if (!kaynak) continue;
    // Markdown yolu bir kez çözülür; kalan işlem düz dosya yolu üzerinedir.
    const yol = gorselIcYolu(kaynak);
    const anahtar = `${yol}\u0000${kaynak}`;
    if (gorulen.has(anahtar)) continue;
    gorulen.add(anahtar);
    sonuc.push({ yol, kaynak });
  }
  return sonuc;
}

/* ------------------------- Markdown -> bloklar --------------------------- */

function inlineHtml(metin, baglantiIcinde = false) {
  let cikti = '';
  let i = 0;
  const uzunluk = metin.length;
  const kacisli = '\\`*_~=[]<>#.-!|';
  // Düz metin parçası bir boşlukla başlayıp çıplak URL içerebilir; ayırıcı
  // karakter olmadığı için URL dalına hiç gelinmez. Burada dönüştürüyoruz.
  const duz = (parca) => {
    if (baglantiIcinde) return kac(parca);
    let cikti = '';
    let son = 0;
    const urlDeseni = /https?:\/\/[^\s<>()\]]+/gi;
    let eslesme;
    while ((eslesme = urlDeseni.exec(parca))) {
      cikti += kac(parca.slice(son, eslesme.index));
      cikti += `<a href="${nitelik(eslesme[0])}" target="_blank" rel="noopener">${kac(eslesme[0])}</a>`;
      son = eslesme.index + eslesme[0].length;
    }
    return cikti + kac(parca.slice(son));
  };

  while (i < uzunluk) {
    const c = metin[i];

    if (c === '\\' && i + 1 < uzunluk && kacisli.includes(metin[i + 1])) {
      cikti += duz(metin[i + 1]);
      i += 2;
      continue;
    }

    if (c === '`') {
      let sayi = 1;
      while (metin[i + sayi] === '`') sayi++;
      const cit = '`'.repeat(sayi);
      const son = metin.indexOf(cit, i + sayi);
      if (son > i) {
        cikti += `<code>${kac(metin.slice(i + sayi, son))}</code>`;
        i = son + sayi;
        continue;
      }
      cikti += duz(cit);
      i += sayi;
      continue;
    }

    if (metin.startsWith('![', i)) {
      const m = metin.slice(i).match(/^!\[((?:[^\]]|\\\])*)\]\(([^)\s]+)\)/);
      if (m) {
        cikti += `<img class="satirGorsel" src="${nitelik(gorselUrl(m[2]))}" alt="${nitelik(altCoz(m[1]))}">`;
        i += m[0].length;
        continue;
      }
    }

    if (metin.startsWith('[[', i)) {
      const son = metin.indexOf(']]', i + 2);
      if (son > i) {
        const ic = metin.slice(i + 2, son);
        let hedef = ic;
        let etiket = ic;
        const boru = ic.indexOf('|');
        if (boru >= 0) {
          hedef = ic.slice(0, boru);
          etiket = ic.slice(boru + 1);
        }
        cikti += `<a class="sayfa-baglantisi" data-hedef="${nitelik(hedef)}" href="#">${kac(etiket)}</a>`;
        i = son + 2;
        continue;
      }
    }

    if (metin.startsWith('**', i) || metin.startsWith('__', i)) {
      const isaret = metin.slice(i, i + 2);
      const son = metin.indexOf(isaret, i + 2);
      if (son > i + 2) {
        cikti += `<b>${inlineHtml(metin.slice(i + 2, son), baglantiIcinde)}</b>`;
        i = son + 2;
        continue;
      }
    }

    if (metin.startsWith('~~', i)) {
      const son = metin.indexOf('~~', i + 2);
      if (son > i + 2) {
        cikti += `<s>${inlineHtml(metin.slice(i + 2, son), baglantiIcinde)}</s>`;
        i = son + 2;
        continue;
      }
    }

    if (metin.startsWith('==', i)) {
      const son = metin.indexOf('==', i + 2);
      if (son > i + 2) {
        cikti += `<mark>${inlineHtml(metin.slice(i + 2, son), baglantiIcinde)}</mark>`;
        i = son + 2;
        continue;
      }
    }

    if (c === '*') {
      const son = metin.indexOf('*', i + 1);
      if (son > i + 1 && metin[i + 1] !== ' ') {
        cikti += `<i>${inlineHtml(metin.slice(i + 1, son), baglantiIcinde)}</i>`;
        i = son + 1;
        continue;
      }
    }

    if (metin.startsWith('<punto=', i)) {
      const m = metin.slice(i).match(/^<punto=(\d+(?:\.\d+)?)>/);
      if (m) {
        const son = metin.indexOf('</punto>', i + m[0].length);
        if (son > i) {
          const boyut = Math.max(10, Math.min(28, Math.round(Number(m[1]))));
          cikti += `<span class="punto" data-punto="${boyut}" style="font-size:${boyut}px">${inlineHtml(metin.slice(i + m[0].length, son), baglantiIcinde)}</span>`;
          i = son + 8;
          continue;
        }
      }
    }

    if (c === '[') {
      const m = metin.slice(i).match(/^\[([^\]]*)\]\(([^)\s]+)\)/);
      if (m) {
        const adres = m[2];
        if (/^(https?:\/\/|mailto:|\/|#)/i.test(adres)) {
          cikti += `<a href="${nitelik(adres)}" target="_blank" rel="noopener">${inlineHtml(m[1], true)}</a>`;
        } else {
          cikti += kac(m[0]);
        }
        i += m[0].length;
        continue;
      }
    }

    if (!baglantiIcinde && /^https?:\/\//i.test(metin.slice(i, i + 8))) {
      const m = metin.slice(i).match(/^https?:\/\/[^\s<>()\]]+/i);
      if (m) {
        cikti += `<a href="${nitelik(m[0])}" target="_blank" rel="noopener">${kac(m[0])}</a>`;
        i += m[0].length;
        continue;
      }
    }

    let son = i + 1;
    // `!` de ayırıcıdır: aksi hâlde önceki düz metin parçası ünlemi yutar ve
    // metin içindeki ![alt](yol) görselleri düz bağlantıya dönüşür.
    while (son < uzunluk && !'\\`*_~=[<!'.includes(metin[son])) son++;
    cikti += duz(metin.slice(i, son));
    i = son;
  }
  return cikti;
}

/* Blok metnini kaçış karakterleriyle Markdown'a yazar. */
function kacislaMetin(metin) {
  return String(metin)
    .replace(/\\/g, '\\\\')
    .replace(/([`*_~=[\]<>])/g, '\\$1')
    // Satır başındaki düz metin yeniden yüklenince başlık/liste/alıntı
    // sanılmasın; yalnızca ilk karakteri kaçır.
    .replace(/(^|\n)([ \t]*)([#|]|[*+](?=\s)|-(?=[\s-]))/g, '$1$2\\$3')
    .replace(/(^|\n)([ \t]*\d+)\.(?=\s)/g, '$1$2\\.');
}

function htmlMarkdown(kok) {
  let cikti = '';
  for (const dugum of kok.childNodes) {
    if (dugum.nodeType === Node.TEXT_NODE) {
      cikti += kacislaMetin(dugum.nodeValue);
    } else if (dugum.nodeType === Node.ELEMENT_NODE) {
      const etiket = dugum.tagName.toLowerCase();
      if (etiket === 'br') {
        cikti += '\n';
      } else if (etiket === 'b' || etiket === 'strong') {
        cikti += `**${htmlMarkdown(dugum)}**`;
      } else if (etiket === 'i' || etiket === 'em') {
        cikti += `*${htmlMarkdown(dugum)}*`;
      } else if (etiket === 's' || etiket === 'strike' || etiket === 'del') {
        cikti += `~~${htmlMarkdown(dugum)}~~`;
      } else if (etiket === 'mark') {
        cikti += `==${htmlMarkdown(dugum)}==`;
      } else if (etiket === 'code') {
        const metin = dugum.textContent || '';
        let uzunluk = 1;
        while (metin.includes('`'.repeat(uzunluk))) uzunluk++;
        const cit = '`'.repeat(uzunluk);
        cikti += `${cit}${metin}${cit}`;
      } else if (etiket === 'a') {
        const hedef = dugum.dataset.hedef;
        const ic = htmlMarkdown(dugum);
        if (hedef != null) {
          const gorunen = dugum.textContent || '';
          cikti += gorunen === hedef ? `[[${hedef}]]` : `[[${hedef}|${gorunen}]]`;
        } else {
          cikti += `[${ic}](${dugum.getAttribute('href') || ''})`;
        }
      } else if (etiket === 'img') {
        const kaynak = gorselMarkdownYolu(dugum.getAttribute('src') || '');
        cikti += `![${String(dugum.getAttribute('alt') || '').replace(/]/g, '\\]')}](${kaynak})`;
      } else if (etiket === 'span' && dugum.dataset.punto) {
        cikti += `<punto=${dugum.dataset.punto}>${htmlMarkdown(dugum)}</punto>`;
      } else {
        cikti += htmlMarkdown(dugum);
      }
    }
  }
  return cikti;
}

function markdownBloklara(markdown) {
  const hamSatirlar = String(markdown || '').replace(/\r\n/g, '\n').split('\n');
  const BOS_MERKEZ = '\u0001';
  const SATIR_AYIRICI = '\u0002';
  // Sarmalayıcı sayılacak <center> etiketi kaçışlı olamaz, inline kodun veya
  // bağlantı/görsel alt metninin içinde bulunamaz.
  const korunuyor = (metin, ofset) => {
    let geri = 0;
    while (ofset - 1 - geri >= 0 && metin[ofset - 1 - geri] === '\\') geri++;
    if (geri % 2 === 1) return true;
    let cit = 0;
    for (let k = 0; k < ofset; k++) {
      if (metin[k] !== '`') continue;
      let n = 1;
      while (metin[k + n] === '`') n++;
      if (cit === 0) {
        let b = 0;
        while (k - 1 - b >= 0 && metin[k - 1 - b] === '\\') b++;
        if (b % 2 === 0) cit = n;
      } else if (cit === n) cit = 0;
      k += n - 1;
    }
    if (cit !== 0) return true;
    let koseli = 0;
    for (let k = 0; k < ofset; k++) {
      if (metin[k] === '\\') { k++; continue; }
      if (metin[k] === '[') koseli++;
      else if (metin[k] === ']' && koseli > 0) koseli--;
    }
    return koseli > 0;
  };
  const merkezSatiri = (ham) => {
    let orta = false;
    let metin = ham;
    const temizle = (desen, yerine) => {
      metin = metin.replace(desen, (eslesme, ...args) => {
        const ofset = args[args.length - 2];
        if (korunuyor(metin, ofset)) return eslesme;
        orta = true;
        return yerine;
      });
    };
    temizle(/<\/center>\s*<br\s*\/?>\s*<center>/gi, SATIR_AYIRICI);
    temizle(/<center>|<\/center>/gi, '');
    if (orta && metin.trim() === '') metin = BOS_MERKEZ;
    return { metin, orta };
  };
  const satirHtml = (satir) => (satir === BOS_MERKEZ ? '' : inlineHtml(satir));
  // Çit durumu temizlenmiş satırdan belirlenir; kod içi ham satır geri verilir.
  // Böylece <center> ile sarılmış çit açılır, kod içindeki etiket ise metin kalır.
  const yigin = [];
  let kodIci = false;
  let acikCit = 0;
  for (const ham of hamSatirlar) {
    const on = merkezSatiri(ham);
    // Info kısmında backtick olan satır satır içi koddur, çit değildir.
    const cizgi = on.metin.match(/^\s*(`{3,})([^`]*)$/);
    if (kodIci) {
      const kapanis = cizgi && cizgi[1].length >= acikCit && !cizgi[2].trim();
      if (kapanis) { kodIci = false; acikCit = 0; yigin.push({ metin: on.metin, orta: false }); }
      else yigin.push({ metin: ham, orta: false });
      continue;
    }
    if (cizgi) {
      kodIci = true;
      acikCit = cizgi[1].length;
      yigin.push({ metin: on.metin, orta: on.orta });
      continue;
    }
    yigin.push(on);
  }
  const satirlar = [];
  const ortalar = [];
  for (const s of yigin) {
    for (const parca of s.metin.split(SATIR_AYIRICI)) {
      satirlar.push(parca);
      ortalar.push(s.orta);
    }
  }
  const ortami = (bas, son = bas) => {
    for (let k = bas; k <= son; k++) if (ortalar[k]) return true;
    return false;
  };
  const bloklar = [];
  let i = 0;

  // Aynı paragrafın yumuşak satır sonları tek blokta tutulur.
  const ozel = (satir) => {
    const t = satir.trim();
    return !t
      || /^\s*`{3,}[^`]*$/.test(t)
      || t === '---'
      || /^>/.test(t)
      || /^!\[[^\]]*\]\([^)]+\)/.test(t)
      || /^#{1,6}\s+/.test(t)
      || /^[-*]\s+/.test(t)
      || /^\d+\.\s+/.test(t)
      || /^\|/.test(t);
  };

  while (i < satirlar.length) {
    const satir = satirlar[i];

    if (satir.trim() === '') {
      // Boş bir paragraf bloğu dosyada tek boşluk olarak yazılır. Düz boş
      // satırlar (ör. kod/tablo ayırıcıları) ise okunurken atlanır.
      if (satir.length) bloklar.push({ t: 'p', html: '' });
      i++;
      continue;
    }

    const kodAcilis = satir.trim().match(/^(`{3,})([^`]*)$/);
    if (kodAcilis) {
      const kodBasi = i;
      const citUzun = kodAcilis[1].length;
      let etiket = kodAcilis[2].trim();
      let orta = ortami(kodBasi);
      if (etiket.includes('{center}')) {
        orta = true;
        etiket = etiket.replace('{center}', '').trim();
      }
      const govde = [];
      i++;
      while (i < satirlar.length) {
        const kapanis = satirlar[i].trim().match(/^(`{3,})(.*)$/);
        if (kapanis && kapanis[1].length >= citUzun && !kapanis[2].trim()) break;
        govde.push(satirlar[i]);
        i++;
      }
      if (i < satirlar.length) i++;
      bloklar.push({ t: 'kod', dil: etiket, orta, metin: govde.join('\n') });
      continue;
    }

    if (satir.trim() === '---') {
      bloklar.push({ t: 'ayrac' });
      i++;
      continue;
    }

    const uyari = satir.match(/^>\s*\[!([^\s\]]+)\s*([^\]]*)\]\s?(.*)$/);
    if (uyari) {
      const uyariBasi = i;
      const emoji = uyari[1];
      const renk = (uyari[2].trim().split(/\s+/)[0] || 'sarı').toLowerCase();
      const govde = [uyari[3]];
      i++;
      while (i < satirlar.length && /^>/.test(satirlar[i])) {
        govde.push(satirlar[i].replace(/^>\s?/, ''));
        i++;
      }
      while (govde.length && govde[govde.length - 1].trim() === '') govde.pop();
      bloklar.push({
        t: 'uyari',
        emoji,
        renk,
        html: govde.join('\n').split('\n').map(satirHtml).join('<br>'),
        orta: ortami(uyariBasi, i - 1)
      });
      continue;
    }

    if (/^>/.test(satir)) {
      const alintiBasi = i;
      const govde = [];
      while (i < satirlar.length && /^>/.test(satirlar[i])) {
        govde.push(satirlar[i].replace(/^>\s?/, ''));
        i++;
      }
      while (govde.length && govde[govde.length - 1].trim() === '') govde.pop();
      bloklar.push({
        t: 'alinti',
        html: govde.join('\n').split('\n').map(satirHtml).join('<br>'),
        orta: ortami(alintiBasi, i - 1)
      });
      continue;
    }

    const gorsel = satir.match(/^\s*!\[((?:[^\]]|\\\])*)\]\(([^)]+)\)(?:\{(\d+)x(\d+)\})?\s*$/);
    if (gorsel) {
      bloklar.push({
        t: 'gorsel',
        yol: gorsel[2],
        alt: altCoz(gorsel[1]) || '',
        w: gorsel[3] ? Number(gorsel[3]) : null,
        h: gorsel[4] ? Number(gorsel[4]) : null,
        orta: ortami(i)
      });
      i++;
      continue;
    }

    const baslik = satir.match(/^(#{1,6})\s+(.*)$/);
    if (baslik) {
      bloklar.push({ t: 'h', seviye: baslik[1].length, html: satirHtml(baslik[2]), orta: ortami(i) });
      i++;
      continue;
    }

    const gorev = satir.match(/^(\s*)[-*]\s+\[([ xX])\]\s+(.*)$/);
    if (gorev) {
      bloklar.push({
        t: 'gorev',
        girinti: Math.floor(gorev[1].length / 2),
        tamam: gorev[2].toLowerCase() === 'x',
        html: satirHtml(gorev[3]),
        orta: ortami(i)
      });
      i++;
      continue;
    }

    const madde = satir.match(/^(\s*)[-*]\s+(.*)$/);
    if (madde) {
      bloklar.push({
        t: 'madde',
        girinti: Math.floor(madde[1].length / 2),
        html: satirHtml(madde[2]),
        orta: ortami(i)
      });
      i++;
      continue;
    }

    const numarali = satir.match(/^(\s*)(\d+)\.\s+(.*)$/);
    if (numarali) {
      bloklar.push({
        t: 'madde',
        girinti: Math.floor(numarali[1].length / 2),
        numara: Number(numarali[2]),
        html: satirHtml(numarali[3]),
        orta: ortami(i)
      });
      i++;
      continue;
    }

    if (/^\s*\|/.test(satir) && i + 1 < satirlar.length && /^\s*\|?[\s:|-]+\|?\s*$/.test(satirlar[i + 1])) {
      const tabloBasi = i;
      const ayiriciHucreleri = satirlar[i + 1].trim().replace(/^\|/, '').replace(/\|$/, '').split('|').map((h) => h.trim());
      const hizalar = ayiriciHucreleri.map((h) => (/^:.*:$/.test(h) ? 'ortala' : /:$/.test(h) ? 'sag' : /^:/.test(h) ? 'sol' : null));
      // Yalnızca çift sayıda ters eğik çizgiyle önce gelen | ayırıcıdır;
      // \| içeriktir ve hücreyi ikiye bölmemelidir.
      const bol = (satirH) => {
        const ham = satirH.trim();
        const parcalar = [];
        let bas = 0;
        let cit = 0;
        let ilkAyirici = -1;
        let sonAyirici = -1;
        for (let k = 0; k < ham.length; k++) {
          if (ham[k] === '`') {
            let n = 1;
            while (ham[k + n] === '`') n++;
            if (cit === 0) {
              let geri = 0;
              while (k - 1 - geri >= 0 && ham[k - 1 - geri] === '\\') geri++;
              if (geri % 2 === 0) cit = n;
            } else if (cit === n) cit = 0;
            k += n - 1;
            continue;
          }
          if (ham[k] !== '|' || cit !== 0) continue;
          let geri = 0;
          while (k - 1 - geri >= 0 && ham[k - 1 - geri] === '\\') geri++;
          if (geri % 2 === 0) {
            if (ilkAyirici < 0) ilkAyirici = k;
            sonAyirici = k;
            parcalar.push(ham.slice(bas, k));
            bas = k + 1;
          }
        }
        parcalar.push(ham.slice(bas));
        if (ilkAyirici === 0) parcalar.shift();
        if (sonAyirici === ham.length - 1) parcalar.pop();
        return parcalar.map((h) => inlineHtml(h.trim()));
      };
      const satirlarT = [bol(satir)];
      i += 2;
      while (i < satirlar.length && /^\s*\|/.test(satirlar[i])) {
        satirlarT.push(bol(satirlar[i]));
        i++;
      }
      const tablo = { t: 'tablo', satirlar: satirlarT, orta: ortami(tabloBasi, i) };
      if (hizalar.some((h) => h)) tablo.hizalar = hizalar;
      bloklar.push(tablo);
      continue;
    }

    const parcaBasi = i;
    const parcalar = [satirHtml(satir)];
    i++;
    while (i < satirlar.length && !ozel(satirlar[i])) {
      parcalar.push(satirHtml(satirlar[i]));
      i++;
    }
    bloklar.push({ t: 'p', html: parcalar.join('<br>'), orta: ortami(parcaBasi, i - 1) });
  }

  return bloklar;
}

/* Tablo hücresindeki | ayırıcısını kaçırır; inline kod ve kaçırılmış | bozulmaz. */
function hucreKacis(metin) {
  let cikti = '';
  let cit = 0;
  for (let i = 0; i < metin.length; i++) {
    if (metin[i] === '`') {
      let n = 1;
      while (metin[i + n] === '`') n++;
      if (cit === 0) {
        let geri = 0;
        while (i - 1 - geri >= 0 && metin[i - 1 - geri] === '\\') geri++;
        if (geri % 2 === 0) cit = n;
      } else if (cit === n) cit = 0;
      cikti += metin.slice(i, i + n);
      i += n - 1;
      continue;
    }
    if (metin[i] === '|' && cit === 0) {
      let geri = 0;
      while (i - 1 - geri >= 0 && metin[i - 1 - geri] === '\\') geri++;
      if (geri % 2 === 0) cikti += '\\';
    }
    cikti += metin[i];
  }
  return cikti;
}

function bloklariMarkdown(bloklar) {
  const satirlar = [];
  // Çok satırlı içerikte her satır ayrı sarılır; tek sarmalayıcı yeniden
  // okunurken </center> etiketlerinin düz metin olarak görünmesine yol açıyordu.
  const sarmala = (b, metin) => b.orta
    ? metin.split('\n').map((s) => `<center>${s}</center>`).join('\n')
    : metin;

  for (const b of bloklar) {
    switch (b.t) {
      case 'p': {
        const govde = htmlMarkdownHtml(b.html);
        // Boş paragrafı tek boşlukla yazarız; aksi hâlde yeniden açılınca
        // Markdown ayrıştırıcısı boş satırı atlar ve eklenen boşluk kaybolur.
        satirlar.push(govde.trim() ? sarmala(b, govde) : ' ');
        break;
      }
      case 'h':
        satirlar.push(sarmala(b, `${'#'.repeat(b.seviye || 1)} ${htmlMarkdownHtml(b.html)}`));
        break;
      case 'madde': {
        const girinti = '  '.repeat(Math.max(0, b.girinti || 0));
        const isaret = b.numara != null ? `${b.numara}. ` : '- ';
        satirlar.push(sarmala(b, `${girinti}${isaret}${htmlMarkdownHtml(b.html)}`));
        break;
      }
      case 'gorev': {
        const girinti = '  '.repeat(Math.max(0, b.girinti || 0));
        satirlar.push(sarmala(b, `${girinti}- [${b.tamam ? 'x' : ' '}] ${htmlMarkdownHtml(b.html)}`));
        break;
      }
      case 'alinti': {
        const govde = htmlMarkdownHtml(b.html).split('\n');
        satirlar.push(...govde.map((s) => `> ${b.orta ? `<center>${s}</center>` : s}`));
        break;
      }
      case 'uyari': {
        const govde = htmlMarkdownHtml(b.html).split('\n');
        let ilk = `> [!${b.emoji || '⚠'} ${b.renk || 'sarı'}] ${govde[0] || ''}`;
        if (b.orta) ilk = `> [!${b.emoji || '⚠'} ${b.renk || 'sarı'}] <center>${govde[0] || ''}</center>`;
        satirlar.push(ilk);
        for (let j = 1; j < govde.length; j++) {
          satirlar.push(`> ${b.orta ? `<center>${govde[j]}</center>` : govde[j]}`);
        }
        break;
      }
      case 'kod': {
        const metin = b.metin || '';
        let cit = '```';
        while (metin.includes(cit)) cit += '`';
        satirlar.push(cit + (b.dil || '') + (b.orta ? ' {center}' : ''));
        if (metin.length) satirlar.push(...metin.split('\n'));
        satirlar.push(cit);
        break;
      }
      case 'gorsel':
        satirlar.push(sarmala(b, `![${String(b.alt || '').replace(/]/g, '\\]')}](${gorselMarkdownYolu(b.yol || '')})${b.w || b.h ? `{${b.w || 0}x${b.h || 0}}` : ''}`));
        break;
      case 'tablo': {
        const satirYaz = (hucreler) => `| ${hucreler.map((h) => hucreKacis(htmlMarkdownHtml(h))).join(' | ')} |`;
        if (!b.satirlar || !b.satirlar.length) break;
        satirlar.push(sarmala(b, satirYaz(b.satirlar[0])));
        satirlar.push(sarmala(b, `| ${b.satirlar[0].map((_, k) => {
          const h = b.hizalar && b.hizalar[k];
          return h === 'ortala' ? ':---:' : h === 'sag' ? '---:' : h === 'sol' ? ':---' : '---';
        }).join(' | ')} |`));
        for (let j = 1; j < b.satirlar.length; j++) satirlar.push(sarmala(b, satirYaz(b.satirlar[j])));
        break;
      }
      case 'ayrac':
        satirlar.push('---');
        break;
      case 'ham':
        satirlar.push(b.ham || '');
        break;
      default:
        satirlar.push(b.html || '');
    }
  }
  return satirlar.join('\n') + '\n';
}

/* Blok HTML'ini güvenli biçimde düz metne çevirip Markdown üretir. */
function htmlMarkdownHtml(html) {
  const kutu = document.createElement('div');
  kutu.innerHTML = html || '';
  return htmlMarkdown(kutu).replace(/\u00a0/g, ' ');
}

/* Dışa aktarma için görseli gömülü veri adresine çevirir. */
async function gorselDataUrl(yol) {
  if (!yol) return '';
  const okuYolu = gorselOkuYolu(yol);
  if (!okuYolu) return yol;
  try {
    const r = await cagir('gorselOku', { yol: okuYolu });
    return r.veriUrl || gorselUrl(yol);
  } catch (_) {
    return gorselUrl(yol);
  }
}

/* Dışa aktarma için sade HTML üretimi. */
async function bloklariHtml(bloklar) {
  const parcalar = [];
  for (const b of bloklar) {
    switch (b.t) {
      case 'p': parcalar.push(`<p${b.orta ? ' style="text-align:center"' : ''}>${b.html || '&nbsp;'}</p>`); break;
      case 'h': {
        const n = Math.min(6, Math.max(1, b.seviye || 1));
        parcalar.push(`<h${n}${b.orta ? ' style="text-align:center"' : ''}>${b.html || ''}</h${n}>`);
        break;
      }
      case 'madde': {
        const etiket = b.numara != null ? 'ol' : 'ul';
        const ic = `<li>${b.html || ''}</li>`;
        if (parcalar.length && parcalar[parcalar.length - 1].startsWith(`<${etiket}>`)) {
          parcalar[parcalar.length - 1] = parcalar[parcalar.length - 1].replace(`</${etiket}>`, `${ic}</${etiket}>`);
        } else {
          parcalar.push(`<${etiket}${b.orta ? ' style="text-align:center"' : ''}>${ic}</${etiket}>`);
        }
        break;
      }
      case 'gorev':
        parcalar.push(`<div class="gorev"${b.orta ? ' style="text-align:center"' : ''}>${b.tamam ? '☑' : '☐'} ${b.html || ''}</div>`);
        break;
      case 'alinti': parcalar.push(`<blockquote${b.orta ? ' style="text-align:center"' : ''}>${b.html || ''}</blockquote>`); break;
      case 'uyari': {
        // HTML dışa aktarma macOS `HtmlCevirici` paletini kullanır: ekran tonu değil,
        // beyaz sayfada okunacak doygun ton ve .14 dolgu opaklığı.
        const r = uyariRengi(b.renk);
        const rgb = `rgb(${r.html})`;
        const hiza = b.orta ? 'text-align:center;' : '';
        parcalar.push(`<div class="uyari" style="${hiza}border-color:${rgb};background:rgba(${r.html},0.14)"><div class="uyari-baslik" style="color:${rgb}">${kac(b.emoji || '⚠')} ${kac(b.renk || 'sarı')}</div><div>${b.html || ''}</div></div>`);
        break;
      }
      case 'kod': parcalar.push(`<pre${b.orta ? ' style="text-align:center"' : ''}><code>${kac(b.metin || '')}</code></pre>`); break;
      case 'gorsel': {
        const img = `<img src="${nitelik(await gorselDataUrl(b.yol))}" alt="${nitelik(b.alt || '')}">`;
        parcalar.push(b.orta ? `<div style="text-align:center">${img}</div>` : img);
        break;
      }
      case 'tablo': {
        const hizali = b.orta ? ' style="text-align:center"' : '';
        const satirlar = (b.satirlar || []).map((s, j) => `<tr>${s.map((h) => j === 0 ? `<th${hizali}>${h || ''}</th>` : `<td${hizali}>${h || ''}</td>`).join('')}</tr>`).join('');
        parcalar.push(`<table>${satirlar}</table>`);
        break;
      }
      case 'ayrac': parcalar.push('<hr>'); break;
      default: parcalar.push(`<p>${b.html || ''}</p>`);
    }
  }
  let html = parcalar.join('\n');
  // Satır içi görseller de uygulamaya özel adresle yazılmış olabilir.
  // Kabul edilen bütün uygulama adresleri (nd://, nd.dosya, nd.localhost) aynı
  // biçimde çözülür; dış bağlantılara dokunulmaz.
  const eslesmeler = Array.from(html.matchAll(/src="([^"]+)"/g));
  for (const eslesme of eslesmeler) {
    if (uygulamaGorselYolu(eslesme[1]) == null) continue;
    const veri = await gorselDataUrl(eslesme[1]);
    html = html.replace(eslesme[0], `src="${nitelik(veri)}"`);
  }
  return html;
}

/* ------------------------------- bildirim -------------------------------- */

let toastZaman = null;
function toast(mesaj) {
  const kutu = $('#toast');
  if (!kutu) return;
  kutu.textContent = mesaj;
  kutu.classList.remove('gizli');
  clearTimeout(toastZaman);
  toastZaman = setTimeout(() => kutu.classList.add('gizli'), 1800);
}

function hataGoster(hata) {
  const metin = hata && hata.message ? hata.message : String(hata || 'Bilinmeyen hata');
  toast(metin);
  console.error(hata);
}

