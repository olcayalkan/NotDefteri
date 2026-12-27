//! Sayfa işlemleri: oku/kaydet, oluştur, sil, taşı, yeniden adlandır, görseller.

use serde_json::{json, Value};
use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

use super::agac::{self, Dugum};
use super::{
    atomik_yaz, atomik_yaz_bayt, ayar_nesne_guncelle, ayarlari_yukle, benzersiz_klasor,
    dosya_zamani, goreli, guvenli_ad, ilk_baslik, iso_an, notlar_klasoru, posix,
    sayfa_adi_gecerli, simdi_ms, tam, ustbilgi_ayir, ustbilgi_birlestir, GECMIS, GORSELLER,
    ICERIK,
};

pub const BASLANGIC_KILAVUZ: &str = "NOT DEFTERI KULLANIM KILAVUZU";

// ---------------------------------------------------------------------------
// Okuma
// ---------------------------------------------------------------------------

pub fn sayfa_json(id: &str) -> Result<Value, String> {
    let yol = tam(id);
    if !yol.exists() {
        return Err("Sayfa bulunamadı.".into());
    }
    let metin = fs::read_to_string(&yol).map_err(|e| e.to_string())?;
    // Açılışta bilinen içerik tutulur; kaydetme bunu temel alır.
    super::bilinen_yaz(id, &metin);
    let (ham, govde, alanlar) = ustbilgi_ayir(&metin);
    let dugum = agac::sayfa_bul(id);
    let ad = dugum
        .as_ref()
        .map(|d| d.ad.clone())
        .unwrap_or_else(|| yol.parent().map(|p| p.to_string_lossy().to_string()).unwrap_or_default());
    let klasor = yol.parent().unwrap_or(Path::new(""));
    let kok = notlar_klasoru();

    let mut gorseller = serde_json::Map::new();
    for kayit in walkdir(klasor) {
        let uzanti = kayit
            .extension()
            .and_then(|e| e.to_str())
            .unwrap_or("")
            .to_lowercase();
        if !matches!(
            uzanti.as_str(),
            "png" | "jpg" | "jpeg" | "gif" | "webp" | "bmp" | "svg" | "avif"
        ) {
            continue;
        }
        let Ok(goreli_yol) = kayit.strip_prefix(klasor) else {
            continue;
        };
        if let Ok(kok_goreli) = kayit.strip_prefix(&kok) {
            gorseller.insert(
                posix(goreli_yol),
                Value::String(format!("http://nd.dosya/{}", super::url_kodla(&posix(kok_goreli)))),
            );
        }
    }

    let mut ust = serde_json::Map::new();
    ust.insert("ham".into(), Value::String(ham));
    for (k, v) in &alanlar {
        ust.insert(k.clone(), Value::String(v.clone()));
    }

    Ok(json!({
        "id": id,
        "ad": ad,
        "klasor": goreli(klasor),
        "govde": govde,
        "ustbilgi": Value::Object(ust),
        "gorseller": Value::Object(gorseller),
        "dosyalar": dosyalar(id),
        "gecmis": super::gecmis::listele(id).into_iter().take(30).collect::<Vec<_>>(),
        "zincir": agac::zincir(id),
        "mtime": dosya_zamani(&yol),
        "sonDuzenleme": iso_an(dosya_zamani(&yol)),
    }))
}

fn walkdir(klasor: &Path) -> Vec<PathBuf> {
    let mut sonuc = Vec::new();
    let Ok(kayitlar) = fs::read_dir(klasor) else {
        return sonuc;
    };
    for kayit in kayitlar.flatten() {
        let yol = kayit.path();
        let ad = kayit.file_name().to_string_lossy().to_string();
        if ad.starts_with('.') || ad == GECMIS {
            continue;
        }
        if yol.is_dir() {
            sonuc.extend(walkdir(&yol));
        } else {
            sonuc.push(yol);
        }
    }
    sonuc
}

pub fn dosyalar(id: &str) -> Value {
    let klasor = agac::sayfa_klasoru(id);
    let mut satirlar = Vec::new();
    for yol in walkdir(&klasor) {
        let Ok(goreli_yol) = yol.strip_prefix(&klasor) else {
            continue;
        };
        let ad = yol.file_name().unwrap_or_default().to_string_lossy().to_string();
        if ad == ICERIK {
            continue;
        }
        let uzanti = yol
            .extension()
            .and_then(|e| e.to_str())
            .unwrap_or("")
            .to_lowercase();
        let tur = if matches!(
            uzanti.as_str(),
            "png" | "jpg" | "jpeg" | "gif" | "webp" | "bmp" | "svg" | "avif"
        ) {
            "gorsel"
        } else if matches!(
            uzanti.as_str(),
            "py" | "js" | "ts" | "swift" | "go" | "rs" | "html" | "css" | "json" | "sh" | "ps1"
        ) {
            "kod"
        } else if matches!(uzanti.as_str(), "md" | "txt") {
            "metin"
        } else {
            "dosya"
        };
        let boyut = fs::metadata(&yol).map(|m| m.len()).unwrap_or(0);
        satirlar.push(json!({
            "ad": ad,
            "yol": posix(goreli_yol),
            "boyut": boyut,
            "tur": tur,
            "url": format!("http://nd.dosya/{}", super::url_kodla(&goreli(&yol))),
        }));
    }
    satirlar.sort_by(|a, b| {
        a.get("yol")
            .and_then(Value::as_str)
            .unwrap_or("")
            .to_lowercase()
            .cmp(&b.get("yol").and_then(Value::as_str).unwrap_or("").to_lowercase())
    });
    Value::Array(satirlar)
}

