# نقشه راه اجرایی ارتقای طراحی AAA دیوکش
## Divslayer AAA Design Implementation Roadmap

**تاریخ ممیزی:** ۲ دسامبر ۲۰۲۶ / 2026-12-02  
**خط مبنای ممیزی:** `main` — `afbf2f6ec2a677e7e9da33a1cc817fd21a0fb3b7`  
**نسخه ثبت‌شده در README:** `0.43.0`  
**موتور هدف:** Godot 4.7.2  
**وضعیت سند:** نقشه راه و فهرست پذیرش؛ به‌معنای ادغام قابلیت‌های Draft نیست.

این نقشه راه، پژوهش Game Design و Level Design ارائه‌شده توسط مالک پروژه را با وضعیت واقعی مخزن Divslayer تطبیق می‌دهد. هدف، تبدیل اصول طراحی به وظایف قابل پیگیری، معیار پذیرش و تصمیم روشن درباره ابزارهای آماده است. سند پژوهشی، استانداردهای پیشنهادی را تعیین می‌کند؛ وضعیت پیاده‌سازی فقط با شواهد مخزن، تست‌های دقیق و بازبینی انسانی تأیید می‌شود.

**مرز مهم:** این PR فقط مستندات است. هیچ تغییری در `main`، منطق بازی، دارایی‌ها، تنظیمات Android، کلیدهای امضا یا وابستگی‌های تولیدی اعمال نمی‌کند. PR #58 باز و ادغام‌نشده باقی می‌ماند.

---

## ۱. قواعد تصمیم‌گیری و شواهد

### وضعیت‌ها
- **Merged / در main:** تغییر در شاخه اصلی قرار دارد.
- **Draft / در حال بررسی:** PR باز است و هنوز نباید بخشی از نسخه اصلی تلقی شود.
- **CI passed / تست خودکار موفق:** فقط همان workflow و همان commit را پوشش می‌دهد.
- **Limited evidence / شواهد محدود:** تست smoke، ورودی کنترل‌شده یا یک سناریوی خاص؛ نه تکمیل کل بازی.
- **Blocked / مسدود:** به دارایی منبع، مدرک حقوقی، اجرای دستی مالک یا قابلیت خارج از دسترس نیاز دارد.
- **Not yet verified / تأییدنشده:** برای آن مدرک کافی در مخزن پیدا نشده است.

### قوانین غیرقابل‌چشم‌پوشی
1. Stars و Forks فقط شاخص توجه/پذیرش‌اند؛ کیفیت کد، سازگاری، امنیت یا مجوز را ثابت نمی‌کنند.
2. README نقطه شروع است، نه جایگزین اجرای واقعی و بازبینی سورس.
3. هر افزونه ابتدا در پروژه مستقل یا کپی موقت آزمایش می‌شود؛ واردکردن آن به پروژه تولیدی نیازمند تصمیم جداگانه است.
4. پاس‌شدن headless CI، آزمایش emulator، تست ورودی کنترل‌شده، تست بصری و تجربه واقعی بازیکن چهار نوع شاهد متفاوت‌اند و نباید با یکدیگر اشتباه شوند.
5. گزارش هر تست باید commit دقیق، نسخه Godot، کلاس، نقشه، دشمن/باس، روش ورودی، نتیجه، خطاها و artifact را ثبت کند.
6. هیچ وضعیت مجوزی بدون مدرک مربوط به همان فایل تغییر نمی‌کند.
7. Boss AI اختصاصی و معماری موجود بازی نباید صرفاً برای استفاده از یک framework جایگزین شوند.

---

## ۲. خط مبنای تأییدشده در ۲ دسامبر ۲۰۲۶

