//! Not Defteri Windows — disk, ayarlar ve ortak yardımcılar.
//!
//! Notlar `Belgeler\NotDefteri` altında düz Markdown olarak tutulur. Her sayfa
//! kendi klasöründe `index.md` barındırır; eski `Ad.md` düzeni de okunur.

pub mod agac;
pub mod arama;
pub mod cop;
pub mod gecmis;
pub mod sayfa;

use serde_json::{json, Map, Value};
use std::collections::BTreeMap;
use std::fs;
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};

/// Aynı anda gelen IPC isteklerinin günlüğü bozmaması için yazma kilidi.
static LOG_KILIT: Mutex<()> = Mutex::new(());

/// Son yüklenen/kaydedilen ham dosya içeriği; dışarıdan değişikliği saptamak için.
static BILINEN_ICERIK: Mutex<BTreeMap<String, String>> = Mutex::new(BTreeMap::new());

pub fn bilinen_oku(id: &str) -> Option<String> {
    BILINEN_ICERIK
        .lock()
        .unwrap_or_else(|e| e.into_inner())
        .get(id)
        .cloned()
}

pub fn bilinen_yaz(id: &str, icerik: &str) {
    BILINEN_ICERIK
        .lock()
        .unwrap_or_else(|e| e.into_inner())
        .insert(id.to_string(), icerik.to_string());
}

pub fn bilinen_sil(id: &str) {
    BILINEN_ICERIK
        .lock()
        .unwrap_or_else(|e| e.into_inner())
        .remove(id);
}

pub fn bilinen_tasi(eski: &str, yeni: &str) {
    let mut m = BILINEN_ICERIK.lock().unwrap_or_else(|e| e.into_inner());
    if let Some(v) = m.remove(eski) {
        m.insert(yeni.to_string(), v);
    }
}

pub const GORSELLER: &str = "Görseller";
pub const ICERIK: &str = "index.md";
pub const SIRA: &str = ".sira.json";
pub const COP: &str = ".cop";
pub const GECMIS: &str = ".gecmis";
pub const COP_BILGI: &str = ".cop-bilgi.json";

// ---------------------------------------------------------------------------
// Klasörler
// ---------------------------------------------------------------------------

pub fn notlar_klasoru() -> PathBuf {
    if let Ok(kok) = std::env::var("NOTDEFTERI_KOK") {
        let yol = PathBuf::from(&kok);
        if yol.is_absolute() {
            let _ = fs::create_dir_all(&yol);
            return yol;
        }
    }
    let ev = std::env::var("USERPROFILE")
        .or_else(|_| std::env::var("HOME"))
        .unwrap_or_else(|_| ".".into());
    let klasor = PathBuf::from(ev).join("Documents").join("NotDefteri");
    let _ = fs::create_dir_all(&klasor);
    klasor
}

pub fn ayar_klasoru() -> PathBuf {
    let kok = std::env::var("APPDATA")
        .map(PathBuf::from)
        .unwrap_or_else(|_| PathBuf::from(".").join("AppData").join("Roaming"));
    let klasor = kok.join("NotDefteri");
    let _ = fs::create_dir_all(&klasor);
    klasor
}

/// WebView tarafındaki çalışma zamanı hatalarını ayar klasörüne yazar.
pub fn hata_kaydet(metin: &str) {
    use std::io::Write;
    let _kilit = LOG_KILIT.lock().unwrap_or_else(|e| e.into_inner());
    let yol = ayar_klasoru().join("hata.log");
    if let Ok(mut dosya) = fs::OpenOptions::new().create(true).append(true).open(yol) {
        let damga = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_secs())
            .unwrap_or(0);
        let _ = writeln!(dosya, "{damga}  {metin}");
    }
}

pub fn posix(yol: &Path) -> String {
    yol.to_string_lossy().replace('\\', "/")
}

#[cfg(test)]
mod testler {
    use super::{tam, url_coz, url_kodla};

    #[test]
    fn url_cift_yonlu() {
        const KAYNAK: &str = "Klasör/örnek görsel %20.png";
        assert_eq!(url_coz(&url_kodla(KAYNAK)), KAYNAK);
    }