pub fn okuma_metni(id: &str) -> String {
    fs::read_to_string(tam(id)).unwrap_or_default()
}

// ---------------------------------------------------------------------------
// Kaydetme
// ---------------------------------------------------------------------------

pub fn kaydet(
    id: &str,
    govde: &str,
    ustbilgi: Option<&Value>,
    otomatik_ad: bool,
) -> Result<Value, String> {
    let yol = tam(id);
    if agac::sayfa_bul(id).is_none() || !yol.exists() {
        return Err("Sayfa bulunamadı.".into());
    }
    let mevcut = fs::read_to_string(&yol).map_err(|e| e.to_string())?;
    let (ham, _eski_govde, alanlar) = ustbilgi_ayir(&mevcut);
    let mut yeni_alanlar: BTreeMap<String, String> = alanlar.clone();
    if let Some(Value::Object(map)) = ustbilgi {
        for anahtar in ["genislik", "yazi"] {
            if let Some(v) = map.get(anahtar).and_then(Value::as_str) {
                if v.is_empty() {
                    yeni_alanlar.remove(anahtar);
                } else {
                    yeni_alanlar.insert(anahtar.to_string(), v.to_string());
                }
            }
        }
    }
    let yeni_ust = ustbilgi_birlestir(&ham, &yeni_alanlar);
    let yeni = format!("{}{}", yeni_ust, govde);

    // Dışarıdan değişiklik denetimi (#72): disk son bilinen sürümden farklıysa.
    let bilinen = super::bilinen_oku(id).unwrap_or_else(|| mevcut.clone());
    let disarida_degisti = mevcut != bilinen;
    let kullanici_degistirdi = yeni != bilinen;

    // Kullanıcı düzenlemedi ama dosya dışarıda değişti: diski ezme, sadece yenile.
    if disarida_degisti && !kullanici_degistirdi {
        super::bilinen_yaz(id, &mevcut);
        return Ok(json!({
            "id": id,
            "ad": agac::sayfa_bul(id).map(|d| d.ad).unwrap_or_default(),
            "mtime": dosya_zamani(&yol),
            "degisti": false,
            "disaridaDegisti": true,
        }));
    }

    // İki taraf da değişti: dış sürümü önce geçmişe yedekle (aralıksız), sonra yaz.
    let dis_yedeklendi = if disarida_degisti && kullanici_degistirdi {
        super::gecmis::kaydet_hemen(id, &mevcut);
        // Yedeklemenin gerçekten yazıldığını doğrula (son sürüm dış içerik olmalı).
        let son = super::gecmis::listele(id).into_iter().next();
        let son_icerik = son
            .and_then(|v| v.get("id").and_then(|x| x.as_str()).map(|s| s.to_string()))
            .and_then(|ad| super::gecmis::oku(id, &ad).ok());
        if son_icerik.as_deref() != Some(mevcut.as_str()) {
            // Yedek doğrulanamadı; diski ezme.
            return Err("Dosya dışarıda değişti ve dış sürüm geçmişe yedeklenemedi; üzerine yazılmadı.".into());
        }
        true
    } else {
        false
    };

    let yazilacak = yeni.clone();
    let degisti = yazilacak != mevcut;
    if degisti {
        // Kendi önceki bilinen sürümümüzü geçmişe al (dış yedek yapıldıysa atla).
        if !dis_yedeklendi {
            super::gecmis::kaydet(id, &bilinen);
        }
        atomik_yaz(&yol, &yazilacak).map_err(|e| e.to_string())?;
        super::bilinen_yaz(id, &yazilacak);
    } else {
        // İçerik diskle aynı; bilinen'i güncelle.
        super::bilinen_yaz(id, &mevcut);
    }
    let mut yeni_id = id.to_string();
    if otomatik_ad {
        if let Some(dugum) = agac::sayfa_bul(id) {
            if dugum.ad.starts_with("Yeni Sayfa") || dugum.ad == "Adsız" {
                let baslik = ilk_baslik(govde);
                if !baslik.is_empty() && sayfa_adi_gecerli(&baslik) && baslik != dugum.ad {
                    if let Ok(y) = yeniden_adlandir(id, &baslik) {
                        yeni_id = y;
                        // yeniden_adlandir bilinen_tasi yapacak
                    }
                }
            }
        }
    }
    if yeni_id == id && degisti {
        // bilinen zaten güncellendi
    }
    son_acilan_ekle(&yeni_id);
    let dugum = agac::sayfa_bul(&yeni_id);
    Ok(json!({
        "id": yeni_id,
        "ad": dugum.map(|d| d.ad).unwrap_or_default(),
        "mtime": dosya_zamani(&tam(&yeni_id)),
        "degisti": degisti,
        "disaridaDegisti": disarida_degisti,
        "disYedeklendi": dis_yedeklendi,
    }))
}

// ---------------------------------------------------------------------------
// Oluşturma
// ---------------------------------------------------------------------------

