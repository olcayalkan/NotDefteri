import Foundation
import XCTest
@testable import NotDefteriCekirdek
@testable import NotDefteriLinux

final class LinuxPanoHTMLTestleri: XCTestCase {
    private func parcalar(_ html: String, _ anahtar: NSAttributedString.Key, kaynak: Bool = false) -> [String] {
        let sonuc = LinuxPanoHTML.cevir(html, kaynak: kaynak)
        var bulunan: [String] = []
        sonuc.enumerateAttribute(anahtar, in: NSRange(location: 0, length: sonuc.length)) { deger, aralik, _ in
            if deger != nil { bulunan.append((sonuc.string as NSString).substring(with: aralik)) }
        }
        return bulunan
    }

    func testMaddeImiVeTekBasinaBirlestiriciIsaretCokmez() {
        for kaynak in [false, true] {
            for isaret in ["\u{301}", "\u{200D}"] {
                for bosluk in [" ", "   ", "\t"] {
                    let sonuc = LinuxPanoHTML.cevir("•\(bosluk)\(isaret)", kaynak: kaynak)
                    XCTAssertEqual(Array(sonuc.string.utf16), Array("• \(isaret)".utf16))
                    XCTAssertNotNil(sonuc.attributes(at: sonuc.length - 1, effectiveRange: nil))
                }
            }
        }
    }

    func testBosluklarSilininceBicimAyniHarflerdeKalir() {
        let html = "<p>bir </p><p>i\u{200B}ki </p><p>üç <b>kalın</b> <i>eğik</i> <a href=\"https://a.b/\">bağ</a> son</p>"
        for kaynak in [false, true] {
            XCTAssertEqual(LinuxPanoHTML.cevir(html, kaynak: kaynak).string, "bir\niki\nüç kalın eğik bağ son\n")
            XCTAssertEqual(parcalar(html, kKalinAnahtari, kaynak: kaynak), ["kalın"])
            XCTAssertEqual(parcalar(html, kItalikAnahtari, kaynak: kaynak), ["eğik"])
            XCTAssertEqual(parcalar(html, kBaglantiAnahtari, kaynak: kaynak), ["bağ"])
        }
    }
}
