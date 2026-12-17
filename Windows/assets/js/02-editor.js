'use strict';

/* ==========================================================================
   Editör: bloklar, imleç, otomatik kayıt, biçimlendirme, öneriler
   ========================================================================== */

const editor = $('#editor');
const editorSar = $('#editorSar');
const icindekiler = $('#icindekiler');
const altBilgi = $('#altBilgi');

let secimCubugu = null;
let bulKutusu = null;
let sonKelimeZamani = 0;
let editorPointerBaslangic = null;

/* ------------------------------- blok çizimi ----------------------------- */

function bosBlok() {
  return { t: 'p', html: '' };
}

// Boşluğa tıklamak, tıklanan bloğun hemen altına yeni yazı satırı açar.
function yeniSatirA(idx) {
  anlikAl();
  durum.bloklar.splice(idx + 1, 0, bosBlok());
  blokDegisiklikYap(idx + 1);
}

// macOS'teki blok tutamacının karşılığı: sürükleyerek taşı, tıklayarak menüyü aç.
function blokTutamacOlustur() {
  const tut = document.createElement('button');
  tut.type = 'button';
  tut.className = 'blokTutamac';
  tut.contentEditable = 'false';
  tut.draggable = true;
  tut.title = 'Sürükle veya menü';
  tut.setAttribute('aria-label', 'Blok tutamacı');
  tut.innerHTML = IKON.nokta;
  return tut;
}

function blokIcerikEtiketi(b, icerik, ekSinif = '') {
  const sar = document.createElement('div');
  sar.className = ('blokIcerik ' + ekSinif).trim();
  sar.contentEditable = 'true';
  sar.spellcheck = false;
  sar.innerHTML = icerik || '';
  return sar;
}

function blokElemani(b, idx) {
  const sar = document.createElement('div');
  sar.className = 'blok';
  sar.dataset.idx = String(idx);
  sar.dataset.tur = b.t;

  switch (b.t) {
    case 'h': {
      const n = Math.min(6, Math.max(1, b.seviye || 1));
      const h = document.createElement('h' + n);
      h.className = 'blokIcerik';
      h.contentEditable = 'true';
      h.spellcheck = false;
      h.innerHTML = b.html || '';
      if (b.orta) h.style.textAlign = 'center';
      sar.appendChild(h);
      break;
    }
    case 'madde':
    case 'gorev': {
      const gorev = b.t === 'gorev';
      const satir = document.createElement('div');
      satir.className = 'satirListe' + (gorev ? ' gorev' : '') + (gorev && b.tamam ? ' tamam' : '');
      satir.style.setProperty('--girinti', String(Math.max(0, b.girinti || 0)));
      if (gorev) {
        const kutu = document.createElement('button');
        kutu.className = 'kutu';
        kutu.type = 'button';
        kutu.textContent = b.tamam ? '✓' : '';
        kutu.title = 'Tamamlandı olarak işaretle';
        satir.appendChild(kutu);
      } else {
        const isaret = document.createElement('span');
        isaret.className = 'isaret';
        isaret.textContent = b.numara != null ? `${b.numara}.` : '•';
        satir.appendChild(isaret);
      }
      const icerik = document.createElement('div');
      icerik.className = 'icerik';
      icerik.contentEditable = 'true';
      icerik.spellcheck = false;
      icerik.innerHTML = b.html || '';
      if (b.orta) icerik.style.textAlign = 'center';
      satir.appendChild(icerik);
      sar.appendChild(satir);
      break;
    }
    case 'alinti': {
      const kutu = document.createElement('div');
      kutu.className = 'blokAlinti blokIcerik';
      kutu.contentEditable = 'true';
      kutu.spellcheck = false;
      kutu.innerHTML = b.html || '';
      if (b.orta) kutu.style.textAlign = 'center';
      sar.appendChild(kutu);
      break;
    }
    case 'uyari': {
      const renk = uyariRengi(b.renk);
      const kutu = document.createElement('div');
      kutu.className = 'blokUyari';
      kutu.style.setProperty('--uyariRenk', rgbYazi(renk));
      kutu.style.setProperty('--uyariDolgu', rgbaYazi(renk, 0.16));
      kutu.style.setProperty('--uyariCizgi', rgbaYazi(renk, 0.75));
      const bas = document.createElement('div');
      bas.className = 'uyariBaslik';
      bas.textContent = `${b.emoji || '⚠'} ${b.renk || 'sarı'}`;
      bas.title = 'Uyarı rengini değiştir';
      const icerik = document.createElement('div');
      icerik.className = 'uyariIcerik';
      icerik.contentEditable = 'true';
      icerik.spellcheck = false;
      icerik.innerHTML = b.html || '';
      if (b.orta) icerik.style.textAlign = 'center';
      kutu.append(bas, icerik);
      sar.appendChild(kutu);
      break;
    }
    case 'kod': {
      const kutu = document.createElement('div');
      kutu.className = 'blokKod';
      if (b.orta) kutu.classList.add('orta');
      const ust = document.createElement('div');
      ust.className = 'kodUst';
      const dil = document.createElement('span');
      dil.className = 'kodDil';
      dil.textContent = b.dil || 'düz metin';
      const kopyala = document.createElement('button');
      kopyala.className = 'kodKopyala';
      kopyala.type = 'button';
      kopyala.textContent = 'Kopyala';
      ust.append(dil, kopyala);
      const pre = document.createElement('pre');
      pre.className = 'kodIcerik';
      pre.contentEditable = 'true';
      pre.spellcheck = false;
      pre.textContent = b.metin || '';
      kodVurgulaUygula(pre, false, b.dil || '');
      kutu.append(ust, pre);
      sar.appendChild(kutu);
      break;
    }
    case 'gorsel': {
      const kutu = document.createElement('div');
      kutu.className = 'blokGorsel';
      const cerceve = document.createElement('div');
      cerceve.className = 'gorselCerceve';
      if (b.w) cerceve.style.width = `${b.w}px`;
      const resim = document.createElement('img');
      resim.src = gorselUrl(b.yol);
      resim.alt = b.alt || b.yol || '';
      resim.loading = 'lazy';
      if (b.w) resim.style.width = '100%';
      if (b.h) resim.style.height = `${b.h}px`;
      const tutamac = document.createElement('span');
      tutamac.className = 'gorselTutamac';
      tutamac.title = 'Boyutlandır';
      cerceve.append(resim, tutamac);
      kutu.appendChild(cerceve);
      sar.appendChild(kutu);
      break;
    }
    case 'tablo': {
      const kutu = document.createElement('div');
      kutu.className = 'blokTablo';
      const tablo = document.createElement('table');
      (b.satirlar || []).forEach((satir, j) => {
        const tr = document.createElement('tr');
        if (j > 0 && j % 2 === 0) tr.classList.add('alternatif');
        satir.forEach((hucre, k) => {
          const td = document.createElement(j === 0 ? 'th' : 'td');
          td.contentEditable = 'true';
          td.spellcheck = false;
          td.dataset.satir = String(j);
          td.dataset.hucre = String(k);
          td.innerHTML = hucre || '';
          tr.appendChild(td);
        });
        tablo.appendChild(tr);
      });
      kutu.appendChild(tablo);
      sar.appendChild(kutu);
      break;
    }
    case 'ayrac': {
      const cizgi = document.createElement('hr');
      cizgi.className = 'blokAyrac';
      sar.appendChild(cizgi);
      break;
    }
    default: {
      sar.appendChild(blokIcerikEtiketi(b, b.html));
    }
  }
  sar.appendChild(blokTutamacOlustur());
  if (b.katli) sar.classList.add('katli');
  return sar;
}

function editorCiz(kaydirmaKoru = true) {
  const kaydirma = kaydirmaKoru ? editorSar.scrollTop : 0;
  editor.innerHTML = '';
  if (!durum.bloklar.length) durum.bloklar.push(bosBlok());
  durum.bloklar.forEach((b, i) => editor.appendChild(blokElemani(b, i)));
  editorSar.scrollTop = kaydirma;
  durum.seciliBlok = null;
}

/* --------------------------------- imleç --------------------------------- */

function imlecBlogu() {
  const secim = window.getSelection();
  if (!secim || !secim.rangeCount) return null;
  let dugum = secim.anchorNode;
  if (!dugum) return null;
  if (dugum.nodeType === Node.TEXT_NODE) dugum = dugum.parentElement;
  return dugum ? dugum.closest('.blok') : null;
}

function yazilanAlan() {
  const blok = imlecBlogu();
  if (!blok) return null;
  return blok.querySelector('[contenteditable="true"]');
}

function blokIndeksi(el) {
  const blok = el && el.closest ? el.closest('.blok') : null;
  return blok ? Number(blok.dataset.idx) : -1;
}

function imlecBasta(el) {
  const secim = window.getSelection();
  if (!secim || !secim.rangeCount || !secim.isCollapsed) return false;
  const aralik = secim.getRangeAt(0);
  const test = aralik.cloneRange();
  test.selectNodeContents(el);
  test.setEnd(aralik.startContainer, aralik.startOffset);
  return test.toString().length === 0;
}

function imlecSonda(el) {
  const secim = window.getSelection();
  if (!secim || !secim.rangeCount || !secim.isCollapsed) return false;
  const aralik = secim.getRangeAt(0);
  const test = aralik.cloneRange();
  test.selectNodeContents(el);
  test.setStart(aralik.endContainer, aralik.endOffset);
  return test.toString().length === 0;
}

function imlecOncesi(el) {
  const secim = window.getSelection();
  if (!secim || !secim.rangeCount) return '';
  const aralik = secim.getRangeAt(0);
  const test = aralik.cloneRange();
  test.selectNodeContents(el);
  test.setEnd(aralik.startContainer, aralik.startOffset);
  return test.toString();
}

function imlecOncesiHtml(el) {
  const secim = window.getSelection();
  if (!secim || !secim.rangeCount || !el.contains(secim.anchorNode)) {
    return { html: '', text: '' };
  }
  const aralik = secim.getRangeAt(0);
  const once = aralik.cloneRange();
  once.selectNodeContents(el);
  once.setEnd(aralik.startContainer, aralik.startOffset);
  const kutu = document.createElement('div');
  kutu.appendChild(once.cloneContents());
  return { html: kutu.innerHTML, text: kutu.textContent || '' };
}

/** İmleçten blok sonuna kadar olan HTML'i biçimlendirmeyle birlikte döndürür. */
function imlecSonrasiHtml(el) {
  const secim = window.getSelection();
  if (!secim || !secim.rangeCount || !el.contains(secim.anchorNode)) return '';
  const aralik = secim.getRangeAt(0);
  const kalan = aralik.cloneRange();
  kalan.selectNodeContents(el);
  kalan.setStart(aralik.startContainer, aralik.startOffset);
  const kutu = document.createElement('div');
  kutu.appendChild(kalan.cloneContents());
  return kutu.innerHTML;
}