    #[test]
    fn url_bozuk_yuzde() {
        assert_eq!(url_coz("%ZZ"), "%ZZ");
        assert_eq!(url_coz("%2"), "%2");
    }

    #[test]
    fn yol_kokten_kacamaz() {
        let kok = super::notlar_klasoru();
        for kader in ["../../gizli.md", "C:\\Windows\\system.ini", "/etc/passwd", "Klasör/../../x.md"] {
            let hedef = tam(kader);
            assert!(hedef.starts_with(&kok), "{kader} kök dışına çıktı: {}", hedef.display());
            assert!(!hedef.to_string_lossy().contains(".."));
        }
    }
}

/// Not köküne göre göreli yol (`A/B/index.md`).
pub fn goreli(yol: &Path) -> String {
    let kok = notlar_klasoru();
    match yol.strip_prefix(&kok) {
        Ok(g) => posix(g),
        Err(_) => posix(yol),
    }
}

/// IPC'den gelen yolları not köküne sabitler: mutlak yol, `..` ve sürücü/UNC
/// bileşenleri atılır; böylece çağıran kökün dışına çıkamaz.
pub fn tam(goreli_yol: &str) -> PathBuf {
    let mut yol = notlar_klasoru();
    for parca in goreli_yol.replace('\\', "/").split('/') {
        if parca.is_empty() || parca == "." || parca == ".." || parca.contains(':') {
            continue;
        }
        yol.push(parca);
    }
    yol
}

pub fn url_kodla(metin: &str) -> String {
    let mut sonuc = String::with_capacity(metin.len());
    for b in metin.as_bytes() {
        match *b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' | b'/' => {
                sonuc.push(*b as char)
            }
            _ => sonuc.push_str(&format!("%{b:02X}")),
        }
    }
    sonuc
}

pub fn url_coz(metin: &str) -> String {
    let baytlar = metin.as_bytes();
    let mut cikti: Vec<u8> = Vec::with_capacity(baytlar.len());
    let mut i = 0;
    while i < baytlar.len() {
        if baytlar[i] == b'%' && i + 2 < baytlar.len() {
            let parca = std::str::from_utf8(&baytlar[i + 1..i + 3]).unwrap_or("");
            if let Ok(deger) = u8::from_str_radix(parca, 16) {
                cikti.push(deger);
                i += 3;
                continue;
            }
        }
        cikti.push(baytlar[i]);
        i += 1;
    }
    String::from_utf8_lossy(&cikti).to_string()
}

// ---------------------------------------------------------------------------
// Yazma ve ad kuralları
// ---------------------------------------------------------------------------

static YAZMA_SAYACI: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);

pub fn atomik_yaz(yol: &Path, metin: &str) -> io::Result<()> {
    atomik_yaz_bayt(yol, metin.as_bytes())
}

/// Metin ve ikili dosyalar için aynı yazma güvenliğini kullanır: geçici dosya
/// diske zorlanır, sonra tek rename ile hedefe geçilir.
pub fn atomik_yaz_bayt(yol: &Path, baytlar: &[u8]) -> io::Result<()> {
    use std::sync::atomic::Ordering;
    if let Some(ust) = yol.parent() {
        fs::create_dir_all(ust)?;
    }
    let benzersiz = YAZMA_SAYACI.fetch_add(1, Ordering::Relaxed);
    let damga = simdi_ms() as u64;
    let gecici = yol.with_file_name(format!(
        ".nd-{}-{}-{}.tmp",
        std::process::id(),
        damga,
        benzersiz
    ));
    {
        let mut dosya = fs::File::create(&gecici)?;
        dosya.write_all(baytlar)?;
        dosya.sync_all()?;
    }

    // Windows'ta var olan hedefin üzerine rename yapılamaz. Eski dosyayı
    // yedekle; yeni dosya yerine konamazsa yedeği geri getir.
    let yedek = yol.with_file_name(format!(
        ".nd-{}-{}-{}.bak",
        std::process::id(),
        damga,
        benzersiz
    ));
    let yedek_var = if yol.exists() {
        fs::rename(yol, &yedek)?;
        true
    } else {
        false
    };
    match fs::rename(&gecici, yol) {
        Ok(()) => {
            if yedek_var {
                let _ = fs::remove_file(&yedek);
            }
            Ok(())
        }
        Err(hata) => {
            if yedek_var {
                let _ = fs::rename(&yedek, yol);
            }
            let _ = fs::remove_file(&gecici);
            Err(hata)
        }
    }
}

