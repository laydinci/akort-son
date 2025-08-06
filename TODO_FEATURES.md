# 🚀 Gelecekte Eklenecek Özellikler

## 🎵 A4 Referans Frekansı Ayarı
**Öncelik:** Yüksek  
**Durum:** Planlandı

### Açıklama:
Akort cihazlarında bulunan A4 referans frekansı ayarı. Kullanıcılar farklı orkestralar ve enstrümanlar için referans frekansını değiştirebilecek.

### Teknik Detaylar:
- **Aralık:** 440-444 Hz (veya daha geniş)
- **Varsayılan:** 440 Hz (Standart)
- **Seçenekler:**
  - 440 Hz (Standart)
  - 442 Hz (Avrupa orkestraları)
  - 438 Hz (Eski enstrümanlar)
  - 444 Hz (Modern orkestralar)

### Gerekli Değişiklikler:
1. **TunerProvider'a A4 referans frekansı değişkeni ekleme**
2. **SettingsDialog'a yeni slider ekleme**
3. **NoteUtils'te frekans hesaplama mantığını güncelleme**
4. **Ayarları kalıcı kaydetme (SharedPreferences)**

### Kullanım Senaryoları:
- Farklı orkestralarla çalışırken doğru akort
- Eski enstrümanlar için düşük frekans
- Modern orkestralar için yüksek frekans
- Profesyonel müzisyenler için hassas ayar

---

## 📝 Diğer Gelecek Özellikler

### Metronom Özelliği
- BPM ayarı
- Ritim seçenekleri
- Görsel ve sesli metronom

### Akort Geçmişi
- Son akort edilen enstrümanlar
- Akort istatistikleri
- Performans takibi

### Çoklu Enstrüman Desteği
- Daha fazla enstrüman türü
- Özel akort seçenekleri
- Kullanıcı tanımlı akortlar

### Gelişmiş UI Özellikleri
- Karanlık/Aydınlık tema
- Animasyonlu geçişler
- Özelleştirilebilir renkler

---

*Son güncelleme: $(date)* 