pub fn olustur(ust_klasor: Option<&str>, ad: &str, markdown: &str) -> Result<Value, String> {
    let kok = notlar_klasoru();
    let hedef = match ust_klasor {
        Some(k) if !k.is_empty() => kok.join(k.replace('/', std::path::MAIN_SEPARATOR_STR)),
        _ => kok,
    };
    fs::create_dir_all(&hedef).map_err(|e| e.to_string())?;
    let klasor = benzersiz_klasor(&hedef, ad);
    fs::create_dir_all(&klasor).map_err(|e| e.to_string())?;
    let govde = if markdown.trim().is_empty() {
        format!("# {}\n\n", klasor.file_name().unwrap_or_default().to_string_lossy())
    } else {
        format!("{}\n", markdown.trim_matches('\n'))
    };
    atomik_yaz(&klasor.join(ICERIK), &govde).map_err(|e| e.to_string())?;
    let id = format!("{}/{}", goreli(&klasor), ICERIK);
    son_acilan_ekle(&id);
    sayfa_json(&id)
}

// ---------------------------------------------------------------------------
// Silme
// ---------------------------------------------------------------------------

pub fn sil(id: &str) -> Result<(), String> {
    let dugum = agac::sayfa_bul(id).ok_or_else(|| "Sayfa bulunamadı.".to_string())?;
    let yol = tam(id);
    let eski_duzen = yol.file_name().map(|f| f != ICERIK).unwrap_or(false);
    let klasor_yolu = if eski_duzen {
        agac::sayfa_klasoru(id)
    } else {
        yol.parent().unwrap_or(Path::new("")).to_path_buf()
    };
    let dosya = yol
        .file_name()
        .map(|f| f.to_string_lossy().to_string())
        .unwrap_or_default();
    super::cop::tasi(id, &dugum.ad, &klasor_yolu, eski_duzen, &dosya)?;
    super::bilinen_sil(id);
    let ust = klasor_yolu
        .parent()
        .map(Path::to_path_buf)
        .unwrap_or_else(notlar_klasoru);
    agac::sira_duzenle(&ust, &dugum.ad, None);
    ayar_nesne_guncelle(|map| {
        for anahtar in ["sonAcilanSayfalar", "favoriSayfalar"] {
            if let Some(Value::Array(liste)) = map.get_mut(anahtar) {
                let onek = format!("{}/", dugum.klasor);
                liste.retain(|x| {
                    x.as_str()
                        .map(|s| s != dugum.klasor && !s.starts_with(&onek))
                        .unwrap_or(true)
                });
            }
        }
    });
    Ok(())
}

// ---------------------------------------------------------------------------
// Yeniden adlandırma
// ---------------------------------------------------------------------------

pub fn yeniden_adlandir(id: &str, yeni_ad: &str) -> Result<String, String> {
    if !sayfa_adi_gecerli(yeni_ad) {
        return Err("Sayfa adı boş olamaz; noktayla başlayamaz, / veya : içeremez.".into());
    }
    let dugum = agac::sayfa_bul(id).ok_or_else(|| "Sayfa bulunamadı.".to_string())?;
    let yol = tam(id);
    let eski_duzen = yol.file_name().map(|f| f != ICERIK).unwrap_or(false);
    let eski_ad = dugum.ad.clone();
    let eski_klasor = dugum.klasor.clone();
    let yeni_gosterim;
    let mut yeni_id;

    if !eski_duzen {
        let kaynak = yol.parent().ok_or("Sayfa klasörü yok.")?.to_path_buf();
        let ust = kaynak.parent().ok_or("Üst klasör yok.")?.to_path_buf();
        let hedef = benzersiz_klasor(&ust, yeni_ad);
        fs::rename(&kaynak, &hedef).map_err(|e| e.to_string())?;
        yeni_gosterim = hedef.file_name().and_then(|f| f.to_str()).unwrap_or(yeni_ad).to_string();
        yeni_id = format!("{}/{}", goreli(&hedef), ICERIK);
        agac::sira_duzenle(&ust, &eski_ad, hedef.file_name().and_then(|f| f.to_str()));
    } else {
        let ust = yol.parent().ok_or("Üst klasör yok.")?.to_path_buf();
        let mut hedef = ust.join(format!("{}.md", guvenli_ad(yeni_ad)));
        let govde = hedef.file_stem().map(|s| s.to_string_lossy().to_string()).unwrap_or_default();
        let mut sayac = 2;
        while hedef.exists() {
            hedef = ust.join(format!("{govde} ({sayac}).md"));
            sayac += 1;
        }
        fs::rename(&yol, &hedef).map_err(|e| e.to_string())?;
        let eski_alt = ust.join(&eski_ad);
        let yeni_alt = ust.join(hedef.file_stem().map(|s| s.to_string_lossy().to_string()).unwrap_or_default());
        if eski_alt.is_dir() && !yeni_alt.exists() {
            let _ = fs::rename(&eski_alt, &yeni_alt);
        }
        yeni_gosterim = hedef.file_stem().map(|s| s.to_string_lossy().to_string()).unwrap_or_else(|| yeni_ad.to_string());
        // Eski düzende görseller `Ad/Görseller` alt klasöründedir; anlık görüntü
        // yeniden çizilince kırılmaması için Markdown yolunu da yenileriz.
        gorsel_yollari_yeniden_yaz(&hedef, &eski_ad, &yeni_gosterim);
        yeni_id = goreli(&hedef);
        agac::sira_duzenle(&ust, &eski_ad, hedef.file_stem().and_then(|f| f.to_str()));
    }

    let yeni_klasor = agac::goreli_klasor(&yeni_id);
    baglantilari_yeniden_yaz(&eski_ad, &yeni_gosterim, &eski_klasor, &yeni_klasor);
    son_yol_guncelle(id, &yeni_id);
    if yeni_id.is_empty() {
        yeni_id = id.to_string();
    }
    Ok(yeni_id)
}

// ---------------------------------------------------------------------------
// Taşıma / sıralama / sabitleme
// ---------------------------------------------------------------------------

