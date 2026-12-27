#if os(Linux)
import XCTest
@testable import NotDefteriCekirdek

/// Linux'ta not klasörünün yeri. Her test kendi geçici ev klasöründe çalışır.
final class BelgelerKlasoruTestleri: GeciciKokTestCase {
    private let adlar = ["HOME", "CFFIXED_USER_HOME", "XDG_DOCUMENTS_DIR", "XDG_CONFIG_HOME"]
    private var eskiler: [String: String] = [:]

    override func setUpWithError() throws {
        try super.setUpWithError()
        eskiler = ProcessInfo.processInfo.environment.filter { adlar.contains($0.key) }
        for ad in adlar { unsetenv(ad) }
        unsetenv("NOTDEFTERI_KOK")
        setenv("HOME", kok.path, 1)
        setenv("CFFIXED_USER_HOME", kok.path, 1)
        // Ev klasörü değişmediyse gerçek klasörlere dokunmadan dur.
        guard fm.homeDirectoryForCurrentUser.standardizedFileURL.path == kok.standardizedFileURL.path else {
            XCTFail("ev klasörü değiştirilemedi"); throw CocoaError(.fileNoSuchFile)
        }
    }

    override func tearDownWithError() throws {
        for ad in adlar { if let eski = eskiler[ad] { setenv(ad, eski, 1) } else { unsetenv(ad) } }
        try super.tearDownWithError()
    }

    /// `<klasor>/user-dirs.dirs` dosyasını yazar.
    private func ayarYaz(_ icerik: String, klasor: String = ".config") throws {
        let k = kok.appendingPathComponent(klasor, isDirectory: true)
        try fm.createDirectory(at: k, withIntermediateDirectories: true)
        try icerik.write(to: k.appendingPathComponent("user-dirs.dirs"), atomically: true, encoding: .utf8)
    }

    /// Not klasörünün geçici ev klasörüne göre yolu; klasörün oluştuğunu da denetler.
    private func yer(dosya: StaticString = #filePath, satir: UInt = #line) -> String {
        let yol = notlarKlasoru().standardizedFileURL.path
        XCTAssertTrue(fm.fileExists(atPath: yol), "klasör oluşmadı: \(yol)", file: dosya, line: satir)
        let ev = kok.standardizedFileURL.path + "/"
        return yol.hasPrefix(ev) ? String(yol.dropFirst(ev.count)) : yol
    }

    // MARK: - Ortam değişkeni ve user-dirs.dirs dosyası

    /// XDG_DOCUMENTS_DIR ortam değişkeni ayarlıysa, not klasörü o klasörün altında açılır.
    func testOrtamDegeriBelgelerKlasorunuBelirler() {
        setenv("XDG_DOCUMENTS_DIR", kok.path + "/Ortam", 1)
        XCTAssertEqual(yer(), "Ortam/NotDefteri")
    }

    /// user-dirs.dirs dosyasındaki XDG_ kayıtları taranır; yorum satırı ve
    /// diğer XDG_ satırları (masaüstü vb.) belgeler yolunu etkilemez.
    func testUserDirsDosyasindakiBelgelerKaydiTaranir() throws {
        let icerik =
            "# açıklama\n" +
            "XDG_DESKTOP_DIR=\"$HOME/Masa\"\n" +
            "XDG_DOCUMENTS_DIR=\"$HOME/Belgeler\"\n"
        try ayarYaz(icerik)
        XCTAssertEqual(yer(), "Belgeler/NotDefteri")
    }

    /// Ortam değişkeninde göreli yol varsa bu değer yok sayılır
    /// ve dosyadaki mutlak $HOME yoluna düşülür.
    func testGoreliOrtamDegeriDosyayaDusurur() throws {
        setenv("XDG_DOCUMENTS_DIR", "goreli/yol", 1)
        try ayarYaz("XDG_DOCUMENTS_DIR=\"$HOME/Belgeler\"\n")
        XCTAssertEqual(yer(), "Belgeler/NotDefteri")
    }

