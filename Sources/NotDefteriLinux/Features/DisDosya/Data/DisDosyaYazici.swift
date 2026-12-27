import CGtk
import Foundation
#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif

/// Dış dosyayı yerinde yazar. GIO izinleri ve sahibi korur; koruyamayacağı durumda (sabit bağ,
/// başkasının dosyası) geçici dosyayla değiştirmek yerine aynı dosyanın içine yazar.
enum DisDosyaYazici {
    struct Hata: LocalizedError {
        let errorDescription: String?
    }

    /// Gerçek yol POSIX realpath ile çözülür; URL standardizasyonu `..` parçalarını bağ
    /// çözülmeden indirgeyip başka dosyanın üzerine yazılmasına yol açabilir.
    /// Kopuk bağda hedef henüz yoktur; ebeveyn çözülüp son bileşenin bağı okunarak ham yol
    /// olarak birleştirilir ve `..` çekirdeğe bırakılır.
    private static func hedef(_ url: URL) throws -> String {
        var yol = url.path
        var bagSayisi = 0
        while true {
            if let cozulen = realpath(yol, nil) {
                defer { free(UnsafeMutableRawPointer(cozulen)) }
                return String(cString: cozulen)
            }
            let kod = errno
            guard kod == ENOENT else {
                throw Hata(errorDescription: String(cString: strerror(kod)))
            }
            let nsYol = yol as NSString
            let son = nsYol.lastPathComponent
            let ustGirdi = nsYol.deletingLastPathComponent
            let ust = ustGirdi.isEmpty ? "." : ustGirdi
            guard let cozulenUst = realpath(ust, nil) else {
                let ustKod = errno
                throw Hata(errorDescription: "Dosya klasörü çözülemedi: \(String(cString: strerror(ustKod)))")
            }
            let ustYolu: String
            do {
                defer { free(UnsafeMutableRawPointer(cozulenUst)) }
                ustYolu = String(cString: cozulenUst)
            }
            let tam = ustYolu.hasSuffix("/") ? ustYolu + son : ustYolu + "/" + son
            var bilgi = stat()
            if lstat(tam, &bilgi) != 0 {
                let lstatKodu = errno
                guard lstatKodu == ENOENT else {
                    throw Hata(errorDescription: String(cString: strerror(lstatKodu)))
                }
                return tam
            }
            guard (bilgi.st_mode & 0o170000) == 0o120000 else { return tam }
            bagSayisi += 1
            guard bagSayisi <= 40 else {
                throw Hata(errorDescription: "Sembolik bağ çok derin; hedef çözülemedi.")
            }
            let hedefYolu = try bagHedefi(tam)
            yol = hedefYolu.hasPrefix("/") ? hedefYolu : ustYolu + "/" + hedefYolu
        }
    }

    private static func bagHedefi(_ yol: String) throws -> String {
        var boyut = 256
        while true {
            var tampon = [CChar](repeating: 0, count: boyut)
            let okunan = tampon.withUnsafeMutableBufferPointer { tamponPtr in
                readlink(yol, tamponPtr.baseAddress!, tamponPtr.count - 1)
            }
            if okunan < 0 {
                let kod = errno
                throw Hata(errorDescription: "Sembolik bağ okunamadı: \(String(cString: strerror(kod)))")
            }
            if okunan < boyut - 1 {
                let veri = Data(bytes: tampon, count: okunan)
                guard let metin = String(data: veri, encoding: .utf8) else {
                    throw Hata(errorDescription: "Sembolik bağ hedefi UTF-8 değil.")
                }
                return metin
            }
            boyut *= 2
        }
    }

    static func yaz(_ veri: Data, _ url: URL) throws {
        // Bağ önce çözülür: yoksa GIO bağlı dosyayı atomik değiştirmek yerine içini boşaltıp yazar.
        let dosya = g_file_new_for_path(try hedef(url))!
        defer { g_object_unref(UnsafeMutableRawPointer(dosya)) }
        var hata: UnsafeMutablePointer<GError>?
        // Boş dosyada taban adresi nil olabilir; GIO nil içerik kabul etmez.
        let baytlar = [UInt8](veri) + [0]
        let oldu = baytlar.withUnsafeBytes {
            g_file_replace_contents(dosya, $0.bindMemory(to: CChar.self).baseAddress, gsize(veri.count), nil, 0,
                                    GFileCreateFlags(rawValue: 0), nil, nil, &hata)
        }
        guard oldu != 0 else {
            let neden = hata.map { String(cString: $0.pointee.message) } ?? "Bilinmeyen hata"
            if let hata { g_error_free(hata) }
            throw Hata(errorDescription: neden)
        }
    }
}
