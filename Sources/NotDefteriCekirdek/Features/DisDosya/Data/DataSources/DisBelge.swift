import Foundation
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

/// Notlar klasörü dışındaki metin dosyası: yerinde okunur, yalnızca gerçek değişiklikte ve disk
/// beklenen hâldeyse yazılır.
package final class DisBelge {
    package enum DiskHali: Equatable {
        case ayni, degisti(Data), yok, okunamadi(String)
    }

    package enum KayitSonucu: Equatable {
        case gerekmedi, yazildi, disaridaDegisti(Data), silinmis, hata(String)
    }

    package let url: URL
    /// Açılış/yenileme anındaki metin. Kayıtta değişmez: geri alma bu metne bayt bayt dönebilsin.
    package private(set) var metin: DisMetin
    /// Diskte olduğu bilinen baytlar.
    package private(set) var sonBaytlar: Data
    /// Son kaydedilen metnin ham hâli; satır sonları buna göre korunur.
    private var sonHam: String

    private let yaz: (Data, URL) throws -> Void
    private let enBuyuk: Int

    package init(url: URL, yaz: @escaping (Data, URL) throws -> Void, enBuyuk: Int = 20_000_000) throws {
        self.url = url
        self.yaz = yaz
        self.enBuyuk = enBuyuk
        let veri = try DisBelge.hamOku(url: url, enBuyuk: enBuyuk)
        let cozulen = try DisMetin.coz(veri)
        self.metin = cozulen
        self.sonBaytlar = veri
        self.sonHam = cozulen.ham
    }

    private static func statDurumu(_ url: URL) -> Result<stat, DisDosyaHatasi> {
        var bilgi = stat()
        if stat(url.path, &bilgi) != 0 {
            let kod = errno
            if kod == ENOENT || kod == ENOTDIR { return .failure(.bulunamadi) }
            return .failure(.okunamadi(String(cString: strerror(kod))))
        }
        return .success(bilgi)
    }

    private static func hamOku(url: URL, enBuyuk: Int) throws -> Data {
        let bilgi: stat
        switch statDurumu(url) {
        case .failure(let hata): throw hata
        case .success(let deger): bilgi = deger
        }
        // Sembolik bağ izlenir; hedef sıradan dosya değilse okumaya hiç girmeden reddedilir.
        if (bilgi.st_mode & 0o170000) != 0o100000 { throw DisDosyaHatasi.siradanDosyaDegil }
        if Int64(bilgi.st_size) > Int64(enBuyuk) { throw DisDosyaHatasi.cokBuyuk }
        do {
            let veri = try Data(contentsOf: url)
            if veri.count > enBuyuk { throw DisDosyaHatasi.cokBuyuk }
            return veri
        } catch let hata as DisDosyaHatasi {
            throw hata
        } catch {
            if !FileManager.default.fileExists(atPath: url.path) { throw DisDosyaHatasi.bulunamadi }
            throw DisDosyaHatasi.okunamadi(error.localizedDescription)
        }
    }

    package func diskHali() -> DiskHali {
        do {
            let disk = try DisBelge.hamOku(url: url, enBuyuk: max(enBuyuk, sonBaytlar.count))
            return disk == sonBaytlar ? .ayni : .degisti(disk)
        } catch let hata as DisDosyaHatasi {
            switch hata {
            case .bulunamadi: return .yok
            case .siradanDosyaDegil:
                return .okunamadi(hata.errorDescription ?? "Dosya sıradan bir dosya değil.")
            default:
                return .okunamadi(hata.errorDescription ?? "Dosya okunamadı.")
            }
        } catch {
            return .okunamadi(error.localizedDescription)
        }
    }

    package func kaydet(_ yeniLF: String, onaylananDis: Data? = nil,
                        yenidenOlustur: Bool = false) -> KayitSonucu {
        let ham = satirSonlariniKoru(asil: sonHam, yeni: yeniLF, acilis: metin.ham)
        let bayt = metin.kodla(ham)
        if bayt == sonBaytlar {
            switch diskHali() {
            case .ayni:
                return .gerekmedi
            case .yok:
                if !yenidenOlustur { return .silinmis }
                return yazVeGuncelle(bayt, ham)
            case .degisti(let dis):
                if let onaylananDis, dis == onaylananDis { return yazVeGuncelle(bayt, ham) }
                return .disaridaDegisti(dis)
            case .okunamadi(let neden):
                return .hata(neden)
            }
        }

        // Yazmadan önce disk yeniden okunur; dış değişiklik onaylanmadan ezilmez.
        switch diskHali() {
        case .yok:
            if !yenidenOlustur { return .silinmis }
        case .degisti(let dis):
            if dis == bayt {
                sonBaytlar = dis
                sonHam = ham
                return .gerekmedi
            }
            if dis != onaylananDis { return .disaridaDegisti(dis) }
        case .ayni:
            break
        case .okunamadi(let neden):
            return .hata(neden)
        }
        return yazVeGuncelle(bayt, ham)
    }

    private func yazVeGuncelle(_ bayt: Data, _ ham: String) -> KayitSonucu {
        do {
            try yaz(bayt, url)
            sonBaytlar = bayt
            sonHam = ham
            return .yazildi
        } catch {
            return .hata(error.localizedDescription)
        }
    }

    package func yenidenYukle() throws {
        let veri = try DisBelge.hamOku(url: url, enBuyuk: enBuyuk)
        let cozulen = try DisMetin.coz(veri)
        metin = cozulen
        sonBaytlar = veri
        sonHam = cozulen.ham
    }
}
