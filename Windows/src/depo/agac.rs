//! Sayfa ağacı: klasör taraması, sıra kaydı (`.sira.json`), düğüm arama.

use serde_json::{json, Value};
use std::fs;
use std::path::Path;

use super::{dosya_zamani, goreli, notlar_klasoru, posix, ICERIK, SIRA};

#[derive(Clone, Debug)]
pub struct Dugum {
    pub id: Option<String>,
    pub ad: String,
    pub klasor: String,
    pub sayfa: bool,
    pub sabit: bool,
    pub tarih: f64,
    pub cocuklar: Vec<Dugum>,
}

impl Dugum {
    pub fn json(&self) -> Value {
        json!({
            "id": self.id,
            "ad": self.ad,
            "klasor": self.klasor,
            "sayfa": self.sayfa,
            "sabit": self.sabit,
            "tarih": self.tarih,
            "cocuklar": self.cocuklar.iter().map(Dugum::json).collect::<Vec<_>>(),
        })
    }
}

fn sira_oku(klasor: &Path) -> Option<(Vec<String>, Vec<String>)> {
    let metin = fs::read_to_string(klasor.join(SIRA)).ok()?;
    let deger: Value = serde_json::from_str(&metin).ok()?;
    let liste = |anahtar: &str| -> Vec<String> {
        deger
            .get(anahtar)
            .and_then(Value::as_array)
            .map(|a| {
                a.iter()
                    .filter_map(Value::as_str)
                    .map(str::to_string)
                    .collect()
            })
            .unwrap_or_default()
    };
    Some((liste("sabitler"), liste("sira")))
}

pub fn sira_yaz(klasor: &Path, sabitler: &[String], sira: &[String]) {
    let deger = json!({ "sabitler": sabitler, "sira": sira });
    if let Ok(metin) = serde_json::to_string_pretty(&deger) {
        let _ = super::atomik_yaz(&klasor.join(SIRA), &metin);
    }
}

pub fn tara(klasor: &Path, goreli_yol: &str) -> Vec<Dugum> {
    let mut klasorler: Vec<std::path::PathBuf> = Vec::new();
    let mut duz_notlar: Vec<std::path::PathBuf> = Vec::new();
    let Ok(kayitlar) = fs::read_dir(klasor) else {
        return Vec::new();
    };
    for kayit in kayitlar.flatten() {
        let yol = kayit.path();
        let ad = kayit.file_name().to_string_lossy().to_string();
        if ad.starts_with('.') || ad == super::GORSELLER || ad == "ekler" {
            continue;
        }
        if yol.is_dir() {
            klasorler.push(yol);
        } else if ad.to_lowercase().ends_with(".md") && ad.to_lowercase() != ICERIK {
            duz_notlar.push(yol);
        }
    }

    let mut dugumler: Vec<Dugum> = Vec::new();

    let cocuk_yolu = |ad: &str| -> String {
        if goreli_yol.is_empty() {
            ad.to_string()
        } else {
            format!("{goreli_yol}/{ad}")
        }
    };

    for k in klasorler {
        let ad = k
            .file_name()
            .map(|a| a.to_string_lossy().to_string())
            .unwrap_or_default();
        let yol = cocuk_yolu(&ad);
        let cocuklar = tara(&k, &yol);
        if k.join(ICERIK).exists() {
            dugumler.push(Dugum {
                id: Some(format!("{yol}/{ICERIK}")),
                ad,
                klasor: yol,
                sayfa: true,
                sabit: false,
                tarih: dosya_zamani(&k.join(ICERIK)),
                cocuklar,
            });
        } else if !cocuklar.is_empty() {
            dugumler.push(Dugum {
                id: None,
                ad,
                klasor: yol,
                sayfa: false,
                sabit: false,
                tarih: dosya_zamani(&k),
                cocuklar,
            });
        }
    }

    for n in duz_notlar {
        let ad = n
            .file_stem()
            .map(|s| s.to_string_lossy().to_string())
            .unwrap_or_default();
        let yol = cocuk_yolu(&ad);
        let alt = klasor.join(&ad);
        let cocuklar = if alt.is_dir() {
            tara(&alt, &yol)
        } else {
            Vec::new()
        };
        dugumler.push(Dugum {
            id: Some(if goreli_yol.is_empty() {
                n.file_name().unwrap_or_default().to_string_lossy().to_string()
            } else {
                format!("{goreli_yol}/{}", n.file_name().unwrap_or_default().to_string_lossy())
            }),
            ad,
            klasor: yol,
            sayfa: true,
            sabit: false,
            tarih: dosya_zamani(&n),
            cocuklar,
        });
    }

    if let Some((sabitler, sira)) = sira_oku(klasor) {
        let mut kalan = dugumler;
        let mut sirali: Vec<Dugum> = Vec::new();
        let adimlar: Vec<(String, bool)> = sabitler
            .iter()
            .map(|a| (a.clone(), true))
            .chain(sira.iter().map(|a| (a.clone(), false)))
            .collect();
        for (ad, sabit) in adimlar {
            if let Some(i) = kalan.iter().position(|d| d.ad == ad) {
                let mut d = kalan.remove(i);
                d.sabit = sabit;
                sirali.push(d);
            }
        }
        // Kayıtta olmayan düğümler ada göre sonda durur.
        kalan.sort_by(|a, b| a.ad.to_lowercase().cmp(&b.ad.to_lowercase()));
        sirali.extend(kalan);
        dugumler = sirali;
    } else {
        dugumler.sort_by(|a, b| {
            b.tarih
                .partial_cmp(&a.tarih)
                .unwrap_or(std::cmp::Ordering::Equal)
                .then_with(|| a.ad.to_lowercase().cmp(&b.ad.to_lowercase()))
        });
    }

    dugumler
}

