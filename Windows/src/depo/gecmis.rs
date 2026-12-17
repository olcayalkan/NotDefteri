//! Sayfa sürümleri: sayfa klasöründeki gizli `.gecmis/<yyyy-MM-dd_HH-mm-ss>.md`.

use serde_json::{json, Value};
use std::fs;

use super::{atomik_yaz, goreli, iso_an, simdi_ms, GECMIS};

pub const EN_FAZLA_SURUM: usize = 50;
pub const EN_AZ_ARALIK_MS: f64 = 600_000.0;

pub fn klasor(sayfa_id: &str) -> std::path::PathBuf {
    super::agac::sayfa_klasoru(sayfa_id).join(GECMIS)
}

pub fn listele(sayfa_id: &str) -> Vec<Value> {
    let k = klasor(sayfa_id);
    let Ok(kayitlar) = fs::read_dir(&k) else {
        return Vec::new();
    };
    let mut sonuc: Vec<(f64, String)> = Vec::new();
    for kayit in kayitlar.flatten() {
        let yol = kayit.path();
        if yol.extension().and_then(|e| e.to_str()) != Some("md") {
            continue;
        }
        let ad = kayit.file_name().to_string_lossy().to_string();
        let ms = super::dosya_zamani(&yol);
        sonuc.push((ms, ad));
    }
    sonuc.sort_by(|a, b| b.0.partial_cmp(&a.0).unwrap_or(std::cmp::Ordering::Equal));
    sonuc
        .into_iter()
        .map(|(ms, ad)| json!({ "id": ad, "tarih": iso_an(ms), "ms": ms }))
        .collect()
}

fn dosya_adi(ms: f64) -> String {
    let iso = iso_an(ms);
    // 2026-11-28T09:05:03 → 2026-11-28_09-05-03
    let (tarih, saat) = iso.split_once('T').unwrap_or((&iso, "00:00:00"));
    format!("{}_{}.md", tarih, saat.replace(':', "-"))
}

/// Kayıt öncesi sürüm; 10 dakikada en fazla bir, içerik değiştiyse.
/// Dış değişiklik gibi kritik durumda aralık denetimi olmadan yedek alır.
pub fn kaydet_hemen(sayfa_id: &str, icerik: &str) {
    let k = klasor(sayfa_id);
    let _ = fs::create_dir_all(&k);
    let mevcutlar = listele(sayfa_id);
    if let Some(son) = mevcutlar.first() {
        let son_id = son.get("id").and_then(Value::as_str).unwrap_or("");
        let onceki = fs::read_to_string(klasor(sayfa_id).join(son_id)).unwrap_or_default();
        if onceki == icerik { return; }
    }
    let mut ms = simdi_ms();
    let mut ad = dosya_adi(ms);
    while k.join(&ad).exists() { ms += 1000.0; ad = dosya_adi(ms); }
    let _ = atomik_yaz(&k.join(&ad), icerik);
    let fazlalar = listele(sayfa_id);
    for eski in fazlalar.iter().skip(EN_FAZLA_SURUM) {
        if let Some(id) = eski.get("id").and_then(Value::as_str) { let _ = fs::remove_file(k.join(id)); }
    }
}

pub fn kaydet(sayfa_id: &str, eski_metin: &str) {
    let yol = super::tam(sayfa_id);
    if !yol.exists() {
        return;
    }
    let mevcutlar = listele(sayfa_id);
    if let Some(son) = mevcutlar.first() {
        let son_id = son.get("id").and_then(Value::as_str).unwrap_or("");
        let son_ms = son.get("ms").and_then(Value::as_f64).unwrap_or(0.0);
        let onceki = fs::read_to_string(klasor(sayfa_id).join(son_id)).unwrap_or_default();
        if onceki == eski_metin {
            return;
        }
        if simdi_ms() - son_ms < EN_AZ_ARALIK_MS {
            return;
        }
    }
    let k = klasor(sayfa_id);
    let _ = fs::create_dir_all(&k);
    let mut ms = simdi_ms();
    let mut ad = dosya_adi(ms);
    while k.join(&ad).exists() {
        ms += 1000.0;
        ad = dosya_adi(ms);
    }
    let _ = atomik_yaz(&k.join(&ad), eski_metin);
    let fazlalar = listele(sayfa_id);
    for eski in fazlalar.iter().skip(EN_FAZLA_SURUM) {
        if let Some(id) = eski.get("id").and_then(Value::as_str) {
            let _ = fs::remove_file(k.join(id));
        }
    }
}

pub fn oku(sayfa_id: &str, surum: &str) -> Result<String, String> {
    if surum.contains('/') || surum.contains('\\') || surum.contains("..") {
        return Err("Geçersiz sürüm adı.".into());
    }
    let yol = klasor(sayfa_id).join(surum);
    fs::read_to_string(&yol).map_err(|e| e.to_string())
}

pub fn surum_sil(sayfa_id: &str, surum: &str) -> Result<(), String> {
    if surum.contains('/') || surum.contains('\\') || surum.contains("..") {
        return Err("Geçersiz sürüm adı.".into());
    }
    let yol = klasor(sayfa_id).join(surum);
    fs::remove_file(yol).map_err(|e| e.to_string())
}

#[allow(dead_code)]
pub fn goreli_klasor(sayfa_id: &str) -> String {
    goreli(&klasor(sayfa_id))
}
