# Ekran taslakları (Hafta 2)

Üç ekran, alttaki menü (NavigationBar) ile birbirine bağlı. Her sekme kendi ekranını açar; sekme değişince ekranın içeriği kaybolmaz (IndexedStack).

```
 ┌─────────────────────────┐   ┌─────────────────────────┐   ┌─────────────────────────┐
 │ Medicine List           │   │ Daily Diary             │   │ Side-Effect Report      │
 ├─────────────────────────┤   ├─────────────────────────┤   ├─────────────────────────┤
 │ [Medicine name    ][Add]│   │ ┌─────────────────────┐ │   │ ⓘ Sample data - not     │
 │  ! hata mesajı (boş /   │   │ │ How do you feel     │ │   │   real backend data     │
 │    tekrar eden ilaç)    │   │ │ today?              │ │   │                         │
 │                         │   │ └─────────────────────┘ │   │ Red-flag scenarios:     │
 │ 💊 Aspirin          🗑  │   │            [Save note]  │   │ (None)(Chest pain)      │
 │ 💊 Ibuprofen        🗑  │   │ ─────────────────────── │   │ (Difficulty breathing)  │
 │ 💊 Amoxicillin      🗑  │   │ 📝 Headache since noon  │   │ (Severe allergic ...)   │
 │                         │   │    05.12.2026 14:32     │   │ ┌ 🔴 Seek medical help ┐│
 │                         │   │ 📝 Slept badly          │   │ └──────────────────────┘│
 │                         │   │    04.12.2026 22:10     │   │ Aspirin                 │
 │                         │   │                         │   │  Indigestion   [Common] │
 │                         │   │                         │   │  Stomach bleed [Rare]   │
 │                         │   │                         │   │ ▸ Alert rules (table)   │
 ├─────────────────────────┤   ├─────────────────────────┤   ├─────────────────────────┤
 │ [Medicines] Diary Report│   │ Medicines [Diary] Report│   │ Medicines Diary [Report]│
 └─────────────────────────┘   └─────────────────────────┘   └─────────────────────────┘
```

## Ekranlar arası geçiş
```
            ┌──────────── NavigationBar (alt menü) ────────────┐
            ▼                        ▼                         ▼
     Medicine List  ◀────────▶  Daily Diary  ◀────────▶  Side-Effect Report
     (ilaç ekle/sil)           (not yaz, kaydet)        (örnek rapor + uyarılar)
```

## Gelecek haftalarda veri akışı (plan)
- Hafta 5: Medicine List → backend'den gerçek ilaç verisi.
- Hafta 6: Daily Diary notu → backend (semptom çıkarma) → Side-Effect Report.
