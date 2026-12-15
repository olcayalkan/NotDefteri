import Foundation

/// Açık notun disk sürümüyle hâlâ aynı olup olmadığını denetler.
package struct DisDegisikligiDenetle: UseCase {
    package struct Girdi {
        package let url: URL
        package let kaydedici: NotKaydedici
        package init(url: URL, kaydedici: NotKaydedici) {
            self.url = url; self.kaydedici = kaydedici
        }
    }

    package enum Sonuc: Equatable {
        case ayni
        case yenidenYukle
        case kaydedilmemisVar
        case dosyaYok
        case okunamadi(String)
        case yedeklenemedi(String)
    }

    private let disSurumuYedekle: (String, URL) throws -> Void

    package init(disSurumuYedekle: @escaping (String, URL) throws -> Void = { try SayfaGecmisi.hemenKaydet(metin: $0, icerikURL: $1) }) {
        self.disSurumuYedekle = disSurumuYedekle
    }

    package func callAsFunction(_ girdi: Girdi) -> Sonuc {
        // Kaydedilmemiş değişiklik varken diskten yenileme yapılmaz.
        if girdi.kaydedici.duzenlendiMi { return .kaydedilmemisVar }
        guard let son = girdi.kaydedici.sonYazilanIcerik else { return .ayni }
        switch DiskDurumu.bak(girdi.url, sonBilinen: son) {
        case .ayni:
            return .ayni
        case .yok:
            return .dosyaYok
        case .okunamadi(let neden):
            return .okunamadi(neden)
        case .degisti:
            // Kendi yazdığımız sürüm yeniden yüklemeden önce geçmişe girmelidir.
            if girdi.kaydedici.kendiYazdigiMi {
                do { try disSurumuYedekle(son, girdi.url) }
                catch { return .yedeklenemedi(error.localizedDescription) }
            }
            return .yenidenYukle
        }
    }
}