/* Son metin düğümündeki komut izini silerken biçimlendirmeyi korur. */
function sonTextSorgusunuKaldir(html, desen) {
  const kutu = document.createElement('div');
  kutu.innerHTML = html || '';
  const dugumlar = [];
  const yuruyucu = document.createTreeWalker(kutu, NodeFilter.SHOW_TEXT);
  let dugum;
  while ((dugum = yuruyucu.nextNode())) dugumlar.push(dugum);
  const son = dugumlar[dugumlar.length - 1];
  if (son) son.nodeValue = son.nodeValue.replace(desen, '');
  return kutu.innerHTML;
}

function imlecKonumu(el) {
  const secim = window.getSelection();
  if (!secim || !secim.rangeCount) return null;
  const aralik = secim.getRangeAt(0).cloneRange();
  aralik.collapse(false);
  let kutu = aralik.getBoundingClientRect();
  if (!kutu || (!kutu.width && !kutu.height)) kutu = el.getBoundingClientRect();
  return kutu;
}

function odakla(idx, yer = 'son') {
  const blok = editor.children[idx];
  if (!blok) return;
  const el = blok.querySelector('[contenteditable="true"]');
  if (!el) return;
  el.focus();
  const aralik = document.createRange();
  aralik.selectNodeContents(el);
  aralik.collapse(yer === 'bas');
  const secim = window.getSelection();
  secim.removeAllRanges();
  secim.addRange(aralik);
  const kaydir = el.getBoundingClientRect();
  if (kaydir.bottom > window.innerHeight - 20) {
    el.scrollIntoView({ block: 'nearest' });
  }
}

function blokDegisiklikYap(idx) {
  editorCiz();
  odakla(Math.max(0, Math.min(idx, durum.bloklar.length - 1)), 'son');
  degisiklik();
}

function blokKopyala(idx) {
  const b = durum.bloklar[idx];
  if (!b) return;
  anlikAl();
  durum.bloklar.splice(idx + 1, 0, JSON.parse(JSON.stringify(durum.bloklar[idx])));
  blokDegisiklikYap(idx + 1);
}

function blokTasi(idx, hedef) {
  if (idx < 0 || idx >= durum.bloklar.length || hedef < 0 || hedef >= durum.bloklar.length) return;
  anlikAl();
  const [b] = durum.bloklar.splice(idx, 1);
  durum.bloklar.splice(hedef, 0, b);
  blokDegisiklikYap(hedef);
}

function blokSil(idx) {
  if (idx < 0 || idx >= durum.bloklar.length) return;
  anlikAl();
  durum.bloklar.splice(idx, 1);
  if (!durum.bloklar.length) durum.bloklar.push(bosBlok());
  blokDegisiklikYap(idx);
}

function hepsiniSec(el) {
  el.focus();
  const aralik = document.createRange();
  aralik.selectNodeContents(el);
  const secim = window.getSelection();
  secim.removeAllRanges();
  secim.addRange(aralik);
}

function icerigiBol(el) {
  const secim = window.getSelection();
  if (!secim || !secim.rangeCount) return [el.innerHTML, ''];
  const aralik = secim.getRangeAt(0);
  const sonra = aralik.cloneRange();
  sonra.selectNodeContents(el);
  sonra.setStart(aralik.endContainer, aralik.endOffset);
  const parca = sonra.extractContents();
  const kutu = document.createElement('div');
  kutu.appendChild(parca);
  return [el.innerHTML, kutu.innerHTML];
}

/* -------------------------------- model ---------------------------------- */

function blokSenkron(alani) {
  const el = alani || yazilanAlan();
  if (!el) return null;
  const blok = el.closest('.blok');
  if (!blok) return null;
  const idx = Number(blok.dataset.idx);
  const b = durum.bloklar[idx];
  if (!b) return null;
  if (el.tagName === 'PRE') {
    b.metin = preMetni(el);
  } else if (el.tagName === 'TD' || el.tagName === 'TH') {
    const satir = Number(el.dataset.satir);
    const hucre = Number(el.dataset.hucre);
    if (b.satirlar && b.satirlar[satir]) {
      while (b.satirlar[satir].length <= hucre) b.satirlar[satir].push('');
      b.satirlar[satir][hucre] = el.innerHTML;
    }
  } else {
    b.html = el.innerHTML;
  }
  return b;
}

function preMetni(pre) {
  let cikti = '';
  const gez = (dugum) => {
    for (const alt of dugum.childNodes) {
      if (alt.nodeType === Node.TEXT_NODE) cikti += alt.nodeValue;
      else if (alt.nodeType === Node.ELEMENT_NODE) {
        const etiket = alt.tagName.toLowerCase();
        if (etiket === 'br') cikti += '\n';
        else if (etiket === 'div') { cikti += '\n'; gez(alt); }
        else gez(alt);
      }
    }
  };
  gez(pre);
  return cikti.replace(/\u00a0/g, ' ');
}

/* Kod bloğunu macOS'teki geçici token renkleriyle yeniden çizer.
   İmleç konumu metin ofseti olarak korunur; düzenleme sırasında renkler anlık güncellenir. */
function preKonumu(pre, dugum, ofset) {
  if (!dugum) return 0;
  if (dugum === pre) {
    let toplam = 0;
    for (let i = 0; i < ofset && i < pre.childNodes.length; i++) {
      const alt = pre.childNodes[i];
      toplam += (alt.nodeType === Node.ELEMENT_NODE && alt.tagName === 'BR') ? 1
        : (alt.textContent || '').replace(/\u00a0/g, ' ').length;
    }
    return toplam;
  }
  const aralik = document.createRange();
  aralik.selectNodeContents(pre);
  try { aralik.setEnd(dugum, ofset); }
  catch (_) { return 0; }
  return aralik.toString().replace(/\u00a0/g, ' ').length;
}

function preImleciAyarla(pre, bas, son) {
  const dugumler = [];
  const yuruyucu = document.createTreeWalker(pre, NodeFilter.SHOW_TEXT);
  let dugum, toplam = 0;
  while ((dugum = yuruyucu.nextNode())) {
    dugumler.push({ dugum, bas: toplam, son: toplam + dugum.nodeValue.length });
    toplam += dugum.nodeValue.length;
  }
  const nokta = (hedef) => {
    for (const parca of dugumler) {
      if (hedef <= parca.son) {
        return { dugum: parca.dugum, ofset: Math.max(0, Math.min(parca.dugum.nodeValue.length, hedef - parca.bas)) };
      }
    }
    const sonDugum = dugumler[dugumler.length - 1];
    return sonDugum
      ? { dugum: sonDugum.dugum, ofset: sonDugum.dugum.nodeValue.length }
      : { dugum: pre, ofset: 0 };
  };
  const a = nokta(bas);
  const b = nokta(son);
  try {
    const aralik = document.createRange();
    aralik.setStart(a.dugum, a.ofset);
    aralik.setEnd(b.dugum, b.ofset);
    const secim = window.getSelection();
    secim.removeAllRanges();
    secim.addRange(aralik);
  } catch (_) { /* bozuk seçim imleci engellemez */ }
}

function kodVurgulaUygula(pre, imleciKoru = false, dil = null) {
  if (!pre) return;
  const metin = preMetni(pre);
  const secim = window.getSelection();
  const korunacak = imleciKoru && secim && secim.rangeCount &&
    pre.contains(secim.anchorNode) && pre.contains(secim.focusNode);
  const imlec = korunacak ? {
    bas: preKonumu(pre, secim.anchorNode, secim.anchorOffset),
    son: preKonumu(pre, secim.focusNode, secim.focusOffset)
  } : null;
  if (!dil) {
    const blok = pre.closest('.blok');
    const b = blok ? durum.bloklar[Number(blok.dataset.idx)] : null;
    dil = b ? b.dil : '';
  }
  // Metin aşağıda parça parça yeniden ekleniyor; burada yazarsak iki kez görünür.
  pre.textContent = '';
  const tokenlar = kodVurgula(metin, dil);
  let konum = 0;
  for (const t of tokenlar) {
    if (t.bas > konum) pre.appendChild(document.createTextNode(metin.slice(konum, t.bas)));
    const parca = document.createElement('span');
    parca.className = 'kod-token';
    parca.style.color = kodRengi(t.tur);
    parca.textContent = metin.slice(t.bas, t.son);
    pre.appendChild(parca);
    konum = t.son;
  }
  if (konum < metin.length) pre.appendChild(document.createTextNode(metin.slice(konum)));
  if (imlec) preImleciAyarla(pre, imlec.bas, imlec.son);
}

function degisiklik() {
  durum.surumSayaci = (durum.surumSayaci || 0) + 1;
  durum.kirli = true;
  durum.sonAnlik = Date.now();
  clearTimeout(durum.kaydetZamanlayici);
  durum.kaydetZamanlayici = setTimeout(() => { kaydet().catch(hataGoster); }, 5000);
  const simdi = Date.now();
  if (simdi - sonKelimeZamani > 150) {
    sonKelimeZamani = simdi;
    setTimeout(altBilgiGuncelle, 150);
  }
  // Arama açıkken yazınca vurguları yeniden kur; aksi hâlde eski aralıklar ekranda
  // kalır ama durum sıfırlanır ve sonraki/önceki eşleşme komutları çalışmaz.
  if (durum.bul && durum.bul.sorgu) {
    const { sorgu, sira } = durum.bul;
    bulAra(sorgu, false);
    if (durum.bul.araliklar.length) {
      durum.bul.sira = sira % durum.bul.araliklar.length;
      bulGit(0, false);
    }
  } else {
    temizleVurgular();
  }
}

/* ------------------------------ geri / yinele ---------------------------- */

function anlikAl() {
  if (!durum.aktifId) return;
  const metin = JSON.stringify(durum.bloklar);
  if (durum.geri.length && durum.geri[durum.geri.length - 1] === metin) return;
  durum.geri.push(metin);
  if (durum.geri.length > 100) durum.geri.shift();
  durum.ileri = [];
}

function geriAl() {
  if (!durum.geri.length) { toast('Geri alınacak işlem yok.'); return; }
  durum.ileri.push(JSON.stringify(durum.bloklar));
  durum.bloklar = JSON.parse(durum.geri.pop());
  editorCiz();
  degisiklik();
  icindekilerCiz();
  toast('Geri alındı');
}

function ileriAl() {
  if (!durum.ileri.length) { toast('Yinelenecek işlem yok.'); return; }
  durum.geri.push(JSON.stringify(durum.bloklar));
  durum.bloklar = JSON.parse(durum.ileri.pop());
  editorCiz();
  degisiklik();
  icindekilerCiz();
  toast('Yinelendi');
}

/* --------------------------------- kayıt --------------------------------- */

const KAYIT_YOK = { ok: true, atlandi: true };