| حوزه | وضعیت مشاهده‌شده | برداشت اجرایی |
|---|---|---|
| شاخه اصلی | `main` روی `afbf2f6` | مبنای فعلی این ممیزی |
| Godot CI | اجرای [#46780307624](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46780307624) موفق | چهار shard اصلی Godot در آن commit پاس شده‌اند |
| Android QA | اجرای [#46780307634](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46780307634) موفق | APK ساخته و در emulator نصب/اجرا شده است |
| لمس Android در CI | اسکریپت `.github/scripts/android-qa-touch-emulator.sh` | دکمه New Game لمس شده؛ اسکرین‌شات قبل/بعد گرفته شده و نسبت پیکسل‌های دکمه طلایی Start Adventure برای تشخیص ورود به انتخاب کلاس بررسی شده است |
| آزمایش گوشی واقعی | هنوز در شواهد این run نیست | مالک باید touch، اندازه رابط، عملکرد و پایداری را روی گوشی هدف بررسی کند |
| حفاظت شاخه main | API وضعیت شاخه را `protected: false` گزارش می‌کند | فعال‌سازی branch protection و required checks توصیه می‌شود |
| حقوق تصاویر | ۴۰۳ ردیف تصویر در `docs/ASSET_RIGHTS_REGISTER.csv`؛ هر ۴۰۳ مورد `UNVERIFIED` | مانع ادعای clearance تجاری |
| حقوق موسیقی | ۳۰ ترک Suno/Hoosha طبق Issue #2 فاقد مدارک مستقل کافی‌اند | هر ترک به شواهد تولید/دانلود و شرایط تاریخ مربوط نیاز دارد |
| مشارکت عمومی | Issue #1 باز؛ مجوز اختصاصی فعلی و CLA پیش‌نویس تأییدنشده است | پیش از پذیرش PR عمومی، بازبینی حقوقی و فرایند پذیرش مشارکت لازم است |
| انتشار Android | Issue #3 باز | QA APK با انتشار تولیدی یکسان نیست؛ package identity، signing و export preset خصوصی باید توسط مالک تأیید شوند |

### شواهد مهم که نباید بیش‌ازحد تفسیر شوند
- Android QA فعلی از یک شبیه‌ساز استفاده می‌کند. تست لمس ADB و تشخیص تصویری ناحیه دکمه، پیشرفت مهمی است؛ اما جایگزین تست انگشت روی گوشی فیزیکی نیست.
- اجرای موفق Godot CI، صحت همه انیمیشن‌ها، توازن بازی یا تکمیل کمپین را ثابت نمی‌کند.
- تصویر یا اسکرین‌شات می‌تواند شاهد وضعیت بصری باشد، اما تأیید هنری نهایی و خوانایی واقعی در اندازه موبایل همچنان بازبینی انسانی می‌خواهد.
- تست یک باس توسط عامل، اثبات شکست همه باس‌ها یا تکمیل داستان نیست.

---

## ۳. فاز اول — Combat & Feel Overhaul
### هدف: مبارزه منصفانه، خوانا، واکنش‌پذیر و عمیق

| شناسه | اولویت / کار | وضعیت مخزن | معیار پذیرش |
|---|---|---|---|
| C1-01 | تلگراف حملات تماس دشمنان عادی | [PR #102](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/102)؛ Draft، Godot CI، Multi-tool، Android QA و Creative Tools در head فعلی موفق | Wind-up و علامت خطر پیش از آسیب؛ خروج بازیکن از محدوده موجب miss شود؛ وقفه، stun/freeze، parley و مرگ حمله را لغو کنند؛ رفتار Boss/Mini-boss مستقل باقی بماند؛ هر چهار کلاس آزموده شوند |
| C1-02 | بافر ورودی حمله | [PR #101](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/101)؛ Draft و workflowهای اصلی موفق | Tap زودهنگام، Heavy/Hold، Combo، Dodge، Block، مرگ، وقفه و focus loss تست شوند؛ بافر هرگز حمله ناخواسته پس از انقضا اجرا نکند |
| C1-03 | تنظیم مقدار Input Buffer | مقدار آزمایشی PR #101 برابر ۰٫۳۰ ثانیه است؛ پژوهش مالک بازه ۵۰ تا ۱۲۰ میلی‌ثانیه را مثال می‌زند | مقدار ۳۰۰ms را خودکار نپذیریم یا رد نکنیم؛ چند مقدار با اندازه‌گیری ورودی و playtest چهار کلاس و لمس موبایل مقایسه شود و مقدار نهایی مستند گردد |
| C1-04 | Dodge، Perfect Dodge، Parry/Block و i-Frames | نیازمند ممیزی رفتار فعلی و تست مستقل؛ این نقشه راه ادعای تکمیل آن‌ها را ندارد | پنجره‌های فعال دقیق، پاداش قابل فهم، محدودیت منابع و جلوگیری از Stunlock؛ تست برخورد، گوشه دیوار، چند دشمن و نرخ فریم هدف |
| C1-05 | Game Feel | نیازمند برنامه تست مستقل | Hitstop، لرزش جهت‌دار، knockback/flinch، صدای لایه‌ای و بازخورد کریتیکال به‌صورت قابل تنظیم؛ بدون افت ورودی یا لرزش آزاردهنده روی Android |
| C1-06 | نقش‌های تاکتیکی دشمن | سیستم فعلی دشمنان باید با نقش‌های Chaser، Tank/Shielded، Ranged و Buffer/Summoner ممیزی شود | هر دشمن نقش و ضدراه‌حل مشخص داشته باشد؛ گروه دشمنان یک مسئله تاکتیکی بسازند، نه صرفاً HP بالاتر |
| C1-07 | فازهای باس | سیستم‌های اختصاصی باس حفظ شوند | هر باس اصلی حداقل دو فاز واقعاً متمایز، telegraph خوانا، فرصت Punish و الگوی متناسب با میدان نبرد داشته باشد |
| C1-08 | عامل بازیکن بدون API پولی | [PR #92](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/92)؛ Draft؛ شش workflow روی head ثبت‌شده موفق | بازبینی امنیت و trace؛ تکمیل سناریوهای محدود با هر چهار کلاس؛ هیچ ورودی خارج از allowlist یا اجرای کد دلخواه مجاز نباشد |
| C1-09 | عامل بصری مبتنی بر تصویر | [PR #79](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/79)؛ آزمایشی | secret با نام `OPENAI` در preflight پذیرفته شده، اما اجرای مدل در تست جنگل با HTTP 429 و اعتبار صفر متوقف شد؛ تا زمان تأمین اعتبار تکرار خودکار نشود؛ مسیر offline در #92 مستقل بماند |
| C1-10 | انیمیشن حمله Mage و Paladin | [Issue #78](https://github.com/miladesmaeilpoor85-cell/Divslayer/issues/78) مسدود به منبع هنری؛ [PR #58](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/58) فقط Cast overlay روبه‌رو است | برای هر کلاس atlas واقعی ۴×۳: سه جهت down/up/side و چهار pose؛ ۱۲ فریم متمایز؛ بدون duplicate/rotate/warp؛ بررسی در اندازه واقعی موبایل، timing و حقوق منبع قبل از manifest |

### ترتیب اجرای فاز اول
1. بازبینی کد و تست‌های دقیق PR #102 و PR #101؛ Draft باقی بمانند تا fairness و حس کنترل در playtest تأیید شود.
2. بازبینی مرزهای امنیتی و گزارش‌های PR #92؛ این مسیر بدون API پولی، فعلاً گزینه اصلی QA خودکار بازیکن است.
3. اجرای جداگانه عامل بصری #79 فقط پس از رفع مانع اعتبار API؛ نتیجه نباید با عامل آفلاین #92 مخلوط گزارش شود.
4. ممیزی Dodge/Parry و دشمنان/باس‌ها؛ سپس Game Feel و انیمیشن‌های منبع‌دار.
5. هیچ آرت موقت یا فریم تکراری برای بستن ظاهری Issue #78 تولید و وارد بازی نشود.

---

## ۴. فاز دوم — Level Design Overhaul
### هدف: تبدیل نقشه‌ها از فضاهای صرفاً قابل عبور به ماجراجویی‌های قابل کشف

| شناسه | اولویت / کار | وضعیت مخزن | معیار پذیرش |
|---|---|---|---|
| L2-01 | استاندارد طراحی مراحل | [PR #105](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/105)؛ Draft، دو سند جدید Combat/RPG و Level Design | بازبینی دو سند، لینک‌ها و تطبیق اصطلاحات با بازی؛ Creative Tools در یکی از اجراها هنگام نصب Blender با exit 124 timeout شد؛ این شکست نصب ابزار محیط CI است و باید مستقل پیگیری شود |
| L2-02 | ممیزی یک‌به‌یک نقشه‌ها | معماری نقشه در [ممیزی استفاده مجدد #94](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/94) به‌صورت JSON/runtime توصیف شده است | برای هر نقشه: هدف روایی، Landmark، Sightline، مسیر اصلی/فرعی، حداقل دو ضرب‌آهنگ پیش از باس، معما/تعامل یا مانع، پاداش، نشانه‌های Breadcrumb، فضای تنفس و روایت محیطی ثبت شود |
| L2-03 | توپولوژی Dungeon | پیشنهاد طراحی در پژوهش و استاندارد Level Design | ورودی با هویت بصری، Hub قابل فهم، ۲–۳ شاخه معنادار در صورت تناسب، کلید/Ability Gate، Challenge Room، Reward Room، Shortcut و Boss Arena با مکانیک اختصاصی |
| L2-04 | راهنمایی نامرئی | استاندارد Landmark، Sightline، نور، کنتراست و Breadcrumb | بازیکن بدون اتکای دائمی به پیکان HUD هدف را تشخیص دهد؛ مسیر فرعی با نشانه‌های محیطی قابل کشف باشد |
| L2-05 | Alborz playable slice و هویت بصری منطقه | [PR #100](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/100)؛ Draft و workflowهای Godot/Android/Multi-tool/Creative در head ثبت‌شده موفق | بازبینی انسانی Scout، Gale Warden، زمین و نقشه در اندازه گوشی؛ تأیید منشأ و حقوق تمام فایل‌های جدید؛ collision، مسیر و خوانایی محیط حفظ شوند |
| L2-06 | پراکندگی اشیای تزئینی | [PR #96](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/96)؛ Vu Scatter 2D Lite در پروژه جداگانه، سه workflow موفق | فقط ابزار Editor؛ تست UX دستی، خروجی داده سازگار با map JSON، Y-sorting، عملکرد موبایل و بازبینی بصری پیش از هر ادغام؛ افزونه در runtime تولیدی فعال نشود |
| L2-07 | تعامل لمسی و HUD | Android QA فعلی لمس New Game و تشخیص ناحیه Start Adventure را در emulator بررسی می‌کند | مالک باید روی گوشی فیزیکی: joystick، دکمه‌های حمله/جاخالی، تعامل NPC، انتخاب کلاس، aspect ratio، اندازه فونت، نواحی شست، haptics و عملکرد را بررسی و شواهد ثبت کند |
| L2-08 | روایت محیطی | پژوهش مالک: صحنه‌سازی تاریخ جهان در خود محیط | در هر منطقه حداقل یک نشانه روایی دیداری/فضایی که با تاریخ یا مأموریت همان ناحیه ارتباط دارد؛ از تزئینات بی‌ارتباط پرهیز شود |

### قالب پذیرش هر نقشه
- **هویت:** نام، زیست‌بوم، حال‌وهوا، دلیل حضور قهرمان و پیوند اسطوره‌ای.
- **راهنمایی:** Landmark اصلی، قاب دید ورودی، نشانه نور و Breadcrumb.
- **ریتم:** کاوش ← درگیری/مانع ← معما یا تنفس ← اوج/باس ← پاداش/رهایی.
- **اختیار:** مسیر فرعی، راز، انتخاب یا آیتم اختیاری متناسب با منطقه.
- **معماری:** نقاط اتصال، قفل/کلید، shortcut و راه بازگشت.
- **دشمنان:** نقش تاکتیکی و ترکیب هدفمند.
- **روایت محیطی:** شواهد قابل مشاهده از اتفاقات گذشته یا وضعیت فعلی جهان.
- **موبایل:** خوانایی، collision، فاصله لمس، دوربین و کارایی روی دستگاه هدف.
- **آزمون:** ورود/خروج، تعامل، دشمن‌ها، باس، ذخیره/بارگذاری و گزارش خطا با commit دقیق.

---

## ۵. فاز سوم — RPG Depth & Narrative
### هدف: افزایش انتخاب و پیامد، نه فقط بالابردن اعداد

| شناسه | اولویت / کار | وضعیت مخزن | معیار پذیرش |
|---|---|---|---|
| R3-01 | ممیزی پایه سیستم‌های RPG | سیستم‌های کلاس، تجهیزات، مهارت، داستان و مأموریت در مخزن موجودند؛ ارزیابی reuse در PR #94 | پیش از افزودن framework، رفتار فعلی XP، level، damage، defense، mana، stamina، gold، gear و skill مستند و تست شود |
| R3-02 | پیشرفت افقی و Build Crafting | پیشنهاد پژوهش؛ نیازمند طراحی و balance pass | رون/تجهیزات/توانایی جدید باید روش بازی را تغییر دهد؛ حداقل دو انتخاب معتبر برای هر کلاس؛ از افزایش صرف اعداد اجتناب شود |
| R3-03 | اقتصاد و منابع | فرمول‌های پژوهش نقطه شروع‌اند، نه قانون قطعی | شبیه‌سازی منحنی XP و آسیب با داده واقعی دشمن/بازیکن؛ بررسی خطر نامیرایی، grind و مصرف بی‌پایان؛ هر تغییر با تست چهار کلاس |
| R3-04 | Flask / Shrine / Checkpoint | پیشنهاد پژوهش؛ وضعیت ادغام در این سند تأیید نشده | ابتدا چرخه فعلی ذخیره، مرگ، درمان و مصرفی‌ها ممیزی شود؛ سپس نمونه محدود با مقایسه تجربه و طول مسیر آزمایش شود؛ جایگزینی گسترده بدون playtest ممنوع |
| R3-05 | مأموریت‌های معنادار | ساختار Kishōtenketsu در پژوهش مالک | برای مأموریت‌های منتخب: Ki معرفی، Shō توسعه، Ten پیچش، Ketsu تلفیق؛ اهداف فقط Fetch/Kill تکراری نباشند و پیامد قابل مشاهده داشته باشند |
| R3-06 | ابزار گفت‌وگو و مأموریت | [PR #76](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/76)؛ Dialogue Manager در کپی CI ایزوله، ۲۰۳ check موفق در اجرای ثبت‌شده | این آزمایش، ادغام در بازی تولیدی نیست؛ مسیرهای دیالوگ، save/load، state mutation، resource ownership و لمس واقعی Android باید بررسی شوند؛ سیستم فعلی dialogue/story بدون نیاز اثبات‌شده جایگزین نشود |
| R3-07 | پیامد تصمیم‌ها و روایت جهان | نیازمند طراحی فصل/مأموریت | تصمیم بازیکن وضعیت NPC، پناهگاه، مسیر، پاداش یا دیالوگ بعدی را به شکل قابل آزمون تغییر دهد |

### محدودیت استفاده از فرمول‌های پژوهش
فرمول زره `Damage_final = Damage_raw × K / (K + DEF)` و منحنی XP پیشنهادی، فقط فرضیه‌های قابل آزمایش‌اند. پیش از تغییر باید با مقادیر واقعی پروژه، دامنه level، critical damage، نوع سلاح، مقاومت دشمن و مدت فصل مقایسه شوند. مقدارهای نمونه پژوهش، الزام نهایی بالانس نیستند.

---

## ۶. سیاست استفاده از پروژه‌ها و ابزارهای آماده

ممیزی موجود در [PR #94 — Third-party Reuse Review](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/94) و آزمایش‌ها در [PR #96](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/96) مبنای تصمیم فعلی‌اند:

| ابزار / پروژه | تصمیم فعلی | دلیل و شرط بازنگری |
|---|---|---|
| [Godot ARPG Kit](https://github.com/ClarkWain/godot-arpg-kit) | مرجع فنی؛ عدم انتقال کامل | MIT، اما با combat/stats/skills/inventory/quests فعلی Divslayer هم‌پوشانی دارد؛ فقط الگوریتم یا الگوی تست مشخص و مفید استخراج شود |
| [Godot Dialogue & Quest System](https://github.com/CodingQuests/godot-dialogue-quest-system) | عدم جایگزینی سیستم فعلی | MIT، ولی autoload و Quest/Dialogue stack جدید با `scripts/dialogue.gd` و `scripts/story.gd` هم‌پوشانی دارد |
| [Vu Scatter 2D Lite](https://github.com/Trixt33r/vu-scatter-2d-lite) | Editor pilot ایزوله | MIT؛ نیازمند UX دستی و bridge مطمئن به map JSON؛ نه runtime dependency |
| [LimboAI](https://github.com/limbonaut/limboai) v1.8.1 | فعلاً خارج از تولید | تست واقعی skeleton، tick شدن BT و اجرای x86_64 Android ثبت شده؛ اما رفتار تقریباً با AI فعلی یکسان بود و APK حدود ۶٫۲ MiB بزرگ‌تر شد؛ ARM64 و برتری تصمیم‌گیری هنوز ثابت نشده است |
| [Beehave](https://github.com/bitbrain/beehave) | گزینه مقایسه‌ای، نه نصب هم‌زمان | در صورت عدم توجیه هزینه native/runtime در LimboAI، نمونه GDScript مستقل بررسی شود |
| [Phantom Camera](https://github.com/ramokz/phantom-camera) | مرحله بعد از تثبیت combat/level | فقط برای یک نمونه کوچک انتقال دوربین، صحنه و aspect ratio در Android آزمایش شود |
| [Dialogue Manager](https://github.com/nathanhoad/godot_dialogue_manager) v4.2.0 | آزمایش CI ایزوله | اجرای تست داستانی موفق است؛ ادغام production و لمس واقعی هنوز gate جداگانه دارد |
| [Vollkorn-Games/godot-mcp](https://github.com/Vollkorn-Games/godot-mcp) | CI-only با proxy محدود | ابزارها و exclusions باید پیش از اجرا راستی‌آزمایی شوند؛ فقط ورودی allowlist، screenshot و خواندن محدود وضعیت |
| [Erodenn/godot-mcp-runtime](https://github.com/Erodenn/godot-mcp-runtime) | رد برای agent خودکار بدون sandbox | توضیح upstream درباره دسترسی arbitrary GDScript/SceneTree با سیاست عدم اجرای کد دلخواه سازگار نیست |

### محدودیت امنیتی عامل Godot MCP
- عامل فقط در runner یا کپی disposable اجرا شود.
- هیچ دسترسی به کلید امضا، secret، token نوشتن GitHub یا فایل خصوصی نداشته باشد.
- اجرای کد دلخواه، ویرایش فایل/صحنه، mutation آزاد property، فراخوانی method دلخواه و export از toolset حذف شوند.
- registry و allowlist واقعی قبل از اجرای بازی ثبت شود.
- اگر exclusionها قابل اثبات نیستند، آزمایش متوقف شود.
- نتیجه، screenshot، input trace، گزارش خطا و اثبات عدم تغییر سورس نگهداری شود.

---

## ۷. گلوگاه‌های سراسری و انتشار

این موارد به فاز خاص محدود نیستند و باید پیش از انتشار تجاری یا دعوت عمومی حل شوند:

1. **حقوق دارایی‌ها — [Issue #2](https://github.com/miladesmaeilpoor85-cell/Divslayer/issues/2):** ۴۰۳ تصویر در register همگی `UNVERIFIED` هستند؛ ۳۰ ترک موسیقی نیز به شواهد فردی تولید/دانلود و شرایط تاریخ مربوط نیاز دارند. مدرک خصوصی خارج از مخزن عمومی نگهداری شود.
2. **مجوز و مشارکت — [Issue #1](https://github.com/miladesmaeilpoor85-cell/Divslayer/issues/1):** LICENSE فعلی اختصاصی و موقت است و CLA پیش‌نویس تأییدنشده؛ تا بررسی حقوقی و روش پذیرش صریح تکمیل نشده، وعده مجوز مشارکت یا پرداخت داده نشود.
3. **Android production — [Issue #3](https://github.com/miladesmaeilpoor85-cell/Divslayer/issues/3):** package identity و export preset تولیدی خصوصی‌اند؛ مالک باید همان شناسه و signing continuity را تعیین/تأیید کند. QA APK و debug key، نسخه انتشار نیستند.
4. **آزمایش فیزیکی:** نصب/به‌روزرسانی، touch، save/load، lifecycle، performance، رزولوشن و رفتار حرارتی روی گوشی هدف بررسی شود.
5. **حفاظت main:** در زمان ممیزی branch protection خاموش گزارش شده است؛ فعال‌سازی protection، جلوگیری از force-push و الزام PR + checks موفق توصیه می‌شود.
6. **حفظ PR #58:** طبق تصمیم مالک، [PR #58](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/58) باز و ادغام‌نشده بماند مگر دستور جداگانه مالک.

---

## ۸. ترتیب اقدام پیشنهادی پس از این ممیزی

| ترتیب | اقدام | خروجی مورد انتظار |
|---:|---|---|
| ۱ | بازبینی دقیق PR #102 و #101 | گزارش test/playtest و تصمیم درباره timing؛ نه ادغام صرفاً بر اساس CI |
| ۲ | بازبینی امنیت و شواهد PR #92 | عامل deterministic بدون API پولی برای سناریوهای محدود چهار کلاس |
| ۳ | بازبینی PR #105 و رفع/توضیح Creative Tools timeout | استاندارد طراحی معتبر و قابل ارجاع در مخزن |
| ۴ | بررسی PR #94 و نتیجه isolated pilot در #96 | فهرست ابزارهای مجاز/ردشده و دلایل تصمیم |
| ۵ | تکمیل آزمون‌های فیزیکی و گزارش انیمیشن/آرت | رفع موانع کیفیت و منبع دارایی |
| ۶ | ممیزی مرحله‌به‌مرحله نقشه‌ها با قالب L2 | backlog دقیق برای هر نقشه و فصل |
| ۷ | طراحی Build/Rune/Economy و مأموریت‌های منتخب | نمونه قابل بازی و اندازه‌گیری برای هر کلاس |
| ۸ | بستن موانع حقوقی، دارایی و Android release | آمادگی برای نسخه تجاری و دعوت مشارکت‌کننده طبق شرایط نهایی |

**قانون ارتقا:** هر تغییر ابتدا Draft می‌ماند؛ فقط پس از green بودن workflowهای مربوط روی همان commit، بازبینی کد، سنجش بازی، بررسی حقوق دارایی و قبولی Android به مرحله بعد می‌رود. هیچ PR از روی این نقشه راه به‌صورت خودکار merge نمی‌شود.

---

## English summary

This roadmap maps the supplied AAA Game Design / Level Design research to Divslayer's verified repository state as of 2 December 2026.

- **Phase 1 — Combat & Feel:** review the telegraphed-contact-attack PR #102 and input-buffer PR #101; compare the experimental 300 ms buffer against the research's 50–120 ms example through four-class and mobile playtests; review dodge/parry/i-frames, enemy roles and boss phases; prioritize the API-free deterministic player agent in PR #92. The paid vision run in PR #79 reached the model endpoint but stopped with HTTP 429 because the account had no credits. Genuine Mage and Paladin attack atlases remain blocked by source art in Issue #78.
- **Phase 2 — Level Design:** use the Level Design standard proposed in PR #105 to audit every map for landmarks, sightlines, exploration beats, puzzles, optional content, dungeon topology, shortcuts, environmental storytelling and mobile readability. Keep the Vu Scatter 2D Lite editor pilot isolated (PR #96). Review Alborz art in PR #100 for human visual approval and asset rights.
- **Phase 3 — RPG & Narrative:** audit existing stats/equipment/skills before adding systems; test horizontal progression, builds/runes, resource economy and shrine/flask ideas; keep Dialogue Manager PR #76 isolated until touch, state mutation and save/load acceptance are complete.
- **Cross-cutting blockers:** 403 image records and 30 soundtrack tracks still need rights evidence (Issue #2); contributor terms/CLA need legal review (Issue #1); production Android identity/signing and physical-device tests remain owner/release tasks (Issue #3). Main branch protection was reported disabled.
- Third-party frameworks are not adopted wholesale. Each candidate must pass a pinned, disposable Godot 4.7.2 test, license/source review, architecture-fit check and Android-specific QA before promotion.

The roadmap is a planning and acceptance document, not a claim that Draft PRs are merged or that the full game has passed end-to-end testing.


---

## ۹. Execution checkpoint — 2 December 2026

This checkpoint records the work completed after the initial repository audit. It updates evidence and does not promote any Draft PR.

### Combat input buffer — PR #101

- Current tested head: `78ccae211b523d889bff649880119eb2f529dc1b`.
- Added pause/focus interruption handling in `scripts/player.gd`: queued attack and held charge are cleared on `NOTIFICATION_PAUSED`, `NOTIFICATION_APPLICATION_PAUSED`, and `NOTIFICATION_APPLICATION_FOCUS_OUT`.
- Regression coverage was added for the notification cases; all four Godot 4.7.2 shards passed on the exact head.
- Exact-head Multi-tool production pipeline, GDScript lint, Ruff, Pillow/map preview and Creative Tools pipeline passed.
- Exact-head Android QA [run #46857362972](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46857362972) passed. The emulator installed and launched the APK, tapped New Game, captured before/after screenshots, and passed `DIVSLAYER_CLASS_SELECT_VISUAL_PASS`.
- Limitation: this is emulator touchscreen input via ADB, not physical-device acceptance. The experimental input buffer remains 300 ms; compare it with the research's 50–120 ms example using four-class playtesting before choosing final timing.

### Ordinary enemy contact telegraph — PR #102

- Current tested head: `11e7192c14b1ca7787dd079847e093c055a729d9`.
- Expanded `tests/contactwinduptest.gd` from 25 helper-level checks to **32/32 checks**, including a live Player/Enemy Trial-arena scenario.
- The seven runtime checks cover actual warning start/ring, no pre-impact damage, the Player's real `dodge()` leaving the marked reach, a missed attack after evasion, cancellation when the enemy is hit, and a final warned strike that lands when the player stays in range.
- Exact-head Godot 4.7.2 CI passed all 4/4 shards; Multi-tool and Creative Tools pipelines passed.
- Exact-head Android QA [run #46858838921](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46858838921) was still in progress at checkpoint time. The previous gameplay-code head's Android QA [run #46840406678](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46840406678) passed.
- Limitation: runtime test is a controlled Warrior Trial scenario. It does not replace visual telegraph inspection, all-four-class combat playtesting or physical Android testing.

### API-free deterministic player agent — PR #92

- Current reviewed head: `0b5be93384b8f278d4b3017a0b7b4b650e7833f6`.
- Exact-head policy, Godot, Android QA, Multi-tool, Creative Tools and restricted MCP security-POC workflows passed.
- Structured-observation runtime test defeated Anvil-Warden in the Trial arena for Warrior, Mage, Rogue and Paladin (4/4 controlled encounters; players remained alive).
- A separate story-boss scout reported 7/7 configured bosses for each class (28/28 controlled encounters; players remained alive).
- The restricted MCP POC verified a pinned server, a narrow allowlist, disposable-project execution and no source-checkout changes.
- Limitation: the offline agent makes decisions from structured Godot runtime state, not screenshot vision. Boss-scout runs stage encounter progression/state and are not natural campaign playthroughs. They do not prove complete exploration, all quests, every map or full-game completion.

### Promotion boundary

- PRs #101, #102 and #92 remain Draft and unmerged.
- PR #58 remains open, Draft and unmerged.
- No production addon was enabled and no third-party runtime dependency was promoted.
- No changes were made to `main` by these experiments.
- All four-class and human-facing acceptance gates remain separate from CI evidence. Physical-device touch/layout/performance, visual combat review and rights clearance are still required where applicable.


---

## ۱۰. Execution checkpoint — 2 December 2026 (continuation)

این بخش وضعیت تازه را ثبت می‌کند. همهٔ PRها همچنان Draft می‌مانند و هیچ‌یک به main ادغام نشده‌اند.

### ماتریس عامل بازیکن و نقشه‌ها — PR #92

- سر فعلی شاخه: `5a41aa36af189866c4c42d680a57512adb931598`.
- آزمون runtime در commit قبلی `05596cacf32b7c01f8f9727c29315e56ae629c9e` برای حرکت طبیعی تا NPC زال، آغاز Q1، تعامل با `forest_wagon` و جمع‌آوری واقعی herb از مسیر عادی World، **۱۶/۱۶** assertion را پاس کرد. این سناریو بازیکن را teleport نمی‌کند و مستقیماً inventory را تغییر نمی‌دهد.
- ماتریس Anvil-Warden در Trial برای هر چهار کلاس قبلاً موفق بود؛ چهار کلاس زنده ماندند.
- در scout کنترل‌شدهٔ هفت باس، گزارش‌های Warrior، Mage و Paladin هرکدام **۷/۷** شکست باس با زنده ماندن قهرمان را ثبت کردند. اجرای Rogue در آن run لغو شد؛ اجرای تازهٔ چهار کلاس در جریان است. این آزمون‌ها encounterهای جداگانه و مرحله‌بندی‌شده‌اند، نه اتمام طبیعی کمپین.
- تست جدید `tests/mapintegritytest.gd` به `tools/run_all_tests.sh` افزوده شد. در head فعلی، Godot CI هر چهار shard را پاس کرد. تست از `Main.goto_map()` برای بارگذاری تک‌تک شناسه‌های ثبت‌شده استفاده می‌کند و ابعاد map-data/world-graph، تعداد exitهای ساخته‌شده، مقصدهای معتبر و bounds خروجی‌ها را کنترل می‌کند.
- snapshot فعلی مخزن **۲۲ شناسهٔ نقشهٔ اجرایی** در `data/Maps` و `data/world_graph.json` دارد. این عدد با هدف ۸۸ محتوای نقشه که مالک پیش‌تر مطرح کرده یکسان نیست؛ ۸۸ مورد به شکل ۸۸ شناسهٔ مستقل در registry کنونی وجود ندارد و باید با سند طراحی/فهرست مقصد نهایی تطبیق داده شود. بارگذاری فنی ۲۲ شناسه به معنی playthrough طبیعی هر نقشه نیست.
- Trial از تعامل با NPC میدان در روستا باز می‌شود؛ Peaks نیز یک خروجی runtime به Emberforge می‌سازد. بنابراین world_graph ایستا تمام مسیرهای دسترسی را نشان نمی‌دهد.
- Godot CI، Multi-tool، Creative Tools و restricted MCP POC روی head فعلی موفق شدند. اجرای مجدد عامل/چهار کلاس و Android QA در آخرین بررسی هنوز در جریان بودند. Android QA قبلی روی emulator موفق شده بود، نه گوشی واقعی.

### LimboAI — PR #107

- گزینهٔ بررسی‌شده: LimboAI v1.8.1، مجوز MIT، GDExtension با کتابخانه‌های Android در release رسمی. این افزونه هنوز به پروژهٔ اصلی اضافه نشده است.
- بستهٔ رسمی GDExtension دانلود و checksum آن تأیید شد؛ کتابخانه‌های native Android برای ABIهای تعریف‌شده در بسته پیدا شدند.
- smoke test دسکتاپ در اجرای قبلی نشان `LIMBOAI_PROBE_OK` را ثبت کرد: `BTPlayer → BehaviorTree → BTSequence → custom GDScript BTAction` روی Godot 4.7.2 اجرا شد. آن job به‌علت نبودن پوشهٔ log پس از چاپ نشان موفقیت fail شد؛ workflow اصلاح شده تا پوشه را قبل از tee بسازد.
- head فعلی PR #107: `d671fc9f30202ac0267665b4a3865ea1bb746401`. اجرای تازه برای تکرار smoke test و سپس export مقایسه‌ای APK و emulator هنوز در صف/اجراست. پس سازگاری نهایی Android، رشد واقعی APK و تست گوشی فیزیکی هنوز تأیید نشده‌اند.
- تصمیم فعلی: تا سبز شدن کل POC و بررسی اندازه/ABIها، LimboAI وارد runtime بازی اصلی نشود.

### عامل تصویری — PR #108

- smoke test تصویری، بازی را در نقشهٔ Village اجرا کرد، پل local MCP و allowlist محدود را برقرار کرد و screenshot آغازین را ثبت کرد.
- نخستین درخواست مدل با HTTP 429 به‌دلیل اتمام اعتبار حساب API متوقف شد؛ هیچ تصمیم مدل یا ورودی حرکتی اجرا نشد. صرف وجود secret با نام `OPENAI` به معنی اعتبار قابل‌استفاده نیست.
- برای جلوگیری از هزینهٔ ناخواسته، اجرای PR-triggered به متغیر opt-in مخزن `DIVSLAYER_ENABLE_VISION_AGENT=true` محدود شده است؛ اجرای دستی مالک همچنان امکان‌پذیر است. تست‌های API-free قرارداد و امنیت جداگانه اجرا می‌شوند.
- این نمونه فقط یک smoke محدود Village است؛ نه agent تکمیل‌کنندهٔ کمپین و نه اثبات پوشش ۸۸ نقشه.

### سایر تغییرها و مرز انتشار

- PR #101 و #102 روی commitهای بررسی‌شدهٔ خود، Godot CI، Android emulator QA و pipelineهای کمکی را موفق گذراندند؛ هر دو همچنان Draft هستند. بافر حملهٔ ۳۰۰ms هنوز نیازمند مقایسهٔ عملی با بازهٔ ۵۰–۱۲۰ms و تست حس لمسی روی گوشی واقعی است.
- PR #58 طبق تصمیم مالک باز و ادغام‌نشده نگه داشته شد؛ دست‌نخورده باقی ماند.
- main تغییر نکرد؛ هیچ PR merge نشد.
- حقوق ۴۰۳ تصویر و ۳۰ ترک موسیقی هنوز UNVERIFIED/فاقد شواهد کامل‌اند؛ CLA/مجوز نهایی، Android production signing، آزمون گوشی واقعی و تأیید branch protection همچنان کارهای باز هستند.
