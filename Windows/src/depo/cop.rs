//! Çöp kutusu: `.cop/<damga>-<ad>/` zarfları ve 30 günlük temizlik.

use serde_json::{json, Value};
use std::fs;
use std::path::{Path, PathBuf};

use super::{atomik_yaz, benzersiz_klasor, iso_an, notlar_klasoru, simdi_ms, tam, COP, COP_BILGI};

pub const SAKLAMA_GUN: f64 = 30.0;

pub fn klasor() -> PathBuf {
    notlar_klasoru().join(COP)
}

pub struct Oge {
    pub zarf: String,
    pub ad: String,
    pub ozgun_yol: String,
    pub silinme: String,
    pub ms: f64,
    pub eski_duzen: bool,
    pub dosya: String,
}

pub fn ogeler() -> Vec<Oge> {
    let k = klasor();
    let Ok(kayitlar) = fs::read_dir(&k) else {
        return Vec::new();
    };
    let mut sonuc = Vec::new();
    for kayit in kayitlar.flatten() {
        let yol = kayit.path();
        if !yol.is_dir() {
            continue;
        }
        let zarf = kayit.file_name().to_string_lossy().to_string();
        if zarf.starts_with('.') {
            continue;
        }
        let Ok(metin) = fs::read_to_string(yol.join(COP_BILGI)) else {
            continue;
        };
        let Ok(bilgi) = serde_json::from_str::<Value>(&metin) else {
            continue;
        };
        sonuc.push(Oge {
            ad: bilgi
                .get("ad")
                .and_then(Value::as_str)
                .unwrap_or(&zarf)
                .to_string(),
            ozgun_yol: bilgi
                .get("ozgunYol")
                .and_then(Value::as_str)
                .unwrap_or("")
                .to_string(),
            silinme: bilgi
                .get("silinmeTarihi")
                .and_then(Value::as_str)
                .unwrap_or("")
                .to_string(),
            ms: bilgi.get("ms").and_then(Value::as_f64).unwrap_or(0.0),
            eski_duzen: bilgi
                .get("eskiDuzen")
                .and_then(Value::as_bool)
                .unwrap_or(false),
            dosya: bilgi
                .get("dosya")
                .and_then(Value::as_str)
                .unwrap_or("")
                .to_string(),
            zarf,
        });
    }
    sonuc.sort_by(|a, b| b.ms.partial_cmp(&a.ms).unwrap_or(std::cmp::Ordering::Equal));
    sonuc
}

pub fn liste_json() -> Value {
    Value::Array(
        ogeler()
            .iter()
            .map(|o| {
                json!({
                    "zarf": o.zarf,
                    "ad": o.ad,
                    "ozgunYol": o.ozgun_yol,
                    "tarih": if o.silinme.is_empty() { iso_an(o.ms) } else { o.silinme.clone() },
                    "ms": o.ms,
                    "gun": ((simdi_ms() - o.ms) / 86_400_000.0).floor().max(0.0),
                })
            })
            .collect(),
    )
}

/// Zarf adı yalnızca sunucunun ürettiği tek klasör adı olabilir.
fn zarf_gecerli(zarf: &str) -> bool {
    !zarf.is_empty()
        && zarf != "."
        && zarf != ".."
        && !zarf.starts_with('.')
        && !zarf.contains('/')
        && !zarf.contains('\\')
        && !zarf.contains(':')
}