    /// Dosyada göreli yol yazılmışsa bu değer de yok sayılır
    /// ve varsayılan Documents klasörüne dönülür.
    func testGoreliDosyaDegeriVarsayilanaDusurur() throws {
        try ayarYaz("XDG_DOCUMENTS_DIR=\"goreli\"\n")
        XCTAssertEqual(yer(), "Documents/NotDefteri")
    }

    /// Ne ortam değişkeni ne ayar dosyası varsa varsayılan Documents/NotDefteri kullanılır.
    func testHicBelirtiOlmayincaVarsayilanKlasorKullanilir() {
        XCTAssertEqual(yer(), "Documents/NotDefteri")
    }

    /// Ayar dosyasındaki tırnaklı değerde \" kaçışı açılır; ters bölü klasör adından kalkar.
    func testKlasorAdindakiTirnakEscapelerindenArinir() throws {
        try ayarYaz("XDG_DOCUMENTS_DIR=\"$HOME/a\\\"b\"\n")
        XCTAssertEqual(yer(), "a\"b/NotDefteri")
    }

    // MARK: - XDG_CONFIG_HOME ve $HOME genişletmesi

    /// XDG_CONFIG_HOME ayar klasörünü yönlendirir; alt klasördeki
    /// user-dirs.dirs dosyası okunur.
    func testXdgConfigHomeAltindaAyarDosyasiOkunur() throws {
        try ayarYaz("XDG_DOCUMENTS_DIR=\"$HOME/Ozel\"\n", klasor: "ayar")
        setenv("XDG_CONFIG_HOME", kok.path + "/ayar", 1)
        XCTAssertEqual(yer(), "Ozel/NotDefteri")
    }

    /// XDG_CONFIG_HOME göreliyse yok sayılır ve standart .config
    /// altındaki user-dirs.dirs dosyası kullanılır.
    func testGoreliXdgConfigHomeYoksayilir() throws {
        setenv("XDG_CONFIG_HOME", "ayar", 1)
        try ayarYaz("XDG_DOCUMENTS_DIR=\"$HOME/Belgeler\"\n")
        XCTAssertEqual(yer(), "Belgeler/NotDefteri")
    }

    /// Değer tam olarak $HOME ise, NotDefteri klasörü ev klasörünün kendisine açılır.
    func testTamHomeYoluEvKlasoruneAcilir() throws {
        try ayarYaz("XDG_DOCUMENTS_DIR=\"$HOME\"\n")
        XCTAssertEqual(yer(), "NotDefteri")
    }

    /// $HOME öneki yalnızca satır başındaki tam değişken adıyla genişletilir;
    /// $HOMEX gibi adlar tanınmaz ve değer göreli sayılarak varsayılana dönülür.
    func testHomeOneginiBaskaDegiskendeGenisletmez() throws {
        try ayarYaz("XDG_DOCUMENTS_DIR=\"$HOMEX/a\"\n")
        XCTAssertEqual(yer(), "Documents/NotDefteri")
    }

    // MARK: - NOTDEFTERI_KOK

    /// NOTDEFTERI_KOK en yüksek öncelikle, klasör henüz yoksa bile o yol doğrudan kullanılır.
    func testNotDefteriKokOrtamiKlasoruDogrudanBelirler() {
        setenv("NOTDEFTERI_KOK", kok.path + "/yeni/kok", 1)
        XCTAssertEqual(yer(), "yeni/kok")
    }

    /// NOTDEFTERI_KOK göreliyse yok sayılır ve varsayılan Documents/NotDefteri kullanılır.
    func testGoreliNotDefteriKokYoksayilir() {
        setenv("NOTDEFTERI_KOK", "goreli", 1)
        XCTAssertEqual(yer(), "Documents/NotDefteri")
    }
}
#endif
