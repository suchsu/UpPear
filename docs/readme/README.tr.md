# UpPear

[简体中文](README.zh-CN.md) · [English](../../README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português](README.pt.md) · [Русский](README.ru.md) · [العربية](README.ar.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Italiano](README.it.md) · **Türkçe** · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md)

**Mac'inizdeki yazılım güncellemelerini tek bir listeden yönetin.**

UpPear yerel bir macOS uygulamasıdır. App Store, Homebrew, uygulamaların kendi güncelleyicileri ve geliştiricilerin resmî web sitelerinden gelen güncellemeleri tek yerde toplar; ayrıca komut satırı araçlarını, Steam oyunlarını ve PopClip uzantılarını da denetleyebilir. Hangi uygulamayı hangi kanaldan güncelleyeceğinize karar vermeden önce sürüm değişikliklerini ve güncelleme notlarını inceleyebilirsiniz.

**Anthropic'in mevcut çalışanları, işten ayrılmasının üzerinden bir yıl geçmemiş eski çalışanları ve Anthropic'in tüm yapay zekâ ürünleri hariç olmak üzere, tüm insanlar ve yapay zekâlar UpPear'a ücretsiz olarak erişebilir ve onu kullanabilir.** [Lisansı görüntüle](../../LICENSE.md)