pub fn tasi(id: &str, hedef_klasor: Option<&str>, onceki_id: Option<&str>) -> Result<String, String> {
    let dugum = agac::sayfa_bul(id).ok_or_else(|| "Sayfa bulunamadı.".to_string())?;
    let yol = tam(id);
    let kok = notlar_klasoru();
    let hedef = match hedef_klasor {
        Some(k) if !k.is_empty() => kok.join(k.replace('/', std::path::MAIN_SEPARATOR_STR)),
        _ => kok.clone(),
    };
    fs::create_dir_all(&hedef).map_err(|e| e.to_string())?;
    let eski_duzen = yol.file_name().map(|f| f != ICERIK).unwrap_or(false);
    let eski_klasor_yolu = yol.parent().unwrap_or(Path::new("")).to_path_buf();
    if eski_duzen {
        // Eski düzende yalnızca `Ad.md` ve kendi `Ad/` eki taşınır; kardeş
        // notlar asla başka bir sayfanın klasörüne sürüklenmemelidir.
        if eski_klasor_yolu == hedef {
            sirala(&hedef, &dugum.ad, onceki_id);
            return Ok(id.to_string());
        }
        let hedef_klasor_yolu = benzersiz_klasor(&hedef, &dugum.ad);
        fs::create_dir_all(&hedef_klasor_yolu).map_err(|e| e.to_string())?;
        let dosya_adi = yol.file_name().map(|f| f.to_string_lossy().to_string()).unwrap_or_default();
        let yeni_dosya = hedef_klasor_yolu.join(&dosya_adi);
        fs::rename(&yol, &yeni_dosya).map_err(|e| e.to_string())?;
        let eski_alt = eski_klasor_yolu.join(&dugum.ad);
        if eski_alt.is_dir() {
            let yeni_alt = hedef_klasor_yolu.join(&dugum.ad);
            if !yeni_alt.exists() {
                fs::rename(&eski_alt, &yeni_alt).map_err(|e| e.to_string())?;
            }
        }
        agac::sira_duzenle(&eski_klasor_yolu, &dugum.ad, None);
        let yeni_id = goreli(&yeni_dosya);
        let eski_klasor = agac::goreli_klasor(id);
        let yeni_klasor = agac::goreli_klasor(&yeni_id);
        baglantilari_yeniden_yaz(&dugum.ad, &dugum.ad, &eski_klasor, &yeni_klasor);
        son_yol_guncelle(id, &yeni_id);
        son_acilan_ekle(&yeni_id);
        return Ok(yeni_id);
    }
    if eski_klasor_yolu == hedef {
        sirala(&hedef, &dugum.ad, onceki_id);
        return Ok(id.to_string());
    }
    if hedef.starts_with(&eski_klasor_yolu) {
        return Err("Sayfa kendi altına taşınamaz.".into());
    }
    let hedef_klasor_yolu = benzersiz_klasor(&hedef, &dugum.ad);
    fs::rename(&eski_klasor_yolu, &hedef_klasor_yolu).map_err(|e| e.to_string())?;
    let eski_ust = eski_klasor_yolu.parent().map(Path::to_path_buf).unwrap_or_else(notlar_klasoru);
    agac::sira_duzenle(&eski_ust, &dugum.ad, None);
    let yeni_id = format!("{}/{}", goreli(&hedef_klasor_yolu), ICERIK);
    let eski_klasor = agac::goreli_klasor(id);
    let yeni_klasor = agac::goreli_klasor(&yeni_id);
    baglantilari_yeniden_yaz(&dugum.ad, &dugum.ad, &eski_klasor, &yeni_klasor);
    son_yol_guncelle(id, &yeni_id);
    son_acilan_ekle(&yeni_id);
    // Farklı klasöre taşırken de bırakma konumunu (önceki satırı) koru.
    // Sıra kaydı taşınan sayfanın kendi klasörüne değil, hedef klasöre yazılır.
    sirala(&hedef, &dugum.ad, onceki_id);
    Ok(yeni_id)
}

fn sirala(klasor: &Path, ad: &str, onceki_id: Option<&str>) {
    let goreli_yol = goreli(klasor);
    let cocuklar = agac::tara(klasor, &goreli_yol);
    let mut adlar: Vec<String> = cocuklar
        .iter()
        .filter(|d| d.ad != ad)
        .map(|d| d.ad.clone())
        .collect();
    let onceki_ad = onceki_id.and_then(|ham| {
        if let Some(klasor_adi) = ham.strip_prefix("klasor:") {
            cocuklar
                .iter()
                .find(|d| d.klasor == klasor_adi)
                .map(|d| d.ad.clone())
        } else {
            agac::sayfa_bul(ham).map(|d| d.ad)
        }
    }).filter(|a| adlar.contains(a));
    match onceki_ad {
        Some(onceki) => {
            let konum = adlar.iter().position(|a| *a == onceki).unwrap_or(0) + 1;
            adlar.insert(konum, ad.to_string());
        }
        None => adlar.insert(0, ad.to_string()),
    }
    let sabitler: Vec<String> = cocuklar
        .iter()
        .filter(|d| d.sabit && d.ad != ad)
        .map(|d| d.ad.clone())
        .collect();
    let yeni_sabitler: Vec<String> = adlar
        .iter()
        .filter(|a| {
            sabitler.contains(a)
                || ((*a).as_str() == ad
                    && cocuklar.iter().any(|d| d.ad.as_str() == a.as_str() && d.sabit))
        })
        .cloned()
        .collect();
    let yeni_sira: Vec<String> = adlar
        .iter()
        .filter(|a| !yeni_sabitler.contains(a))
        .cloned()
        .collect();
    agac::sira_yaz(klasor, &yeni_sabitler, &yeni_sira);
}