pub fn agac() -> Vec<Dugum> {
    tara(&notlar_klasoru(), "")
}

pub fn agac_json() -> Value {
    Value::Array(agac().iter().map(Dugum::json).collect())
}

pub fn tum_sayfalar_ic(dugumler: &[Dugum], sonuc: &mut Vec<Dugum>) {
    for d in dugumler {
        if d.sayfa && d.id.is_some() {
            sonuc.push(d.clone());
        }
        tum_sayfalar_ic(&d.cocuklar, sonuc);
    }
}

pub fn tum_sayfalar() -> Vec<Dugum> {
    let mut sonuc = Vec::new();
    tum_sayfalar_ic(&agac(), &mut sonuc);
    sonuc
}

pub fn sayfa_bul(sayfa_id: &str) -> Option<Dugum> {
    tum_sayfalar().into_iter().find(|d| d.id.as_deref() == Some(sayfa_id))
}

#[allow(dead_code)]
pub fn dugum_yolu(dugum: &Dugum) -> String {
    dugum.id.clone().unwrap_or_default()
}

/// Sayfa klasörünün kökü (id'den).
pub fn sayfa_klasoru(sayfa_id: &str) -> std::path::PathBuf {
    super::tam(sayfa_id)
        .parent()
        .map(Path::to_path_buf)
        .unwrap_or_else(notlar_klasoru)
}

pub fn goreli_klasor(sayfa_id: &str) -> String {
    let yerel = sayfa_id.replace('/', std::path::MAIN_SEPARATOR_STR);
    let p = Path::new(&yerel);
    p.parent().map(posix).unwrap_or_default()
}

/// Ata zinciri (kökten sayfaya) — başlık çubuğundaki yol için.
pub fn zincir(sayfa_id: &str) -> Vec<Value> {
    let parcalar: Vec<&str> = sayfa_id.split('/').collect();
    if parcalar.len() < 2 {
        return Vec::new();
    }
    let mut sonuc = Vec::new();
    let mut birikim = String::new();
    for parca in &parcalar[..parcalar.len() - 1] {
        if birikim.is_empty() {
            birikim = (*parca).to_string();
        } else {
            birikim = format!("{birikim}/{parca}");
        }
        let aday = notlar_klasoru().join(birikim.replace('/', std::path::MAIN_SEPARATOR_STR));
        let id = format!("{birikim}/{ICERIK}");
        // Klasör tabanlı sayfalarda ata döngüsü sayfanın kendisini de
        // üretir; zincirde yalnızca gerçek atalar bulunmalı.
        if id != sayfa_id && aday.join(ICERIK).exists() {
            sonuc.push(json!({ "ad": parca, "id": id }));
        }
    }
    // Son öğe açık sayfanın kendisidir; istemci son düğmeyi ayrıca eklemez.
    let son_ad = if parcalar.last() == Some(&ICERIK) {
        parcalar.get(parcalar.len() - 2).copied().unwrap_or_default()
    } else {
        parcalar.last().copied().unwrap_or_default()
    };
    if !son_ad.is_empty() {
        sonuc.push(json!({ "ad": son_ad, "id": sayfa_id }));
    }
    sonuc
}

/// Sıra dosyasında bir adı yeniden adlandırır/siler.
pub fn sira_duzenle(klasor: &Path, eski: &str, yeni: Option<&str>) {
    let Some((sabitler, sira)) = sira_oku(klasor) else {
        return;
    };
    let uygula = |liste: Vec<String>| -> Vec<String> {
        liste
            .into_iter()
            .filter_map(|a| {
                if a == eski {
                    yeni.map(str::to_string)
                } else {
                    Some(a)
                }
            })
            .collect()
    };
    sira_yaz(klasor, &uygula(sabitler), &uygula(sira));
}

#[allow(dead_code)]
pub fn goreli_yol(sayfa_id: &str) -> String {
    goreli(&super::tam(sayfa_id))
}
