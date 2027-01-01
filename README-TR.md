# PIPEBREAK AutoLISP

[English](README.md) | **Türkçe**

AutoCAD'de iki kenar çizgisiyle çizilmiş bir boruyu koparır ve S biçimli kesit sembolleri ekler.

## Özellikler

* İki boru kenar çizgilerini tek komutla koparır
* `LINE` ve `LWPOLYLINE` nesneleriyle veya ikisi karışık olarak da çalışır
* Mevcut bir boru ucuna, çizgileri değiştirmeden kesit sembolü ekler
* Seçilen nesneleri vurgular
* Varsayılan boşluk, özel boşluk veya borunun bir ucunu silme
* Kesilen her uca kesit sembolü çizer
* Sembol, katman ve rengini seçilen ilk nesneden alır
* Tüm değişiklikler tek seferde geri alınır

## Gereksinimler

* AutoLISP destekli AutoCAD 2015 veya üzeri

## Kurulum

1. `PIPEBREAK.lsp` dosyasını indirin.
2. AutoCAD'de `APPLOAD` komutunu çalıştırıp dosyayı yükleyin.
3. Her oturumda yüklenmesi için `APPLOAD` penceresinde dosyayı **Startup Suite** listesine ekleyin.

## Kullanım

| Komut | Kısayol | Amaç |
| --- | --- | --- |
| `PIPEBREAK` | `PBR` | Boruyu koparır ve kesit sembolleri çizer |
| `PIPEEND` | `PBE` | Mevcut bir boru ucuna kesit sembolü çizer |

### PIPEBREAK

1. Birinci boru çizgisini borunun kopacağı noktadan seçin.
2. İkinci boru çizgisini seçin.
3. İkinci kopma noktasını belirtin:

| Girdi | Sonuç |
| --- | --- |
| Enter | İlk tıklanan noktayı ortalayan, boru genişliğinin yarısı kadar boşluk |
| Boru üzerinde bir nokta | İki nokta arasındaki bölüm silinir |
| Boru ucunun dışında bir nokta | Borunun o taraftaki ucu silinir |

### PIPEEND

1. Birinci boru çizgisini sembol istenen uca yakın seçin.
2. İkinci boru çizgisini seçin.

Sembolün kapalı yarısı ilk seçilen çizginin tarafına yerleştirilir. İki çizgi aynı hizada bitmelidir.

## Ayarlar

Bu değerler `PIPEBREAK.lsp` dosyasının başından değiştirilebilir.

| Değişken | Varsayılan | Açıklama |
| --- | --- | --- |
| `pbr:bulge` | `0.4` | Kesit sembolünün yay derinliği |
| `pbr:gap` | `0.5` | Varsayılan boşluğun boru genişliğine oranı |

## Sınırlamalar

* Yalnızca `LINE` nesneleri ve düz `LWPOLYLINE` parçalarıyla çalışır
* Yay parçaları ve kapalı polyline desteklenmez
* Boşluk bir polyline köşesini aşamaz
* İki kenar paralel olmalı ve ayrı nesnelere ait olmalıdır
* Kenarlar WCS XY düzlemine paralel olmalıdır
* Kilitli katmandaki nesneler seçilemez

## Lisans

[MIT](LICENSE)

## Geliştirici

**Mesut Akcan**

* E-posta: makcan@gmail.com
* Blog: [mesutakcan.blogspot.com](https://mesutakcan.blogspot.com)
* YouTube: [@mesutakcan](https://www.youtube.com/@mesutakcan)
* GitHub: [mesutakcan](https://github.com/mesutakcan)
