'use strict';

/* ==========================================================================
   Arayüz: menüler, modallar, kenar paneli, ana sayfa
   ========================================================================== */

const panel = $('#panel');
const tutamac = $('#tutamac');
const agacKutu = $('#agac');
const aramaAlani = $('#aramaAlani');
const aramaKutu = $('#aramaKutu');
const anaSayfaKutu = $('#anaSayfa');
const anaSayfaDugme = $('#anaSayfaDugme');

let anaSayfaSaati = null;
let aramaZamanlayici = null;

/* --------------------------------- menüler -------------------------------- */

let acikAltMenu = null;

function altMenuKapat() {
  if (acikAltMenu) { acikAltMenu.remove(); acikAltMenu = null; }
}

function menuKapatEt() {
  altMenuKapat();
  const katman = $('#menuKatman');
  katman.classList.remove('acik');
  katman.innerHTML = '';
}

function menuSatirEkle(kutu, oge) {
  if (!oge) return;
  if (oge.ayrac) {
    const cizgi = document.createElement('div');
    cizgi.className = 'ayrac';
    kutu.appendChild(cizgi);
    return;
  }
  if (oge.baslik) {
    const bas = document.createElement('div');
    bas.className = 'baslik';
    bas.textContent = oge.baslik;
    kutu.appendChild(bas);
    return;
  }
  const satir = document.createElement('div');
  satir.className = 'oge' + (oge.pasif ? ' pasif' : '');
  const isaret = document.createElement('span');
  isaret.className = 'isaret';
  isaret.textContent = oge.isaret || '';
  const ad = document.createElement('span');
  ad.textContent = oge.ad;
  satir.append(isaret, ad);
  if (oge.kisa) {
    const kisa = document.createElement('span');
    kisa.className = 'kisa';
    kisa.textContent = oge.kisa;
    satir.appendChild(kisa);
  }
  if (oge.alt && oge.alt.length) {
    satir.classList.add('altli');
    const ok = document.createElement('span');
    ok.className = 'altOku';
    ok.textContent = '›';
    satir.appendChild(ok);
    satir.addEventListener('mouseenter', () => { altMenuKapat(); altMenuAc(satir, oge.alt); });
  } else if (!oge.pasif) {
    satir.addEventListener('click', () => {
      menuKapatEt();
      try { oge.eylem && oge.eylem(); } catch (hata) { hataGoster(hata); }
    });
  }
  kutu.appendChild(satir);
}

function altMenuAc(satir, ogeler) {
  const katman = $('#menuKatman');
  const kutu = document.createElement('div');
  kutu.className = 'menu altMenu';
  for (const oge of ogeler) menuSatirEkle(kutu, oge);
  katman.appendChild(kutu);
  const r = satir.getBoundingClientRect();
  const genislik = kutu.offsetWidth;
  const yukseklik = kutu.offsetHeight;
  let sol = r.right + 3;
  if (sol + genislik > window.innerWidth - 6) sol = Math.max(6, r.left - genislik - 3);
  const ust = Math.max(6, Math.min(r.top - 5, window.innerHeight - yukseklik - 6));
  kutu.style.left = `${sol}px`;
  kutu.style.top = `${ust}px`;
  acikAltMenu = kutu;
}

function menuAc(x, y, ogeler) {
  menuKapatEt();
  const katman = $('#menuKatman');
  katman.classList.add('acik');
  const kutu = document.createElement('div');
  kutu.className = 'menu';
  for (const oge of ogeler) menuSatirEkle(kutu, oge);
  katman.appendChild(kutu);
  const genislik = kutu.offsetWidth;
  const yukseklik = kutu.offsetHeight;
  kutu.style.left = `${Math.max(6, Math.min(window.innerWidth - genislik - 6, x))}px`;
  kutu.style.top = `${Math.max(6, Math.min(window.innerHeight - yukseklik - 6, y))}px`;
}

$('#menuKatman').addEventListener('pointerdown', (e) => {
  if (e.target.id === 'menuKatman') menuKapatEt();
});

// macOS ana sayfada sağ tıklandığında da Görünüm menüsünü gösterir.
anaSayfaKutu.addEventListener('contextmenu', (e) => {
  e.preventDefault();
  menuAc(e.clientX, e.clientY, [{ ad: 'Görünüm', alt: gorunumBaglamOgeleri() }]);
});

/* --------------------------------- modallar ------------------------------- */

