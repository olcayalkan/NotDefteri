//! WebView ↔ Rust köprüsü: gelen komutları depo katmanına yönlendirir.

use serde_json::{json, Value};
use std::sync::Mutex;

use crate::depo;

// Her IPC isteği ayrı iş parçacığında çalışır. Kaydetme, adlandırma ve taşıma
// aynı klasörü değiştirebildiğinden komutları tek sıraya sokarız; aksi halde
// bekleyen bir kayıt taşınmış klasörü yeniden yaratabilir.
static KOMUT_KILIT: Mutex<()> = Mutex::new(());

pub fn calistir(cmd: &str, args: &Value) -> Result<Value, String> {
    // Yalnızca not kökünü değiştiren komutlar sıralanır. Dosya diyaloğu veya
    // ekran görüntüsü gibi kullanıcıyı bekleyen işlemler kilide girerse bütün
    // IPC çağrıları zaman aşımına uğrar.
    let mut kilitli = matches!(
        cmd,
        "kaydet"
            | "yeni"
            | "sil"
            | "yenidenAdlandir"
            | "tasi"
            | "sabitle"
            | "klasoreDonustur"
            | "copGeri"
            | "copSil"
            | "copBosalt"
            | "gorselKaydet"
            | "gecmisSil"
            | "ayarYaz"
            | "mentese"
    );
    if cmd == "disaAktar" {
        // Test modunda diyalog yoktur ve dışa aktarma kökü değiştirmez; yine de
        // kaynak görselleri okunurken eşzamanlı taşıma olmasın.
        kilitli = std::env::var_os("NOTDEFTERI_TEST").is_some();
    }
    let _kilit = if kilitli {
        Some(KOMUT_KILIT.lock().unwrap_or_else(|hata| hata.into_inner()))
    } else {
        None
    };
    let metin = |anahtar: &str| -> String {
        args.get(anahtar)
            .and_then(Value::as_str)
            .unwrap_or("")
            .to_string()
    };
    let sayi = |anahtar: &str, varsayilan: usize| -> usize {
        args.get(anahtar)
            .and_then(Value::as_u64)
            .map(|v| v as usize)
            .unwrap_or(varsayilan)
    };
    let mantik = |anahtar: &str, varsayilan: bool| -> bool {
        args.get(anahtar)
            .and_then(Value::as_bool)
            .unwrap_or(varsayilan)
    };

    match cmd {
        "durum" => {
            let ayarlar = depo::ayarlari_yukle();
            Ok(json!({
                "ayarlar": ayarlar,
                "agac": depo::agac::agac_json(),
                "sonAcilanlar": depo::sayfa::son_acilanlar(8),
                "favoriler": depo::sayfa::favoriler(),
                "kok": depo::posix(&depo::notlar_klasoru()),
                "cop": depo::cop::liste_json(),
            }))
        }
        "agac" => Ok(json!({
            "agac": depo::agac::agac_json(),
            "sonAcilanlar": depo::sayfa::son_acilanlar(8),
            "favoriler": depo::sayfa::favoriler(),
            "cop": depo::cop::liste_json(),
        })),
        "sayfa" => {
            let id = metin("id");
            depo::sayfa::son_acilan_ekle(&id);
            depo::sayfa::sayfa_json(&id)
        }
        "kaydet" => {
            let ust = args.get("ustbilgi");
            depo::sayfa::kaydet(
                &metin("id"),
                &metin("govde"),
                ust,
                mantik("otomatikAd", false),
            )
        }
        "yeni" => depo::sayfa::olustur(
            args.get("ustKlasor").and_then(Value::as_str),
            &metin("ad"),
            &metin("markdown"),
        ),
        "sil" => {
            depo::sayfa::sil(&metin("id"))?;
            Ok(json!({ "tamam": true }))
        }
        "yenidenAdlandir" => {
            let yeni = depo::sayfa::yeniden_adlandir(&metin("id"), &metin("ad"))?;
            Ok(json!({ "id": yeni, "agac": depo::agac::agac_json() }))
        }
        "tasi" => {
            let yeni = depo::sayfa::tasi(
                &metin("id"),
                args.get("hedefKlasor").and_then(Value::as_str),
                args.get("oncekiId").and_then(Value::as_str),
            )?;
            Ok(json!({ "id": yeni, "agac": depo::agac::agac_json() }))
        }
        "sabitle" => {
            depo::sayfa::sabitle(&metin("id"))?;
            Ok(json!({ "agac": depo::agac::agac_json() }))
        }
        "klasoreDonustur" => {
            let yeni = depo::sayfa::klasore_donustur(&metin("id"))?;
            Ok(json!({ "id": yeni, "agac": depo::agac::agac_json() }))
        }
        "ara" => Ok(depo::arama::ara(
            &metin("sorgu"),
            mantik("icerikDahil", true),
            sayi("sinir", 60),
        )),
        "sayfaListesi" => Ok(depo::arama::tum_sayfa_listesi()),
        "geriBaglantilar" => Ok(depo::sayfa::geri_baglantilar(&metin("id"))),
        "copListesi" => Ok(depo::cop::liste_json()),
        "copGeri" => {
            let yeni = depo::cop::geri_yukle(&metin("zarf"))?;
            Ok(json!({ "id": yeni, "agac": depo::agac::agac_json(), "cop": depo::cop::liste_json() }))
        }
        "copSil" => {
            depo::cop::kalici_sil(&metin("zarf"))?;
            Ok(json!({ "cop": depo::cop::liste_json() }))
        }
        "copBosalt" => {
            depo::cop::bosalt()?;
            Ok(json!({ "cop": depo::cop::liste_json() }))
        }
        "gecmis" => Ok(Value::Array(depo::gecmis::listele(&metin("id")))),
        "gecmisOku" => {
            let icerik = depo::gecmis::oku(&metin("id"), &metin("surum"))?;
            Ok(json!({ "govde": icerik }))
        }
        "gecmisSil" => {
            depo::gecmis::surum_sil(&metin("id"), &metin("surum"))?;
            Ok(json!({ "gecmis": depo::gecmis::listele(&metin("id")) }))
        }
        "ayarYaz" => {
            depo::ayar_yaz(&metin("anahtar"), args.get("deger").cloned().unwrap_or(Value::Null));
            Ok(json!({ "tamam": true }))
        }
        "gorselOku" => depo::sayfa::gorsel_oku(&metin("yol")),
        "gorselKaydet" => depo::sayfa::gorsel_kaydet(
            &metin("id"),
            &metin("veriUrl"),
            &metin("ad"),
            &metin("bolumBasligi"),
        ),
        "disaAktar" => {
            // Markdown çıktısındaki görseller `.md` yanına kopyalanır; her çift
            // (dışa aktarma klasöründeki yol, not kökündeki kaynak yol).
            let gorseller = args
                .get("gorseller")
                .and_then(Value::as_array)
                .map(|liste| {
                    liste
                        .iter()
                        .filter_map(|oge| {
                            Some((
                                oge.get("yol")?.as_str()?.to_string(),
                                oge.get("kaynak")?.as_str()?.to_string(),
                            ))
                        })
                        .collect::<Vec<_>>()
                })
                .unwrap_or_default();
            let yol = depo::sayfa::kaydet_dosya(
                &metin("icerik"),
                &metin("onAd"),
                &metin("uzanti"),
                &gorseller,
            )?;
            Ok(json!({ "yol": yol }))
        }
        "baglantiAc" => {
            depo::sayfa::dis_baglanti_ac(&metin("url"));
            Ok(json!({ "tamam": true }))
        }
        "mentese" => {
            let id = metin("id");
            if mantik("ekle", true) {
                depo::sayfa::mentesele(&id);
            } else {
                depo::sayfa::menteseden_cikar(&id);
            }
            Ok(json!({ "favoriler": depo::sayfa::favoriler() }))
        }
        "klasorAc" => {
            let _ = std::process::Command::new("explorer")
                .arg(depo::notlar_klasoru())
                .spawn();
            Ok(json!({ "tamam": true }))
        }
        "hataBildir" => {
            let kaynak = metin("kaynak");
            let mesaj = metin("mesaj");
            let satir = args.get("satir").and_then(Value::as_u64).unwrap_or(0);
            let sutun = args.get("sutun").and_then(Value::as_u64).unwrap_or(0);
            eprintln!("[webview] {kaynak}:{satir}:{sutun} — {mesaj}");
            depo::hata_kaydet(&format!("{kaynak}:{satir}:{sutun} — {mesaj}"));
            Ok(json!({ "tamam": true }))
        }
        "icerikYenile" => Ok(json!({
            "agac": depo::agac::agac_json(),
            "sonAcilanlar": depo::sayfa::son_acilanlar(8),
            "favoriler": depo::sayfa::favoriler(),
            "cop": depo::cop::liste_json(),
        })),
        // Görsel test koşucusu: adım işaretini yazar, dışarıdan devam sinyalini bekler.
        "testAdim" => {
            let klasor = std::env::var("NOTDEFTERI_TEST_DIR").unwrap_or_default();
            if klasor.is_empty() {
                return Ok(json!({ "tamam": true }));
            }
            let kok = std::path::PathBuf::from(&klasor);
            let _ = std::fs::create_dir_all(&kok);
            let ad = metin("ad");
            let not = metin("not");
            let _ = std::fs::write(
                kok.join("adim.json"),
                serde_json::to_string_pretty(&json!({ "ad": ad, "not": not }))
                    .unwrap_or_default(),
            );
            let devam = kok.join("devam.txt");
            let _ = std::fs::remove_file(&devam);
            for _ in 0..300 {
                if devam.exists() {
                    let _ = std::fs::remove_file(&devam);
                    break;
                }
                std::thread::sleep(std::time::Duration::from_millis(100));
            }
            // Bitiş dosyası yalnızca koşucu son adımı okuyup devam sinyali verdiğinde yazılır.
            if ad == "TAMAM" {
                let _ = std::fs::write(kok.join("tamam.json"), "{}");
            }
            Ok(json!({ "tamam": true }))
        }
        _ => Err(format!("Bilinmeyen komut: {cmd}")),
    }
}
