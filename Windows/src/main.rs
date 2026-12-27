#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod depo;
mod komut;

use serde_json::{json, Value};
use std::borrow::Cow;
use std::sync::atomic::{AtomicIsize, Ordering};
use std::sync::Arc;
use tao::dpi::{LogicalPosition, LogicalSize};
use tao::event::{Event, WindowEvent};
use tao::event_loop::{ControlFlow, EventLoopBuilder};
use tao::window::{Fullscreen, WindowBuilder};
use wry::http::{header::CONTENT_TYPE, Response};
use wry::WebViewBuilder;

const INDEX_HTML: &str = include_str!("../assets/index.html");
const STYLE_CSS: &str = include_str!("../assets/style.css");
const APP1: &str = include_str!("../assets/js/01-cekirdek.js");
const APP2: &str = include_str!("../assets/js/02-editor.js");
const APP3: &str = include_str!("../assets/js/03-arayuz.js");
const APP4: &str = include_str!("../assets/js/04-uygulama.js");
const APP5: &str = include_str!("../assets/js/05-test.js");

#[derive(Debug)]
enum KullaniciOlayi {
    Yanit(String),
    Renk(u8, u8, u8),
    Kapat,
}

fn icerik_turu(yol: &str) -> &'static str {
    match yol
        .rsplit('.')
        .next()
        .unwrap_or("")
        .to_lowercase()
        .as_str()
    {
        "html" => "text/html; charset=utf-8",
        "css" => "text/css; charset=utf-8",
        "js" => "text/javascript; charset=utf-8",
        "json" => "application/json; charset=utf-8",
        "png" => "image/png",
        "jpg" | "jpeg" => "image/jpeg",
        "gif" => "image/gif",
        "webp" => "image/webp",
        "bmp" => "image/bmp",
        "svg" => "image/svg+xml",
        "avif" => "image/avif",
        "pdf" => "application/pdf",
        "txt" | "md" => "text/plain; charset=utf-8",
        _ => "application/octet-stream",
    }
}

fn renkoku(metin: &str) -> Option<(u8, u8, u8)> {
    let govde = metin
        .trim()
        .strip_prefix("rgb(")?
        .strip_suffix(')')?;
    let parcalar: Vec<&str> = govde.split(',').map(str::trim).collect();
    if parcalar.len() != 3 {
        return None;
    }
    Some((
        parcalar[0].parse().ok()?,
        parcalar[1].parse().ok()?,
        parcalar[2].parse().ok()?,
    ))
}

fn yanit(govde: Vec<u8>, tur: &str) -> Response<Cow<'static, [u8]>> {
    Response::builder()
        .status(200)
        .header(CONTENT_TYPE, tur)
        .header("Access-Control-Allow-Origin", "*")
        .body(Cow::Owned(govde))
        .unwrap_or_else(|_| Response::new(Cow::Borrowed(&b""[..])))
}