/// Sayfa klasörünü çöpe taşır; dönen değer zarf adıdır.
pub fn tasi(sayfa_id: &str, ad: &str, klasor_yolu: &Path, eski_duzen: bool, dosya: &str) -> Result<String, String> {
    let k = klasor();
    fs::create_dir_all(&k).map_err(|e| e.to_string())?;
    let damga = simdi_ms() as i64;
    let mut zarf = k.join(format!("{damga}-{ad}"));
    let mut sayac = 2;
    while zarf.exists() {
        zarf = k.join(format!("{damga}-{ad}-{sayac}"));
        sayac += 1;
    }
    fs::create_dir_all(&zarf).map_err(|e| e.to_string())?;
    let bilgi = json!({
        "ad": ad,
        "ozgunYol": super::agac::goreli_klasor(sayfa_id),
        "silinmeTarihi": iso_an(simdi_ms()),
        "ms": simdi_ms(),
        "eskiDuzen": eski_duzen,
        "dosya": dosya,
    });
    atomik_yaz(
        &zarf.join(COP_BILGI),
        &serde_json::to_string_pretty(&bilgi).unwrap_or_default(),
    )
    .map_err(|e| e.to_string())?;

    if eski_duzen {
        let dosya_yolu = tam(sayfa_id);
        let hedef = zarf.join(if dosya.is_empty() {
            dosya_yolu
                .file_name()
                .map(|s| s.to_string_lossy().to_string())
                .unwrap_or_else(|| format!("{ad}.md"))
        } else {
            dosya.to_string()
        });
        fs::rename(&dosya_yolu, &hedef).map_err(|e| e.to_string())?;
        if klasor_yolu.is_dir() && klasor_yolu != dosya_yolu.parent().unwrap_or(Path::new("")) {
            let _ = fs::rename(klasor_yolu, zarf.join(ad));
        }
    } else {
        fs::rename(klasor_yolu, zarf.join(ad)).map_err(|e| e.to_string())?;
    }
    Ok(zarf
        .file_name()
        .map(|s| s.to_string_lossy().to_string())
        .unwrap_or_default())
}

pub fn geri_yukle(zarf: &str) -> Result<String, String> {
    if !zarf_gecerli(zarf) {
        return Err("Geçersiz zarf adı.".into());
    }
    let oge = ogeler()
        .into_iter()
        .find(|o| o.zarf == zarf)
        .ok_or_else(|| "Çöp öğesi bulunamadı.".to_string())?;
    let zarf_yolu = klasor().join(&oge.zarf);
    let hedef = if oge.ozgun_yol.is_empty() {
        notlar_klasoru().join(&oge.ad)
    } else {
        tam(&oge.ozgun_yol)
    };
    let hedef = if hedef.parent().map(Path::exists).unwrap_or(false) && !hedef.exists() {
        hedef
    } else {
        benzersiz_klasor(&notlar_klasoru(), &oge.ad)
    };

    let sayfa_id;
    if oge.eski_duzen {
        let kaynak_dosya = if oge.dosya.is_empty() {
            zarf_yolu.join(format!("{}.md", oge.ad))
        } else {
            zarf_yolu.join(&oge.dosya)
        };
        let hedef_dosya = hedef
            .parent()
            .unwrap_or(Path::new(""))
            .join(format!("{}.md", hedef.file_name().unwrap_or_default().to_string_lossy()));
        fs::rename(&kaynak_dosya, &hedef_dosya).map_err(|e| e.to_string())?;
        let alt = zarf_yolu.join(&oge.ad);
        if alt.is_dir() {
            let _ = fs::rename(&alt, &hedef);
        }
        sayfa_id = super::goreli(&hedef_dosya);
    } else {
        let alt = zarf_yolu.join(&oge.ad);
        if !alt.is_dir() {
            return Err("Çöp öğesinin içeriği bulunamadı.".into());
        }
        fs::rename(&alt, &hedef).map_err(|e| e.to_string())?;
        sayfa_id = format!("{}/index.md", super::goreli(&hedef));
    }
    // Zarfın içinde .cop-bilgi.json kaldığı için remove_dir yeterli değil;
    // aksi hâlde geri yüklenen öğe çöp listesinde hayalet olarak kalır.
    let _ = fs::remove_dir_all(&zarf_yolu);
    super::sayfa::son_acilan_ekle(&sayfa_id);
    Ok(sayfa_id)
}

pub fn kalici_sil(zarf: &str) -> Result<(), String> {
    if !zarf_gecerli(zarf) {
        return Err("Geçersiz zarf adı.".into());
    }
    let yol = klasor().join(zarf);
    if yol.is_dir() {
        fs::remove_dir_all(yol).map_err(|e| e.to_string())?;
    }
    Ok(())
}

pub fn bosalt() -> Result<(), String> {
    for oge in ogeler() {
        kalici_sil(&oge.zarf)?;
    }
    Ok(())
}

/// 30 günden eski zarfları siler; hataları döndürür.
pub fn temizle() -> Vec<String> {
    let sinir = simdi_ms() - SAKLAMA_GUN * 86_400_000.0;
    let mut hatalar = Vec::new();
    for oge in ogeler() {
        if oge.ms >= sinir {
            continue;
        }
        if let Err(e) = kalici_sil(&oge.zarf) {
            hatalar.push(format!("{}: {e}", oge.ad));
        }
    }
    hatalar
}