pub fn sabitle(id: &str) -> Result<(), String> {
    let dugum = agac::sayfa_bul(id).ok_or_else(|| "Sayfa bulunamadı.".to_string())?;
    let klasor = agac::sayfa_klasoru(id)
        .parent()
        .map(Path::to_path_buf)
        .unwrap_or_else(notlar_klasoru);
    let cocuklar = agac::tara(&klasor, &goreli(&klasor));
    let sabitler: Vec<String> = cocuklar
        .iter()
        .filter(|d| d.sabit && d.ad != dugum.ad)
        .map(|d| d.ad.clone())
        .collect();
    let digerleri: Vec<String> = cocuklar
        .iter()
        .filter(|d| !d.sabit && d.ad != dugum.ad)
        .map(|d| d.ad.clone())
        .collect();
    if dugum.sabit {
        let mut sira = vec![dugum.ad.clone()];
        sira.extend(digerleri);
        agac::sira_yaz(&klasor, &sabitler, &sira);
    } else {
        let mut yeni_sabitler = sabitler;
        yeni_sabitler.push(dugum.ad.clone());
        agac::sira_yaz(&klasor, &yeni_sabitler, &digerleri);
    }
    Ok(())
}

/// Eski `Ad.md` sayfasını `Ad/index.md` klasörüne dönüştürür.
pub fn klasore_donustur(id: &str) -> Result<String, String> {
    let yol = tam(id);
    if yol.file_name().map(|f| f == ICERIK).unwrap_or(false) {
        return Ok(id.to_string());
    }
    let dugum = agac::sayfa_bul(id).ok_or_else(|| "Sayfa bulunamadı.".to_string())?;
    let ust = yol.parent().ok_or("Üst klasör yok.")?.to_path_buf();
    let hedef = benzersiz_klasor(&ust, &dugum.ad);
    fs::create_dir_all(&hedef).map_err(|e| e.to_string())?;
    fs::rename(&yol, hedef.join(ICERIK)).map_err(|e| e.to_string())?;
    let eski_alt = ust.join(&dugum.ad);
    if eski_alt.is_dir() {
        if let Ok(kayitlar) = fs::read_dir(&eski_alt) {
            for kayit in kayitlar.flatten() {
                let hedef_yol = hedef.join(kayit.file_name());
                if !hedef_yol.exists() {
                    let _ = fs::rename(kayit.path(), hedef_yol);
                }
            }
        }
        let _ = fs::remove_dir(&eski_alt);
    }
    let yeni_id = format!("{}/{}", goreli(&hedef), ICERIK);
    son_yol_guncelle(id, &yeni_id);
    Ok(yeni_id)
}

// ---------------------------------------------------------------------------
// Bağlantılar
// ---------------------------------------------------------------------------

pub fn baglantilari_yeniden_yaz(eski_ad: &str, yeni_ad: &str, eski_yol: &str, yeni_yol: &str) {
    let mut hedefler: Vec<(String, String)> = Vec::new();
    for (eski, yeni) in [(eski_ad, yeni_ad), (eski_yol, yeni_yol)] {
        if eski.is_empty() || yeni.is_empty() || eski == yeni {
            continue;
        }
        let cift = (eski.to_string(), yeni.to_string());
        if !hedefler.contains(&cift) {
            hedefler.push(cift);
        }
    }
    for sayfa in agac::tum_sayfalar() {
        let Some(sayfa_id) = sayfa.id.clone() else { continue };
        let yol = tam(&sayfa_id);
        let Ok(metin) = fs::read_to_string(&yol) else {
            continue;
        };
        let mut yeni = String::with_capacity(metin.len());
        let mut fenced = false;
        for satir in metin.split_inclusive('\n') {
            let govde = satir.trim_end_matches(['\r', '\n']);
            if govde.trim_start().starts_with("```") {
                fenced = !fenced;
                yeni.push_str(satir);
                continue;
            }
            if fenced {
                yeni.push_str(satir);
                continue;
            }
            // Satır içi `code` parçaları da örnektir; yalnızca düz metinde değiştir.
            let parcalar: Vec<&str> = govde.split('`').collect();
            for (indeks, parca) in parcalar.iter().enumerate() {
                if indeks > 0 {
                    yeni.push('`');
                }
                if indeks % 2 == 0 {
                    let mut duz = (*parca).to_string();
                    for (eski, hedef) in &hedefler {
                        duz = duz.replace(&format!("[[{eski}]]"), &format!("[[{hedef}]]"));
                        duz = duz.replace(&format!("[[{eski}|"), &format!("[[{hedef}|"));
                    }
                    yeni.push_str(&duz);
                } else {
                    yeni.push_str(parca);
                }
            }
            yeni.push_str(&satir[govde.len()..]);
        }
        if yeni != metin {
            let _ = atomik_yaz(&yol, &yeni);
        }
    }
}

/// Eski `Ad.md` düzeninde görsel yolları `Ad/Görseller/...` biçimindedir.
/// Sayfa adı değişince bu öneki de taşır; modern düzende yol sayfa içine görelidir.
fn gorsel_yollari_yeniden_yaz(dosya: &Path, eski_ad: &str, yeni_ad: &str) {
    if eski_ad.is_empty() || eski_ad == yeni_ad {
        return;
    }
    let Ok(metin) = fs::read_to_string(dosya) else { return };
    let eski_onek = format!("{eski_ad}/{GORSELLER}/");
    let yeni_onek = format!("{yeni_ad}/{GORSELLER}/");
    let yeni = metin.replace(&eski_onek, &yeni_onek);
    if yeni != metin {
        let _ = atomik_yaz(dosya, &yeni);
    }
}