fn protokol_yaniti(istek: wry::http::Request<Vec<u8>>) -> Response<Cow<'static, [u8]>> {
    let uri = istek.uri().to_string();
    let geri_kalan = uri
        .strip_prefix("nd://")
        .or_else(|| uri.strip_prefix("http://nd.localhost/"))
        .or_else(|| uri.strip_prefix("https://nd.localhost/"))
        .unwrap_or("");
    let (ana, yol) = geri_kalan
        .split_once('/')
        .map(|(a, y)| (a, y))
        .unwrap_or((geri_kalan, ""));
    let yol = yol.split('?').next().unwrap_or("");
    let yol = yol.split('#').next().unwrap_or("");

    match ana {
        "app" => {
            if yol.is_empty() || yol == "index.html" {
                let mut html = INDEX_HTML.to_string();
                html = html.replace("{{STYLE}}", STYLE_CSS);
                html = html.replace("{{APP1}}", APP1);
                html = html.replace("{{APP2}}", APP2);
                html = html.replace("{{APP3}}", APP3);
                html = html.replace("{{APP4}}", APP4);
                let test_js = if std::env::var_os("NOTDEFTERI_TEST").is_some() {
                    APP5
                } else {
                    ""
                };
                html = html.replace("{{APP5}}", test_js);
                yanit(html.into_bytes(), "text/html; charset=utf-8")
            } else {
                Response::builder()
                    .status(404)
                    .body(Cow::Borrowed(&b""[..]))
                    .unwrap_or_else(|_| Response::new(Cow::Borrowed(&b""[..])))
            }
        }
        "dosya" => {
            let cozulmus = depo::url_coz(yol);
            let aday = depo::tam(&cozulmus);
            let kok = depo::notlar_klasoru();
            let (Ok(gercek), Ok(kok_gercek)) = (aday.canonicalize(), kok.canonicalize()) else {
                return Response::builder()
                    .status(404)
                    .body(Cow::Borrowed(&b""[..]))
                    .unwrap_or_else(|_| Response::new(Cow::Borrowed(&b""[..])));
            };
            if !gercek.starts_with(&kok_gercek) {
                return Response::builder()
                    .status(403)
                    .body(Cow::Borrowed(&b""[..]))
                    .unwrap_or_else(|_| Response::new(Cow::Borrowed(&b""[..])));
            }
            match std::fs::read(&gercek) {
                Ok(icerik) => {
                    let tur = icerik_turu(&gercek.to_string_lossy());
                    yanit(icerik, tur)
                }
                Err(_) => Response::builder()
                    .status(404)
                    .body(Cow::Borrowed(&b""[..]))
                    .unwrap_or_else(|_| Response::new(Cow::Borrowed(&b""[..]))),
            }
        }
        _ => Response::builder()
            .status(404)
            .body(Cow::Borrowed(&b""[..]))
            .unwrap_or_else(|_| Response::new(Cow::Borrowed(&b""[..]))),
    }
}

#[cfg(windows)]
static HANDLE: AtomicIsize = AtomicIsize::new(0);

#[cfg(windows)]
fn pencere_koseleri(yuvarlak: bool) {
    use std::ffi::c_void;
    extern "system" {
        fn DwmSetWindowAttribute(hwnd: isize, attr: u32, deger: *const c_void, boyut: u32) -> i32;
    }
    const DWMWA_WINDOW_CORNER_PREFERENCE: u32 = 33;
    let tercih: u32 = if yuvarlak { 2 } else { 1 };
    unsafe {
        let _ = DwmSetWindowAttribute(
            HANDLE.load(Ordering::Relaxed),
            DWMWA_WINDOW_CORNER_PREFERENCE,
            &tercih as *const u32 as *const c_void,
            std::mem::size_of::<u32>() as u32,
        );
    }
}