function modalAc({ baslik = '', dar = false, genis = false, kapaninca = null } = {}) {
  if (durum.aktifModal) durum.aktifModal.kapat();
  const katman = $('#modalKatman');
  katman.classList.add('acik');
  katman.innerHTML = '';
  const kutu = document.createElement('div');
  kutu.className = 'modal' + (dar ? ' dar' : '') + (genis ? ' genis' : '');

  const bas = document.createElement('div');
  bas.className = 'modalBaslik';
  const baslikEl = document.createElement('div');
  baslikEl.className = 'baslikMetin';
  baslikEl.textContent = baslik;
  const kapatButon = document.createElement('button');
  kapatButon.className = 'kapat';
  kapatButon.type = 'button';
  kapatButon.textContent = '✕';
  kapatButon.title = 'Kapat';
  bas.append(baslikEl, kapatButon);

  const govde = document.createElement('div');
  govde.className = 'modalGovde';
  kutu.append(bas, govde);
  katman.appendChild(kutu);

  let kapandi = false;
  const esc = (e) => {
    if (e.key === 'Escape') {
      e.preventDefault();
      e.stopPropagation();
      kapat();
    }
  };
  const kapat = () => {
    if (kapandi) return;
    kapandi = true;
    document.removeEventListener('keydown', esc, true);
    if (katman._disKapatDinleyici) {
      katman.removeEventListener('pointerdown', katman._disKapatDinleyici);
      delete katman._disKapatDinleyici;
    }
    katman.classList.remove('acik');
    katman.innerHTML = '';
    if (durum.aktifModal && durum.aktifModal.kutu === kutu) durum.aktifModal = null;
    if (kapaninca) kapaninca();
  };
  document.addEventListener('keydown', esc, true);
  kapatButon.addEventListener('click', kapat);
  const disKapat = (e) => {
    if (e.target === katman && durum.aktifModal && durum.aktifModal.kutu === kutu) kapat();
  };
  katman._disKapatDinleyici = disKapat;
  katman.addEventListener('pointerdown', disKapat);

  const kayit = { kutu, govde, kapat };
  durum.aktifModal = kayit;
  setTimeout(() => {
    const odak = kutu.querySelector('input, textarea, button.odak');
    if (odak) odak.focus();
  }, 20);
  return kayit;
}

function dugmeSatiri(dugmeler) {
  const satir = document.createElement('div');
  satir.className = 'modalDugmeler';
  for (const d of dugmeler) {
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'miniDugme' + (d.vurgu ? ' vurgu' : '');
    b.textContent = d.ad;
    b.addEventListener('click', d.eylem);
    satir.appendChild(b);
  }
  return satir;
}

function metinSor(baslik, varsayilan = '', ipucu = '', onay = 'Tamam') {
  return new Promise((coz) => {
    let sonuc = null;
    const m = modalAc({ baslik, dar: true, kapaninca: () => coz(sonuc) });
    const girdi = document.createElement('input');
    girdi.className = 'alan';
    girdi.type = 'text';
    girdi.value = varsayilan;
    girdi.placeholder = ipucu;
    girdi.spellcheck = false;
    m.govde.appendChild(girdi);

    const bitir = (deger) => {
      sonuc = deger;
      m.kapat();
    };
    const satir = dugmeSatiri([
      { ad: 'İptal', eylem: () => bitir(null) },
      { ad: onay, vurgu: true, eylem: () => bitir(girdi.value) }
    ]);
    m.govde.appendChild(satir);
    girdi.addEventListener('keydown', (e) => {
      if (e.key === 'Enter') { e.preventDefault(); bitir(girdi.value); }
    });
    setTimeout(() => girdi.select(), 30);
  });
}

function tabloBoyutSor() {
  return new Promise((coz) => {
    let sonuc = null;
    const m = modalAc({ baslik: 'Tablo ekle', dar: true, kapaninca: () => coz(sonuc) });
    const aciklama = document.createElement('div');
    aciklama.className = 'modalAciklama';
    aciklama.textContent = 'Satır sayısına başlık satırı dahildir. Satır 2-30, sütun 2-12 arasında olabilir.';
    m.govde.appendChild(aciklama);

    const alan = (etiket, enaz, encok) => {
      const kutu = document.createElement('label');
      kutu.className = 'tabloBoyutAlani';
      const ad = document.createElement('span');
      ad.textContent = etiket;
      const girdi = document.createElement('input');
      girdi.className = 'alan';
      girdi.type = 'number';
      girdi.min = String(enaz);
      girdi.max = String(encok);
      girdi.value = '3';
      kutu.append(ad, girdi);
      m.govde.appendChild(kutu);
      return girdi;
    };
    const satirGirdi = alan('Satır', 2, 30);
    const sutunGirdi = alan('Sütun', 2, 12);

    const bitir = (deger) => { sonuc = deger; m.kapat(); };
    const ekle = () => {
      const satir = Number(satirGirdi.value);
      const sutun = Number(sutunGirdi.value);
      if (!Number.isInteger(satir) || satir < 2 || satir > 30) {
        toast('Satır için 2-30 arasında tam sayı girin.');
        satirGirdi.focus();
        satirGirdi.select();
        return;
      }
      if (!Number.isInteger(sutun) || sutun < 2 || sutun > 12) {
        toast('Sütun için 2-12 arasında tam sayı girin.');
        sutunGirdi.focus();
        sutunGirdi.select();
        return;
      }
      bitir({ satir, sutun });
    };
    m.govde.appendChild(dugmeSatiri([
      { ad: 'Vazgeç', eylem: () => bitir(null) },
      { ad: 'Ekle', vurgu: true, eylem: ekle }
    ]));
    [satirGirdi, sutunGirdi].forEach((girdi) => girdi.addEventListener('keydown', (e) => {
      if (e.key === 'Enter') { e.preventDefault(); ekle(); }
    }));
    setTimeout(() => satirGirdi.select(), 30);
  });
}