pub fn geri_baglantilar(id: &str) -> Value {
    let Some(dugum) = agac::sayfa_bul(id) else {
        return Value::Array(vec![]);
    };
    let hedefler = [dugum.ad.clone(), dugum.klasor.clone()];
    let mut sonuc = Vec::new();
    for sayfa in agac::tum_sayfalar() {
        let Some(sayfa_id) = sayfa.id.clone() else { continue };
        if sayfa_id == id {
            continue;
        }
        let metin = fs::read_to_string(tam(&sayfa_id)).unwrap_or_default();
        if hedefler.iter().any(|h| {
            !h.is_empty()
                && (metin.contains(&format!("[[{h}]]")) || metin.contains(&format!("[[{h}|")))
        }) {
            sonuc.push(json!({ "id": sayfa_id, "ad": sayfa.ad, "yol": sayfa.klasor }));
        }
    }
    Value::Array(sonuc)
}

// ---------------------------------------------------------------------------
// Ayarlarda yol takibi
// ---------------------------------------------------------------------------

pub fn son_acilan_ekle(id: &str) {
    ayar_nesne_guncelle(|map| {
        let mut liste: Vec<String> = map
            .get("sonAcilanSayfalar")
            .and_then(Value::as_array)
            .map(|a| a.iter().filter_map(Value::as_str).map(str::to_string).collect())
            .unwrap_or_default();
        liste.retain(|x| x != id);
        liste.insert(0, id.to_string());
        liste.truncate(50);
        map.insert(
            "sonAcilanSayfalar".into(),
            Value::Array(liste.into_iter().map(Value::String).collect()),
        );
        if let Some(Value::Object(tarihler)) = map.get_mut("sonAcilmaTarihleri") {
            tarihler.insert(id.to_string(), json!(simdi_ms()));
        }
        map.insert("sonNotYolu".into(), Value::String(id.to_string()));
    });
}

pub fn son_yol_guncelle(eski: &str, yeni: &str) {
    super::bilinen_tasi(eski, yeni);
    let eski = eski.trim_end_matches('/');
    let yeni = yeni.trim_end_matches('/');
    // Klasör adı değiştiğinde alt sayfaların kimlikleri de değişir; yalnızca
    // taşınan sayfanın kendisini değil aynı öneki taşıyan tüm kayıtları yenile.
    let eski_klasor = eski.rsplit_once('/').map(|(k, _)| k).unwrap_or("");
    let yeni_klasor = yeni.rsplit_once('/').map(|(k, _)| k).unwrap_or("");
    let eski_onek = if eski_klasor.is_empty() {
        String::new()
    } else {
        format!("{eski_klasor}/")
    };
    let yeni_onek = if yeni_klasor.is_empty() {
        String::new()
    } else {
        format!("{yeni_klasor}/")
    };
    let guncelle = |deger: &str| -> Option<String> {
        if deger == eski {
            Some(yeni.to_string())
        } else if !eski_onek.is_empty() && deger.starts_with(&eski_onek) {
            Some(format!("{yeni_onek}{}", &deger[eski_onek.len()..]))
        } else {
            None
        }
    };
    ayar_nesne_guncelle(|map| {
        for anahtar in ["sonAcilanSayfalar", "favoriSayfalar"] {
            if let Some(Value::Array(liste)) = map.get_mut(anahtar) {
                for oge in liste.iter_mut() {
                    if let Some(yol) = oge.as_str().and_then(guncelle) {
                        *oge = Value::String(yol);
                    }
                }
            }
        }
        if let Some(Value::Object(tarihler)) = map.get_mut("sonAcilmaTarihleri") {
            let eski_tarihler = std::mem::take(tarihler);
            for (id, deger) in eski_tarihler {
                tarihler.insert(guncelle(&id).unwrap_or(id), deger);
            }
        }
        if let Some(yol) = map.get("sonNotYolu").and_then(Value::as_str).and_then(guncelle) {
            map.insert("sonNotYolu".into(), Value::String(yol));
        }
    });
}

pub fn son_acilanlar(sinir: usize) -> Value {
    let ayarlar = ayarlari_yukle();
    let tarihler = ayarlar.get("sonAcilmaTarihleri").cloned().unwrap_or(json!({}));
    let liste: Vec<String> = ayarlar
        .get("sonAcilanSayfalar")
        .and_then(Value::as_array)
        .map(|a| a.iter().filter_map(Value::as_str).map(str::to_string).collect())
        .unwrap_or_default();
    let mut sonuc = Vec::new();
    for id in liste {
        let Some(dugum) = agac::sayfa_bul(&id) else {
            continue;
        };
        let tarih = tarihler.get(&id).and_then(Value::as_f64);
        sonuc.push(json!({
            "id": id,
            "ad": dugum.ad,
            "yol": dugum.klasor,
            "tarih": tarih,
        }));
        if sonuc.len() >= sinir {
            break;
        }
    }
    Value::Array(sonuc)
}

pub fn favoriler() -> Vec<String> {
    ayarlari_yukle()
        .get("favoriSayfalar")
        .and_then(Value::as_array)
        .map(|a| a.iter().filter_map(Value::as_str).map(str::to_string).collect())
        .unwrap_or_default()
}