fn main() -> wry::Result<()> {
    depo::sayfa::ilk_kurulum();
    let _ = depo::cop::temizle();

    let ayarlar = depo::ayarlari_yukle();
    let pencere_ayar = ayarlar.get("pencere").cloned().unwrap_or(json!({}));
    // Her açılışta 640x480 başlanır; kullanıcı oturum içinde serbestçe boyutlandırabilir.
    let w: f64 = 640.0;
    let h: f64 = 480.0;
    let px = pencere_ayar.get("x").and_then(Value::as_f64);
    let py = pencere_ayar.get("y").and_then(Value::as_f64);
    let buyuk = false;

    let olay_dongusu = EventLoopBuilder::<KullaniciOlayi>::with_user_event().build();
    let proxy = olay_dongusu.create_proxy();

    let mut pencere_olusturucu = WindowBuilder::new()
        .with_title("Not Defteri")
        .with_decorations(false)
        .with_resizable(true)
        .with_maximized(buyuk)
        .with_inner_size(LogicalSize::new(w.max(460.0), h.max(320.0)))
        .with_min_inner_size(LogicalSize::new(460.0, 320.0));
    if let (Some(x), Some(y)) = (px, py) {
        pencere_olusturucu = pencere_olusturucu.with_position(LogicalPosition::new(x, y));
    }
    let pencere = Arc::new(pencere_olusturucu.build(&olay_dongusu).unwrap());

    #[cfg(windows)]
    {
        use tao::platform::windows::WindowExtWindows;
        HANDLE.store(pencere.hwnd(), Ordering::Relaxed);
        if !buyuk {
            pencere_koseleri(true);
        }
    }

    let proxy_ipc = proxy.clone();
    let pencere_ipc = pencere.clone();
    let proxy_kapat = proxy.clone();
    let proxy_kapat_kapanma = proxy_kapat.clone();

    let webview = WebViewBuilder::new()
        .with_custom_protocol("nd".into(), move |_id, istek| protokol_yaniti(istek))
        .with_url("nd://app/index.html")
        .with_background_color((14, 12, 20, 255))
        .with_devtools(cfg!(debug_assertions))
        .with_ipc_handler(move |istek| {
            let metin = istek.body().to_string();
            let Ok(deger) = serde_json::from_str::<Value>(&metin) else {
                if let Ok(js) = serde_json::to_string(&json!({
                    "id": 0, "ok": false, "hata": "Geçersiz IPC isteği."
                })) {
                    let _ = proxy_ipc.send_event(KullaniciOlayi::Yanit(format!(
                        "window.__ndYanit({js});"
                    )));
                }
                return;
            };
            let id = deger.get("id").cloned().unwrap_or(json!(0));
            let cmd = deger
                .get("cmd")
                .and_then(Value::as_str)
                .unwrap_or("")
                .to_string();
            let args = deger.get("args").cloned().unwrap_or(json!({}));

            if cmd == "arkaRenk" {
                if let Some((r, g, b)) = args.get("renk").and_then(Value::as_str).and_then(renkoku) {
                    let _ = proxy_ipc.send_event(KullaniciOlayi::Renk(r, g, b));
                }
                return;
            }

            if cmd == "pencere" {
                let eylem = args.get("eylem").and_then(Value::as_str).unwrap_or("");
                match eylem {
                    "surukle" => {
                        let _ = pencere_ipc.drag_window();
                    }
                    "buyut" => {
                        let m = pencere_ipc.is_maximized();
                        pencere_ipc.set_maximized(!m);
                        #[cfg(windows)]
                        pencere_koseleri(!pencere_ipc.is_maximized());
                    }
                    "kucult" => pencere_ipc.set_minimized(true),
                    "kapat" => {
                        let _ = proxy_kapat.send_event(KullaniciOlayi::Kapat);
                    }
                    "tamEkran" => {
                        if pencere_ipc.fullscreen().is_some() {
                            pencere_ipc.set_fullscreen(None::<Fullscreen>);
                        } else {
                            pencere_ipc.set_fullscreen(Some(Fullscreen::Borderless(None)));
                        }
                    }
                    "ustte" => {
                        let acik = args.get("acik").and_then(Value::as_bool).unwrap_or(false);
                        pencere_ipc.set_always_on_top(acik);
                    }
                    "durum" => {
                        let durum = json!({
                            "buyuk": pencere_ipc.is_maximized(),
                            "tamEkran": pencere_ipc.fullscreen().is_some(),
                        });
                        if let Ok(js) = serde_json::to_string(&json!({
                            "id": id, "ok": true, "veri": durum
                        })) {
                            let _ = proxy_ipc.send_event(KullaniciOlayi::Yanit(format!(
                                "window.__ndYanit({js});"
                            )));
                        }
                    }
                    _ => {}
                }
                return;
            }

            let proxy = proxy_ipc.clone();
            std::thread::spawn(move || {
                let sonuc = komut::calistir(&cmd, &args);
                let yanit = match sonuc {
                    Ok(veri) => json!({ "id": id, "ok": true, "veri": veri }),
                    Err(hata) => json!({ "id": id, "ok": false, "hata": hata }),
                };
                if let Ok(js) = serde_json::to_string(&yanit) {
                    let _ = proxy.send_event(KullaniciOlayi::Yanit(format!(
                        "window.__ndYanit({js});"
                    )));
                }
            });
        })
        .build(&pencere)?;
    if std::env::var_os("NOTDEFTERI_TEST").is_some() {
        let _ = webview.evaluate_script(
            "window.__ndTest = true; if (document.readyState === 'complete') { window.dispatchEvent(new Event('nd-test')); } else { document.addEventListener('DOMContentLoaded', function () { window.dispatchEvent(new Event('nd-test')); }, { once: true }); }",
        );
    }

    let mut kapatma_basladi = false;
    olay_dongusu.run(move |olay, _hedef, kontrol| {
        *kontrol = ControlFlow::Wait;
        match olay {
            Event::NewEvents(_) => {}
            Event::WindowEvent {
                event: WindowEvent::CloseRequested,
                ..
            } => {
                if !kapatma_basladi {
                    kapatma_basladi = true;
                    // Önce WebView'a bekleyen kaydı bitirme fırsatı verilir.
                    let _ = webview.evaluate_script(
                        "if (window.ndKapat) window.ndKapat(); else window.close();",
                    );
                    let yedek = proxy_kapat_kapanma.clone();
                    std::thread::spawn(move || {
                        std::thread::sleep(std::time::Duration::from_secs(10));
                        let _ = yedek.send_event(KullaniciOlayi::Kapat);
                    });
                }
            }
            Event::UserEvent(KullaniciOlayi::Kapat) => {
                pencere_durumunu_kaydet(&pencere);
                *kontrol = ControlFlow::Exit;
            }
            Event::UserEvent(KullaniciOlayi::Yanit(js)) => {
                let _ = webview.evaluate_script(&js);
            }
            Event::UserEvent(KullaniciOlayi::Renk(r, g, b)) => {
                let _ = webview.set_background_color((r, g, b, 255));
                pencere.set_background_color(Some((r, g, b, 255)));
            }
            _ => {}
        }
    });
}

