# MostVPN

MostVPN — Android VPN ilovasi loyihasi. Ushbu repozitoriy dastlab MVP talablari va foydalaniladigan komponentlarning litsenziya tekshiruvi uchun ochildi. Hozircha ishlaydigan VPN servisi yoki ilova mavjud emas.

> Holat: avtomatik tanlash uchun Dart mantiqi va testlar qo‘shildi. Flutter loyiha skeleti, haqiqiy VPN yadrolari, server va platforma integratsiyasi hali mavjud emas. [Ulanish siyosati](docs/connection-policy.md).

## MVP talablari (dastlabki)

- Android ilovasi: ro‘yxatdan o‘tish/kirish, server tanlash, ulanish/uzish, ulanish holati va xatolarni ko‘rsatish.
- Backend: hisoblar, obuna holati, serverlar ro‘yxati va foydalanuvchiga ulanish konfiguratsiyasini xavfsiz yetkazish.
- VPN infratuzilmasi: tanlanadigan protokol va server konfiguratsiyasi bo‘yicha kichik sinov muhiti; ulanish, uzilish, DNS va trafik oqimini tekshirish.
- Xavfsizlik: sirlarni repozitoriyga joylamaslik, minimal diagnostika ma’lumoti yig‘ish, vaqtida yangilash va foydalanuvchi ma’lumotlarini himoyalash.
- Sinov: bitta Android qurilmada asosiy ulanish oqimi va serverga yuklama xarajatini o‘lchash.

Protokol (masalan, WireGuard yoki VLESS), to‘lov provayderi, tarif va arxitektura xarajat hamda texnik sinovlardan keyin tanlanadi. «Cheksiz trafik» taklifi uchun server trafik narxi va foydalanish chegaralari alohida hisoblanadi.

## Kod va litsenziya tekshiruvi

Tashqi kodni qo‘shishdan oldin quyidagilarni qayd etish kerak:

1. Manba havolasi, muallifi, aniq versiyasi va LICENSE faylini tekshirish.
2. Tijoratda foydalanish, o‘zgartirish va qayta tarqatish shartlarini aniqlash.
3. Ilova, backend, VPN yadro/protokol kutubxonalari, ikonka, shrift va boshqa aktivlar litsenziyalarini alohida qayd etish.
4. CodeCanyon shabloni tanlansa, tegishli litsenziya turi, bitta mahsulot/oxirgi foydalanuvchidan haq olish qoidalari va qo‘shimcha kutubxonalar huquqlarini sotib olishdan avval tekshirish.
5. Uchinchi tomon bildirishnomalari va manba kodini oshkor qilish majburiyati mavjudligini aniqlash.

**Hozirgi holat:** hech qanday shablon yoki uchinchi tomon kodi tanlanmagan; litsenziyalar tasdiqlanmagan.

## Keyingi qarorlar

- Dastlabki bozor va server hududi.
- Protokolning real qurilmalarda ishlashi.
- Oylik trafik va server xarajati; tarifning foyda chegarasi.
- Noldan ishlab chiqish yoki litsenziyasi mos tayyor shablondan foydalanish.

## Litsenziya

MostVPN loyihasi uchun litsenziya hali tanlanmagan. Public repozitoriy koddan erkin foydalanishga ruxsat beradi degani emas.