function kaydet(zorla = false) {
  clearTimeout(durum.kaydetZamanlayici);
  if (!durum.aktifId) return Promise.resolve(KAYIT_YOK);
  if (!durum.kirli && !zorla) return Promise.resolve(KAYIT_YOK);
  // Kuyruğa girerken anlık görüntü alınır; beklerken başka sayfa açılırsa
  // bu kayıt eski kimliğe yazılır ve yeni sayfanın durumu bozulmaz.
  const id = durum.aktifId;
  const surum = durum.surumSayaci || 0;
  const govde = bloklariMarkdown(durum.bloklar);
  const ustbilgi = {
    genislik: durum.ustbilgi.genislik || '',
    yazi: durum.ustbilgi.yazi || ''
  };
  durum.kaydetKuyrugu = durum.kaydetKuyrugu.then(async () => {
    const sonuc = await cagir('kaydet', { id, govde, ustbilgi, otomatikAd: true });
    const kimlik = sonuc.id || id;
    const paket = { ok: true, id: kimlik, ad: sonuc.ad, mtime: sonuc.mtime, disaridaDegisti: !!sonuc.disaridaDegisti, disYedeklendi: !!sonuc.disYedeklendi };
    if (kimlik !== id) {
      // Sayfadan çoktan çıkılmış olsa bile eski kimliği yeniye bağla; ağaç,
      // son açılanlar ve ileride yapılacak açılışlar güncel kimliği kullansın.
      kimlikEsle(id, kimlik);
      if (durum.sayfa && durum.sayfa.id === id) {
        durum.sayfa.id = kimlik;
        durum.sayfa.ad = sonuc.ad || durum.sayfa.ad;
      }
      durum.sonAcilanlar = durum.sonAcilanlar.map((s) => s.id === id
        ? { ...s, id: kimlik, ad: sonuc.ad || s.ad }
        : s);
      if (durum.aktifId === id) {
        durum.aktifId = kimlik;
        await sayfaUstverisiniYenile(kimlik, { yenidenCiz: false });
        basligiGuncelle();
      }
      await agaciYenile(true);
    }
    if (durum.aktifId !== kimlik) return paket;
    // Dışarıda değişti ama kullanıcı bu turda düzenleme yapmadıysa diski ezmedik;
    // sayfayı diskten yeniden yükle.
    if (sonuc.disaridaDegisti && !sonuc.degisti && !durum.kirli) {
      await sayfaDisaridanYenile(kimlik);
      toast('Sayfa dışarıda değişti; yenilendi.');
      return paket;
    }
    if (durum.surumSayaci === surum) {
      durum.kirli = false;
      if (durum.sayfa && durum.sayfa.id === kimlik) durum.sayfa.mtime = sonuc.mtime;
    }
    yaklasikZamanGuncelle(sonuc.mtime);
    altBilgiGuncelle();
    agaciYenile(true).catch(() => {});
    if (sonuc.disYedeklendi) {
      toast('Dış değişiklik geçmişe yedeklendi; notunuz kaydedildi.');
    } else if (zorla) {
      toast('Kaydedildi');
    }
    return paket;
  }).catch((hata) => {
    // Kuyruk reddedilirse sonraki tüm kayıtlar atlanır; hatayı gösterip
    // kuyruğu çözülmüş hâle getir ve kirli durumu yeniden dene.
    hataGoster(hata);
    if (!durum.kaydetZamanlayici) {
      durum.kaydetZamanlayici = setTimeout(() => {
        durum.kaydetZamanlayici = null;
        kaydet().catch(() => {});
      }, 5000);
    }
    return { ok: false, id, hata };
  });
  return durum.kaydetKuyrugu;
}

async function kaydetVeDevam() {
  try { return await kaydet(); } catch (_) { return { ok: false }; }
}

/* ----------------------------- otomatik biçim ---------------------------- */