function onaySor(baslik, mesaj, onay = 'Tamam') {
  return new Promise((coz) => {
    let sonuc = false;
    const m = modalAc({ baslik, dar: true, kapaninca: () => coz(sonuc) });
    const metin = document.createElement('div');
    metin.className = 'soruMetni';
    metin.textContent = mesaj;
    m.govde.appendChild(metin);
    const satir = dugmeSatiri([
      { ad: 'İptal', eylem: () => { sonuc = false; m.kapat(); } },
      { ad: onay, vurgu: true, eylem: () => { sonuc = true; m.kapat(); } }
    ]);
    m.govde.appendChild(satir);
    setTimeout(() => {
      const d = satir.querySelector('.vurgu');
      if (d) d.focus();
    }, 30);
  });
}

/* -------------------------------- kenar panel ----------------------------- */

function paneliUygula() {
  const istenen = Math.max(140, Math.min(360, Number(durum.ayarlar.kenarPanelGenislik) || 190));
  // Dar pencerede panel pencereyi ezmesin: en çok pencerenin %40'ı kadar olabilir.
  const enFazla = Math.max(140, Math.min(360, Math.round(window.innerWidth * 0.4)));
  const genislik = Math.min(istenen, enFazla);
  const gizli = !!durum.ayarlar.kenarPanelGizli;
  panel.classList.toggle('kapali', gizli);
  tutamac.classList.toggle('gizli', gizli);
  panel.style.width = gizli ? '0px' : `${genislik}px`;
  document.documentElement.style.setProperty('--panelGenislik', `${genislik}px`);
}

window.addEventListener('resize', () => paneliUygula());

function paneliDegistir() {
  durum.ayarlar.kenarPanelGizli = !durum.ayarlar.kenarPanelGizli;
  paneliUygula();
  cagir('ayarYaz', { anahtar: 'kenarPanelGizli', deger: durum.ayarlar.kenarPanelGizli }).catch(() => {});
}

let panelSurukle = null;
tutamac.addEventListener('pointerdown', (e) => {
  e.preventDefault();
  panelSurukle = { x: e.clientX, genislik: panel.getBoundingClientRect().width };
  tutamac.setPointerCapture(e.pointerId);
  document.body.classList.add('boyutlandiriyor');
});
tutamac.addEventListener('pointermove', (e) => {
  if (!panelSurukle) return;
  const enFazla = Math.max(140, Math.min(360, Math.round(window.innerWidth * 0.4)));
  const yeni = Math.max(140, Math.min(enFazla, panelSurukle.genislik + (e.clientX - panelSurukle.x)));
  durum.ayarlar.kenarPanelGenislik = Math.round(yeni);
  panel.style.width = `${yeni}px`;
  document.documentElement.style.setProperty('--panelGenislik', `${yeni}px`);
});
tutamac.addEventListener('pointerup', () => {
  if (!panelSurukle) return;
  panelSurukle = null;
  document.body.classList.remove('boyutlandiriyor');
  cagir('ayarYaz', { anahtar: 'kenarPanelGenislik', deger: durum.ayarlar.kenarPanelGenislik }).catch(() => {});
});
tutamac.addEventListener('dblclick', () => {
  durum.ayarlar.kenarPanelGenislik = 190;
  paneliUygula();
  cagir('ayarYaz', { anahtar: 'kenarPanelGenislik', deger: 190 }).catch(() => {});
});

/* --------------------------------- ağaç ---------------------------------- */

function bolumBasligi(kutu, metin) {
  const bas = document.createElement('div');
  bas.className = 'bolumBasligi';
  bas.textContent = metin;
  kutu.appendChild(bas);
  return bas;
}