pub fn guvenli_ad(ad: &str) -> String {
    let yasak = ['<', '>', ':', '"', '/', '\\', '|', '?', '*'];
    let mut temiz: String = ad
        .chars()
        .map(|c| {
            if yasak.contains(&c) || (c as u32) < 32 {
                '-'
            } else {
                c
            }
        })
        .collect();
    while temiz.contains("  ") {
        temiz = temiz.replace("  ", " ");
    }
    temiz.trim_matches(|c: char| c == ' ' || c == '.').to_string()
}

pub fn sayfa_adi_gecerli(ad: &str) -> bool {
    let ad = ad.trim();
    !ad.is_empty()
        && !ad.starts_with('.')
        && !ad.contains('/')
        && !ad.contains(':')
        && !ad.contains('[')
        && !ad.contains(']')
        && ad.to_lowercase() != "ekler"
        && ad.to_lowercase() != GORSELLER.to_lowercase()
}

pub fn benzersiz_klasor(klasor: &Path, ad: &str) -> PathBuf {
    let temel = {
        let g = guvenli_ad(ad);
        if g.is_empty() {
            "Yeni Sayfa".to_string()
        } else {
            g
        }
    };
    let mut aday = klasor.join(&temel);
    let mut sayac = 2;
    while aday.exists() || klasor.join(format!("{temel}.md")).exists() {
        aday = klasor.join(format!("{temel} ({sayac})"));
        sayac += 1;
    }
    aday
}

// ---------------------------------------------------------------------------
// Zaman
// ---------------------------------------------------------------------------

pub fn simdi_ms() -> f64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_millis() as f64)
        .unwrap_or(0.0)
}

pub fn dosya_zamani(yol: &Path) -> f64 {
    fs::metadata(yol)
        .and_then(|m| m.modified())
        .ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map(|d| d.as_millis() as f64)
        .unwrap_or(0.0)
}

pub fn iso_an(ms: f64) -> String {
    // Yerel saat biçimi: YYYY-MM-DDTHH:MM:SS
    let saniye = (ms / 1000.0) as i64;
    let gun_sayisi = saniye.div_euclid(86_400);
    let gun_ici = saniye.rem_euclid(86_400);
    let (yil, ay, gun) = tarihe_cevir(gun_sayisi);
    format!(
        "{yil:04}-{ay:02}-{gun:02}T{:02}:{:02}:{:02}",
        gun_ici / 3600,
        (gun_ici % 3600) / 60,
        gun_ici % 60
    )
}

fn tarihe_cevir(gun_sayisi: i64) -> (i64, i64, i64) {
    // Howard Hinnant'ın gün→tarih algoritması (1970-01-01 tabanlı).
    let z = gun_sayisi + 719_468;
    let era = if z >= 0 { z } else { z - 146_096 } / 146_097;
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let yil = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let gun = doy - (153 * mp + 2) / 5 + 1;
    let ay = mp + if mp < 10 { 3 } else { -9 };
    (yil + if ay <= 2 { 1 } else { 0 }, ay, gun)
}

#[allow(dead_code)]
pub fn gun_adi_tr(ms: f64) -> (&'static str, String, String) {
    let saniye = (ms / 1000.0) as i64;
    let gun_sayisi = saniye.div_euclid(86_400);
    // 1970-01-01 Perşembe (4).
    let hafta = ((gun_sayisi + 4).rem_euclid(7)) as usize;
    let adlar = [
        "Pazar",
        "Pazartesi",
        "Salı",
        "Çarşamba",
        "Perşembe",
        "Cuma",
        "Cumartesi",
    ];
    let aylar = [
        "Ocak",
        "Şubat",
        "Mart",
        "Nisan",
        "Mayıs",
        "Haziran",
        "Temmuz",
        "Ağustos",
        "Eylül",
        "Ekim",
        "Kasım",
        "Aralık",
    ];
    let (_, ay, gun) = tarihe_cevir(gun_sayisi);
    let ay_adi = aylar
        .get((ay - 1).max(0) as usize)
        .copied()
        .unwrap_or("Ocak");
    (adlar[hafta], format!("{gun} {ay_adi}"), ay_adi.to_string())
}

