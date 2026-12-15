import Foundation
import XCTest
@testable import NotDefteriCekirdek

/// Yapıştırma sadeleştirmesi metni kısaltıp uzatırken öznitelikler aynı harflerde kalmalı.
/// Linux'ta `mutableString` öznitelik tablosunu güncellemediği için biçim kayıyor, metin
/// uzadığında da uygulama çöküyordu.
final class YapistirmaSadelestirmeTestleri: XCTestCase {
    /// `[` ile `]` arasını kalın yapıp çevirir; sonucu aynı gösterimle döndürür.
    private func cevir(_ gosterim: String) -> String {
        let gelen = NSMutableAttributedString(string: "")
        for (sira, parca) in gosterim.components(separatedBy: CharacterSet(charactersIn: "[]")).enumerated() where !parca.isEmpty {
            gelen.append(NSAttributedString(string: parca, attributes: sira % 2 == 1 ? [kKalinAnahtari: true] : [:]))
        }
        let sonuc = disIcerigiNotBicimineCevir(gelen)
        let ns = sonuc.string as NSString
        var metin = ""
        sonuc.enumerateAttribute(kKalinAnahtari, in: NSRange(location: 0, length: sonuc.length)) { deger, aralik, _ in
            metin += deger == nil ? ns.substring(with: aralik) : "[" + ns.substring(with: aralik) + "]"
        }
        return metin
    }

    /// Swift `==` birleşen dizilerde kanonik eşitliğe bakar; burada kod birimleri karşılaştırılır.
    private func esit(_ gosterim: String, _ beklenen: String, line: UInt = #line) {
        XCTAssertEqual(Array(cevir(gosterim).utf16), Array(beklenen.utf16), gosterim.debugDescription, line: line)
    }

    func testMaddeImindenSonraTekBasinaBirlestiriciIsaretCokmez() {
        for isaret in ["\u{301}", "\u{200D}", "\u{FE0F}"] {
            for bosluk in [" ", "   ", "\t", " \t "] {
                esit("•\(bosluk)\(isaret)", "• \(isaret)")
                esit("•\(bosluk)\(isaret)a[KAL]son", "• \(isaret)a[KAL]son")
            }
        }
    }

    func testMetinKisalincaKalinAyniHarflerdeKalir() {
        esit("a\u{200B}b[KAL]son", "ab[KAL]son")
        esit("\u{FEFF}a[KAL]son", "a[KAL]son")
        esit("a\r\nb[KAL]son", "a\nb[KAL]son")
        esit("a  \nb[KAL]son", "a\nb[KAL]son")
        esit("\t•\tb[KAL]son", "• b[KAL]son")
        esit("a[KA\u{200B}L]son", "a[KAL]son")
        esit("a[KAL \u{200B}]\nson", "a[KAL]\nson")
        esit("a[KAL]  ", "a[KAL]")
        esit("\u{200B}[ ]\u{200B}", "")
    }

    func testBoyDegismeyenKurallarBicimiKorur() {
        esit("a\u{A0}b\r[KAL]\u{2028}son\u{2029}x", "a b\n[KAL]\nson\nx")
        esit("a[KAL]son", "a[KAL]son")
    }
}