function agacDuzListe(dugumler = durum.agac, ust = '', sonuc = []) {
  let onceki = null;
  for (const d of dugumler) {
    sonuc.push({ d, ust, onceki: onceki ? onceki.id : null });
    if (d.cocuklar && d.cocuklar.length) {
      agacDuzListe(d.cocuklar, d.klasor, sonuc);
    }
    onceki = d;
  }
  return sonuc;
}

function sayfaIdleri(d) {
  if (d.id) return [d.id];
  const liste = [];
  for (const c of d.cocuklar || []) liste.push(...sayfaIdleri(c));
  return liste;
}

function satirOlustur({ ad, id, klasor, sayfa, sabit, cocuklar, derinlik = 0, ikonTuru = '', ustBaslik = '' }) {
  const satir = document.createElement('div');
  satir.className = 'agacSatir' + (sayfa ? '' : ' klasor');
  if (id && id === durum.aktifId && durum.mod === 'not') satir.classList.add('secili');
  satir.dataset.id = id || '';
  satir.dataset.klasor = klasor || '';
  satir.dataset.ad = ad;
  satir.style.paddingLeft = `${4 + derinlik * 12}px`;

  const ok = document.createElement('span');
  ok.className = 'ok';
  const acik = durum.acikKlasorler.has(klasor);
  ok.textContent = cocuklar && cocuklar.length ? (acik ? '▾' : '▸') : '';
  satir.appendChild(ok);

  const simge = document.createElement('span');
  simge.className = 'simge';
  const cocukVar = !!(cocuklar && cocuklar.length);
  simge.innerHTML = ikonTuru === 'saat' ? IKON.saat
    : ikonTuru === 'yildiz' ? IKON.yildiz
      : cocukVar ? IKON.klasor
        : sayfa ? IKON.doc : IKON.klasor;
  satir.appendChild(simge);

  const adEl = document.createElement('span');
  adEl.className = 'ad';
  adEl.textContent = ad;
  adEl.title = ustBaslik || ad;
  satir.appendChild(adEl);

  if (sabit) {
    const tutam = document.createElement('span');
    tutam.className = 'tutam';
    tutam.innerHTML = IKON.sabitle;
    tutam.title = 'Sabitlendi';
    satir.appendChild(tutam);
  }

  if (id) {
    satir.draggable = true;
    satir.addEventListener('dragstart', (e) => {
      durum.suruklenen = id;
      e.dataTransfer.effectAllowed = 'move';
      e.dataTransfer.setData('text/plain', id);
      setTimeout(() => satir.classList.add('surukleniyor'), 0);
    });
    satir.addEventListener('dragend', () => {
      durum.suruklenen = null;
      satir.classList.remove('surukleniyor');
      $$('.agacSatir').forEach((s) => s.classList.remove('surukleUst', 'surukleAlt', 'surukleIci'));
    });
  }

  satir.addEventListener('dragover', (e) => {
    if (!durum.suruklenen || durum.suruklenen === id) return;
    e.preventDefault();
    e.dataTransfer.dropEffect = 'move';
    const kutu = satir.getBoundingClientRect();
    const oran = (e.clientY - kutu.top) / kutu.height;
    satir.classList.remove('surukleUst', 'surukleAlt', 'surukleIci');
    if (sayfa && id && oran > 0.3 && oran < 0.7) satir.classList.add('surukleIci');
    else if (oran < 0.5) satir.classList.add('surukleUst');
    else satir.classList.add('surukleAlt');
  });
  satir.addEventListener('dragleave', () => {
    satir.classList.remove('surukleUst', 'surukleAlt', 'surukleIci');
  });
  satir.addEventListener('drop', (e) => {
    e.preventDefault();
    e.stopPropagation();
    const tasinan = durum.suruklenen;
    satir.classList.remove('surukleUst', 'surukleAlt', 'surukleIci');
    if (!tasinan) return;
    const kutu = satir.getBoundingClientRect();
    const oran = (e.clientY - kutu.top) / kutu.height;
    const iceride = sayfa && id && oran > 0.3 && oran < 0.7;
    durum.suruklenen = null;
    if (iceride) {
      tasiVeAc(tasinan, klasor, null);
      return;
    }
    const giris = agacDuzListe().find((x) => x.d.id === id || (!id && x.d.klasor === klasor && x.d.ad === ad));
    if (!giris) { tasiVeAc(tasinan, '', null); return; }
    const hedefKlasor = giris.ust || '';
    // Klasör satırının kimliği yoksa alt yarıda bırakma "klasörden sonra"
    // anlamına gelir; sunucu bu öneki klasör adına çevirir.
    const onceki = oran < 0.5 ? giris.onceki : (id || `klasor:${giris.d.klasor}`);
    if (giris.d.id === tasinan) return;
    tasiVeAc(tasinan, hedefKlasor, onceki);
  });

  ok.addEventListener('click', (e) => {
    e.stopPropagation();
    if (!cocuklar || !cocuklar.length) return;
    if (durum.acikKlasorler.has(klasor)) durum.acikKlasorler.delete(klasor);
    else durum.acikKlasorler.add(klasor);
    acikKlasorleriKaydet();
    agacCiz();
  });

  satir.addEventListener('click', () => {
    if (sayfa && id) {
      sayfaAc(id).catch(hataGoster);
    } else if (cocuklar && cocuklar.length) {
      if (durum.acikKlasorler.has(klasor)) durum.acikKlasorler.delete(klasor);
      else durum.acikKlasorler.add(klasor);
      acikKlasorleriKaydet();
      agacCiz();
    }
  });

  satir.addEventListener('dblclick', (e) => {
    e.preventDefault();
    if (sayfa && id) satirYenidenAdlandir(satir, id, ad);
  });

  satir.addEventListener('contextmenu', (e) => {
    e.preventDefault();
    e.stopPropagation();
    agacMenusu(e.clientX, e.clientY, { ad, id, klasor, sayfa, sabit });
  });

  return satir;
}