// ---------------------------------------------------------------------------
// Ayarlar
// ---------------------------------------------------------------------------

pub fn varsayilan_ayarlar() -> Value {
    json!({
        "temaIndex": 0,
        "kenarPanelGenislik": 190,
        "kenarPanelGizli": false,
        "acilistaAnaSayfa": true,
        "sonNotYolu": "",
        "acikKlasorler": [],
        "sonAcilanSayfalar": [],
        "sonAcilmaTarihleri": {},
        "favoriSayfalar": [],
        "kucukYazi": false,
        "pencere": { "w": 680, "h": 520, "x": null, "y": null }
    })
}

pub fn ayar_yolu() -> PathBuf {
    ayar_klasoru().join("ayarlar.json")
}

pub fn ayarlari_yukle() -> Value {
    let varsayilan = varsayilan_ayarlar();
    let mut sonuc = varsayilan.clone();
    let Ok(metin) = fs::read_to_string(ayar_yolu()) else {
        return sonuc;
    };
    let Ok(Value::Object(kayit)) = serde_json::from_str::<Value>(&metin) else {
        return sonuc;
    };
    if let Value::Object(hedef) = &mut sonuc {
        for (anahtar, deger) in kayit {
            hedef.insert(anahtar, deger);
        }
    }
    sonuc
}

pub fn ayarlari_kaydet(ayarlar: &Value) {
    if let Ok(metin) = serde_json::to_string_pretty(ayarlar) {
        let _ = atomik_yaz(&ayar_yolu(), &metin);
    }
}

#[allow(dead_code)]
pub fn ayar_al(ayarlar: &Value, anahtar: &str) -> Value {
    ayarlar
        .get(anahtar)
        .cloned()
        .unwrap_or(Value::Null)
}

#[allow(dead_code)]
pub fn ayar_metin(ayarlar: &Value, anahtar: &str) -> String {
    ayarlar
        .get(anahtar)
        .and_then(Value::as_str)
        .unwrap_or("")
        .to_string()
}

static AYAR_KILIT: Mutex<()> = Mutex::new(());

pub fn ayar_yaz(anahtar: &str, deger: Value) {
    let _kilit = AYAR_KILIT.lock().unwrap_or_else(|e| e.into_inner());
    let mut ayarlar = ayarlari_yukle();
    if let Value::Object(map) = &mut ayarlar {
        map.insert(anahtar.to_string(), deger);
    }
    ayarlari_kaydet(&ayarlar);
}

pub fn ayar_nesne_guncelle<F: FnOnce(&mut Map<String, Value>)>(f: F) {
    let _kilit = AYAR_KILIT.lock().unwrap_or_else(|e| e.into_inner());
    let mut ayarlar = ayarlari_yukle();
    if let Value::Object(map) = &mut ayarlar {
        f(map);
    }
    ayarlari_kaydet(&ayarlar);
}

// ---------------------------------------------------------------------------
// Metin yardımcıları
// ---------------------------------------------------------------------------

/// Türkçe duyarlı arama normalleştirmesi (İstanbul → istanbul).
pub fn sadelestir(metin: &str) -> String {
    let mut sonuc = String::with_capacity(metin.len());
    for c in metin.chars() {
        let kucuk = match c {
            'İ' | 'I' | 'ı' | 'i' => Some('i'),
            'Ş' | 'ş' => Some('s'),
            'Ğ' | 'ğ' => Some('g'),
            'Ü' | 'ü' => Some('u'),
            'Ö' | 'ö' => Some('o'),
            'Ç' | 'ç' => Some('c'),
            _ => None,
        };
        match kucuk {
            Some(c) => sonuc.push(c),
            None => sonuc.extend(c.to_lowercase()),
        }
    }
    sonuc.trim().to_string()
}

