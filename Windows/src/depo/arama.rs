//! Arama: ad + yol + içerik, Türkçe duyarlı normalleştirmeyle.

use serde_json::{json, Value};

use super::agac;
use super::sadelestir;

pub fn ara(sorgu: &str, icerik_dahil: bool, sinir: usize) -> Value {
    let sade = sadelestir(sorgu);
    let sayfalar = agac::tum_sayfalar();
    if sade.is_empty() {
        let liste: Vec<Value> = sayfalar
            .iter()
            .map(|d| {
                json!({
                    "id": d.id,
                    "ad": d.ad,
                    "yol": d.klasor,
                    "ust": d.klasor.rsplit_once('/').map(|(u, _)| u).unwrap_or(""),
                })
            })
            .collect();
        return Value::Array(liste);
    }
    let mut puanli: Vec<(u32, Value)> = Vec::new();
    for dugum in &sayfalar {
        let ad = sadelestir(&dugum.ad);
        let yol = sadelestir(&dugum.klasor);
        let mut puan = 0u32;
        if ad == sade {
            puan = 100;
        } else if ad.starts_with(&sade) {
            puan = 80;
        } else if ad.contains(&sade) {
            puan = 60;
        } else if yol.contains(&sade) {
            puan = 35;
        } else if icerik_dahil {
            let Some(id) = &dugum.id else { continue };
            let metin = super::sayfa::okuma_metni(id);
            if sadelestir(&metin).contains(&sade) {
                puan = 20;
            }
        }
        if puan > 0 {
            puanli.push((
                puan,
                json!({
                    "id": dugum.id,
                    "ad": dugum.ad,
                    "yol": dugum.klasor,
                    "ust": dugum.klasor.rsplit_once('/').map(|(u, _)| u).unwrap_or(""),
                }),
            ));
        }
    }
    puanli.sort_by(|a, b| {
        b.0.cmp(&a.0).then_with(|| {
            a.1["ad"]
                .as_str()
                .unwrap_or("")
                .to_lowercase()
                .cmp(&b.1["ad"].as_str().unwrap_or("").to_lowercase())
        })
    });
    Value::Array(puanli.into_iter().take(sinir).map(|(_, v)| v).collect())
}

pub fn tum_sayfa_listesi() -> Value {
    Value::Array(
        agac::tum_sayfalar()
            .iter()
            .map(|d| json!({ "id": d.id, "ad": d.ad, "yol": d.klasor }))
            .collect(),
    )
}
