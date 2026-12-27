import XCTest
@testable import NotDefteriCekirdek

final class SatirIciBicimTestleri: XCTestCase {
    func testBlokIsaretiVeEkAcKapaKarariniBozmaz() {
        let parcalar = [
            SatirIciBicimParcasi(etkin: true),
            SatirIciBicimParcasi(etkin: false, blokIsaretiMi: true),
            SatirIciBicimParcasi(etkin: false, ekMi: true),
        ]
        XCTAssertTrue(satirIciBicimTumuEtkin(parcalar: parcalar))
    }

    func testKapaliGercekMetinVarkenKapaliKalir() {
        XCTAssertFalse(satirIciBicimTumuEtkin(parcalar: [
            SatirIciBicimParcasi(etkin: true),
            SatirIciBicimParcasi(etkin: false),
            SatirIciBicimParcasi(etkin: false, blokIsaretiMi: true),
        ]))
    }

    func testYalnizIsaretciVeEkVarsaAcikSayilir() {
        XCTAssertTrue(satirIciBicimTumuEtkin(parcalar: [
            SatirIciBicimParcasi(etkin: false, blokIsaretiMi: true),
            SatirIciBicimParcasi(etkin: false, ekMi: true),
        ]))
    }
}