async function tasiVeAc(id, hedefKlasor, oncekiId) {
  try {
    const aktifti = durum.aktifId === id;
    const kayit = await kaydetVeDevam();
    if (kayit && kayit.ok === false) return;
    // Otomatik adlandırma açık sayfanın kimliğini değiştirebilir; bekleyen
    // kaydı bitirdikten sonra güncel kimlikle işlem yapılmalı.
    const gecerliId = kimlikCoz(aktifti ? durum.aktifId : id);
    const r = await cagir('tasi', { id: gecerliId, hedefKlasor, oncekiId });
    if (r.agac) durum.agac = r.agac;
    if (aktifti && r.id) {
      durum.aktifId = r.id;
      await sayfaUstverisiniYenile(r.id, { yenidenCiz: false });
      basligiGuncelle();
    }
    // Kapalı bir klasörün içine bırakıldığında taşınan sayfa görünmez kalmasın.
    if (hedefKlasor) {
      durum.acikKlasorler.add(hedefKlasor);
      acikKlasorleriKaydet();
    }
    await agaciYenile(true);
  } catch (hata) {
    hataGoster(hata);
  }
}

function acikKlasorleriKaydet() {
  durum.ayarlar.acikKlasorler = Array.from(durum.acikKlasorler);
  clearTimeout(durum.acikKayitZaman);
  durum.acikKayitZaman = setTimeout(() => {
    cagir('ayarYaz', { anahtar: 'acikKlasorler', deger: durum.ayarlar.acikKlasorler }).catch(() => {});
  }, 400);
}

function agacDugumleriCiz(kutu, dugumler, derinlik) {
  for (const d of dugumler) {
    const satir = satirOlustur({
      ad: d.ad,
      id: d.id,
      klasor: d.klasor,
      sayfa: d.sayfa,
      sabit: d.sabit,
      cocuklar: d.cocuklar,
      derinlik
    });
    kutu.appendChild(satir);
    if (d.cocuklar && d.cocuklar.length && durum.acikKlasorler.has(d.klasor)) {
      agacDugumleriCiz(kutu, d.cocuklar, derinlik + 1);
    }
  }
}

