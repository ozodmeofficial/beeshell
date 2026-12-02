# BeeShell — sinf boshqaruvi (Veyon uslubida), Flutter + Windows

Lokal tarmoqda ishlaydigan masofadan nazorat tizimi. Internet, markaziy server yoki
IP/MAC kiritish KERAK EMAS. Ustoz va o'quvchi kompyuterlari KALIT orqali bog'lanadi.
Cheklov yo'q — faqat kuzatish va boshqaruv (xuddi Veyon). Interfeys: rus tili.

## Nimalardan iborat
- beeshell.exe — bitta Flutter ilova, ikki rejim: --teacher va --student. WebView yo'q; ekran olish/boshqarish Win32 (FFI) orqali.
- guardian.exe — C++ Windows xizmati. Kompyuter yonganda avtomatik ishga tushadi va o'quvchi ilovasini SYSTEM huquqida tirik saqlaydi (o'quvchi o'chira olmaydi).
- Ikki o'rnatuvchi (Inno Setup): BeeShell-Teacher-Setup.exe va BeeShell-Student-Setup.exe. Ikkalasi "Dasturlar" ro'yxatiga tushadi.

## Kalit
- Ustoz: kalit yaratish / import / export / o'chirish.
- O'quvchi: kalit import / o'chirish (yarata olmaydi).
- Ustoz .beekey faylni export qilib, o'quvchi kompyuterlariga beradi. Bir xil kalitli kompyuterlar bir-birini lokal tarmoqda o'zi topadi. Aloqa AES-GCM bilan shifrlangan. IP o'zgarsa ham kalit orqali qayta ulanadi.

## Ustoz imkoniyatlari
- Kompyuterlar grid'i (jonli kichik ekranlar), xonalar, kompyuterlarni qo'shish.
- Jonli ekran + masofadan boshqarish (sichqoncha/klaviatura) yoki faqat ko'rish.
- Bloklash (tanlangan yoki hammasi), xabar yuborish.
- Ekran ko'rsatish 2 usulda: oynada (o'quvchi ishlayveradi) va to'liq ekran (bloklab).
- Masofadan fayl yuborish, cmd komanda, sayt ochish.
- Wake-on-LAN, qayta yuklash, o'chirish, sessiyadan chiqarish. Har kompyuterning logi.

## O'quvchi
- Trey ikonkasi doim ko'rinadi. Kompyuter yonganda avtomatik ishga tushadi.
- O'chirish va sozlama parol so'raydi.

## Windows exe'larni yig'ish (GitHub Actions)
MacBook'da Windows exe chiqmaydi, shuning uchun GitHub Actions:
1. tools/push.command ni MacBook'da ishga tushiring — loyiha ozodmeofficial/beeshell (private) repoga yuklanadi.
2. GitHub -> repo -> Actions -> build-windows tugashini kuting (~5-8 daqiqa).
3. Artifacts dan BeeShell-Setup.zip ni yuklab oling (ikkala o'rnatuvchi ichida).
4. Ixtiyoriy: git tag v1.0.0 && git push --tags -> Release'ga o'zi joylaydi.
push.command uchun MacBook'da gh (GitHub CLI) login bo'lishi kerak.

## Sinash
1. Ustozga Teacher-Setup, o'quvchilarga Student-Setup.
2. Ustozda kalit yarating -> export (.beekey).
3. O'quvchi o'rnatishda: nom (1-PC), parol, kalit fayli.
4. Bitta tarmoqda bo'lsa o'quvchi ustoz panelida o'zi paydo bo'ladi. Avval 1-2 PC da sinang.

## Texnologiyalar
Flutter (Dart), Win32 FFI, C++ Windows service, AES-GCM, UDP discovery + shifrlangan TCP, Inno Setup.