/// Sayfanın adını ilk anlamlı satırdan üretir.
pub fn ilk_baslik(markdown: &str) -> String {
    for satir in markdown.lines() {
        let mut s = satir.trim();
        if s.is_empty() || s == "---" {
            continue;
        }
        s = s.trim_start_matches('#').trim_start();
        if let Some(kalan) = s.strip_prefix("- [ ] ").or_else(|| s.strip_prefix("- [x] ")) {
            s = kalan;
        } else if let Some(kalan) = s.strip_prefix("- ") {
            s = kalan;
        } else if let Some(kalan) = s.strip_prefix("> ") {
            s = kalan;
        }
        if let Some(kalan) = s.split_once(". ").filter(|(a, _)| a.chars().all(|c| c.is_ascii_digit())) {
            s = kalan.1;
        }
        let temiz: String = s
            .chars()
            .filter(|c| !matches!(c, '*' | '_' | '~' | '`' | '=' | '<' | '>' | '[' | ']'))
            .collect();
        let temiz = temiz.trim();
        if !temiz.is_empty() {
            return temiz.chars().take(80).collect();
        }
    }
    String::new()
}

// ---------------------------------------------------------------------------
// Sayfa üstbilgisi (frontmatter)
// ---------------------------------------------------------------------------

pub fn ustbilgi_ayir(metin: &str) -> (String, String, BTreeMap<String, String>) {
    let satirlar: Vec<&str> = metin.split_inclusive('\n').collect();
    let ilk = satirlar
        .first()
        .map(|s| s.trim_end_matches(['\r', '\n']))
        .unwrap_or("");
    if ilk != "---" {
        return (String::new(), metin.to_string(), BTreeMap::new());
    }
    let kapanis = satirlar
        .iter()
        .take(200)
        .enumerate()
        .skip(1)
        .find(|(_, s)| s.trim_end_matches(['\r', '\n']) == "---")
        .map(|(i, _)| i);
    let Some(kapanis) = kapanis else {
        return (String::new(), metin.to_string(), BTreeMap::new());
    };
    let ham: String = satirlar[..=kapanis].concat();
    let govde: String = satirlar[kapanis + 1..].concat();
    let mut alanlar = BTreeMap::new();
    for satir in &satirlar[1..kapanis] {
        let s = satir.trim_end_matches(['\r', '\n']);
        if let Some(iki_nokta) = s.find(':') {
            let anahtar = s[..iki_nokta].trim();
            if anahtar == "genislik" || anahtar == "yazi" {
                alanlar.insert(anahtar.to_string(), s[iki_nokta + 1..].trim().to_string());
            }
        }
    }
    (ham, govde, alanlar)
}

pub fn ustbilgi_birlestir(ham: &str, alanlar: &BTreeMap<String, String>) -> String {
    if ham.is_empty() {
        if alanlar.values().all(|v| v.is_empty()) {
            return String::new();
        }
        let mut cikti = String::from("---\n");
        for (k, v) in alanlar {
            if !v.is_empty() {
                cikti.push_str(&format!("{k}: {v}\n"));
            }
        }
        cikti.push_str("---\n");
        return cikti;
    }
    let satirlar: Vec<&str> = ham.lines().collect();
    let Some(son) = satirlar
        .iter()
        .enumerate()
        .rev()
        .find(|(i, s)| *i > 0 && s.trim() == "---")
        .map(|(i, _)| i)
    else {
        return ham.to_string();
    };
    let mut yeni: Vec<String> = vec!["---".into()];
    let mut yazilan: Vec<String> = Vec::new();
    for satir in &satirlar[1..son] {
        let anahtar = satir
            .find(':')
            .map(|i| satir[..i].trim().to_string())
            .filter(|k| alanlar.contains_key(k));
        match anahtar {
            Some(k) => {
                if let Some(v) = alanlar.get(&k) {
                    if !v.is_empty() {
                        yeni.push(format!("{k}: {v}"));
                        yazilan.push(k);
                    }
                }
            }
            None => yeni.push((*satir).to_string()),
        }
    }
    for (k, v) in alanlar {
        if !v.is_empty() && !yazilan.contains(k) {
            yeni.push(format!("{k}: {v}"));
        }
    }
    if yeni.len() == 1 {
        return String::new();
    }
    yeni.push("---".into());
    let mut cikti = yeni.join("\n");
    cikti.push('\n');
    cikti
}
