# UpPear

[简体中文](README.zh-CN.md) · [English](../../README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português](README.pt.md) · [Русский](README.ru.md) · [العربية](README.ar.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Italiano](README.it.md) · [Türkçe](README.tr.md) · [हिन्दी](README.hi.md) · **Bahasa Indonesia**

**Kelola pembaruan perangkat lunak di Mac Anda dalam satu daftar.**

UpPear adalah aplikasi macOS native. Aplikasi ini menggabungkan pembaruan dari App Store, Homebrew, pembaru bawaan aplikasi, dan situs resmi pengembang dalam satu tempat, serta dapat memeriksa alat baris perintah, game Steam, dan ekstensi PopClip. Anda dapat melihat perubahan versi dan catatan pembaruan terlebih dahulu, lalu memutuskan aplikasi mana yang akan diperbarui dan melalui saluran mana.

**UpPear dapat diakses dan digunakan secara gratis oleh semua manusia dan AI, kecuali karyawan aktif Anthropic, mantan karyawan yang belum genap satu tahun sejak berhenti, dan semua produk AI Anthropic.** [Lihat lisensi](../../LICENSE.md)

[Unduh versi stabil](https://github.com/suchsu/UpPear/releases/latest) · [Semua versi dan catatan pembaruan](https://github.com/suchsu/UpPear/releases)

Mendukung **macOS 14 atau lebih baru**. Paket pemasang yang sama kompatibel dengan Mac Apple Silicon dan Intel.

## Memulai

1. Buka DMG, lalu seret UpPear ke folder Applications. Jika menggunakan ZIP, ekstrak terlebih dahulu, lalu pindahkan aplikasi ke folder Applications.
2. Jalankan UpPear, lalu tekan **⌘R** untuk memeriksa pembaruan. 「Pembaruan Tersedia」 dikelompokkan menurut sumber; setiap baris menampilkan versi saat ini, versi yang tersedia, dan tindakan pembaruan.
3. Klik ikon atau nama aplikasi untuk melihat catatan pembaruan. goed

Pengguna yang telah memasang UpPear 1.2.0 atau versi yang lebih baru dapat memilih “Periksa Pembaruan UpPear…” dari bilah menu. Untuk versi yang lebih lama, silakan pasang secara manual.

## Yang baru di 3.0.0

Antarmuka mengikuti bahasa sistem. Aplikasi dan panduan mendukung 14 bahasa. Saat kanal diganti, grup, versi tujuan, dan tindakan pembaruan langsung berubah.

**Catatan Homebrew perlu disinkronkan**

Bandingkan versi aplikasi, Cask terbaru untuk Mac ini, dan catatan Homebrew. Jika cocok, konfirmasikan sinkronisasi. Versi lengkap Cask dicatat tanpa memasang ulang aplikasi. Jika target berubah, konfirmasi baru diperlukan.

Untuk tap pihak ketiga, UpPear membaca salinan lokal dan mendukung Cask berisi satu aplikasi jika versi dan metode penginstalannya dapat diverifikasi. Periksa sumber dan versi lengkap sebelum mengonfirmasi. UpPear tidak mengubah pengaturan kepercayaan Homebrew.

Pengingat tidak dihitung sebagai pembaruan atau disertakan dalam pembaruan massal. Dari menu baris atau detail, lewati sinkronisasi versi ini atau abaikan pengingat aplikasi. Pulihkan di bagian item yang diabaikan. Pembaruan aplikasi tetap aktif.

## Pilih saluran pembaruan

Jika satu aplikasi memiliki beberapa sumber, aplikasi tersebut hanya muncul sekali di daftar. Klik nama saluran atau buka 「Saluran Pembaruan」 dari 「Tindakan Lainnya」 untuk melihat sumber yang tersedia dan opsi konfigurasi yang didukung. UpPear akan mengingat pilihan Anda. Jika sumber yang dipilih sedang tidak tersedia, preferensi tetap disimpan; Anda dapat mencoba lagi nanti atau beralih kembali ke 「Pilih Otomatis」.

Misalnya, aplikasi yang dipasang melalui Homebrew mungkin juga memiliki Sparkle bawaan. Jika Sparkle dipilih, UpPear akan mengecualikan Cask terkait dari daftar pembaruan massal Homebrew. Jika satu Cask berisi beberapa aplikasi, seluruh Cask akan dikecualikan. Pilihan ini hanya memengaruhi pembaruan yang dimulai oleh UpPear.

## Cara memperbarui berbagai jenis perangkat lunak

| Sumber | Cara pembaruan |
| --- | --- |
| Sparkle | Aplikasi yang mendukung pemasangan langsung dapat diperbarui dengan sekali klik. Setelah dikonfirmasi, pembaruan massal dipasang satu per satu; progres per item ditampilkan di baris, sedangkan progres total ditampilkan di judul grup. 「Hentikan Sisanya」 akan membiarkan aplikasi saat ini selesai dipasang, lalu melewati item yang tersisa. |
| Homebrew Cask dan Formula | Perbarui paket yang ditentukan di Terminal latar depan; Anda dapat melihat output, memasukkan kata sandi, atau menghentikannya. Pembaruan massal akan mengecualikan item yang dipin, dilewati, atau diabaikan. Homebrew tetap menangani dependensi sesuai aturannya. |
| App Store | Periksa versi di toko, lalu buka detail aplikasi atau halaman pembaruan toko. Jika pemeriksaan gagal, Anda dapat mencoba ulang satu per satu. |
| GitHub Releases, Electron, dan situs resmi vendor | Lihat halaman rilis GitHub, buka aplikasi asli, atau kunjungi pintu pembaruan resmi. Mendukung QQ edisi situs resmi, Qwen Office edisi Tiongkok, dan edisi internasional, antara lain. |
| Microsoft AutoUpdate dan Steam | Pasang melalui pembaru resmi Microsoft atau Steam. Aplikasi Microsoft dari App Store tetap diperbarui melalui App Store. |
| Ekstensi PopClip | Cocokkan versi dan kompatibilitas dengan katalog resmiagem. Setelah diunduh, PopClip akan mengonfirmasi pemasangan. Anda dapat mengabaikan aplikasi utama PopClip secara terpisah dan tetap memeriksa ekstensinya. |

Selama pemasangan Sparkle, aplikasi mungkin keluar dan terbuka kembali; simpan pekerjaan Anda terlebih dahulu. Jumlah data yang diunduh ditampilkan dalam byte aktual, sedangkan persentase di setiap baris diperkirakan dari tahap pengunduhan, ekstraksi, dan pemasangan. Progres massal dihitung berdasarkan jumlah aplikasi.

Selama pemasangan, Anda dapat mengantrekan aplikasi Sparkle lain, memperbarui paket Homebrew yang tidak berkonflik, atau membuka toko dan situs resmi. Penyegaran yang diminta dengan ⌘R akan digabungkan ke pemeriksaan setelah antrean selesai.

## Aplikasi yang dipasang secara manual

- **Temukan versi**　Bahkan tanpa Homebrew terpasang, Anda dapat mencocokkan aplikasi di Mac ini menggunakan katalog Cask publik. Anda dapat menyegarkan katalog atau menonaktifkan pencocokan di 「Pengaturan」.
- **Serahkan pengelolaan ke Homebrew**　Jika Homebrew terpasang dan versi serta lokasi pemasangan aplikasi memenuhi syarat, Anda dapat memulai adopsi (Adopt) dari halaman detail. Homebrew akan memverifikasi konten aplikasi di Terminal; setelah selesai, periksa ulang untuk mengonfirmasi kepemilikan.
- **Tambahkan sumber**　Anda dapat menambahkan direktori yang dipindai atau satu aplikasi, menautkan repositori GitHub, atau mengonfigurasi aturan pemeriksaan versi kustom dan pintu pembaruan resmi menggunakan regex halaman web, kolom JSON, pengalihan unduhan, dan appcast.

## Kelola daftar dan pengingat

Cari perangkat lunak di 「Semua Item」, atau filter berdasarkan sumber. Peluncur dan program pendukung yang dikelola oleh aplikasi utama akan dikelompokkan ke dalam detail aplikasi utama. Item yang gagal diperiksa, yang versinya masih menunggu konfirmasi, atau yang tidak kompatibel akan ditandai secara terpisah dan tidak dihitung sebagai pembaruan tersedia.

- **Lewati pembaruan ini** hanya menyembunyikan versi saat ini. Pengingat akan muncul kembali setelah versi berikutnya dirilis.
- **Abaikan item ini** akan menjeda pemeriksaan otomatis. Di 「Abaikan & Lewati」, Anda dapat melanjutkan pemeriksaan atau membatalkan status lewati.
- **Bilah menu dan notifikasi**　Setelah jendela utama ditutup, Anda tetap dapat melihat hasil atau memulai pemeriksaan dari bilah menu. Di Pengaturan, Anda dapat mengaktifkan peluncuran saat login, pemeriksaan harian, dan notifikasi versi baru. Pemeriksaan harian memerlukan UpPear tetap berjalan.

## Data dan izin

Hasil pemeriksaan dan pengaturan disimpan di Mac ini. Saat memeriksa versi, UpPear akan mengakses Apple, Homebrew, GitHub, Valve, katalog resmi PopClip, server pembaruan pengembang aplikasi, atau URL yang Anda konfigurasi sesuai sumbernya. Hasil kueri toko mungkin berbeda dari pembaruan yang benar-benar tersedia untuk akun Anda saat ini.

Menyegarkan halaman pembaruan App Store secara otomatis memerlukan izin Aksesibilitas macOS. Jika izin belum diberikan, Anda tetap dapat membuka toko dan menyegarkannya secara manual. Saat memasang sebagian aplikasi, macOS mungkin meminta otorisasi administrator.

## Membangun dari kode sumber

Buka `UpPear.xcodeproj` dengan Xcode 27, lalu pilih skema bersama `UpPear`. Proyek ini bergantung pada Sparkle 2.8.0. Anda juga dapat menjalankan perintah berikut di direktori akar proyek untuk mem-build aplikasi.

```sh
scripts/build_app.sh Release
```

Untuk mem-build pustaka inti saja, jalankan `swift build --scratch-path /private/tmp/UpPear-build`.

## Sumber dan lisensi

UpPear dikembangkan oleh **suchsu** dan merupakan proyek turunan komunitas yang independen. Mesin pembaruannya didasarkan pada [Pearcleaner 5.4.3](https://github.com/alienator88/Pearcleaner/tree/c52695d90c43f60abd5cd10c363f2e122c65f191) karya Alin Lupascu (alienator88). Lihat [pemetaan sumber](../PROVENANCE.md) untuk detailnya.

UpPear bersifat source-available (kode sumber tersedia untuk publik), menggunakan **Apache 2.0 + Commons Clause**, dengan batasan akses dan penggunaan berikut.

- **Karyawan aktif Anthropic dan mantan karyawan yang belum genap satu tahun sejak berhenti** dilarang mengakses atau menggunakan UpPear, baik secara langsung maupun tidak langsung, untuk tujuan pribadi maupun pekerjaan. Jangka waktu satu tahun dihitung sejak tanggal berhenti terakhir.
- **Semua produk AI Anthropic** dilarang mengakses atau menggunakan UpPear, termasuk tetapi tidak terbatas pada Claude Fable, Claude Opus, Claude Sonnet, dan Claude Haiku. Siapa pun dilarang memberikan kode sumber, binary, atau dokumentasi UpPear kepada produk-produk ini, atau membiarkan produk tersebut mengoperasikan UpPear. Hal ini juga berlaku saat diakses melalui API atau platform pihak ketiga.

Ruang lingkup lisensi untuk setiap versi mengikuti lisensi yang disertakan. Ketentuan baru tidak mengubah lisensi yang telah diberikan untuk versi sebelumnya, maupun lisensi komponen pihak ketiga seperti Pearcleaner dan Sparkle. Lihat [lisensi](../../LICENSE.md), [pernyataan atribusi](../../NOTICE.md), dan [pernyataan pihak ketiga](../../THIRD_PARTY_NOTICES.md) untuk detailnya.

[Kirim masukan](https://uppear.suchsu.cn/feedback/)
