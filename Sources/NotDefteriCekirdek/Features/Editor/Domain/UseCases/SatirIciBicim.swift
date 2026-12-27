import Foundation

/// Presentation katmanının `NSAttributedString` parçalarını core'a taşıdığı taşınabilir biçim modeli.
package struct SatirIciBicimParcasi: Equatable {
    package var etkin: Bool
    package var blokIsaretiMi: Bool
    package var ekMi: Bool

    package init(etkin: Bool, blokIsaretiMi: Bool = false, ekMi: Bool = false) {
        self.etkin = etkin
        self.blokIsaretiMi = blokIsaretiMi
        self.ekMi = ekMi
    }
}

/// Biçimin açıkça kapalı bir gerçek metin parçası kalmamışsa toggle açık sayılır.
///
/// Görünmez blok işaretçileri ve ekler biçim taşımaz; aç/kapa kararını bozmaz.
package func satirIciBicimTumuEtkin(parcalar: [SatirIciBicimParcasi]) -> Bool {
    for parca in parcalar where !parca.blokIsaretiMi && !parca.ekMi {
        if !parca.etkin { return false }
    }
    return true
}