function agacCiz() {
  const kutu = agacKutu;
  kutu.innerHTML = '';
  anaSayfaDugme.classList.toggle('secili', durum.mod === 'ana');
  const arama = durum.aramaMetni.trim();

  if (arama) {
    const sade = sadelestir(arama);
    const sonuc = [];
    const gez = (dugumler) => {
      for (const d of dugumler) {
        if (d.sayfa && (sadelestir(d.ad).includes(sade) || sadelestir(d.klasor).includes(sade))) sonuc.push(d);
        if (d.cocuklar) gez(d.cocuklar);
      }
    };
    gez(durum.agac);
    if (sonuc.length) {
      bolumBasligi(kutu, `${sonuc.length} sonuç`);
      for (const d of sonuc) {
        const satir = satirOlustur({ ad: d.ad, id: d.id, klasor: d.klasor, sayfa: true, cocuklar: [], ustBaslik: d.klasor });
        kutu.appendChild(satir);
      }
    } else {
      const bos = document.createElement('div');
      bos.className = 'agacBos';
      bos.textContent = 'Adlarda eşleşme yok; içerikte aranıyor…';
      kutu.appendChild(bos);
      icerikteAra(arama, kutu);
    }
    return;
  }

  if (durum.sonAcilanlar.length) {
    bolumBasligi(kutu, 'Son notlar');
    durum.sonAcilanlar.slice(0, 5).forEach((s) => {
      const satir = satirOlustur({
        ad: s.ad,
        id: s.id,
        klasor: s.yol || '',
        sayfa: true,
        cocuklar: [],
        ikonTuru: 'saat',
        ustBaslik: s.yol || ''
      });
      kutu.appendChild(satir);
    });
  }

  if (durum.favoriler.length) {
    const favoriDugumler = [];
    const gez = (dugumler) => {
      for (const d of dugumler) {
        if (d.id && durum.favoriler.includes(d.id)) favoriDugumler.push(d);
        if (d.cocuklar) gez(d.cocuklar);
      }
    };
    gez(durum.agac);
    if (favoriDugumler.length) {
      bolumBasligi(kutu, 'Favoriler');
      for (const d of favoriDugumler) {
        kutu.appendChild(satirOlustur({
          ad: d.ad,
          id: d.id,
          klasor: d.klasor,
          sayfa: true,
          cocuklar: [],
          ikonTuru: 'yildiz',
          ustBaslik: d.klasor
        }));
      }
    }
  }

  bolumBasligi(kutu, 'Notlar');
  if (!durum.agac.length) {
    const bos = document.createElement('div');
    bos.className = 'agacBos';
    bos.textContent = 'Henüz sayfa yok. Yeni Not ile başlayın.';
    kutu.appendChild(bos);
    return;
  }
  agacDugumleriCiz(kutu, durum.agac, 0);
}

let icerikAramaZaman = null;
function icerikteAra(sorgu, kutu) {
  clearTimeout(icerikAramaZaman);
  icerikAramaZaman = setTimeout(async () => {
    try {
      const liste = await cagir('ara', { sorgu, icerikDahil: true, sinir: 30 });
      if (durum.aramaMetni.trim() !== sorgu) return;
      kutu.innerHTML = '';
      if (!liste.length) {
        const bos = document.createElement('div');
        bos.className = 'agacBos';
        bos.textContent = 'Eşleşen sayfa yok.';
        kutu.appendChild(bos);
        return;
      }
      bolumBasligi(kutu, `İçerikte ${liste.length} sonuç`);
      for (const s of liste) {
        kutu.appendChild(satirOlustur({
          ad: s.ad,
          id: s.id,
          klasor: s.yol || '',
          sayfa: true,
          cocuklar: [],
          ustBaslik: s.yol || ''
        }));
      }
    } catch (hata) {
      hataGoster(hata);
    }
  }, 260);
}

function sayfaBaglantisiMetni(d) {
  const esler = (durum.sayfaListesi || []).filter((s) => s.ad === d.ad);
  return esler.length > 1 && d.klasor ? d.klasor : d.ad;
}

function agacMenusu(x, y, d) {
  const ogeler = [];
  if (d.sayfa && d.id) {
    ogeler.push({ ad: 'Aç', eylem: () => sayfaAc(d.id).catch(hataGoster) });
    ogeler.push({ ad: 'Yeni alt sayfa', eylem: () => yeniSayfa(d.klasor).catch(hataGoster) });
    ogeler.push({ ad: 'Yeniden adlandır', eylem: () => {
      const satir = $$('.agacSatir').find((s) => s.dataset.id === d.id);
      if (satir) satirYenidenAdlandir(satir, d.id, d.ad);
    } });
    ogeler.push({ ad: d.sabit ? 'Sabitlemeyi kaldır' : 'Sabitle', eylem: () => sabitle(d.id).catch(hataGoster) });
    ogeler.push({ ayrac: true });
    ogeler.push({ ad: 'Bağlantıyı kopyala', eylem: () => {
      // Aynı adlı birden fazla sayfa varsa ad tek başına belirsizdir;
      // klasör yolunu içeren bağlantı kopyalanır.
      const hedef = sayfaBaglantisiMetni(d);
      try {
        if (!navigator.clipboard || !navigator.clipboard.writeText) throw new Error('Pano kullanılamıyor.');
        navigator.clipboard.writeText(`[[${hedef}]]`)
          .then(() => toast('Bağlantı kopyalandı'))
          .catch((hata) => hataGoster(hata));
      } catch (hata) { hataGoster(hata); }
    } });
    ogeler.push({ ad: 'Çöp kutusuna taşı', eylem: () => sayfaSil(d.id, d.ad).catch(hataGoster) });
  } else {
    ogeler.push({ ad: 'Yeni sayfa', eylem: () => yeniSayfa(d.klasor).catch(hataGoster) });
  }
  ogeler.push({ ayrac: true });
  ogeler.push({ ad: 'Not klasörünü aç', eylem: () => cagir('klasorAc', {}).catch(hataGoster) });
  menuAc(x, y, ogeler);
}

