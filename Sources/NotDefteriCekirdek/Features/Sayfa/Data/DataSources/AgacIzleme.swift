import Foundation

/// Ağaç yapısının sırasız özeti; tarih sıralaması otomatik kayıtta değiştiği için sıra bilerek yok.
/// Bayt kullanılır çünkü String ==, NFC/NFD farkını gizler.
package func agacYapisi(_ dugumler: [AgacDugumu]) -> Set<[UInt8]> {
    var sonuc = Set<[UInt8]>()
    for dugum in dugumler {
        var baytlar = Array(dugum.klasorURL.path.utf8)
        baytlar.append(0)
        baytlar += Array((dugum.icerikURL?.path ?? "").utf8)
        baytlar.append(0)
        baytlar.append(dugum.sabit ? UInt8(ascii: "1") : UInt8(ascii: "0"))
        sonuc.insert(baytlar)
        sonuc.formUnion(agacYapisi(dugum.cocuklar))
    }
    return sonuc
}

package enum AgacOlayi: Equatable {
    case yok, icerik, yapi
}

/// İzleyici yolunu ağacın yeniden kurulup kurulmayacağına çevirir; yollar `.path` yazılışındadır.
package func agacOlayi(_ url: URL, bilinenNotlar: Set<String>, bilinenKlasorler: Set<String>) -> AgacOlayi {
    let ad = url.lastPathComponent
    // Gizli dosyalar (geçmiş, sıra, atomik yazım kalıntıları) ağacı değiştirmez.
    if ad.hasPrefix(".") { return .yok }
    if ad == "ekler" || ad == kGorsellerKlasorAdi { return .yok }
    let yol = url.path
    var klasorMu: ObjCBool = false
    let varMi = FileManager.default.fileExists(atPath: url.path, isDirectory: &klasorMu)
    // Klasör sayfasında hem not hem klasör yolu bilinir; not denetimi önce gelir.
    if bilinenNotlar.contains(yol) { return varMi ? .icerik : .yapi }
    // Bilinen klasörde her olay (silinme ya da silinip yeniden kurulma) yapı değişimidir.
    if bilinenKlasorler.contains(yol) { return .yapi }
    guard varMi, klasorMu.boolValue || url.pathExtension.lowercased() == "md" else { return .yok }
    return .yapi
}