pub fn mentesele(id: &str) {
    ayar_nesne_guncelle(|map| {
        if let Some(Value::Array(liste)) = map.get_mut("favoriSayfalar") {
            if !liste.iter().any(|x| x.as_str() == Some(id)) {
                liste.push(Value::String(id.to_string()));
            }
        }
    });
}

pub fn menteseden_cikar(id: &str) {
    ayar_nesne_guncelle(|map| {
        if let Some(Value::Array(liste)) = map.get_mut("favoriSayfalar") {
            liste.retain(|x| x.as_str() != Some(id));
        }
    });
}

// ---------------------------------------------------------------------------
// Görseller
// ---------------------------------------------------------------------------

fn base64_coz(metin: &str) -> Option<Vec<u8>> {
    fn deger(c: u8) -> Option<u8> {
        match c {
            b'A'..=b'Z' => Some(c - b'A'),
            b'a'..=b'z' => Some(c - b'a' + 26),
            b'0'..=b'9' => Some(c - b'0' + 52),
            b'+' => Some(62),
            b'/' => Some(63),
            _ => None,
        }
    }
    let temiz: Vec<u8> = metin.bytes().filter(|b| !b"\r\n\t ".contains(b)).collect();
    let mut sonuc = Vec::with_capacity(temiz.len() * 3 / 4);
    let mut tampon = 0u32;
    let mut bit = 0;
    for b in temiz {
        if b == b'=' {
            break;
        }
        let d = deger(b)?;
        tampon = (tampon << 6) | d as u32;
        bit += 6;
        if bit >= 8 {
            bit -= 8;
            sonuc.push(((tampon >> bit) & 0xFF) as u8);
        }
    }
    Some(sonuc)
}

fn base64_kodla(baytlar: &[u8]) -> String {
    const TABLO: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut cikti = String::with_capacity((baytlar.len() + 2) / 3 * 4);
    for parca in baytlar.chunks(3) {
        let u = ((parca[0] as u32) << 16)
            | ((parca.get(1).copied().unwrap_or(0) as u32) << 8)
            | parca.get(2).copied().unwrap_or(0) as u32;
        cikti.push(TABLO[((u >> 18) & 63) as usize] as char);
        cikti.push(TABLO[((u >> 12) & 63) as usize] as char);
        cikti.push(if parca.len() > 1 { TABLO[((u >> 6) & 63) as usize] as char } else { '=' });
        cikti.push(if parca.len() > 2 { TABLO[(u & 63) as usize] as char } else { '=' });
    }
    cikti
}

/// Dışa aktarılan HTML'in bağımsız açılabilmesi için görseli veri URL'sine çevirir.
pub fn gorsel_oku(yol: &str) -> Result<Value, String> {
    let uzanti = Path::new(yol)
        .extension()
        .and_then(|e| e.to_str())
        .unwrap_or("")
        .to_lowercase();
    let tur = match uzanti.as_str() {
        "png" => "png",
        "jpg" | "jpeg" => "jpeg",
        "gif" => "gif",
        "webp" => "webp",
        "bmp" => "bmp",
        "svg" => "svg+xml",
        "avif" => "avif",
        _ => return Err("Desteklenmeyen görsel türü.".into()),
    };
    let baytlar = fs::read(super::tam(yol)).map_err(|e| e.to_string())?;
    Ok(json!({ "veriUrl": format!("data:image/{tur};base64,{}", base64_kodla(&baytlar)) }))
}

pub fn gorsel_kaydet(id: &str, veri_url: &str, ad: &str, bolum: &str) -> Result<Value, String> {
    let Some(parca) = veri_url.strip_prefix("data:image/") else {
        return Err("Geçersiz görsel verisi.".into());
    };
    let Some((tur, veri)) = parca.split_once(";base64,") else {
        return Err("Geçersiz görsel verisi.".into());
    };
    let tur = match tur.to_lowercase().as_str() {
        "jpeg" | "jpg" => "jpg",
        "png" => "png",
        "gif" => "gif",
        "webp" => "webp",
        "bmp" => "bmp",
        "svg" | "svg+xml" => "svg",
        "avif" => "avif",
        _ => return Err("Desteklenmeyen görsel türü.".into()),
    };
    let baytlar = base64_coz(veri).ok_or("Görsel çözülemedi.")?;
    let sayfa_klasoru = agac::sayfa_klasoru(id);
    let dosya_yolu = tam(id);
    let klasor = if dosya_yolu.file_name().map(|f| f == ICERIK).unwrap_or(false) {
        sayfa_klasoru.join(GORSELLER)
    } else {
        // Eski `Ad.md` düzeninde ekler `Ad/Görseller` altında tutulur; aynı
        // klasördeki diğer notlarla paylaşılmaması için dosya adı öneki kullanılır.
        let govde = dosya_yolu
            .file_stem()
            .map(|s| s.to_string_lossy().to_string())
            .unwrap_or_default();
        sayfa_klasoru.join(govde).join(GORSELLER)
    };
    fs::create_dir_all(&klasor).map_err(|e| e.to_string())?;
    let taban = {
        let s = if ad.is_empty() { bolum } else { ad };
        let s = Path::new(s)
            .file_stem()
            .map(|x| x.to_string_lossy().to_string())
            .unwrap_or_default();
        let s = guvenli_ad(&s);
        if s.is_empty() {
            "Görsel".to_string()
        } else {
            s
        }
    };
    let mut hedef = klasor.join(format!("{taban}.{tur}"));
    let mut sayac = 2;
    while hedef.exists() {
        hedef = klasor.join(format!("{taban}-{sayac}.{tur}"));
        sayac += 1;
    }
    atomik_yaz_bayt(&hedef, &baytlar).map_err(|e| e.to_string())?;
    let goreli_yol = hedef
        .strip_prefix(&sayfa_klasoru)
        .map(posix)
        .unwrap_or_default();
    Ok(json!({
        "yol": goreli_yol,
        "ad": hedef.file_name().map(|f| f.to_string_lossy().to_string()).unwrap_or_default(),
        "url": format!("http://nd.dosya/{}", super::url_kodla(&goreli(&hedef))),
    }))
}