function satirYenidenAdlandir(satir, id, ad) {
  const adEl = satir.querySelector('.ad');
  if (!adEl || satir.querySelector('.adDuzenle')) return;
  const girdi = document.createElement('input');
  girdi.className = 'adDuzenle';
  girdi.value = ad;
  girdi.spellcheck = false;
  adEl.replaceWith(girdi);
  girdi.focus();
  girdi.select();
  let bitti = false;

  const bitir = async (kaydet) => {
    if (bitti) return;
    bitti = true;
    const yeni = girdi.value.trim();
    if (kaydet && yeni && yeni !== ad) {
      try {
        const aktifti = durum.aktifId === id;
        const kayit = await kaydetVeDevam();
        if (kayit && kayit.ok === false) return;
        // Kayıt sırasında otomatik adlandırma olabilir; eski kimlik artık
        // geçersizdir.
        const gecerliId = kimlikCoz(aktifti ? durum.aktifId : id);
        const r = await cagir('yenidenAdlandir', { id: gecerliId, ad: yeni });
        if (r.agac) durum.agac = r.agac;
        if (aktifti) {
          durum.aktifId = r.id;
          await sayfaUstverisiniYenile(r.id, { yenidenCiz: false });
          basligiGuncelle();
        }
        await agaciYenile(true);
      } catch (hata) {
        hataGoster(hata);
      }
    } else {
      agacCiz();
    }
  };

  girdi.addEventListener('keydown', (e) => {
    if (e.key === 'Enter') { e.preventDefault(); bitir(true); }
    if (e.key === 'Escape') { e.preventDefault(); bitir(false); }
    e.stopPropagation();
  });
  girdi.addEventListener('blur', () => bitir(true));
}

/* -------------------------------- ana sayfa ------------------------------- */

// macOS AnaSayfa.sayfaRengi(_:) ile aynı kararlı palet ve karma.
function sayfaRengi(ad) {
  const renkler = [
    'rgb(10, 132, 255)', 'rgb(191, 90, 242)', 'rgb(255, 55, 95)', 'rgb(255, 159, 10)',
    'rgb(48, 213, 200)', 'rgb(48, 209, 88)', 'rgb(94, 92, 230)', 'rgb(255, 69, 58)'
  ];
  let toplam = 0;
  for (const harf of String(ad || '')) toplam = ((toplam * 31) + harf.codePointAt(0)) & 0xffff;
  return renkler[toplam % renkler.length];
}

function kucukKart(ad, simgeHtml, renk, eylem) {
  const kart = document.createElement('button');
  kart.className = 'kart kucuk';
  const simge = document.createElement('span');
  simge.className = 'kartIkon';
  simge.style.background = `color-mix(in srgb, ${renk} 22%, transparent)`;
  simge.style.color = renk;
  simge.innerHTML = simgeHtml;
  const etiket = document.createElement('span');
  etiket.className = 'kartAd';
  etiket.textContent = ad;
  kart.append(simge, etiket);
  kart.addEventListener('click', eylem);
  return kart;
}

