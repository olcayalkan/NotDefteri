import Foundation

package struct DisMetin: Equatable {
    package enum Kodlama: Equatable {
        case utf8, utf8BOM, utf16LE, utf16BE
    }

    package enum DisDosyaHatasi: LocalizedError, Equatable {
        case metinDegil, kodlamaTaninmadi, cokBuyuk, siradanDosyaDegil, bulunamadi, okunamadi(String)

        package var errorDescription: String? {
            switch self {
            case .metinDegil:
                return "Dosya metin değil; ikili veri (NUL karakteri) içeriyor. Dosyaya dokunulmadı."
            case .kodlamaTaninmadi:
                return "Dosya kodlaması tanınamadı. Yalnızca UTF-8 ve BOM'lu UTF-16 desteklenir; dosyaya dokunulmadı."
            case .cokBuyuk:
                return "Dosya izin verilen en büyük boyutu aşıyor; dosyaya dokunulmadı."
            case .siradanDosyaDegil:
                return "Yalnızca sıradan dosyalar açılabilir; klasör, FIFO veya aygıt okunmadı."
            case .bulunamadi:
                return "Dosya bulunamadı."
            case .okunamadi(let neden):
                return "Dosya okunamadı: \(neden)"
            }
        }
    }

    package let kodlama: Kodlama
    package let ham: String

    package init(kodlama: Kodlama, ham: String) {
        self.kodlama = kodlama
        self.ham = ham
    }

    // String == kanonik eşdeğerlik kullanır; NFD/NFC farkını gizlememek için bayt karşılaştırılır.
    package static func == (sol: DisMetin, sag: DisMetin) -> Bool {
        sol.kodlama == sag.kodlama && sol.ham.utf8.elementsEqual(sag.ham.utf8)
    }

    package func kodla(_ ham: String) -> Data {
        switch kodlama {
        case .utf8:
            return Data(ham.utf8)
        case .utf8BOM:
            var veri = Data([0xEF, 0xBB, 0xBF])
            veri.append(contentsOf: ham.utf8)
            return veri
        case .utf16LE:
            var veri = Data([0xFF, 0xFE])
            for skaler in ham.unicodeScalars {
                if skaler.value <= 0xFFFF {
                    veri.append(UInt8(skaler.value & 0xFF))
                    veri.append(UInt8((skaler.value >> 8) & 0xFF))
                } else {
                    let v = skaler.value - 0x10000
                    let yuksek = 0xD800 + (v >> 10)
                    let dusuk = 0xDC00 + (v & 0x3FF)
                    for birim in [yuksek, dusuk] {
                        veri.append(UInt8(birim & 0xFF))
                        veri.append(UInt8((birim >> 8) & 0xFF))
                    }
                }
            }
            return veri
        case .utf16BE:
            var veri = Data([0xFE, 0xFF])
            for skaler in ham.unicodeScalars {
                if skaler.value <= 0xFFFF {
                    veri.append(UInt8((skaler.value >> 8) & 0xFF))
                    veri.append(UInt8(skaler.value & 0xFF))
                } else {
                    let v = skaler.value - 0x10000
                    let yuksek = 0xD800 + (v >> 10)
                    let dusuk = 0xDC00 + (v & 0x3FF)
                    for birim in [yuksek, dusuk] {
                        veri.append(UInt8((birim >> 8) & 0xFF))
                        veri.append(UInt8(birim & 0xFF))
                    }
                }
            }
            return veri
        }
    }

    package var gorunen: String {
        let baytlar = Array(ham.utf8)
        if !baytlar.contains(13) { return ham }
        var sonuc = [UInt8]()
        sonuc.reserveCapacity(baytlar.count)
        var i = 0
        while i < baytlar.count {
            let b = baytlar[i]
            if b == 13 {
                if i + 1 < baytlar.count, baytlar[i + 1] == 10 { i += 1 }
                sonuc.append(10)
            } else {
                sonuc.append(b)
            }
            i += 1
        }
        return String(decoding: sonuc, as: UTF8.self)
    }

    package static func coz(_ veri: Data) throws -> DisMetin {
        let baytlar = Array(veri)
        let kodlama: Kodlama
        var baslangic = 0
        if baytlar.count >= 3, baytlar[0] == 0xEF, baytlar[1] == 0xBB, baytlar[2] == 0xBF {
            kodlama = .utf8BOM
            baslangic = 3
        } else if baytlar.count >= 4, baytlar[0] == 0xFF, baytlar[1] == 0xFE,
                  baytlar[2] == 0x00, baytlar[3] == 0x00 {
            // UTF-32 LE BOM'u UTF-16 LE sanılmamalı.
            throw DisDosyaHatasi.kodlamaTaninmadi
        } else if baytlar.count >= 2, baytlar[0] == 0xFF, baytlar[1] == 0xFE {
            kodlama = .utf16LE
            baslangic = 2
        } else if baytlar.count >= 2, baytlar[0] == 0xFE, baytlar[1] == 0xFF {
            kodlama = .utf16BE
            baslangic = 2
        } else {
            kodlama = .utf8
        }

        let govde = baytlar[baslangic...]
        let ham: String
        switch kodlama {
        case .utf8, .utf8BOM:
            ham = try utf8Coz(Array(govde))
        case .utf16LE:
            ham = try utf16Coz(Array(govde), kucukUc: true)
        case .utf16BE:
            ham = try utf16Coz(Array(govde), kucukUc: false)
        }
        let sonuc = DisMetin(kodlama: kodlama, ham: ham)
        // Geri kodlanınca bayt bayt aynı olmayan girdi bozuk veya desteklenmeyen demektir.
        guard sonuc.kodla(ham) == veri else { throw DisDosyaHatasi.kodlamaTaninmadi }
        return sonuc
    }

    private static func utf8Coz(_ baytlar: [UInt8]) throws -> String {
        var skalarlar = String.UnicodeScalarView()
        var i = 0
        func devam(_ k: Int) throws -> UInt32 {
            guard k < baytlar.count, baytlar[k] & 0xC0 == 0x80 else { throw DisDosyaHatasi.kodlamaTaninmadi }
            return UInt32(baytlar[k] & 0x3F)
        }
        while i < baytlar.count {
            let b = baytlar[i]
            let deger: UInt32
            if b < 0x80 {
                if b == 0 { throw DisDosyaHatasi.metinDegil }
                deger = UInt32(b)
                i += 1
            } else if b >= 0xC2 && b <= 0xDF {
                let d1 = try devam(i + 1)
                deger = (UInt32(b & 0x1F) << 6) | d1
                i += 2
            } else if b >= 0xE0 && b <= 0xEF {
                guard i + 2 < baytlar.count else { throw DisDosyaHatasi.kodlamaTaninmadi }
                let b1 = baytlar[i + 1]
                if b == 0xE0 && (b1 < 0xA0 || b1 > 0xBF) { throw DisDosyaHatasi.kodlamaTaninmadi }
                if b == 0xED && (b1 < 0x80 || b1 > 0x9F) { throw DisDosyaHatasi.kodlamaTaninmadi }
                let d1 = try devam(i + 1)
                let d2 = try devam(i + 2)
                deger = (UInt32(b & 0x0F) << 12) | (d1 << 6) | d2
                i += 3
            } else if b >= 0xF0 && b <= 0xF4 {
                guard i + 3 < baytlar.count else { throw DisDosyaHatasi.kodlamaTaninmadi }
                let b1 = baytlar[i + 1]
                if b == 0xF0 && (b1 < 0x90 || b1 > 0xBF) { throw DisDosyaHatasi.kodlamaTaninmadi }
                if b == 0xF4 && (b1 < 0x80 || b1 > 0x8F) { throw DisDosyaHatasi.kodlamaTaninmadi }
                let d1 = try devam(i + 1)
                let d2 = try devam(i + 2)
                let d3 = try devam(i + 3)
                deger = (UInt32(b & 0x07) << 18) | (d1 << 12) | (d2 << 6) | d3
                i += 4
            } else {
                throw DisDosyaHatasi.kodlamaTaninmadi
            }
            guard let skaler = Unicode.Scalar(deger) else { throw DisDosyaHatasi.kodlamaTaninmadi }
            if skaler.value == 0 { throw DisDosyaHatasi.metinDegil }
            skalarlar.append(skaler)
        }
        return String(skalarlar)
    }

    private static func utf16Coz(_ baytlar: [UInt8], kucukUc: Bool) throws -> String {
        guard baytlar.count % 2 == 0 else { throw DisDosyaHatasi.kodlamaTaninmadi }
        var birimler = [UInt16]()
        birimler.reserveCapacity(baytlar.count / 2)
        var i = 0
        while i < baytlar.count {
            let a = UInt16(baytlar[i]), b = UInt16(baytlar[i + 1])
            birimler.append(kucukUc ? (a | (b << 8)) : ((a << 8) | b))
            i += 2
        }
        var skalarlar = String.UnicodeScalarView()
        var j = 0
        while j < birimler.count {
            let birim = birimler[j]
            let deger: UInt32
            if birim >= 0xD800 && birim <= 0xDBFF {
                guard j + 1 < birimler.count, birimler[j + 1] >= 0xDC00, birimler[j + 1] <= 0xDFFF else {
                    throw DisDosyaHatasi.kodlamaTaninmadi
                }
                let dusuk = UInt32(birimler[j + 1])
                deger = 0x10000 + ((UInt32(birim) - 0xD800) << 10) + (dusuk - 0xDC00)
                j += 2
            } else if birim >= 0xDC00 && birim <= 0xDFFF {
                throw DisDosyaHatasi.kodlamaTaninmadi
            } else {
                if birim == 0 { throw DisDosyaHatasi.metinDegil }
                deger = UInt32(birim)
                j += 1
            }
            guard let skaler = Unicode.Scalar(deger) else { throw DisDosyaHatasi.kodlamaTaninmadi }
            if skaler.value == 0 { throw DisDosyaHatasi.metinDegil }
            skalarlar.append(skaler)
        }
        return String(skalarlar)
    }
}

package typealias Kodlama = DisMetin.Kodlama
package typealias DisDosyaHatasi = DisMetin.DisDosyaHatasi