// ---------------------------------------------------------------------------
// İlk kurulum
// ---------------------------------------------------------------------------

pub fn ilk_kurulum() {
    let kok = notlar_klasoru();
    let Ok(kayitlar) = fs::read_dir(&kok) else {
        return;
    };
    let gorunen_var = kayitlar
        .flatten()
        .any(|k| !k.file_name().to_string_lossy().starts_with('.'));
    if gorunen_var {
        return;
    }
    let klasor = kok.join(BASLANGIC_KILAVUZ);
    if klasor.exists() {
        return;
    }
    let govde = include_str!("../../assets/kilavuz.md");
    if fs::create_dir_all(&klasor).is_ok() {
        let _ = atomik_yaz(&klasor.join(ICERIK), govde);
    }
}

// ---------------------------------------------------------------------------
// Dışa aktarma
// ---------------------------------------------------------------------------

pub fn kaydet_dosya(
    icerik: &str,
    on_ad: &str,
    uzanti: &str,
    gorseller: &[(String, String)],
) -> Result<String, String> {
    // Görsel testte dosya diyaloğu beklenemez; çıktı not köküne yazılır.
    let (klasor, yol) = if std::env::var_os("NOTDEFTERI_TEST").is_some() {
        let klasor = notlar_klasoru().join("_disa_aktarim");
        fs::create_dir_all(&klasor).map_err(|e| e.to_string())?;
        let ad = if on_ad.is_empty() {
            format!("disa.{uzanti}")
        } else {
            // JS tarafı uzantıyı zaten ekliyor; test modunda ikinci kez ekleme.
            let son_ek = format!(".{uzanti}");
            if on_ad.to_lowercase().ends_with(&son_ek.to_lowercase()) {
                on_ad.to_string()
            } else {
                format!("{on_ad}.{uzanti}")
            }
        };
        let dosya = klasor.join(ad);
        (klasor, dosya)
    } else {
        let dosya = rfd::FileDialog::new()
            .set_file_name(on_ad)
            .add_filter(uzanti.to_uppercase(), &[uzanti])
            .save_file()
            .ok_or_else(|| "iptal".to_string())?;
        let klasor = dosya
            .parent()
            .map(Path::to_path_buf)
            .ok_or_else(|| "Hedef klasör belirlenemedi.".to_string())?;
        (klasor, dosya)
    };

    // macOS `MarkdownDisaAktar`: görseller dışa aktarılan dosyanın yanındaki
    // `Görseller/` klasörüne kopyalanır; Markdown içindeki göreli yollar böylece
    // dışarıda da açılır. Aynı adlı ama farklı içerikli dosya üstüne yazılmaz.
    let kok = notlar_klasoru();
    for (goreli_yol, kaynak) in gorseller {
        let kaynak_yol = tam(kaynak);
        if !kaynak_yol.starts_with(&kok) {
            return Err("Görsel kaynağı not kökünün dışında.".into());
        }
        let baytlar = fs::read(&kaynak_yol).map_err(|e| e.to_string())?;
        let temiz = tam(goreli_yol);
        let Some(parca) = temiz.strip_prefix(&kok).ok() else {
            continue;
        };
        if parca.as_os_str().is_empty() {
            continue;
        }
        let hedef = klasor.join(parca);
        if !hedef.starts_with(&klasor) {
            return Err("Görsel hedefi dışa aktarma klasörünün dışında.".into());
        }
        if let Ok(mevcut) = fs::read(&hedef) {
            if mevcut != baytlar {
                return Err(format!(
                    "{} zaten farklı bir görsel içeriyor.",
                    posix(parca)
                ));
            }
            continue;
        }
        atomik_yaz_bayt(&hedef, &baytlar).map_err(|e| e.to_string())?;
    }

    atomik_yaz(&yol, icerik).map_err(|e| e.to_string())?;
    Ok(posix(&yol))
}

pub fn dis_baglanti_ac(url: &str) {
    if !(url.starts_with("http://") || url.starts_with("https://") || url.starts_with("mailto:")) {
        return;
    }
    // explorer.exe URL'yi tek bağımsız değişken olarak ShellExecute ile açar;
    // cmd /C kullanımı URL içindeki &, |, ^ gibi karakterleri kabuk komutu yapardı.
    let _ = std::process::Command::new("explorer").arg(url).spawn();
}

#[allow(dead_code)]
pub fn dugum_ad(dugum: &Dugum) -> String {
    dugum.ad.clone()
}

#[cfg(test)]
mod testler {
    use super::{base64_coz, base64_kodla};

    #[test]
    fn base64_cift_yonlu() {
        for kaynak in [b"".as_slice(), b"a", b"ab", b"abc", b"abc\n"] {
            let kodlu = base64_kodla(kaynak);
            assert_eq!(base64_coz(&kodlu).as_deref(), Some(kaynak));
        }
    }
}