function anaSayfaCiz() {
  const kutu = anaSayfaKutu;
  kutu.innerHTML = '';

  const selamSatiri = document.createElement('div');
  selamSatiri.className = 'selamSatiri';
  const sol = document.createElement('div');
  sol.className = 'selamSol';
  const selam = document.createElement('div');
  selam.className = 'selam';
  selam.id = 'anasayfaSelam';
  selam.textContent = selamYazi();
  const tarih = document.createElement('div');
  tarih.className = 'tarih';
  tarih.id = 'anasayfaTarih';
  tarih.textContent = tarihYazi();
  sol.append(selam, tarih);
  const saat = document.createElement('div');
  saat.className = 'saat';
  saat.id = 'anasayfaSaat';
  saat.textContent = saatYazi();
  selamSatiri.append(sol, saat);
  kutu.appendChild(selamSatiri);

  const bas1 = document.createElement('div');
  bas1.className = 'anasayfaBaslik';
  bas1.textContent = 'Son açılanlar';
  kutu.appendChild(bas1);

  if (!durum.sonAcilanlar.length) {
    const bos = document.createElement('div');
    bos.className = 'anasayfaBos';
    bos.textContent = 'Henüz bir not açmadınız. Yeni bir sayfayla başlayın.';
    kutu.appendChild(bos);
  } else {
    const izgara = document.createElement('div');
    izgara.className = 'kartIzgara';
    for (const s of durum.sonAcilanlar.slice(0, 8)) {
      const kart = document.createElement('button');
      kart.className = 'kart';
      kart.title = s.yol || s.ad;
      const ust = document.createElement('div');
      ust.className = 'kartUst';
      const vurgu = sayfaRengi(s.ad);
      const simge = document.createElement('span');
      simge.className = 'kartIkon';
      simge.style.background = `color-mix(in srgb, ${vurgu} 16%, transparent)`;
      simge.style.color = vurgu;
      simge.innerHTML = IKON.doc;
      const zaman = document.createElement('span');
      zaman.className = 'kartZaman';
      zaman.textContent = zamanYazi(s.tarih);
      ust.append(simge, zaman);
      const ad = document.createElement('div');
      ad.className = 'kartAd';
      ad.textContent = s.ad;
      const alt = document.createElement('div');
      alt.className = 'kartAlt';
      alt.textContent = s.yol || '';
      kart.append(ust, ad, alt);
      kart.addEventListener('click', () => sayfaAc(s.id).catch(hataGoster));
      izgara.appendChild(kart);
    }
    kutu.appendChild(izgara);
  }

  const bas2 = document.createElement('div');
  bas2.className = 'anasayfaBaslik eylemBaslik';
  bas2.textContent = 'Hızlı eylemler';
  kutu.appendChild(bas2);

  const izgara2 = document.createElement('div');
  izgara2.className = 'kartIzgara eylemler';
  izgara2.append(
    kucukKart('Yeni sayfa', IKON.yeni, 'rgb(52, 120, 246)', () => yeniSayfa().catch(hataGoster)),
    kucukKart('Günlük not', IKON.saat, 'rgb(230, 140, 30)', () => gunlukNot()),
    kucukKart('Şablondan…', IKON.sayfa, 'rgb(150, 90, 220)', () => sablonSec()),
    kucukKart('Hızlı Sayfa Bulucu', IKON.ara, 'rgb(70, 160, 130)', () => hizliBulucu()),
    kucukKart('Tema değiştir', IKON.tema, 'rgb(200, 110, 120)', () => temaDegistir(durum.tema + 1))
  );
  kutu.appendChild(izgara2);
}

function anaSayfaSaatiBaslat() {
  anaSayfaSaatiDurdur();
  anaSayfaSaati = setInterval(() => {
    if (durum.mod !== 'ana') return;
    const saat = $('#anasayfaSaat');
    const selam = $('#anasayfaSelam');
    const tarih = $('#anasayfaTarih');
    if (saat) saat.textContent = saatYazi();
    if (selam) selam.textContent = selamYazi();
    if (tarih) tarih.textContent = tarihYazi();
  }, 1000);
}

function anaSayfaSaatiDurdur() {
  if (anaSayfaSaati) clearInterval(anaSayfaSaati);
  anaSayfaSaati = null;
}

/* -------------------------------- arama kutusu ---------------------------- */

aramaAlani.addEventListener('focus', () => aramaKutu.classList.add('odak'));
aramaAlani.addEventListener('blur', () => aramaKutu.classList.remove('odak'));
aramaAlani.addEventListener('input', () => {
  durum.aramaMetni = aramaAlani.value;
  $('#aramaTemizle').classList.toggle('gorunur', !!aramaAlani.value);
  agacCiz();
});
$('#aramaTemizle').addEventListener('click', () => {
  aramaAlani.value = '';
  durum.aramaMetni = '';
  $('#aramaTemizle').classList.remove('gorunur');
  agacCiz();
  aramaAlani.focus();
});

/* -------------------------------- başlık çubuğu --------------------------- */

ikonalariYerle();
$('#bPanel').addEventListener('click', paneliDegistir);
$('#bYeni').addEventListener('click', () => yeniSayfa().catch(hataGoster));
$('#bGeri').addEventListener('click', geriAl);
$('#bIleri').addEventListener('click', ileriAl);
$('#bKapat').addEventListener('click', () => pencereGonder('kapat'));
$('#bTamEkran').addEventListener('click', () => pencereGonder('tamEkran'));
$('#bArkaya').addEventListener('click', () => pencereGonder('kucult'));
$('#bSabitle').addEventListener('click', () => {
  const acik = !$('#bSabitle').classList.contains('acik');
  $('#bSabitle').classList.toggle('acik', acik);
  pencereGonder('ustte', { acik });
});

const baslikCubugu = $('#baslik');
baslikCubugu.addEventListener('mousedown', (e) => {
  if (e.target.closest('button, input, .yol')) return;
  if (e.button !== 0) return;
  pencereGonder('surukle');
});
baslikCubugu.addEventListener('dblclick', (e) => {
  if (e.target.closest('button, input, .yol')) return;
  // macOS'te çift tık pencereyi tam ekrana alır; küçültme düğmesi ayrı.
  pencereGonder('tamEkran');
});

anaSayfaDugme.addEventListener('click', () => anaSayfayaDon().catch(hataGoster));

