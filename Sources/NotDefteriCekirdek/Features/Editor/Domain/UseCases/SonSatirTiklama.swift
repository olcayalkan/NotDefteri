import Foundation

/// Metnin son satırının altındaki boş alana tıklama "altına yaz" niyetidir.
///
/// Yazının başlaması gereken konum, son görünür karakterin paragrafının sonudur: sondaki
/// boş satırlar böylece yazının altında kalır, araya boşluk girmez.
package func sonSatirAltinaTiklamaHedefi(_ belge: NSAttributedString) -> Int {
    guard belge.length > 0 else { return 0 }
    let ns = (belge as? NSMutableAttributedString)?.mutableString ?? (belge.string as NSString)
    // Sondaki boş ama yapısal satır (boş uyarı/madde) atlanırsa imleç bloğun başına düşer
    // ve yazı bloğun üstüne çıkar; böyle satırda hedef belgenin sonudur.
    if (kKutuAnahtarlari + [kMetinBloguAnahtari, kBaslikSeviyesiAnahtari]).contains(where: {
        belge.attribute($0, at: belge.length - 1, effectiveRange: nil) != nil }) { return belge.length }
    var konum = belge.length - 1
    while konum > 0 {
        let c = ns.character(at: konum)
        if c != 0x0A && c != 0x0D && c != 0x20 && c != 0x09 && c != 0x200B { break }
        konum -= 1
    }
    return NSMaxRange(ns.paragraphRange(for: NSRange(location: konum, length: 0)))
}

/// Kutunun (kod/uyarı) hemen altında yazılabilir boş bir düz satır varsa başlangıç konumunu
/// döndürür. Kutu içindeki satır sonu boş satır sayılmaz; oraya yazmak kodu sürdürür.
package func kutuAltindakiBosSatirKonumu(_ belge: NSAttributedString, konum: Int) -> Int? {
    guard belge.length > 0 else { return nil }
    let k = min(max(0, konum), belge.length - 1)
    let tumu = NSRange(location: 0, length: belge.length)
    var kutu = NSRange()
    guard belge.attribute(kKodBloguAnahtari, at: k, longestEffectiveRange: &kutu, in: tumu) != nil ||
          belge.attribute(kUyariKutusuAnahtari, at: k, longestEffectiveRange: &kutu, in: tumu) != nil else { return nil }
    let alt = NSMaxRange(kutu)
    let ns = (belge as? NSMutableAttributedString)?.mutableString ?? (belge.string as NSString)
    guard alt < belge.length, ns.character(at: alt) == 0x0A,
          !(kKutuAnahtarlari + [kMetinBloguAnahtari, kBaslikSeviyesiAnahtari]).contains(where: {
              belge.attribute($0, at: alt, effectiveRange: nil) != nil }) else { return nil }
    return alt
}