function otomatikBicim(idx, alan) {
  if (!alan || alan.tagName !== 'DIV' || !alan.classList.contains('blokIcerik')) return false;
  const b = durum.bloklar[idx];
  if (!b) return false;
  const metin = alan.textContent || '';
  let m;

  if (b.t === 'p' || b.t === 'alinti') {
    if ((m = metin.match(/^(#{1,6})\s+([\s\S]*)$/))) {
      b.t = 'h'; b.seviye = m[1].length; b.html = inlineHtml(m[2]); b.orta = false;
      return true;
    }
    if ((m = metin.match(/^\[\s?\]\s+([\s\S]*)$/))) {
      b.t = 'gorev'; b.tamam = false; b.girinti = 0; b.html = inlineHtml(m[1]); b.orta = false;
      return true;
    }
    if ((m = metin.match(/^\[[xX]\]\s+([\s\S]*)$/))) {
      b.t = 'gorev'; b.tamam = true; b.girinti = 0; b.html = inlineHtml(m[1]); b.orta = false;
      return true;
    }
    if ((m = metin.match(/^[-*]\s+([\s\S]*)$/))) {
      b.t = 'madde'; b.girinti = 0; delete b.numara; b.html = inlineHtml(m[1]); b.orta = false;
      return true;
    }
    if ((m = metin.match(/^(\d+)\.\s+([\s\S]*)$/))) {
      b.t = 'madde'; b.girinti = 0; b.numara = Number(m[1]); b.html = inlineHtml(m[2]); b.orta = false;
      return true;
    }
    if ((m = metin.match(/^>\s+([\s\S]*)$/))) {
      b.t = 'alinti'; b.html = inlineHtml(m[1]); b.orta = false;
      return true;
    }
  }
  return false;
}

/* ------------------------------ tuş işleme ------------------------------- */

function menuTusu(e) {
  const acik = durum.slash || durum.baglanti;
  if (!acik) return false;
  const kutu = acik.kutu;
  if (!kutu) return false;
  const ogeler = $$('.oge', kutu).filter((x) => !x.classList.contains('pasif'));
  if (!ogeler.length) return false;
  let secili = ogeler.findIndex((x) => x.classList.contains('etkin'));
  if (secili < 0) secili = 0;
  if (e.key === 'ArrowDown') {
    e.preventDefault(); e.stopPropagation();
    ogeler[secili].classList.remove('etkin');
    ogeler[(secili + 1) % ogeler.length].classList.add('etkin');
    return true;
  }
  if (e.key === 'ArrowUp') {
    e.preventDefault(); e.stopPropagation();
    ogeler[secili].classList.remove('etkin');
    ogeler[(secili - 1 + ogeler.length) % ogeler.length].classList.add('etkin');
    return true;
  }
  if (e.key === 'Enter') {
    e.preventDefault(); e.stopPropagation();
    ogeler[secili].click();
    return true;
  }
  if (e.key === 'Escape' || e.key === 'Tab') {
    e.preventDefault(); e.stopPropagation();
    onerileriKapat();
    return true;
  }
  return false;
}

editor.addEventListener('keydown', (e) => {
  if (menuTusu(e)) return;

  const alan = e.target.closest ? e.target.closest('[contenteditable="true"]') : null;
  if (!alan) return;
  const blok = alan.closest('.blok');
  if (!blok) return;
  const idx = Number(blok.dataset.idx);
  const b = durum.bloklar[idx];
  if (!b) return;

  const secim = window.getSelection();
  const secili = secim && !secim.isCollapsed;

  /* --- Tab --- */
  if (e.key === 'Tab') {
    if (b.t === 'madde' || b.t === 'gorev') {
      e.preventDefault();
      anlikAl();
      b.girinti = Math.max(0, Math.min(8, (b.girinti || 0) + (e.shiftKey ? -1 : 1)));
      editordenSonra(idx);
      return;
    }
    if (b.t === 'kod') {
      e.preventDefault();
      document.execCommand('insertText', false, '  ');
      blokSenkron(alan);
      degisiklik();
      return;
    }
    if (b.t === 'tablo') {
      const td = alan;
      if (td.tagName === 'TD' || td.tagName === 'TH') {
        e.preventDefault();
        tabloHucresiGez(td, e.shiftKey ? -1 : 1);
        return;
      }
    }
  }

  /* --- Enter --- */
  if (e.key === 'Enter' && !e.shiftKey) {
    if (b.t === 'kod') {
      e.preventDefault();
      anlikAl();
      const aralik = secim.getRangeAt(0);
      aralik.deleteContents();
      const dugum = document.createTextNode('\n');
      aralik.insertNode(dugum);
      aralik.setStartAfter(dugum);
      aralik.collapse(true);
      secim.removeAllRanges();
      secim.addRange(aralik);
      blokSenkron(alan);
      degisiklik();
      return;
    }
    if (b.t === 'uyari') {
      e.preventDefault();
      anlikAl();
      if (imlecSonda(alan) && /(<br\s*\/?>|\n)\s*$/i.test(alan.innerHTML)) {
        alan.innerHTML = alan.innerHTML.replace(/(<br\s*\/?>|\n)\s*$/i, '');
        b.t = 'p';
        b.html = alan.innerHTML;
        delete b.emoji;
        delete b.renk;
        editorCiz();
        odakla(idx, 'son');
        degisiklik();
        return;
      }
      document.execCommand('insertLineBreak');
      blokSenkron(alan);
      degisiklik();
      return;
    }
    if (b.t === 'tablo') {
      e.preventDefault();
      anlikAl();
      const td = alan;
      if (td.tagName === 'TD' || td.tagName === 'TH') {
        const satir = Number(td.dataset.satir);
        if (satir === (b.satirlar.length - 1)) {
          b.satirlar.push(new Array(b.satirlar[0].length).fill(''));
          editorCiz();
          const hedef = editor.querySelector(`[data-satir="${b.satirlar.length - 1}"][data-hucre="0"]`);
          if (hedef) { hedef.focus(); return; }
        }
        tabloHucresiGez(td, 1);
      }
      return;
    }
    if (b.t === 'gorsel' || b.t === 'ayrac') {
      e.preventDefault();
      anlikAl();
      durum.bloklar.splice(idx + 1, 0, bosBlok());
      editorCiz();
      odakla(idx + 1, 'bas');
      degisiklik();
      return;
    }

    e.preventDefault();
    anlikAl();

    const bosMu = !duzMetin(alan.innerHTML).trim() && !/<img/i.test(alan.innerHTML);
    if (bosMu) {
      b.t = 'p';
      b.html = '';
      delete b.seviye;
      delete b.numara;
      delete b.girinti;
      delete b.tamam;
      delete b.emoji;
      delete b.renk;
      b.orta = false;
      // Boş satırda Enter yeni bir boş satır açar; aksi hâlde sanki hiç
      // basılmamış gibi görünüyordu.
      durum.bloklar.splice(idx + 1, 0, bosBlok());
      editorCiz();
      odakla(idx + 1, 'son');
      degisiklik();
      return;
    }

    if (b.t === 'p' && duzMetin(alan.textContent).trim() === '---') {
      durum.bloklar.splice(idx, 1, { t: 'ayrac' }, bosBlok());
      editorCiz();
      odakla(idx + 1, 'bas');
      degisiklik();
      return;
    }

    const [sol, sag] = icerigiBol(alan);
    const eskiTur = b.t;
    const eskiGirinti = b.girinti || 0;
    const eskiNumara = b.numara;
    b.html = sol;

    let yeni;
    if (eskiTur === 'h') {
      yeni = { t: 'p', html: sag };
    } else if (eskiTur === 'madde') {
      yeni = { t: 'madde', girinti: eskiGirinti, html: sag };
      if (eskiNumara != null) yeni.numara = eskiNumara + 1;
    } else if (eskiTur === 'gorev') {
      yeni = { t: 'gorev', girinti: eskiGirinti, tamam: false, html: sag };
    } else if (eskiTur === 'alinti') {
      yeni = { t: 'alinti', html: sag };
    } else {
      yeni = { t: 'p', html: sag };
      if (b.orta) { yeni.orta = true; }
    }
    durum.bloklar.splice(idx + 1, 0, yeni);
    editorCiz();
    odakla(idx + 1, 'bas');
    degisiklik();
    return;
  }

  /* --- Shift+Enter --- */
  if (e.key === 'Enter' && e.shiftKey) {
    if (b.t === 'kod') return;
    e.preventDefault();
    document.execCommand('insertLineBreak');
    blokSenkron(alan);
    degisiklik();
    return;
  }

  /* --- Backspace --- */
  if (e.key === 'Backspace' && !secili && imlecBasta(alan)) {
    if (b.t === 'ayrac') {
      e.preventDefault();
      anlikAl();
      durum.bloklar.splice(idx, 1);
      if (!durum.bloklar.length) durum.bloklar.push(bosBlok());
      editorCiz();
      odakla(Math.max(0, idx - 1), 'son');
      degisiklik();
      return;
    }
    if (b.t === 'gorsel') {
      e.preventDefault();
      anlikAl();
      durum.bloklar.splice(idx, 1);
      if (!durum.bloklar.length) durum.bloklar.push(bosBlok());
      editorCiz();
      odakla(Math.max(0, idx - 1), 'son');
      degisiklik();
      return;
    }
    if (b.t === 'madde' && (b.girinti || 0) > 0) {
      e.preventDefault();
      anlikAl();
      b.girinti = Math.max(0, b.girinti - 1);
      editordenSonra(idx);
      return;
    }
    if (b.t === 'h' || b.t === 'madde' || b.t === 'gorev' || b.t === 'alinti' || b.t === 'uyari') {
      e.preventDefault();
      anlikAl();
      b.t = 'p';
      delete b.seviye; delete b.numara; delete b.girinti; delete b.tamam;
      delete b.emoji; delete b.renk;
      b.orta = false;
      editorCiz();
      odakla(idx, 'bas');
      degisiklik();
      return;
    }
    if (b.t === 'p') {
      if (idx === 0) { e.preventDefault(); return; }
      e.preventDefault();
      anlikAl();
      const onceki = durum.bloklar[idx - 1];
      const birlestirilebilir = ['p', 'h', 'alinti'].includes(onceki.t);
      if (birlestirilebilir) {
        const ek = b.html || '';
        onceki.html = (onceki.html || '') + ek;
        if (onceki.t === 'h') onceki.t = 'p';
        durum.bloklar.splice(idx, 1);
        editorCiz();
        odakla(idx - 1, 'son');
      } else if (!duzMetin(alan.innerHTML).trim()) {
        durum.bloklar.splice(idx, 1);
        editorCiz();
        odakla(idx - 1, 'son');
      }
      degisiklik();
      return;
    }
  }

  /* --- ok tuşlarıyla bloklar arası geçiş --- */
  if (e.key === 'ArrowUp' && imlecBasta(alan) && idx > 0) {
    e.preventDefault();
    odakla(idx - 1, 'son');
    return;
  }
  if (e.key === 'ArrowDown' && imlecSonda(alan) && idx < durum.bloklar.length - 1) {
    e.preventDefault();
    odakla(idx + 1, 'bas');
    return;
  }
});

function tabloHucresiGez(td, yon) {
  const tablo = td.closest('table');
  if (!tablo) return;
  const hucreler = $$('td,th', tablo);
  const sira = hucreler.indexOf(td);
  const hedef = hucreler[sira + yon];
  if (hedef) hedef.focus();
}

function editordenSonra(idx) {
  editorCiz();
  odakla(idx, 'son');
  degisiklik();
  icindekilerCiz();
}

/* -------------------------------- giriş ---------------------------------- */

editor.addEventListener('input', (e) => {
  const alan = e.target;
  if (!alan.closest || !alan.closest('.blok')) return;
  const blok = alan.closest('.blok');
  const idx = Number(blok.dataset.idx);
  if (Date.now() - (durum.sonAnlik || 0) > 900) {
    anlikAl();
    durum.sonAnlik = Date.now();
  }
  blokSenkron(alan);
  if (alan.tagName === 'PRE') kodVurgulaUygula(alan, true);
  if (otomatikBicim(idx, alan)) {
    editorCiz();
    odakla(idx, 'son');
    degisiklik();
    icindekilerCiz();
    return;
  }
  degisiklik();
  if (durum.bloklar[idx] && durum.bloklar[idx].t === 'h') icindekilerCiz();
  onerileriGuncelle(alan, idx);
});

// Sürükleyerek seçimde click olayı ortak ataya (editör boşluğuna) düşer.
// Baslangıcı tutarak bunu gerçek boşluk tıklamasından ayırıyoruz.
editor.addEventListener('pointerdown', (e) => {
  editorPointerBaslangic = {
    x: e.clientX,
    y: e.clientY,
    hedef: e.target,
    shift: e.shiftKey
  };
});

editor.addEventListener('click', (e) => {
  const baslangic = editorPointerBaslangic;
  editorPointerBaslangic = null;
  const secimVar = !!(window.getSelection() && window.getSelection().toString().trim());
  const hareket = baslangic
    ? Math.hypot(e.clientX - baslangic.x, e.clientY - baslangic.y)
    : 0;
  const yazidanBasladi = !!(baslangic && baslangic.hedef.closest
    && baslangic.hedef.closest('[contenteditable="true"]'));
  const secimHareketi = secimVar || hareket > 4 || yazidanBasladi || (baslangic && baslangic.shift) || e.shiftKey;

  const katli = e.target.closest('.blok.katli');
  if (katli && e.target === katli) {
    const b = durum.bloklar[Number(katli.dataset.idx)];
    if (b) { delete b.katli; durum.katliIdx = null; editorCiz(); }
    return;
  }
  const tut = e.target.closest('.blokTutamac');
  if (tut) {
    e.preventDefault();
    e.stopPropagation();
    const blok = tut.closest('.blok');
    const idx = Number(blok.dataset.idx);
    const r = tut.getBoundingClientRect();
    menuAc(r.right + 5, r.top, [
      { ad: 'Kopyala', eylem: () => blokKopyala(idx) },
      { ad: 'Yukarı taşı', pasif: idx === 0, eylem: () => blokTasi(idx, idx - 1) },
      { ad: 'Aşağı taşı', pasif: idx === durum.bloklar.length - 1, eylem: () => blokTasi(idx, idx + 1) },
      { ayrac: true },
      { ad: 'Sil', eylem: () => blokSil(idx) }
    ]);
    return;
  }
  // Yeni satır yalnızca editörün boş zeminine tıklanınca açılır. Var olan bir
  // satırın içine (boş olsa bile) tıklamak imleci oraya bırakır, satır eklemez.
  if (!secimHareketi && (e.target === editor || e.target === editorSar)) {
    e.preventDefault();
    yeniSatirA(durum.bloklar.length - 1);
    return;
  }
  const kutu = e.target.closest('.kutu');
  if (kutu) {
    e.preventDefault();
    const blok = kutu.closest('.blok');
    const idx = Number(blok.dataset.idx);
    const b = durum.bloklar[idx];
    anlikAl();
    b.tamam = !b.tamam;
    kutu.closest('.satirListe').classList.toggle('tamam', b.tamam);
    kutu.textContent = b.tamam ? '✓' : '';
    durum.kirli = true;
    degisiklik();
    return;
  }

  const kopyala = e.target.closest('.kodKopyala');
  if (kopyala) {
    e.preventDefault();
    const pre = kopyala.closest('.blokKod').querySelector('pre');
    try {
      if (!navigator.clipboard || !navigator.clipboard.writeText) throw new Error('Pano kullanılamıyor.');
      navigator.clipboard.writeText(pre.textContent || '')
        .then(() => toast('Kopyalandı'))
        .catch((hata) => hataGoster(hata));
    } catch (hata) {
      hataGoster(hata);
    }
    return;
  }

  const baglanti = e.target.closest('a');
  if (baglanti) {
    e.preventDefault();
    e.stopPropagation();
    if (baglanti.classList.contains('sayfa-baglantisi')) {
      const hedef = baglanti.dataset.hedef || '';
      sayfaBaglantisiniAc(hedef);
    } else {
      const adres = baglanti.getAttribute('href') || '';
      cagir('baglantiAc', { url: adres }).catch(hataGoster);
    }
    return;
  }
});

function hizalamaUygula(idx, orta) {
  if (idx == null || idx < 0) {
    // Menü dışından gelen çağrılarda imlecin bulunduğu bloku kullan.
    const secim = window.getSelection();
    const dugum = secim && secim.rangeCount ? secim.anchorNode : null;
    const el = dugum && (dugum.nodeType === 1 ? dugum : dugum.parentElement);
    const blokEl = el && el.closest('.blok');
    idx = blokEl ? Number(blokEl.dataset.idx) : -1;
  }
  const blokEl = editor.children[idx];
  if (!blokEl) { toast('Önce bir satıra tıklayın.'); return; }
  const b = durum.bloklar[idx];
  if (!b) return;
  const alan = blokEl.querySelector('[contenteditable="true"]');
  anlikAl();
  if (alan) b.html = alan.innerHTML;
  b.orta = !!orta;
  editorCiz();
  odakla(idx, 'son');
  degisiklik();
}

function gorunumBaglamOgeleri(alan = null, aralik = null) {
  const ogeler = temaListesi().map((t, i) => ({
    ad: t.ad,
    isaret: durum.tema === i ? '\u2713' : '',
    eylem: () => temaDegistir(i)
  }));
  ogeler.push({ ayrac: true });
  const kucuk = durum.ustbilgi.yazi === 'kucuk';
  ogeler.push({ ad: 'Küçük yazı', isaret: kucuk ? '\u2713' : '', eylem: () => {
    durum.ustbilgi.yazi = kucuk ? '' : 'kucuk';
    sayfaGorunumuUygula(); degisiklik(); kaydet().catch(hataGoster);
  } });
  const tam = durum.ustbilgi.genislik === 'tam';
  ogeler.push({ ad: 'Tam genişlik', isaret: tam ? '\u2713' : '', eylem: () => {
    durum.ustbilgi.genislik = tam ? '' : 'tam';
    sayfaGorunumuUygula(); degisiklik(); kaydet().catch(hataGoster);
  } });
  ogeler.push({ ayrac: true });
  ogeler.push({ ad: 'Puntoyu Büyüt', eylem: () => puntoDegistir(1, aralik, alan) });
  ogeler.push({ ad: 'Puntoyu Küçült', eylem: () => puntoDegistir(-1, aralik, alan) });
  ogeler.push({ ayrac: true });
  ogeler.push({ ad: 'Tam Ekran', kisa: 'Ctrl+Alt+F', eylem: () => pencereGonder('tamEkran') });
  ogeler.push({
    ad: durum.ayarlar.kenarPanelGizli ? 'Kenar panelini göster' : 'Kenar panelini gizle',
    kisa: 'Ctrl+Alt+S',
    eylem: () => paneliDegistir()
  });
  return ogeler;
}

function secimiGeriYukle(alan, aralik) {
  if (!alan || !document.contains(alan)) return false;
  alan.focus();
  if (!aralik) return false;
  const secim = window.getSelection();
  if (!secim) return false;
  secim.removeAllRanges();
  secim.addRange(aralik);
  return true;
}

async function panodanYapistir(alan, aralik) {
  try {
    if (!navigator.clipboard || !navigator.clipboard.readText) { toast('Panoya erişilemedi.'); return; }
    const metin = await navigator.clipboard.readText();
    if (!metin) return;
    // Menü tıklaması odağı ve seçimi kaybettirir; yazıyı doğru yere koymak
    // için sağ tık anında yakalanan aralığı geri kurarız.
    secimiGeriYukle(alan, aralik);
    document.execCommand('insertText', false, metin);
    const yazilan = yazilanAlan() || alan;
    if (yazilan) blokSenkron(yazilan);
    degisiklik();
  } catch (_) {
    toast('Panoya erişim izni verilmedi.');
  }
}

function icerikBaglamMenusu(e) {
  const hedef = e.target;
  const blokEl = hedef.closest ? hedef.closest('.blok') : null;
  const idx = blokEl ? Number(blokEl.dataset.idx) : -1;
  const b = durum.bloklar[idx];
  // Sağ tık anındaki odağı ve seçimi yakalarız; menü öğesi tıklandığında
  // tarayıcı odağı değiştirdiği için yapıştırma/kesme yanlış yere gidiyordu.
  const hedefAlan = (hedef.closest && hedef.closest('[contenteditable="true"]')) || yazilanAlan();
  const secim = window.getSelection();
  const secimAraligi = secim && secim.rangeCount ? secim.getRangeAt(0).cloneRange() : null;
  const ogeler = [];

  if (b && b.t === 'kod') {
    const pre = hedef.closest('pre');
    const diller = ['', 'swift', 'go', 'python', 'javascript', 'typescript', 'bash', 'json', 'sql', 'html', 'css'];
    ogeler.push({ ad: 'Dil', alt: diller.map((dil) => ({
      ad: dil || 'Renksiz',
      isaret: (b.dil || '') === dil ? '\u2713' : '',
      eylem: () => { anlikAl(); b.dil = dil; if (pre) kodVurgulaUygula(pre, false, dil); degisiklik(); }
    })) });
    ogeler.push({ ayrac: true });
  } else if (hedef.closest('.uyariBaslik') && b) {
    ogeler.push({ ad: 'Renk', alt: Object.keys(UYARI_RENKLERI).map((ad) => ({
      ad: ad.charAt(0).toLocaleUpperCase('tr-TR') + ad.slice(1),
      isaret: b.renk === ad ? '\u2713' : '',
      eylem: () => { anlikAl(); b.renk = ad; editorCiz(); degisiklik(); }
    })) });
    ogeler.push({ ayrac: true });
  } else if (hedef.closest('.blokGorsel img') && b) {
    ogeler.push(
      { ad: 'Orijinal boyut', eylem: () => { anlikAl(); b.w = null; b.h = null; editorCiz(); degisiklik(); } },
      { ad: 'Genişliğe sığdır', eylem: () => { anlikAl(); b.w = Math.max(160, editor.clientWidth - 40); b.h = null; editorCiz(); degisiklik(); } },
      { ad: 'Yolu kopyala', eylem: () => { navigator.clipboard.writeText(b.yol || '').catch(() => {}); toast('Yol kopyalandı'); } },
      { ayrac: true },
      { ad: 'Görseli sil', eylem: () => { anlikAl(); durum.bloklar.splice(idx, 1); editorCiz(); degisiklik(); } },
      { ayrac: true }
    );
  }

  ogeler.push({ ad: 'Ortala', isaret: (b && b.orta) ? '\u2713' : '', eylem: () => hizalamaUygula(idx, true) });
  ogeler.push({ ad: 'Sola yasla', isaret: !(b && b.orta) ? '\u2713' : '', eylem: () => hizalamaUygula(idx, false) });
  ogeler.push({ ayrac: true });
  ogeler.push({ ad: 'Kes', kisa: 'Ctrl+X', eylem: () => {
    if (!secimiGeriYukle(hedefAlan, secimAraligi)) return;
    document.execCommand('cut');
    blokSenkron(hedefAlan);
    degisiklik();
  } });
  ogeler.push({ ad: 'Kopyala', kisa: 'Ctrl+C', eylem: () => {
    secimiGeriYukle(hedefAlan, secimAraligi);
    document.execCommand('copy');
    toast('Kopyalandı');
  } });
  ogeler.push({ ad: 'Yapıştır', kisa: 'Ctrl+V', eylem: () => panodanYapistir(hedefAlan, secimAraligi) });
  ogeler.push({ ayrac: true });
  ogeler.push({ ad: 'Geri al', kisa: 'Ctrl+Z', eylem: () => geriAl() });
  ogeler.push({ ad: 'Yinele', kisa: 'Ctrl+Y', eylem: () => ileriAl() });
  ogeler.push({ ayrac: true });
  ogeler.push({ ad: 'Görünüm', alt: gorunumBaglamOgeleri(hedefAlan, secimAraligi) });
  menuAc(e.clientX, e.clientY, ogeler);
}

editor.addEventListener('contextmenu', (e) => {
  e.preventDefault();
  icerikBaglamMenusu(e);
});

/* ------------------------------ resim boyut ------------------------------ */

let boyutlandirma = null;
editor.addEventListener('pointerdown', (e) => {
  const tutamac = e.target.closest('.gorselTutamac');
  if (!tutamac) return;
  e.preventDefault();
  const cerceve = tutamac.closest('.gorselCerceve');
  const resim = cerceve.querySelector('img');
  const blok = cerceve.closest('.blok');
  const idx = Number(blok.dataset.idx);
  const b = durum.bloklar[idx];
  const baslangicGenislik = resim.getBoundingClientRect().width;
  const baslangicYukseklik = resim.getBoundingClientRect().height;
  const baslaX = e.clientX;
  const baslaY = e.clientY;
  boyutlandirma = { cerceve, resim, b, baslangicGenislik, baslangicYukseklik, baslaX, baslaY };
  e.target.setPointerCapture(e.pointerId);
  anlikAl();
});

editor.addEventListener('pointermove', (e) => {
  if (!boyutlandirma) return;
  const { cerceve, resim, baslangicGenislik, baslangicYukseklik, baslaX, baslaY } = boyutlandirma;
  const g = Math.max(80, baslangicGenislik + (e.clientX - baslaX));
  const y = Math.max(60, baslangicYukseklik + (e.clientY - baslaY));
  resim.style.width = `${g}px`;
  resim.style.height = `${y}px`;
  cerceve.style.width = `${g}px`;
  cerceve.style.height = `${y}px`;
});

editor.addEventListener('pointerup', () => {
  if (!boyutlandirma) return;
  const { resim, b } = boyutlandirma;
  const kutu = resim.getBoundingClientRect();
  b.w = Math.round(kutu.width);
  b.h = Math.round(kutu.height);
  boyutlandirma = null;
  durum.kirli = true;
  degisiklik();
});

/* -------------------------- yapıştırma ve sürükleme ---------------------- */

function dosyaVeriUrl(dosya) {
  return new Promise((coz, red) => {
    const okuyucu = new FileReader();
    okuyucu.onload = () => coz(okuyucu.result);
    okuyucu.onerror = red;
    okuyucu.readAsDataURL(dosya);
  });
}

function enYakinBaslik() {
  const idx = blokIndeksi(yazilanAlan());
  for (let i = idx; i >= 0; i--) {
    if (durum.bloklar[i] && durum.bloklar[i].t === 'h') return duzMetin(durum.bloklar[i].html);
  }
  return durum.sayfa ? durum.sayfa.ad : '';
}

async function resimEkle(dosya, ekleIdx) {
  if (!durum.aktifId) return;
  // Dosya okuma ve IPC beklerken aktif sayfa değişebilir; görsel başlangıçtaki
  // sayfanın klasörüne yazılır ve yalnızca o sayfa hâlâ açıksa eklenir.
  const aktifId = durum.aktifId;
  const idx = ekleIdx != null ? ekleIdx : Math.max(0, blokIndeksi(yazilanAlan()));
  // Birden fazla dosya eklenirken odak/Choice yeniden çizimde kaybolur; bölüm
  // başlığını imleçten değil, aktarılacak indisten hesapla.
  const bolumBasligi = (() => {
    for (let k = idx; k >= 0; k--) {
      if (durum.bloklar[k] && durum.bloklar[k].t === 'h') return duzMetin(durum.bloklar[k].html);
    }
    return durum.sayfa ? durum.sayfa.ad : '';
  })();
  try {
    toast('Görsel ekleniyor…');
    const veriUrl = await dosyaVeriUrl(dosya);
    const r = await cagir('gorselKaydet', {
      id: kimlikCoz(aktifId),
      veriUrl,
      ad: dosya.name || '',
      bolumBasligi
    });
    if (kimlikCoz(aktifId) !== durum.aktifId) {
      toast('Sayfa değişti; görsel eklenmedi.');
      return;
    }
    anlikAl();
    durum.bloklar.splice(idx + 1, 0, { t: 'gorsel', yol: r.yol, w: null, h: null, alt: dosya.name || '' });
    if (durum.sayfa && durum.sayfa.gorseller) durum.sayfa.gorseller[r.yol] = r.url;
    editorCiz();
    odakla(idx + 1, 'son');
    degisiklik();
    toast('Görsel eklendi');
  } catch (hata) {
    hataGoster(hata);
  }
}

editor.addEventListener('paste', (e) => {
  const veri = e.clipboardData;
  if (!veri) return;
  const resimler = Array.from(veri.files || []).filter((f) => f.type.startsWith('image/'));
  if (resimler.length) {
    e.preventDefault();
    (async () => {
      // Her ekleme DOM'u yeniden çizer ve seçimi kaybeder; konumu bir kez
      // alıp sonraki görselleri bir öncekinin hemen ardına yerleştir.
      let idx = Math.max(0, blokIndeksi(yazilanAlan()));
      for (const dosya of resimler) {
        await resimEkle(dosya, idx);
        idx++;
      }
    })();
    return;
  }
  const metin = veri.getData('text/plain');
  if (!metin) return;
  e.preventDefault();
  if (!metin.includes('\n')) {
    document.execCommand('insertText', false, metin);
    const alan = yazilanAlan();
    if (alan) blokSenkron(alan);
    degisiklik();
    onerileriKapat();
    return;
  }
  const satirlar = metin.replace(/\r\n/g, '\n').split('\n');
  const alan = yazilanAlan();
  const idx = Math.max(0, blokIndeksi(alan));
  anlikAl();
  if (alan) {
    document.execCommand('insertText', false, satirlar.shift() || '');
    blokSenkron(alan);
  }
  const yeniler = markdownBloklara(satirlar.join('\n'));
  durum.bloklar.splice(idx + 1, 0, ...yeniler);
  editorCiz();
  odakla(idx + yeniler.length, 'son');
  degisiklik();
});

let suruklenenBlok = null;
let surukleHedefi = null;

function suruklemeyiTemizle() {
  if (surukleHedefi) surukleHedefi.classList.remove('surukleHedef');
  const suruklenen = suruklenenBlok != null ? editor.children[suruklenenBlok] : null;
  if (suruklenen) suruklenen.classList.remove('surukleniyor');
  suruklenenBlok = null;
  surukleHedefi = null;
}

editor.addEventListener('dragstart', (e) => {
  const tut = e.target.closest && e.target.closest('.blokTutamac');
  if (!tut) return;
  const blok = tut.closest('.blok');
  if (!blok) return;
  suruklenenBlok = Number(blok.dataset.idx);
  if (e.dataTransfer) {
    e.dataTransfer.effectAllowed = 'move';
    e.dataTransfer.setData('text/plain', `blok:${suruklenenBlok}`);
    e.dataTransfer.setData('application/x-notdefteri-blok', String(suruklenenBlok));
  }
  requestAnimationFrame(() => blok.classList.add('surukleniyor'));
});

editor.addEventListener('dragover', (e) => {
  if (suruklenenBlok != null) {
    const hedef = e.target.closest && e.target.closest('.blok');
    if (hedef && hedef !== editor.children[suruklenenBlok]) {
      e.preventDefault();
      if (e.dataTransfer) e.dataTransfer.dropEffect = 'move';
      if (surukleHedefi && surukleHedefi !== hedef) surukleHedefi.classList.remove('surukleHedef');
      surukleHedefi = hedef;
      hedef.classList.add('surukleHedef');
    }
    return;
  }
  if (e.dataTransfer && Array.from(e.dataTransfer.types || []).includes('Files')) {
    e.preventDefault();
    e.dataTransfer.dropEffect = 'copy';
  }
});

editor.addEventListener('dragleave', (e) => {
  if (surukleHedefi && !editor.contains(e.relatedTarget)) {
    surukleHedefi.classList.remove('surukleHedef');
    surukleHedefi = null;
  }
});

editor.addEventListener('drop', (e) => {
  if (suruklenenBlok != null) {
    e.preventDefault();
    const hedef = e.target.closest && e.target.closest('.blok');
    if (hedef) {
      const hedefIdx = Number(hedef.dataset.idx);
      const kutu = hedef.getBoundingClientRect();
      const sonrasi = e.clientY > kutu.top + kutu.height / 2;
      anlikAl();
      const tasinan = durum.bloklar[suruklenenBlok];
      durum.bloklar.splice(suruklenenBlok, 1);
      let yeniHedef = hedefIdx;
      if (suruklenenBlok < hedefIdx) yeniHedef--;
      durum.bloklar.splice(yeniHedef + (sonrasi ? 1 : 0), 0, tasinan);
      suruklemeyiTemizle();
      blokDegisiklikYap(yeniHedef + (sonrasi ? 1 : 0));
      return;
    }
    suruklemeyiTemizle();
    return;
  }
  if (e.dataTransfer && Array.from(e.dataTransfer.types || []).includes('Files')) e.preventDefault();
  const dosyalar = Array.from((e.dataTransfer && e.dataTransfer.files) || []);
  const resimler = dosyalar.filter((f) => f.type.startsWith('image/'));
  if (!resimler.length) return;
  const hedef = document.elementFromPoint && document.elementFromPoint(e.clientX, e.clientY);
  const blok = hedef && hedef.closest && hedef.closest('.blok');
  const hedefIdx = blok && blok.dataset.idx != null ? Number(blok.dataset.idx) : undefined;
  (async () => {
    let idx = hedefIdx;
    for (const dosya of resimler) {
      await resimEkle(dosya, idx);
      if (idx != null) idx++;
    }
  })();
});

editor.addEventListener('dragend', suruklemeyiTemizle);

/* ----------------------------- biçim çubuğu ------------------------------ */

function secimCubuguOlustur() {
  if (secimCubugu) return secimCubugu;
  const kutu = document.createElement('div');
  kutu.id = 'bicimCubugu';
  kutu.className = 'gizli';
  const dugmeler = [
    ['kalin', '<b>B</b>', 'Kalın (Ctrl+B)'],
    ['italik', '<i>I</i>', 'İtalik (Ctrl+I)'],
    ['ustuCizili', '<s>S</s>', 'Üstü çizili (Ctrl+Shift+X)'],
    ['kod', '&lt;/&gt;', 'Satır içi kod (Ctrl+E)'],
    ['vurgu', '==', 'Vurgu (Ctrl+Alt+H)'],
    ['baglanti', '↗', 'Bağlantı (Ctrl+K)'],
    ['h1', 'H1', 'Başlık 1'],
    ['h2', 'H2', 'Başlık 2'],
    ['h3', 'H3', 'Başlık 3'],
    ['madde', '•', 'Madde listesi'],
    ['gorev', '☑', 'Yapılacak']
  ];
  for (const [eylem, icerik, ipucu] of dugmeler) {
    const d = document.createElement('button');
    d.type = 'button';
    d.dataset.eylem = eylem;
    d.title = ipucu;
    d.innerHTML = icerik;
    d.addEventListener('mousedown', (e) => e.preventDefault());
    d.addEventListener('click', () => bicimle(eylem));
    kutu.appendChild(d);
  }
  document.body.appendChild(kutu);
  secimCubugu = kutu;
  return kutu;
}

function secimCubuguGuncelle() {
  const secim = window.getSelection();
  const kutu = secimCubugu;
  if (!kutu) return;
  if (!secim || !secim.rangeCount || secim.isCollapsed || !editor.contains(secim.anchorNode)) {
    kutu.classList.add('gizli');
    return;
  }
  const aralik = secim.getRangeAt(0);
  const kutuKonum = aralik.getBoundingClientRect();
  if (!kutuKonum || (!kutuKonum.width && !kutuKonum.height)) {
    kutu.classList.add('gizli');
    return;
  }
  kutu.classList.remove('gizli');
  const genislik = kutu.offsetWidth || 320;
  let sol = kutuKonum.left + kutuKonum.width / 2 - genislik / 2;
  sol = Math.max(8, Math.min(window.innerWidth - genislik - 8, sol));
  let ust = kutuKonum.top - 38;
  if (ust < 40) ust = kutuKonum.bottom + 8;
  kutu.style.left = `${sol}px`;
  kutu.style.top = `${ust}px`;
}

document.addEventListener('selectionchange', () => {
  secimCubuguOlustur();
  secimCubuguGuncelle();
  const secim = window.getSelection();
  if (secim && secim.rangeCount && !secim.isCollapsed && editor.contains(secim.anchorNode)) {
    const dugum = secim.anchorNode.nodeType === 1 ? secim.anchorNode : secim.anchorNode.parentElement;
    const punto = dugum && dugum.closest('[data-punto]');
    if (punto) {
      const etiket = $('#puntoEtiket');
      if (etiket) etiket.textContent = `${punto.dataset.punto} pt`;
    }
  }
});

function secimiSar(etiket, ayarla) {
  const secim = window.getSelection();
  if (!secim || !secim.rangeCount || secim.isCollapsed) return null;
  const aralik = secim.getRangeAt(0);
  const el = document.createElement(etiket);
  if (ayarla) ayarla(el);
  try {
    aralik.surroundContents(el);
  } catch (_) {
    el.appendChild(aralik.extractContents());
    aralik.insertNode(el);
  }
  const yeni = document.createRange();
  yeni.selectNodeContents(el);
  secim.removeAllRanges();
  secim.addRange(yeni);
  return el;
}

async function bicimle(eylem) {
  const alan = yazilanAlan() || (imlecBlogu() ? imlecBlogu().querySelector('[contenteditable="true"]') : null);
  const blok = imlecBlogu();
  const idx = blok ? Number(blok.dataset.idx) : -1;
  const b = durum.bloklar[idx];
  const secim = window.getSelection();
  const secili = secim && secim.rangeCount && !secim.isCollapsed;
  // Diyalog/menü odak değiştirdiğinde seçim kapanır; düğme ve kısayollar için
  // aralığı şimdi kopyala.
  const secimAraligi = secim && secim.rangeCount ? secim.getRangeAt(0).cloneRange() : null;
  if (!alan) return;
  alan.focus();
  anlikAl();

  switch (eylem) {
    case 'kalin': document.execCommand('bold'); break;
    case 'italik': document.execCommand('italic'); break;
    case 'ustuCizili': document.execCommand('strikeThrough'); break;
    case 'kod': if (secili) secimiSar('code'); break;
    case 'vurgu': if (secili) secimiSar('mark'); break;
    case 'baglanti': {
      if (!secili) { toast('Bağlantı için metin seçin.'); return; }
      const adres = await metinSor('Bağlantı', 'https://', 'Adres (https://…)');
      if (adres == null) return;
      secimiGeriYukle(alan, secimAraligi);
      if (!adres.trim()) {
        const a = secim.anchorNode.parentElement && secim.anchorNode.parentElement.closest('a');
        if (a) { a.replaceWith(...a.childNodes); }
      } else {
        const el = secimiSar('a', (a) => {
          a.href = adres.trim();
          a.target = '_blank';
          a.rel = 'noopener';
        });
        if (el && !/^(https?:|mailto:)/i.test(adres.trim())) el.removeAttribute('href');
      }
      break;
    }
    case 'h1': case 'h2': case 'h3': {
      if (!b) return;
      b.t = 'h';
      b.seviye = Number(eylem[1]);
      b.html = alan.innerHTML;
      editordenSonra(idx);
      icindekilerCiz();
      return;
    }
    case 'madde':
    case 'gorev': {
      if (!b) return;
      b.t = eylem;
      b.girinti = b.girinti || 0;
      if (eylem === 'gorev') b.tamam = false;
      b.html = alan.innerHTML;
      editordenSonra(idx);
      return;
    }
    default: return;
  }
  if (alan.tagName === 'PRE') blokSenkron(alan); else blokSenkron(alan);
  degisiklik();
}

function puntoDegistir(yon, aralik = null, alan = null) {
  if (aralik && alan) secimiGeriYukle(alan, aralik);
  const secim = window.getSelection();
  if (!secim || !secim.rangeCount) { toast('Punto için metin seçin.'); return; }
  const dugum = secim.anchorNode.nodeType === 1 ? secim.anchorNode : secim.anchorNode.parentElement;
  const mevcut = dugum && dugum.closest('[data-punto]');
  if (mevcut && mevcut.contains(secim.getRangeAt(0).commonAncestorContainer)) {
    const yeni = Math.max(10, Math.min(28, Number(mevcut.dataset.punto) + yon));
    mevcut.dataset.punto = String(yeni);
    mevcut.style.fontSize = `${yeni}px`;
    $('#puntoEtiket').textContent = `${yeni} pt`;
    const alan = yazilanAlan();
    if (alan) blokSenkron(alan);
    degisiklik();
    return;
  }
  if (secim.isCollapsed) { toast('Punto için metin seçin.'); return; }
  const taban = (() => {
    const alan = yazilanAlan();
    if (!alan) return 14;
    return Math.round(parseFloat(getComputedStyle(alan).fontSize) || 14);
  })();
  const yeni = Math.max(10, Math.min(28, taban + yon));
  const el = secimiSar('span', (s) => {
    s.className = 'punto';
    s.dataset.punto = String(yeni);
    s.style.fontSize = `${yeni}px`;
  });
  if (el) {
    $('#puntoEtiket').textContent = `${yeni} pt`;
    const alan = yazilanAlan();
    if (alan) blokSenkron(alan);
    degisiklik();
  }
}

/* ------------------------------ blok menüsü ------------------------------ */

const BLOK_SECENEKLERI = [
  { ad: 'Başlık 1', simge: 'H1', anahtar: 'b1 h1 baslik başlık 1', uygula: (b) => { b.t = 'h'; b.seviye = 1; } },
  { ad: 'Başlık 2', simge: 'H2', anahtar: 'b2 h2 baslik başlık 2', uygula: (b) => { b.t = 'h'; b.seviye = 2; } },
  { ad: 'Başlık 3', simge: 'H3', anahtar: 'b3 h3 baslik başlık 3', uygula: (b) => { b.t = 'h'; b.seviye = 3; } },
  { ad: 'Normal metin', simge: 'Aa', anahtar: '0 p normal metin paragraf', uygula: (b) => { b.t = 'p'; } },
  { ad: 'Madde listesi', simge: '•', anahtar: 'liste madde bullet', uygula: (b) => { b.t = 'madde'; b.girinti = 0; delete b.numara; } },
  { ad: 'Numaralı liste', simge: '1.', anahtar: 'numara liste ordered', uygula: (b) => { b.t = 'madde'; b.girinti = 0; b.numara = 1; } },
  { ad: 'Yapılacak', simge: '☑', anahtar: 'gorev yapilacak todo', uygula: (b) => { b.t = 'gorev'; b.girinti = 0; b.tamam = false; } },
  { ad: 'Alıntı', simge: '❝', anahtar: 'alinti quote', uygula: (b) => { b.t = 'alinti'; } },
  { ad: 'Uyarı kutusu', simge: '⚠', anahtar: 'uyari kutu callout', uygula: (b) => { b.t = 'uyari'; b.emoji = '⚠'; b.renk = 'sarı'; } },
  { ad: 'Kod bloğu', simge: '</>', anahtar: 'kod code', uygula: (b) => { b.t = 'kod'; b.dil = ''; b.metin = duzMetin(b.html || ''); } },
  { ad: 'Ayırıcı', simge: '—', anahtar: 'ayirici hr cizgi', uygula: (b) => { Object.keys(b).forEach((k) => delete b[k]); b.t = 'ayrac'; } },
  { ad: 'Görsel ekle', simge: '▣', anahtar: 'gorsel resim image', uygula: null },
  { ad: 'Alt sayfa', simge: '＋', anahtar: 'alt sayfa page', uygula: null },
  { ad: 'Tablo', simge: '▦', anahtar: 'table tablo', uygula: null }
];

function onerileriKapat() {
  if (durum.slash && durum.slash.kutu) durum.slash.kutu.remove();
  if (durum.baglanti && durum.baglanti.kutu) durum.baglanti.kutu.remove();
  durum.slash = null;
  durum.baglanti = null;
}

function oneriKutusu(konum, genislik = 260) {
  const kutu = document.createElement('div');
  kutu.className = 'blokMenu';
  kutu.style.width = `${genislik}px`;
  kutu.style.left = `${Math.max(8, Math.min(window.innerWidth - genislik - 8, konum.left))}px`;
  kutu.style.top = `${Math.min(window.innerHeight - 80, konum.bottom + 4)}px`;
  if (kutu.style.top === '0px') kutu.style.top = '80px';
  document.body.appendChild(kutu);
  return kutu;
}

function onerileriGuncelle(alan, idx) {
  if (!alan || alan.tagName === 'PRE') { onerileriKapat(); return; }
  const once = imlecOncesi(alan);
  const konum = imlecKonumu(alan);

  const egik = once.match(/(?:^|\s)\/([^\s/]*)$/);
  if (egik) {
    onerileriKapat();
    const sorgu = egik[1];
    const kutu = oneriKutusu(konum || alan.getBoundingClientRect(), 260);
    const baslik = document.createElement('div');
    baslik.className = 'sorgu';
    baslik.textContent = sorgu ? `/${sorgu}` : 'Blok ekle';
    kutu.appendChild(baslik);
    const sade = sadelestir(sorgu);
    const uyanlar = BLOK_SECENEKLERI.filter((s) => !sade || sadelestir(s.ad + ' ' + s.anahtar).includes(sade));
    if (!uyanlar.length) {
      const bos = document.createElement('div');
      bos.className = 'oge pasif';
      bos.textContent = 'Eşleşen blok yok';
      kutu.appendChild(bos);
    }
    uyanlar.forEach((s, sira) => {
      const oge = document.createElement('div');
      oge.className = 'oge' + (sira === 0 ? ' etkin' : '');
      oge.innerHTML = `<span class="simge">${kac(s.simge)}</span><span>${kac(s.ad)}</span>`;
      oge.addEventListener('mousedown', (e) => e.preventDefault());
      oge.addEventListener('click', () => { blokSecenegiUygula(idx, alan, s); });
      kutu.appendChild(oge);
    });
    durum.slash = { idx, sorgu, kutu, alan };
    durum.baglanti = null;
    return;
  }

  const bag = once.match(/(?:^|\s)\[\[([^\[\]]*)$/);
  if (bag) {
    onerileriKapat();
    const sorgu = sadelestir(bag[1]);
    const kutu = oneriKutusu(konum || alan.getBoundingClientRect(), 300);
    const baslik = document.createElement('div');
    baslik.className = 'sorgu';
    baslik.textContent = 'Sayfa bağlantısı';
    kutu.appendChild(baslik);
    const uyanlar = durum.sayfaListesi
      .filter((s) => !sorgu || sadelestir(s.ad + ' ' + (s.yol || '')).includes(sorgu))
      .slice(0, 8);
    uyanlar.forEach((s, sira) => {
      const oge = document.createElement('div');
      oge.className = 'oge' + (sira === 0 ? ' etkin' : '');
      oge.innerHTML = `<span class="simge">${IKON.sayfa}</span><span>${kac(s.ad)}</span><span class="kisa">${kac(s.yol || '')}</span>`;
      oge.addEventListener('mousedown', (e) => e.preventDefault());
      oge.addEventListener('click', () => baglantiEkle(alan, s.ad));
      kutu.appendChild(oge);
    });
    if (!uyanlar.length && bag[1].trim()) {
      const oge = document.createElement('div');
      oge.className = 'oge etkin';
      oge.innerHTML = `<span class="simge">${IKON.arti}</span><span>“${kac(bag[1])}” sayfasını oluştur</span>`;
      oge.addEventListener('mousedown', (e) => e.preventDefault());
      oge.addEventListener('click', () => baglantiEkle(alan, bag[1].trim(), true));
      kutu.appendChild(oge);
    }
    durum.baglanti = { idx, sorgu: bag[1], kutu, alan };
    durum.slash = null;
    return;
  }

  onerileriKapat();
}

function blokSecenegiUygula(idx, alan, secenek) {
  const b = durum.bloklar[idx];
  if (!b) { onerileriKapat(); return; }
  const onceHtml = imlecOncesiHtml(alan).html;
  const html = sonTextSorgusunuKaldir(onceHtml, /\s*\/[^\s/]*$/);
  const konum = idx;

  if (secenek.ad === 'Görsel ekle') {
    onerileriKapat();
    alan.innerHTML = html;
    blokSenkron(alan);
    gorselSec(konum);
    return;
  }
  if (secenek.ad === 'Alt sayfa') {
    onerileriKapat();
    alan.innerHTML = html;
    blokSenkron(alan);
    altSayfaOlustur(konum);
    return;
  }
  if (secenek.ad === 'Tablo') {
    onerileriKapat();
    alan.innerHTML = html;
    blokSenkron(alan);
    tabloEkle(konum);
    return;
  }

  anlikAl();
  b.html = html;
  b.orta = false;
  delete b.seviye; delete b.numara; delete b.girinti; delete b.tamam; delete b.emoji; delete b.renk;
  delete b.metin; delete b.dil; delete b.satirlar; delete b.yol; delete b.w; delete b.h;
  secenek.uygula(b);
  onerileriKapat();
  editorCiz();
  odakla(konum, 'son');
  degisiklik();
  icindekilerCiz();
}

function baglantiEkle(alan, ad, olustur = false) {
  const once = imlecOncesi(alan);
  const m = once.match(/\[\[([^\[\]]*)$/);
  if (!m) { onerileriKapat(); return; }
  const onceHtml = imlecOncesiHtml(alan).html;
  const temelHtml = sonTextSorgusunuKaldir(onceHtml, /\[\[([^\[\]]*)$/);
  const kalanHtml = imlecSonrasiHtml(alan);
  onerileriKapat();
  alan.innerHTML = temelHtml + inlineHtml(`[[${ad}]]`) + kalanHtml;
  blokSenkron(alan);
  degisiklik();
  if (olustur) {
    const parcalar = ad.split('/');
    const ust = parcalar.slice(0, -1).join('/');
    cagir('yeni', { ustKlasor: ust || null, ad: parcalar[parcalar.length - 1], markdown: '' })
      .then(() => agaciYenile(true))
      .catch(hataGoster);
  }
  const aralik = document.createRange();
  aralik.selectNodeContents(alan);
  aralik.collapse(false);
  const secim = window.getSelection();
  secim.removeAllRanges();
  secim.addRange(aralik);
}

async function tabloEkle(idx) {
  const boyut = await tabloBoyutSor();
  if (!boyut || !durum.bloklar[idx]) return;
  anlikAl();
  const satirlar = [];
  for (let j = 0; j < boyut.satir; j++) {
    const satir = [];
    for (let k = 0; k < boyut.sutun; k++) {
      satir.push(inlineHtml(j === 0 ? `Başlık ${k + 1}` : 'Hücre'));
    }
    satirlar.push(satir);
  }
  durum.bloklar.splice(idx, 1, { t: 'tablo', satirlar });
  editorCiz();
  odakla(idx, 'son');
  degisiklik();
  icindekilerCiz();
  // macOS `/tablo` akışında ilk başlık hücresi seçilir; yazınca tablo adlandırılır.
  const ilkHucre = editor.children[idx] && editor.children[idx].querySelector('th');
  if (ilkHucre) hepsiniSec(ilkHucre);
}

function gorselSec(ekleIdx) {
  const girdi = document.createElement('input');
  girdi.type = 'file';
  girdi.accept = 'image/*';
  girdi.multiple = true;
  girdi.style.display = 'none';
  document.body.appendChild(girdi);
  girdi.addEventListener('cancel', () => girdi.remove());
  girdi.addEventListener('change', async () => {
    let hedef = ekleIdx;
    for (const dosya of Array.from(girdi.files || [])) {
      await resimEkle(dosya, hedef);
      if (hedef != null) hedef++;
    }
    girdi.remove();
  });
  girdi.click();
}

/* --------------------------------- punto --------------------------------- */

function blokTipiAyarla(tur) {
  const alan = yazilanAlan();
  const blok = imlecBlogu();
  if (!alan || !blok) { toast('Önce bir satıra tıklayın.'); return; }
  const idx = Number(blok.dataset.idx);
  const b = durum.bloklar[idx];
  if (!b) return;
  anlikAl();
  b.html = alan.innerHTML || b.html;
  if (tur === 'p') {
    b.t = 'p';
    delete b.seviye; delete b.numara; delete b.girinti; delete b.tamam; delete b.emoji; delete b.renk;
  } else {
    b.t = 'h';
    b.seviye = tur;
  }
  editordenSonra(idx);
  icindekilerCiz();
}

/* -------------------------------- içindekiler ---------------------------- */

function icindekilerCiz() {
  if (durum.mod !== 'not') { icindekiler.classList.add('gizli'); return; }
  const basliklar = [];
  durum.bloklar.forEach((b, i) => {
    if (b.t === 'h') {
      const metin = duzMetin(b.html).trim();
      if (metin) basliklar.push({ i, seviye: Math.min(3, b.seviye || 1), metin });
    }
  });
  const baglantilar = durum.geriBaglantilar || [];
  if (!basliklar.length && !baglantilar.length) {
    icindekiler.innerHTML = '';
    icindekiler.classList.add('gizli');
    return;
  }
  icindekiler.classList.remove('gizli');
  icindekiler.innerHTML = '';
  for (const bas of basliklar) {
    const satir = document.createElement('div');
    satir.className = `icSatir seviye${bas.seviye}`;
    satir.textContent = bas.metin;
    satir.title = bas.metin;
    satir.addEventListener('click', () => {
      const blok = editor.children[bas.i];
      if (blok) blok.scrollIntoView({ block: 'start', behavior: 'smooth' });
      const el = blok && blok.querySelector('[contenteditable="true"]');
      if (el) el.focus();
    });
    icindekiler.appendChild(satir);
  }
  if (baglantilar.length) {
    const bas = document.createElement('div');
    bas.className = 'icBaslik';
    bas.textContent = 'Bağlantı verenler';
    icindekiler.appendChild(bas);
    for (const bag of baglantilar) {
      const satir = document.createElement('div');
      satir.className = 'icSatir icBaglanti';
      satir.textContent = bag.ad;
      satir.title = bag.yol || bag.ad;
      satir.addEventListener('click', () => sayfaAc(bag.id).catch(hataGoster));
      icindekiler.appendChild(satir);
    }
  }
}

function geriBaglantilariYukle() {
  durum.geriBaglantilar = [];
  icindekilerCiz();
  if (!durum.aktifId) return;
  const id = durum.aktifId;
  cagir('geriBaglantilar', { id })
    .then((liste) => {
      if (durum.aktifId !== id) return;
      durum.geriBaglantilar = liste || [];
      icindekilerCiz();
    })
    .catch(() => {});
}

/* -------------------------------- alt bilgi ------------------------------ */

function kelimeSayisi() {
  const metin = editor.innerText || '';
  const kelimeler = metin.trim().split(/\s+/).filter(Boolean);
  return kelimeler.length;
}

function yaklasikZamanGuncelle(ms) {
  if (!durum.sayfa) return;
  durum.sayfa.mtime = ms || durum.sayfa.mtime;
}

function altBilgiGuncelle() {
  if (!altBilgi) return;
  altBilgi.innerHTML = '';
  if (durum.mod !== 'not') {
    altBilgi.classList.add('gizli');
    return;
  }
  altBilgi.classList.remove('gizli');
  const kelime = document.createElement('span');
  kelime.textContent = `${kelimeSayisi()} kelime`;
  const ayrac1 = document.createElement('span');
  ayrac1.textContent = '·';
  const tarih = document.createElement('span');
  const ms = durum.sayfa && durum.sayfa.mtime;
  tarih.textContent = ms
    ? new Date(ms).toLocaleString('tr-TR', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' })
    : '';
  const ayrac2 = document.createElement('span');
  ayrac2.textContent = '·';
  const durumYazi = document.createElement('span');
  durumYazi.textContent = durum.kirli ? 'Kaydediliyor…' : 'Kaydedildi';
  altBilgi.append(kelime, ayrac1, tarih, ayrac2, durumYazi);
}

/* ---------------------------------- bul ---------------------------------- */

function bulCubuguAc() {
  if (durum.mod !== 'not') return;
  if (!bulKutusu) {
    bulKutusu = document.createElement('div');
    bulKutusu.className = 'bulCubugu';
    bulKutusu.innerHTML = `
      <input type="text" placeholder="Notta bul…" spellcheck="false">
      <span class="bulSayi"></span>
      <button type="button" data-yon="-1" title="Önceki (Shift+Enter)">↑</button>
      <button type="button" data-yon="1" title="Sonraki (Enter)">↓</button>
      <button type="button" class="bulKapat" title="Kapat (Esc)">✕</button>`;
    $('#icerik').appendChild(bulKutusu);
    const girdi = bulKutusu.querySelector('input');
    girdi.addEventListener('input', () => bulAra(girdi.value));
    girdi.addEventListener('keydown', (e) => {
      if (e.key === 'Enter') { e.preventDefault(); bulGit(e.shiftKey ? -1 : 1); }
      if (e.key === 'Escape') { e.preventDefault(); bulKapat(); }
    });
    bulKutusu.querySelectorAll('[data-yon]').forEach((d) => {
      d.addEventListener('click', () => bulGit(Number(d.dataset.yon)));
    });
    bulKutusu.querySelector('.bulKapat').addEventListener('click', bulKapat);
  }
  bulKutusu.classList.add('acik');
  const secim = window.getSelection();
  const girdi = bulKutusu.querySelector('input');
  if (secim && secim.rangeCount && !secim.isCollapsed && editor.contains(secim.anchorNode)) {
    girdi.value = secim.toString();
  }
  girdi.focus();
  girdi.select();
  if (girdi.value) bulAra(girdi.value);
}

function bulKapat() {
  if (bulKutusu) {
    bulKutusu.classList.remove('acik');
    bulKutusu.querySelector('input').value = '';
  }
  temizleVurgular();
  durum.bul = { sorgu: '', araliklar: [], sira: 0 };
  if (durum.mod === 'not') editor.focus();
}

function temizleVurgular() {
  if (window.CSS && CSS.highlights) {
    CSS.highlights.delete('bul');
    CSS.highlights.delete('bulEtkin');
  }
}

function bulAra(sorgu, kaydir = true) {
  temizleVurgular();
  durum.bul = { sorgu, araliklar: [], sira: 0 };
  if (!sorgu) { if (bulKutusu) bulKutusu.querySelector('.bulSayi').textContent = ''; return; }
  if (!window.CSS || !CSS.highlights || typeof Highlight === 'undefined') {
    toast('Bu sürümde vurgulu arama yok.');
    return;
  }
  const kucuk = sorgu.toLocaleLowerCase('tr-TR');
  const araliklar = [];
  const yuruyucu = document.createTreeWalker(editor, NodeFilter.SHOW_TEXT);
  let dugum;
  while ((dugum = yuruyucu.nextNode())) {
    const metin = dugum.nodeValue.toLocaleLowerCase('tr-TR');
    let bas = 0;
    while (true) {
      const bulundu = metin.indexOf(kucuk, bas);
      if (bulundu < 0) break;
      const aralik = document.createRange();
      aralik.setStart(dugum, bulundu);
      aralik.setEnd(dugum, bulundu + kucuk.length);
      araliklar.push(aralik);
      bas = bulundu + kucuk.length;
    }
  }
  durum.bul.araliklar = araliklar;
  if (bulKutusu) bulKutusu.querySelector('.bulSayi').textContent = araliklar.length ? `${1} / ${araliklar.length}` : 'yok';
  if (!araliklar.length) return;
  CSS.highlights.set('bul', new Highlight(...araliklar));
  bulGit(0, kaydir);
}

function bulGit(yon, kaydir = true) {
  const { araliklar } = durum.bul;
  if (!araliklar.length) return;
  if (yon !== 0) durum.bul.sira = (durum.bul.sira + yon + araliklar.length) % araliklar.length;
  const aralik = araliklar[durum.bul.sira];
  CSS.highlights.set('bulEtkin', new Highlight(aralik));
  if (bulKutusu) bulKutusu.querySelector('.bulSayi').textContent = `${durum.bul.sira + 1} / ${araliklar.length}`;
  if (!kaydir) return;
  const blok = aralik.startContainer.parentElement && aralik.startContainer.parentElement.closest('.blok');
  if (blok) blok.scrollIntoView({ block: 'center', behavior: 'smooth' });
}