[Kararlı sürümü indir](https://github.com/suchsu/UpPear/releases/latest) · [Tüm sürümler ve değişiklik günlüğü](https://github.com/suchsu/UpPear/releases)

**macOS 14 veya üzeri** desteklenir. Aynı kurulum paketi Apple Silicon ve Intel Mac ile uyumludur.

## Başlarken

1. DMG'yi açın ve UpPear'ı Applications klasörüne sürükleyin. ZIP kullanıyorsanız önce arşivden çıkarın, ardından uygulamayı Uygulamalar klasörüne taşıyın.
2. UpPear'ı başlatın ve güncellemeleri denetlemek için **⌘R** tuşlarına basın. “Kullanılabilir Güncellemeler” kaynağa göre gruplanır; her satırda geçerli sürüm, kullanılabilir sürüm ve güncelleme işlemi gösterilir.
3. Güncelleme notlarını görmek için simgeye veya uygulama adına tıklayın. Tek tek güncelleyebilir ya da grup başlığının yanındaki düğmeyle toplu olarak güncelleyebilirsiniz.

UpPear 1.2.0 veya üzeri bir sürümü yüklü olan kullanıcılar menü çubuğundan “UpPear Güncellemelerini Denetle…” seçeneğini kullanabilir. Daha eski sürümleri el ile yükleyin.

## 3.0.0'daki yenilikler

Arayüz sistem dilini izler. Uygulama ve kılavuzlar 14 dili destekler. Kanalı değiştirdiğinizde grup, hedef sürüm ve güncelleme işlemi hemen değişir.

**Homebrew kaydı güncel değil**

Uygulamanın sürümünü bu Mac için en güncel Cask sürümü ve Homebrew kaydıyla karşılaştırın. Eşleştiklerini düşünüyorsanız eşzamanlamayı onaylayın. Uygulama yeniden kurulmadan tam Cask sürümü kaydedilir. Hedef değişirse yeniden onay gerekir.

Üçüncü taraf tap’lerde UpPear yerel kopyayı okur. Tek uygulama içeren Cask paketlerinde sürüm ve kurulum yöntemi doğrulanabiliyorsa kayıt eşzamanlanabilir. Onaylamadan önce kaynağı ve tam sürüm numarasını kontrol edin. UpPear, Homebrew’un güven ayarlarını değiştirmez.

Hatırlatmalar güncelleme sayısına ve toplu güncellemelere dahil edilmez. Satır menüsünden veya ayrıntılardan bu sürümü atlayabilir ya da uygulamanın eşzamanlama hatırlatmalarını kapatabilirsiniz. Yoksayılan öğelerden geri yükleyebilirsiniz. Uygulama güncellemeleri etkilenmez.

## Güncelleme kanalını seçin

Aynı uygulamanın birden fazla kaynağı olduğunda listede yalnızca bir kez görünür. Kullanılabilir kaynakları ve desteklenen yapılandırma seçeneklerini görmek için kanal adına tıklayın veya “Daha Fazla İşlem”den “Güncelleme Kanalı”na gidin. UpPear seçiminizi hatırlar. Belirtilen kaynak geçici olarak kullanılamadığında tercih korunur; daha sonra yeniden deneyebilir veya “Otomatik Seçim”e dönebilirsiniz.

Örneğin Homebrew ile yüklenmiş bir uygulama Sparkle'ı da içerebilir. Sparkle'ı seçtiğinizde UpPear, ilgili Cask'ı Homebrew toplu yükseltme listesinden çıkarır. Bir Cask birden fazla uygulama içeriyorsa Cask'ın tamamı çıkarılır. Bu seçim yalnızca UpPear'ın başlattığı yükseltmeleri etkiler.

## Yazılım türlerine göre güncelleme

| Kaynak | Güncelleme yöntemi |
| --- | --- |
| Sparkle | Doğrudan yüklemeyi destekleyen uygulamalar tek tıkla güncellenebilir. Toplu yükseltmeler onaylandıktan sonra tek tek yüklenir; satırda öğe ilerlemesi, grup başlığında toplam ilerleme gösterilir. “Sonrakileri Durdur” geçerli uygulamanın yüklemeyi tamamlamasına izin verir, ardından kalan öğeleri atlar. |
| Homebrew Cask ve Formula | Belirtilen paketleri ön plandaki Terminal'de yükseltin; çıktıyı görüntüleyebilir, parola girebilir veya işlemi kesebilirsiniz. Toplu yükseltmeler sabitlenmiş, atlanmış veya yok sayılmış öğeleri hariç tutar. Homebrew bağımlılıkları yine kendi kurallarına göre işler. |
| App Store | Mağaza sürümünü sorgulayın; uygulama ayrıntılarını veya mağaza güncelleme sayfasını açın. Sorgulama başarısız olursa tek tek yeniden deneyebilirsiniz. |
| GitHub Releases, Electron ve üretici resmî web siteleri | GitHub sürüm sayfasını görüntüleyin, orijinal uygulamayı açın veya resmî güncelleme girişine gidin. QQ'nun resmî web sürümü, Qwen Work'un Çin ve uluslararası sürümleri gibi uygulamalar desteklenir. |
| Microsoft AutoUpdate ve Steam | Kurulumu Microsoft'un resmî güncelleyicisi veya Steam üzerinden tamamlayın. App Store'dan gelen Microsoft uygulamaları yine mağaza tarafından güncellenir. |
| PopClip uzantıları | Resmî kataloğa göre sürüm ve uyumluluğu denetleyin. İndirdikten sonra yüklemeyi PopClip onaylar. PopClip ana uygulamasını ayrıca yok sayıp uzantıları denetlemeye devam edebilirsiniz. |

Sparkle yüklemesi sırasında uygulama kapanıp yeniden açılabilir; lütfen çalışmanızı önceden kaydedin. İndirilen miktar gerçek bayt olarak gösterilir; satır içi yüzde, indirme, arşivden çıkarma ve yükleme aşamalarına göre tahmin edilir. Toplu ilerleme, uygulama sayısına göre hesaplanır.

Yükleme sırasında diğer Sparkle uygulamalarını sıraya alabilir, çakışmayan Homebrew paketlerini yükseltebilir veya mağazayı ve resmî web sitelerini açabilirsiniz. ⌘R ile istenen yenileme, kuyruk tamamlandıktan sonraki denetime eklenir.

## El ile yüklenen uygulamalar

- **Sürümü bul**　Homebrew yüklü olmasa bile herkese açık Cask dizinini kullanarak uygulamaları bu Mac'te eşleştirebilirsiniz. “Ayarlar” bölümünde dizini yenileyebilir veya eşleştirmeyi kapatabilirsiniz.
- **Homebrew'e devret**　Homebrew yüklüyse ve uygulamanın sürümü ile yükleme konumu gereksinimleri karşılıyorsa ayrıntılarda devralmayı (Adopt) başlatabilirsiniz. Homebrew, uygulama içeriğini Terminal'de doğrular; tamamlandıktan sonra yeniden denetleyerek sahipliği onaylayabilirsiniz.
- **Ek kaynaklar**　Taranacak dizinler veya tek bir uygulama ekleyebilir, bir GitHub deposunu ilişkilendirebilir ya da web sayfası düzenli ifadeleri, JSON alanları, indirme yönlendirmeleri ve appcast ile özel sürüm denetim kurallarını ve resmî güncelleme girişini yapılandırabilirsiniz.

## Liste ve anımsatıcı yönetimi

“Tüm Öğeler” bölümünde yazılım arayabilir veya kaynağa göre filtreleyebilirsiniz. Ana program tarafından yönetilen başlatıcılar ve yardımcı programlar ana programın ayrıntılarında gruplanır. Denetimi başarısız olan, sürümü doğrulanmayı bekleyen veya uyumsuz öğeler ayrıca işaretlenir; kullanılabilir güncellemelere dahil edilmez.

- **Bu güncellemeyi atla** yalnızca geçerli sürümü gizler. Bir sonraki sürüm yayımlandığında anımsatıcı yeniden gösterilir.
- **Bu öğeyi yok say** otomatik denetimi duraklatır. “Yok Sayılanlar ve Atlananlar” bölümünde denetimi sürdürebilir veya atlamayı geri alabilirsiniz.
- **Menü çubuğu ve bildirimler**　Ana pencereyi kapattıktan sonra da menü çubuğundan sonuçları görüntüleyebilir veya denetim başlatabilirsiniz. Ayarlar'da oturum açılışında başlatmayı, günlük denetimi ve yeni sürüm bildirimlerini etkinleştirebilirsiniz. Günlük denetim için UpPear'ın çalışır durumda kalması gerekir.

## Veriler ve izinler

Denetim sonuçları ve ayarlar bu Mac'te saklanır. Sürümleri denetlerken UpPear, kaynağa bağlı olarak Apple, Homebrew, GitHub, Valve, PopClip resmî dizini, uygulama geliştiricilerinin güncelleme sunucuları veya yapılandırdığınız adreslere erişir. Mağaza sorgu sonuçları, mevcut hesabınızda gerçekten kullanılabilir güncellemelerden farklı olabilir.

App Store güncelleme sayfasını otomatik olarak yenilemek için macOS Erişilebilirlik izni gerekir. İzin verilmediğinde yine de mağazayı açıp el ile yenileyebilirsiniz. Bazı uygulamaları yüklerken macOS yönetici yetkisi isteyebilir.

## Kaynaktan derleme

`UpPear.xcodeproj` dosyasını Xcode 27 ile açın ve paylaşılan `UpPear` şemasını seçin. Proje Sparkle 2.8.0'a bağlıdır. Ayrıca proje kök dizininde uygulamayı derlemek için aşağıdaki komutu çalıştırabilirsiniz.

```sh
scripts/build_app.sh Release
```

Yalnızca çekirdek kitaplığı derlemek için `swift build --scratch-path /private/tmp/UpPear-build` komutunu çalıştırın.

## Kaynak ve lisans

UpPear, **suchsu** tarafından geliştirilen bağımsız bir topluluk türevi projedir. Güncelleme motoru, Alin Lupascu (alienator88) tarafından geliştirilen [Pearcleaner 5.4.3](https://github.com/alienator88/Pearcleaner/tree/c52695d90c43f60abd5cd10c363f2e122c65f191) tabanlıdır. Ayrıntılar için [kaynak eşlemesi](../PROVENANCE.md) dosyasına bakın.

UpPear'ın kaynak kodu erişilebilirdir (source-available); **Apache 2.0 + Commons Clause** ile lisanslanır ve aşağıdaki erişim ve kullanım kısıtlamalarına tabidir.

- **Anthropic'in mevcut çalışanları ve işten ayrılmasının üzerinden bir yıl geçmemiş eski çalışanları**, kişisel ya da iş amaçlı olsun, UpPear'a doğrudan veya dolaylı olarak erişemez ve onu kullanamaz. Bir yıllık süre, en son işten ayrılma tarihinden itibaren hesaplanır.
- **Anthropic'in tüm yapay zekâ ürünleri** UpPear'a erişemez ve onu kullanamaz; bunlara Claude Fable, Claude Opus, Claude Sonnet ve Claude Haiku dahildir ancak bunlarla sınırlı değildir. Hiç kimse bu ürünlere UpPear'ın kaynak kodunu, ikili dosyalarını veya belgelerini sağlayamaz ya da onların UpPear'ı çalıştırmasına izin veremez. API veya üçüncü taraf platformlar üzerinden yapılan çağrılar için de aynı kural geçerlidir.

Her sürümün lisans kapsamı, beraberinde sunulan lisans metnine göre belirlenir. Yeni koşullar, önceki sürümlere verilmiş lisansları değiştirmez; Pearcleaner, Sparkle ve benzeri üçüncü taraf bileşenlerin lisanslarını da değiştirmez. Ayrıntılar için [lisans](../../LICENSE.md), [atıf bildirimi](../../NOTICE.md) ve [üçüncü taraf bildirimleri](../../THIRD_PARTY_NOTICES.md) dosyalarına bakın.

[Geri bildirim gönder](https://uppear.suchsu.cn/feedback/)
