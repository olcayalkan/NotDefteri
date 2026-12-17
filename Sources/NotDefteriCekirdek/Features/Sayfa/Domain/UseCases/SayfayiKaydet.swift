import Foundation

/// Sayfayı yazar; yazıldıysa sürüm geçmişine ekler. Kaydedici pencereye özeldir (otomatik
/// kayıt durumu), bu yüzden girdiyle gelir.
package struct SayfayiKaydet: UseCase {
    package struct Girdi {
        package let metin: String
        package let url: URL
        package let mevcutURL: URL?
        package let kaydedici: NotKaydedici
        package init(metin: String, url: URL, mevcutURL: URL?, kaydedici: NotKaydedici) {
            self.metin = metin; self.url = url; self.mevcutURL = mevcutURL; self.kaydedici = kaydedici
        }
    }

    private let gecmiseEkle: (String, URL) -> Void
    private let disSurumuYedekle: (String, URL) throws -> Void
    package init(gecmiseEkle: @escaping (String, URL) -> Void = { SayfaGecmisi.kaydet(metin: $0, icerikURL: $1) },
                 disSurumuYedekle: @escaping (String, URL) throws -> Void = { try SayfaGecmisi.hemenKaydet(metin: $0, icerikURL: $1) }) {
        self.gecmiseEkle = gecmiseEkle
        self.disSurumuYedekle = disSurumuYedekle
    }

    package func callAsFunction(_ girdi: Girdi) -> NotKaydedici.Sonuc {
        var sonuc = girdi.kaydedici.yaz(metin: girdi.metin, url: girdi.url, mevcutURL: girdi.mevcutURL)
        if case .disaridaDegismis(let dis) = sonuc {
            var disSurum = dis
            // Dış sürümü önce geçmişe al; arada yine değişirse en çok 3 tur denenir.
            for _ in 0..<3 {
                do { try disSurumuYedekle(disSurum, girdi.url) }
                catch { return .basarisiz("Dosya dışarıdan değişmiş ve o sürüm geçmişe alınamadı; üzerine yazılmadı: \(error.localizedDescription)") }
                sonuc = girdi.kaydedici.yaz(metin: girdi.metin, url: girdi.url, mevcutURL: girdi.mevcutURL,
                                            yedeklenenDisSurum: disSurum)
                switch sonuc {
                case .yazildi, .gerekmedi:
                    gecmiseEkle(girdi.metin, girdi.url)
                    return .yazildiDisSurumGecmiste
                case .disaridaDegismis(let yeni):
                    disSurum = yeni
                case .basarisiz, .yazildiDisSurumGecmiste:
                    return sonuc
                }
            }
            return .basarisiz("Dosya dışarıda değişmeye devam ettiği için üzerine yazılmadı.")
        }
        if sonuc == .yazildi { gecmiseEkle(girdi.metin, girdi.url) }
        return sonuc
    }
}