#[cfg(test)]
mod testler {
    use super::{icerik_turu, renkoku};

    #[test]
    fn renk_okuma() {
        assert_eq!(renkoku("rgb(14, 12, 20)"), Some((14, 12, 20)));
        assert_eq!(renkoku("rgb(300, 1, 2)"), None);
        assert_eq!(renkoku("#0e0c14"), None);
    }

    #[test]
    fn icerik_turu_buyuk_kucuk() {
        assert_eq!(icerik_turu("GORSEL.PNG"), "image/png");
        assert_eq!(icerik_turu("not.MD"), "text/plain; charset=utf-8");
    }
}

fn pencere_durumunu_kaydet(pencere: &tao::window::Window) {
    let olcek = pencere.scale_factor();
    let boyut = pencere.inner_size().to_logical::<f64>(olcek);
    let konum = pencere.outer_position().ok().map(|p| p.to_logical::<f64>(olcek));
    let buyuk = pencere.is_maximized();
    depo::ayar_nesne_guncelle(|map| {
        let eski = map.get("pencere").cloned().unwrap_or(json!({}));
        let x = konum.map(|k| json!(k.x)).unwrap_or_else(|| eski.get("x").cloned().unwrap_or(Value::Null));
        let y = konum.map(|k| json!(k.y)).unwrap_or_else(|| eski.get("y").cloned().unwrap_or(Value::Null));
        map.insert(
            "pencere".into(),
            json!({
                "w": boyut.width.round(),
                "h": boyut.height.round(),
                "x": x,
                "y": y,
                "buyuk": buyuk,
            }),
        );
    });
}
