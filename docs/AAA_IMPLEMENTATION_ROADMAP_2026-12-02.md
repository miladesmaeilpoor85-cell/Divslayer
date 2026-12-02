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


---

## ۱۱. ممیزی اجرایی تکمیلی — ۲ دسامبر ۲۰۲۶

این بخش بر اساس بررسی زندهٔ GitHub، workflowها، خروجی jobها و artifactهای همان روز افزوده شده است. این یادداشت فقط روی شاخهٔ مستندات PR #106 ثبت می‌شود و هیچ PR گیم‌پلی را ادغام یا تأیید نمی‌کند.

### خط مبنای main و Android QA

- شاخهٔ `main` در زمان بررسی روی `afbf2f6ec2a677e7e9da33a1cc817fd21a0fb3b7` قرار داشت؛ آخرین تغییر، افزودن آزمون لمس دکمهٔ New Game در Android QA بود.
- Godot CI روی همین commit، هر چهار shard را با موفقیت گذراند: [run 46780307624](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46780307624).
- Android QA روی همین commit APK را export کرد، package و signature را بررسی کرد و آن را در emulator نصب و اجرا کرد: [run 46780307634](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46780307634). Artifact با نام `Divslayer-Android-QA-APK` و اندازهٔ 181,747,876 بایت ثبت شد.
- این مدرک، آزمون emulator است؛ آزمون روی گوشی فیزیکی مالک، تست حرارتی/کارایی و تأیید انتشار production همچنان جداگانه لازم‌اند.

### تغییرات Combat & Feel — PR #101 و #102

- [PR #101](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/101)، head برابر `66a0ce236bada8b8c9a78a2e59b3de0a689e2cfd`: Godot CI، Android QA و Multi-tool روی همین head موفق شدند؛ Creative Tools نیز موفق بود. PR هنوز Draft و ادغام‌نشده است. بافر حمله باید در بازی واقعی از نظر زمان‌بندی، جلوگیری از اجرای ناخواسته و تجربهٔ لمس بررسی شود؛ مقدار ۳۰۰ms هنوز تصمیم نهایی طراحی نیست.
- [PR #102](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/102)، head برابر `11e7192c14b1ca7787dd079847e093c055a729d9`: Godot CI، Android QA، Multi-tool و Creative Tools روی head ثبت‌شده موفق شدند. PR هنوز Draft و ادغام‌نشده است. تغییر، حملهٔ تماس دشمن عادی را با wind-up هشداردهنده جایگزین می‌کند و باس/مینی‌باس‌ها را روی telegraph اختصاصی خود نگه می‌دارد. قبولی CI جایگزین بررسی بصری تلگراف و playtest چهار کلاس نیست.
- [PR #110](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/110)، head برابر `d238940d2ff8c1cd50cf4c8cfa24aa53353f5e59`: هر چهار shard از Godot CI و Multi-tool pipeline موفق شدند. این PR تستی است و assertionهای نقشه/مبارزه را در `tests/autotest.gd` سخت‌گیرانه‌تر می‌کند. دامنهٔ map tour، **۲۲ فایل تعریف نقشهٔ فعلی** است؛ نباید آن را ۸۸ نقشهٔ مستقل یا playthrough انسانی همهٔ محتوا معرفی کرد.

### عامل آفلاین بازیکن — PR #92

- [اجرای workflow شمارهٔ 46888464897](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46888464897) روی head شاخهٔ `9a900b0524f8fc2ce6e34e9532056ebfa41967dd` موفق شد.
- تست‌های policy و Godot runtime موفق بودند. گزارش `world-playtest.json` شامل **۲۵ از ۲۵ بررسی موفق** برای مشاهدهٔ خروجی‌ها و دیوارهای واقعی، انتخاب مقصد compass، حرکت به‌سمت NPC زال، گفت‌وگو، تعامل با quest point و جمع‌آوری آیتم از مسیر عادی جهان است.
- اجرای کنترل‌شدهٔ Anvil-Warden برای Warrior، Mage، Rogue و Paladin هر چهار بار با شکست باس و زنده‌ماندن بازیکن پایان یافت.
- چهار job جداگانهٔ story-boss scout برای هر کلاس نیز موفق شدند؛ هر کلاس هفت encounter تنظیم‌شده را شکست داد. این‌ها encounterهای مرحله‌بندی‌شده با مشاهدهٔ ساختاری Godot هستند، نه تشخیص تصویر، نه پیمایش طبیعی همهٔ نقشه‌ها و نه تکمیل کمپین. در metadata گزارش، `campaign_completion` صریحاً `not_tested` است.
- artifactها شامل trace، summary و screenshot هستند؛ screenshotهای این workflow از اجرای CI دسکتاپ/Xvfb هستند و مدرک نمایش روی گوشی واقعی محسوب نمی‌شوند.
- PR #92 همچنان Draft و ادغام‌نشده است؛ Issue #91 تا تکمیل معیارهای گسترده‌تر جهان/کمپین و بازبینی امنیت باقی می‌ماند.

### عامل بصری — PR #108

- در [run 46866940270](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46866940270)، job اعتبارسنجی قرارداد و تست‌های ایمنی موفق شد؛ اما job اجرای واقعی `Vision-driven Warrior / Village` با وضعیت **Skipped** پایان یافت و artifact اجرای بصری تولید نشد.
- بنابراین در این اجرا هیچ ادعایی دربارهٔ تصمیم‌گیری مدل، حرکت، تعامل NPC یا تکمیل مأموریت تصویری مجاز نیست. اجرای محدود تصویری باید جداگانه و با opt-in صریح `DIVSLAYER_ENABLE_VISION_AGENT` و کنترل هزینهٔ API انجام شود؛ مسیر آفلاین #92 مستقل می‌ماند.

### LimboAI — PR #107

- گزینهٔ بررسی‌شده LimboAI v1.8.1 با مجوز MIT برای کد افزونه است؛ دارایی‌های demo مجوز جدا دارند و در probe وارد نشده‌اند.
- دانلود release و بررسی checksum، smoke test دسکتاپ با Godot 4.7.2 و export دو APK مقایسه‌ای موفق شدند.
- [اجرای Android compatibility probe شمارهٔ 46898292096](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46898292096) در گام نصب/اجرای emulator شکست خورد. گزارش شامل timeout سرویس‌های emulator و `SIGABRT` در پردازهٔ `droid.bluetooth` بود و نشانگر موفقیت اجرای probe ثبت نشد. از این log به‌تنهایی نمی‌توان نتیجه گرفت که خود LimboAI علت crash بوده؛ اما Android runtime acceptance در این اجرا **ناموفق/تأییدنشده** است.
- تصمیم: LimboAI در پروژهٔ اصلی ادغام نشود. ابتدا باید علت شکست emulator تفکیک و اجرای قابل تکرار روی Android به‌دست آید؛ سپس رشد APK، ABIهای هدف و تست گوشی فیزیکی بررسی شوند.

### عامل پیمایش کمپین — PR #111

- PR [#111](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/111) مسیر‌یابی A* آزمایشی را برای دیوارها و خروجی‌های نقشه و سناریوی محدود Chapter I تا شکست Arzhang، بازگشت به Zal، دریافت پاداش Q1 و فعال‌شدن Q2 اضافه می‌کند.
- روی head فعلی `211c3d090641b87865f095992d6ef347c247d398` اجرای CI قابل تأیید پیدا نشد؛ بنابراین وضعیت تست آن **Not yet verified** است.
- workflow تازهٔ کمپین در بخش `push.branches` نام `agent/offline-campaign-navigation` را فیلتر می‌کند، درحالی‌که head فعلی PR از شاخهٔ `agent/offline-campaign-exit-entry-fix-20261202` است؛ این mismatch باید اصلاح شود یا workflow به‌طور دستی روی head دقیق اجرا شود.
- مقایسهٔ Git بین headهای PR #92 و #111 وضعیت `diverged` و اختلاف `28 ahead / 74 behind` را نشان داد. این دو شاخه را نباید بدون تعیین commit پایه و بازبینی اختلاف‌ها کورکورانه با هم ادغام کرد. ابتدا baseline عامل #92 تثبیت شود، سپس تغییر افزایشی #111 روی آن rebase/cherry-pick و دوباره روی همان head تست شود.
- محدودیت‌های خود PR نیز پابرجاست: فقط یک سفر Warrior در Chapter I، دادهٔ ساختاری بازی به‌جای screenshot perception، شبکهٔ A* با سلول ۳۲ پیکسلی و دیوارهای ایستا؛ این تست، کمپین کامل نیست.

### وضعیت PR #58 و موانع تجاری

- [PR #58](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/58) همچنان open، Draft و unmerged باقی می‌ماند. مدرک فنی قبلی جایگزین اثبات منشأ و مجوز تجاری فایل‌های منبع Mage نمی‌شود.
- Issue #2 هنوز برای مدارک منشأ/حقوق دارایی‌های AI و موسیقی باز است؛ ۴۰۳ ردیف تصویر register همچنان `UNVERIFIED` و ۳۰ ترک Suno/Hoosha نیازمند مدارک جداگانه‌اند.
- Issue #1 دربارهٔ بازبینی حقوقی LICENSE اختصاصی و CLA پیش‌نویس همچنان مانع دعوت/پذیرش مشارکت عمومی است.
- PR #58، #92، #101، #102، #107، #108، #110، #111 و این PR مستندات در این checkpoint ادغام نشده‌اند.

### اولویت اجرایی پس از این checkpoint

1. PR #101 و #102: بازبینی کد نهایی، سپس playtest منصفانه و خوانایی تلگراف با هر چهار کلاس؛ هیچ merge صرفاً بر اساس CI انجام نشود.
2. PR #92: حفظ آن به‌عنوان مسیر QA آفلاین، بررسی traceها و توسعهٔ سناریوهای طبیعیِ نقشه/مأموریت با معیارهای محدود و صریح.
3. PR #111: اصلاح trigger، بازبینی تست‌های A* و برطرف‌کردن divergence؛ اجرای workflow روی head دقیق قبل از هر تصمیم ادغام.
4. PR #107: تشخیص خطای emulator و تکرار Android probe؛ تا آن زمان عدم ادغام LimboAI در runtime.
5. PR #108: اجرای واقعی عامل تصویری فقط با opt-in و کنترل هزینه؛ تست ایمنی موفق به معنی اجرای agent نیست.
6. نقشه‌ها، art و انتشار: حفظ تفکیک QA و release؛ مدرک مجوز هر دارایی و تست روی گوشی فیزیکی همچنان gate است.

**مرز ارتقا:** این checkpoint فقط واقعیت اجرای ابزارها و وضعیت PRها را ثبت می‌کند. هیچ یک از نتایج محدود به معنی تکمیل بازی، اثبات مجوز تجاری یا تأیید انتشار نیست.


---

## ۱۲. ممیزی جایگزین رفتار دشمن — Beehave (۲ دسامبر ۲۰۲۶)

پس از ناموفق ماندن Android emulator gate در آزمایش LimboAI، مخزن Beehave به‌عنوان نامزد جایگزین بررسی شد. این بررسی از README، tag/release، LICENSE، workflow CI و سورس اصلی addon انجام شد؛ هنوز POC داخل Divslayer اجرا نشده است.

- مخزن: [bitbrain/beehave](https://github.com/bitbrain/beehave)، شاخهٔ پیش‌فرض `godot-4.x`، فعال و غیر-archived؛ زبان اصلی GDScript، حدود **۳٬۳۳۸ Star** و **۱۷۶ Fork** در زمان بررسی. این اعداد فقط میزان توجه/استفاده احتمالی را نشان می‌دهند.
- مجوز فایل `LICENSE` در tag بررسی‌شده MIT است؛ حفظ notice حق‌نشر در توزیع لازم است. این ارزیابی فقط دربارهٔ کد افزونه است و مجوز هر دارایی نمونه یا پروژهٔ همراه باید جدا بررسی شود.
- آخرین Release رسمی مشاهده‌شده `v2.9.3` با تاریخ ۱۸ اوت ۲۰۲۶ است: [release notes](https://github.com/bitbrain/beehave/releases/tag/v2.9.3). خود release اعلام می‌کند با Godot 4.7 سازگار است؛ `project.godot` همان tag نیز feature نسخهٔ 4.7 را ثبت می‌کند.
- آخرین push شاخهٔ `godot-4.x` در ۲۰ سپتامبر ۲۰۲۶، commit `fe589153fa780a3f88989578ceb5f539afffb7c2` است. CI آن commit در [run 35537492694](https://github.com/bitbrain/beehave/actions/runs/35537492694) با matrix نسخه‌های Godot 4.5.1، 4.6.3 و 4.7 موفق شده است. این run روی commit شاخهٔ توسعه است، نه الزاماً tag پایدار v2.9.3.
- **ناسازگاری مستندات:** جدول README نسخهٔ `2.10+` را برای Godot 4.5+ پیشنهاد می‌کند، اما release v2.9.3 می‌گوید با Godot 4.7 سازگار است و پروژهٔ همان tag نیز Godot 4.7 را اعلام می‌کند. پیش از نصب باید نسخه دقیق pin و روی Godot 4.7.2 آزمایش شود؛ به عبارت README به‌تنهایی تکیه نمی‌کنیم.
- سورس addon در مسیر `addons/beehave` از GDScript تشکیل شده و در فایل‌های اصلی بررسی‌شده GDExtension یا کتابخانهٔ native لازم ندارد؛ در نتیجه نسبت به LimboAI وابستگی native/ABI و ریسک اندازه APK کمتری *انتظار می‌رود*، ولی اندازه واقعی export و رفتار Android هنوز باید اندازه‌گیری شود.
- فعال‌کردن افزونه از طریق EditorPlugin دو Autoload به نام‌های `BeehaveGlobalMetrics` و `BeehaveGlobalDebugger` ثبت می‌کند و debugger/custom type را اضافه می‌کند. نصب فقط کپی کردن یک فایل نیست؛ باید تغییرات project settings، Autoloadها و script_templates در پروژه آزمایشی کنترل و هنگام حذف پاک‌سازی شود.
- `BeehaveTree` به‌طور پیش‌فرض روی physics tick اجرا می‌شود؛ `tick_rate` و حالت‌های IDLE/PHYSICS/MANUAL در API وجود دارند. برای تعداد زیاد دشمنان، نرخ tick باید پروفایل و محدود شود. README خود پروژه هم Behavior Tree را برای AI ساده overkill می‌داند.
- CI upstream از GdUnit4 برای تست‌ها استفاده می‌کند؛ این وابستگی، وابستگی زمان اجرای addon نیست و در صورت ساخت fixture فقط باید در محیط آزمایش باقی بماند.

### تصمیم

**Beehave نامزد مناسب‌تری برای POC ایزوله نسبت به ادغام مستقیم LimboAI است، اما هنوز برای production پذیرفته نشده است.** گام بعدی پیشنهادی:

1. tag `v2.9.3` را pin و فقط در پروژهٔ آزمایشی جداگانه نصب کنیم.
2. یک دشمن موجود را با یک رفتار سادهٔ Patrol → Chase → Telegraph → Attack در Beehave پیاده کنیم؛ الگوریتم، hitbox، زمان‌بندی و combat balance را از سیستم فعلی کپی کنیم، نه اینکه هم‌زمان طراحی مبارزه را عوض کنیم.
3. در Godot 4.7.2، import/editor، اجرا/حذف افزونه، tick rate، scene reload و آزادشدن Autoloadها را تست کنیم.
4. APK آزمایشی baseline و Beehave را با تنظیمات برابر بسازیم؛ اندازه، startup، CPU/frame time، حافظه، تعداد دشمنان و پایداری emulator را مقایسه کنیم.
5. اگر رفتار بهتر یا نگهداشت‌پذیری بالاتر بدون افت موبایل ثابت نشد، AI فعلی حفظ و افزونه رد شود.

تا قبل از عبور این gate، هیچ dependency یا Autoload مربوط به Beehave به پروژهٔ اصلی اضافه نمی‌شود.


---

## ۱۳. اجرای ادامه‌دار و شواهد به‌روزشده — ۲ دسامبر ۲۰۲۶

این checkpoint، وضعیت تازه‌تر اجراهای واقعی و آزمایش‌های مستقل را ثبت می‌کند. شمار jobها از API صفحه‌بندی‌شدهٔ GitHub خوانده شده است؛ صفحهٔ اول API به‌تنهایی همهٔ jobها را نشان نمی‌داد.

### عامل ورودی روی نسخهٔ واقعیِ کپی‌شده از Divslayer

- اجرای [#46904927517](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46904927517) روی شاخهٔ آزمایشی `experiment/godot-mcp-live-player-20261129` و commit `7d93b69a438d47e8adca53b965c66bbfed012d7a)، **۶/۶ job موفق** داشت.
- شش سناریو: Warrior/Forest، Mage/Forest، Rogue/Forest، Paladin/Forest، Warrior/Village و Warrior/Boss Arena.
- گزارش‌های artifact مجموعاً **۹۵/۹۵ assertion موفق** ثبت کردند؛ همهٔ کاراکترها در پایان سناریوهای محدود زنده ماندند.
- این‌ها ورودی‌های کنترل‌شده در کپی کامل و disposable بازی هستند؛ به‌خودی‌خود اثبات عامل بصری خودمختار، اتمام مأموریت، تست انگشت روی گوشی یا تکمیل کمپین نیستند.

### ماتریس تمام نقشه‌ها و باس‌ها — در حال اجرا

- workflow [#46904927527](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46904927527) ابتدا manifest را با `data/world_graph.json` تطبیق می‌دهد و ماتریس چهارکلاسه می‌سازد.
- manifest فعلی **۲۲ شناسهٔ نقشه** و **۱۳ باس** دارد. گسترش چهار کلاس، ۸۸ سناریوی نقشه + ۵۲ سناریوی باس + یک اعتبارسنجی manifest = **۱۴۱ job** می‌سازد.
- در آخرین بررسی صفحه‌بندی‌شدهٔ ۲ دسامبر، از ۱۴۱ job، **۷۳ موفق، ۷ در حال اجرا و ۶۱ در صف** بودند؛ تا این snapshot هیچ job شکست‌خورده‌ای ثبت نشده بود. ماتریس هنوز در حال اجراست.
- بنابراین ماتریس هنوز کامل نشده است. عبور ۳۰ job اول به معنای عبور کل ماتریس ۱۴۱تایی نیست. گزارش نهایی باید پس از پایان صف، با شمار دقیق موفق/ناموفق و فهرست موارد fail ثبت شود.
- این ماتریس نیز سناریوهای پوشش نقشه/باس روی کپی disposable و روش ورودی محدود است؛ نه playthrough طبیعی همهٔ مأموریت‌ها و نه تست Android فیزیکی.

### کمپین Chapter I — نتیجهٔ واقعی و PR افزایشی

- اجرای موفق [#46907007727](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46907007727) روی Godot 4.7.2، عامل آفلاین Warrior را از Village تا Forest و Dungeon برد، باس Arzhang را شکست داد، به Zal بازگرداند، Q1 را تحویل داد و Q2 را فعال کرد.
- گزارش: `campaign_success=true`، `q1_state=done`، `q2_state=active`، پاداش turn-in برابر ۱۰۳ سکه، بازیکن زنده با ۷۰/۷۲ HP، ۱٬۰۹۰ تصمیم ثبت‌شده و ۱۱۵٫۷۶ ثانیه زمان کل.
- محدودیت‌ها: فقط Warrior؛ Chapter I تا آغاز Q2؛ مشاهده از state ساختاری Godot به‌جای تصویر؛ شبکهٔ A* با سلول ۳۲ پیکسلی و دیوار/خروجی‌های ایستا. این تست، تکمیل کل کمپین یا تست سایر کلاس‌ها نیست.
- برای جلوگیری از ادغام تاریخچهٔ واگرای PR #111، فقط هشت فایل افزایشی روی سرِ PR #92 کپی و روی شاخهٔ تمیز اجرا شد. [PR #113](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/113) اکنون Draft و به‌صورت stacked روی `agent/offline-player-baseline` است؛ اختلاف Git آن نسبت به پایه ۸ commit جلو و صفر commit عقب بود.
- اجرای push شاخهٔ #113، [run #46908396529](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46908396529)، موفق شد. اجرای جداگانهٔ ناشی از PR event در زمان checkpoint هنوز در حال اجرا بود.
- PR #111 همچنان باز و Draft و `mergeable=false` است؛ تا رفع divergence نباید merge یا به‌طور کورکورانه cherry-pick شود.

### عامل بصری

- [run #46904927498](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46904927498) تست قرارداد و safety را با موفقیت گذراند، اما job `Vision-driven` **Skipped** بود.
- در نتیجه، آن اجرا هیچ تصمیم مدل، حرکت، تعامل یا تکمیل مأموریت تصویری را اثبات نمی‌کند. مسیر عامل آفلاین #92 و مسیر ورودی کنترل‌شده در کپی واقعی جداگانه باقی می‌مانند.

### LimboAI روی دشمن واقعی Divslayer

- [run #46904927588](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46904927588) دو APK همسان Godot 4.7.2 را export و در Android 35 x86_64 emulator نصب/اجرا کرد؛ یک اسکلت واقعی Dungeon در هر دو نسخه استفاده شد.
- baseline: **179,173,120 bytes**؛ APK دارای LimboAI v1.8.1: **185,672,009 bytes**؛ اختلاف **6,498,889 bytes (حدود 6.20 MiB، 3.63%)**.
- Behavior Tree تعداد ۴۸ tick ثبت کرد، اما جابه‌جایی دشمن با baseline عملاً یکسان بود: اختلاف فاصلهٔ بسته‌شده حدود 0.0000076 پیکسل بود. این آزمایش، بارگذاری و اجرا در ABI شبیه‌ساز x86_64 را نشان می‌دهد؛ اجرای ARM64 روی دستگاه واقعی در این run انجام نشد.
- تصمیم: سازگاری اندروید در این کپی واقعی تا سطح smoke test تأیید شد، اما **مزیت گیم‌پلی ثابت نشد** و سربار APK اندازه‌گیری شد؛ LimboAI همچنان به پروژهٔ اصلی اضافه نمی‌شود. ابتدا باید use case واقعیِ بهتر و هزینهٔ tick قابل قبول اثبات شود.

### Beehave v2.9.3 — POC و Android export

- [PR #112](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/112) روی شاخهٔ مستقل و به‌صورت Draft باقی است. pinned upstream commit برابر `773a5f6dd9b3433cdb8735ab35e9043d4cd60674`، نسخهٔ addon برابر v2.9.3 و مجوز سورس MIT است.
- [run #46907226253](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46907226253) روی Godot 4.7.2، import/editor و **۸ assertion** مربوط به priority، Sequence/Selector، Blackboard و چرخهٔ disable/enable را موفق گذراند.
- اولین Android export comparison در [run #46909514158](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46909514158) به‌دلیل فعال نبودن تنظیم عمومی `rendering/textures/vram_compression/import_etc2_astc` در پروژه‌های حداقلی شکست خورد. این خطا از تنظیم Export Android بود، نه خطای parse یا runtime افزونه.
- تنظیم ETC2/ASTC در هر دو پروژهٔ baseline و Beehave افزوده شد؛ اجرای تازه روی SHA `f5d85cdd74767f77050c7868235f738cf75a87f7` در صف قرار گرفت. تا عبور export، اندازهٔ APK و اجرای emulator **تأییدنشده** می‌ماند.
- خروجی headless editor قبلی چهار پیام `Can't send message. No active debugger` ثبت کرد؛ چهار priority test، دو autoload و lifecycle assertions پاس شدند. این پیام‌ها به نبود debugger متصل در Godot editor binary مربوط‌اند؛ آزمایش Android export/runtime جداگانه برای بررسی رفتار غیر-editor لازم است.
- این POC یک fixture سادهٔ تصمیم‌گیری است، نه AI دشمن واقعی Divslayer؛ حتی اگر Android export موفق شود، برای ادغام باید روی یک دشمن واقعی، چند دشمن هم‌زمان، هزینهٔ tick و پاک‌سازی Autoloadها مقایسه شود.

### Combat PRs و مرز ادغام

- PR #101 روی head `66a0ce236bada8b8c9a78a2e59b3de0a689e2cfd` همچنان Draft است. Godot 4/4، Android QA و workflowهای کمکی روی head ثبت‌شده موفق‌اند. پنجرهٔ ۳۰۰ms هنوز با بازهٔ ۵۰–۱۲۰ms پژوهش/حس لمس مقایسهٔ انسانی نشده است.
- PR #102 روی head `11e7192c14b1ca7787dd079847e093c055a729d9` همچنان Draft است. تست `contactwinduptest` شامل ۳۲ assertion است: ۲۵ بررسی منطق/range و ۷ آزمون runtime واقعی Enemy/Player در Trial؛ شامل شروع هشدار، عدم آسیب زودهنگام، جاخالی واقعی، miss، لغو با ضربه و اصابت پس از ماندن در محدوده. طبقه‌بندی Captain/Ashkbus از Boss config و رفتار Anvil Warden نیز در همان شاخه پوشش داده شده است.
- هیچ‌یک صرفاً بر اساس CI آمادهٔ merge اعلام نمی‌شوند؛ playtest چهار کلاس، خوانایی بصری، زمان‌بندی و لمس گوشی واقعی همچنان معیار پذیرش هستند.

### کنترل تغییرات مخزن

- `main` در این مرحله همچنان روی `afbf2f6ec2a677e7e9da33a1cc817fd21a0fb3b7` است؛ شاخهٔ اصلی تغییر نکرده و branch protection همچنان خاموش گزارش شده است.
- PR #58 باز، Draft و ادغام‌نشده باقی می‌ماند.
- PRهای #92، #101، #102، #107، #108، #111، #112 و #113 در این checkpoint ادغام نشده‌اند. Beehave و LimboAI هیچ dependency تولیدی ندارند.


### تکمیل اعتبارسنجی PR افزایشی کمپین

- اجرای pull-request event برای [PR #113](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/113)، روی همان head `9b14cfe727052a761c9c8c7e7405737de3c31e27`، در [run #46909616815](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46909616815) نیز موفق شد. بنابراین هر دو اجرای push و pull-request برای تغییر افزایشی Chapter I سبز هستند.
- PR #113 همچنان Draft و به‌صورت stacked روی پایهٔ PR #92 است؛ این نتیجه اجازهٔ merge خودکار یا ادغام PR #92 را نمی‌دهد.


---

## ۱۳. تکمیل ممیزی عامل کمپین و نتیجه مقایسه LimboAI — ۲ دسامبر ۲۰۲۶

### عامل آفلاین کمپین — PR #113 بر پایهٔ PR #92

- [PR #113](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/113) شاخهٔ مستقل خود را روی head فعلی PR #92 (9a900b0524f8fc2ce6e34e9532056ebfa41967dd) بنا می‌کند؛ head آن 9b14cfe727052a761c9c8c7e7405737de3c31e27 است. این ترتیب، مسیر تمیزتری از ترکیب مستقیم و تاریخچهٔ واگرای PR #111 است.
- دو اجرای Godot campaign workflow، [#46908396529](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46908396529) و [#46909616815](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46909616815)، موفق شدند.
- گزارش artifact [Divslayer-quest-aware-campaign-playtest](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46909616815/artifacts/15622630158) نتیجهٔ یک مسیر محدود Warrior در Chapter I را ثبت می‌کند:
  - روستا → جنگل → سیاه‌چال → جنگل → روستا
  - باس Arzhang (کلید encounter در دادهٔ فعلی: boss) شکست خورد؛ سپس عامل به Zal برگشت، Q1 را تحویل داد، ۱۰۳ سکه پاداش گرفت و Q2 را فعال کرد.
  - campaign_success=true برای همین معیار محدود؛ q1_state=done، q2_state=active، بازیکن زنده با 72/72 HP، زمان 103.91 ثانیه و 973 تصمیم ثبت‌شده.
  - در فاز نبرد: 45 آسیب دریافتی، 17 جاخالی، 4 parry، 114 ضربهٔ موفق و 119 swing ثبت شده است.
- **دامنهٔ ادعا:** این اولین مسیر پیوستهٔ محدودِ Chapter I تا تحویل مأموریت و فعال‌شدن Q2 در این شاخه است؛ پایان کل کمپین، همهٔ نقشه‌ها، مأموریت‌های فرعی یا همهٔ کلاس‌ها را اثبات نمی‌کند. عامل از observation ساختاری Godot استفاده می‌کند و هنوز screenshot-based vision نیست. مسیر A* آزمایشی از شبکهٔ ۳۲ پیکسلی و دیوارها/خروجی‌های ایستا استفاده می‌کند؛ برخورد با موانع پویا و recovery گسترده هنوز نیازمند تست است.
- PR #113 Draft و ادغام‌نشده باقی می‌ماند؛ PR #92 نیز Draft باقی می‌ماند. این آزمایش روی شاخهٔ توسعه و کپی QA بوده و چیزی را به main منتقل نکرده است.

### پوشش سراسری نقشه‌ها و باس‌ها — PR #79 آزمایشی

- اجرای [#46903346753](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46903346753) در مجموع **۱۴۱ Job از جمله validator** داشت و همه موفق شدند:
  - ۲۲ شناسهٔ نقشه × چهار کلاس = **۸۸ سناریوی map/class**.
  - ۱۳ encounter باس × چهار کلاس = **۵۲ سناریوی boss/class**.
  - مجموع: **۱۴۰ سناریوی محدود** و ۱۴۱/۱۴۱ Job موفق.
- این ماتریس با manifest مشتق‌شده از world_graph.json اعتبارسنجی شده و برای هر سناریو artifact مستقل دارد. سناریوها کپی disposable، ورودی کنترل‌شده و MCP محدود را اجرا می‌کنند؛ گزارش را نباید «۱۴۰ دور بازی کامل» یا تکمیل خودمختار کمپین توصیف کرد.
- اجرای [#46903346919](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46903346919) نیز ۶/۶ سناریوی ورودی زندهٔ keyboard در کپی کامل بازی را موفق گذراند: Warrior/Forest، Rogue/Forest، Warrior/Village، Paladin/Forest، Warrior/Boss و Mage/Forest. این harness ورودی‌های ازپیش‌تعریف‌شده و allowlisted می‌فرستد و تغییر فریم/وضعیت را راستی‌آزمایی می‌کند؛ تصمیم‌گیری خودمختار مدل بین فریم‌های screenshot هنوز اثبات نشده است.
- شواهد تصویری و JSON به‌عنوان Artifact نگهداری شده‌اند؛ این آزمون‌ها روی runner دسکتاپ/نمایش مجازی هستند، نه تست گوشی واقعی.

### LimboAI روی دشمن واقعی Divslayer — مقایسهٔ matched

- [اجرای #46903346915](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46903346915) موفق شد: دو کپی disposable همسان از Divslayer 0.43.0-qa با Godot 4.7.2 ساخته شدند؛ LimboAI v1.8.1 فقط به یکی اضافه شد؛ دشمن واقعی skeleton در dungeon با اجرای Android 35 x86_64 آزمایش شد.
- در آزمایش runtime، در حالت baseline دشمن 64.686943 پیکسل به بازیکن نزدیک شد؛ در حالت LimboAI مقدار 64.686935 پیکسل و Behavior Tree تعداد 48 tick داشت. اختلاف جابه‌جایی اندازه‌گیری‌شده فقط حدود 0.0000076 px بود؛ هر دو بازیکن و دشمن زنده ماندند.
- **برداشت:** این آزمایش ثابت می‌کند addon در یک سناریوی محدود واقعی فعال می‌شود و Android emulator می‌تواند نسخهٔ Limbo را اجرا کند؛ اما هیچ بهبود قابل اندازه‌گیری در رفتار دشمن نسبت به AI فعلی نشان نمی‌دهد.
- APK baseline برابر 179,173,120 bytes و APK دارای LimboAI برابر 185,672,009 bytes بود؛ افزایش **6,498,889 bytes (حدود 6.20 MiB / 3.63%)**. این مقایسه برای خروجی matched x86_64 Android 35 است؛ معادل اندازهٔ نهایی همهٔ ABIهای انتشار نیست.
- تصمیم فعلی: **LimboAI به runtime اصلی ارتقا پیدا نکند.** هزینهٔ حجم و native dependency، بدون برتری رفتاری ثابت‌شده توجیه ندارد. فقط در صورت نیاز مشخص به درخت‌های پیچیده و استفادهٔ مجدد، با سناریوی متفاوت و profiling چنددشمنی دوباره ارزیابی شود. Boss AI اختصاصی حفظ شود.

### Beehave v2.9.3 — وضعیت اصلاح Android POC

- [PR #112](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/112) نسخهٔ upstream را روی commit ثابت 773a5f6dd9b3433cdb8735ab35e9043d4cd60674 pin می‌کند و تست desktop Godot 4.7.2 چهار اولویت Dodge → Attack → Chase → Patrol، حالت شکست بدون action و چرخهٔ disable/enable را پاس کرده است؛ در نتیجه failure_count=0.
- دو اجرای اولیهٔ Android POC در [#46910057334](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46910057334) و [#46910068471](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46910068471) شکست خوردند. علت قطعی خطای دوم مشخص شد: action runner خطوط اسکریپت چندخطی را با /bin/sh -c جداگانه اجرا می‌کرد؛ ساختار for variant ... do ... done ناقص شده و Syntax error: end of file unexpected (expecting done) رخ داده بود. در اجرای اول نیز ADB/emulator مدتی device offline و Broken pipe بود.
- برای اصلاح، loop به فایل مستقل .github/scripts/run-beehave-emulator-qa.sh منتقل شد و workflow اکنون آن را صریحاً با Bash اجرا می‌کند. Commit اصلاح helper: 20ddd7539e2144de3868a7e45b1fc5917b9c101d؛ commit workflow: 12452b6561adff9c5d2584b413d6f9d2de92b3a2.
- در زمان این checkpoint هنوز اجرای تازه‌ای روی head 12452b6561adff9c5d2584b413d6f9d2de92b3a2 از GitHub Actions قابل مشاهده نبود؛ بنابراین Android POC پس از اصلاح **در انتظار تأیید مجدد** است. نتیجهٔ موفق desktop را نباید به سازگاری Android تعمیم داد.
- نتیجهٔ تصمیم: Beehave همچنان فقط یک نامزد POC است. تا سبز شدن matched Android baseline/addon، APK size report، آزمون scene lifecycle/autoload و تست چند دشمن، به پروژهٔ اصلی اضافه نشود.

### وضعیت promotion و خطوط قرمز

- PR #58 باز و ادغام‌نشده باقی می‌ماند.
- PR #92، #101، #102، #107، #108، #110، #111، #112 و #113 Draft یا آزمایشی می‌مانند تا gateهای جداگانهٔ خود را پاس کنند.
- هیچ تغییری از این آزمایش‌ها به main ادغام نشده است.
- اسناد و آزمایش‌ها، شواهد کنترل‌شدهٔ QA هستند؛ تست گوشی فیزیکی، مجوز دارایی‌ها، شروط مشارکت، حفاظت شاخه و Android production signing همچنان gateهای مستقل‌اند.


---

## ۱۴. نتیجهٔ نهایی Beehave Android POC پس از اصلاح — ۲ دسامبر ۲۰۲۶

اصلاح اسکریپت Bash که در بخش ۱۳ ثبت شد، روی همان HEAD در GitHub Actions اجرا شد و نتیجه موفق است:

- Commit آزمایشی: `12452b6561adff9c5d2584b413d6f9d2de92b3a2`.
- [اجرای نهایی Beehave POC شمارهٔ 46934283231](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46934283231) با نتیجهٔ **success** کامل شد.
- هر دو Job سبز شدند:
  1. Godot 4.7.2 / pinned Beehave v2.9.3 — import افزونه، plugin/autoload، selector/sequence/blackboard، چهار اولویت تصمیم، no-action failure و disable/enable.
  2. Matched Android APK size and runtime smoke test — export دو APK همسان، verify امضا، نصب و اجرای baseline و Beehave روی Android 35 x86_64 emulator، دریافت marker هر دو برنامه و حذف هر دو package.
- markerهای واقعی Android:
  - `BEEHAVE_BASELINE_RESULT`: چهار اولویت Dodge/Attack/Chase/Patrol و حالت all-false بدون action، failure_count=0.
  - `BEEHAVE_POC_RESULT`: همان چهار اولویت با افزونهٔ Beehave و failure_count=0.
  - `BEEHAVE_MATCHED_ANDROID_PASS`: هر دو APK روی emulator آزمایش شدند.
- گزارش اندازه از فایل `apk-size-report.json` داخل artifact استخراج شد:
  - baseline: **52,269,256 bytes**
  - Beehave: **52,444,167 bytes**
  - delta: **174,911 bytes = 0.167 MiB = 0.33%**
  - این اعداد فقط fixture کوچک matched برای تست درخت تصمیم است، نه خروجی کامل Divslayer؛ امضای موقت CI نیز release signing نیست.
- دو artifact موجود:
  - [مقایسه APK و لاگ Android — artifact 15636067824](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46934283231/artifacts/15636067824)
  - [گزارش Desktop POC — artifact 15635077013](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46934283231/artifacts/15635077013)
- در logcat شبیه‌ساز چند crash مربوط به پردازهٔ سیستمی `droid.bluetooth` دیده شد، اما هیچ‌کدام در process برنامهٔ baseline یا Beehave نبودند؛ verifier marker برنامه را از PID خود برنامه می‌خواند و هر دو marker با موفقیت ثبت شدند. بنابراین این رخدادهای سیستم Android را نباید به افزونه نسبت داد.
- در log دسکتاپ پیام‌های noisy مربوط به debugger/metrics دیده شد، ولی چهار تصمیم مورد انتظار، حالت no-action و lifecycle test موفق ماندند. این پیام‌ها برای یک POC کوچک باید پاک‌سازی شوند تا CI در آینده به‌جای عبور با خطای غیرکشنده، log تمیز بدهد.

### تصمیم پس از تکمیل Android gate

Beehave اکنون از gate سازگاری پایهٔ Godot 4.7.2 و Android emulator عبور کرده و اختلاف APK در fixture کوچک ناچیز است. با این حال **هنوز مجاز به ادغام در بازی اصلی نیست**: هنوز روی دشمن واقعی Divslayer، چند دشمن هم‌زمان، هزینهٔ tick، scene reload و cleanup Autoload در Android، و تست گوشی ARM64 مالک شواهد کافی نداریم.

گام بعدی فقط در یک شاخهٔ مستقل: اتصال اختیاری Beehave به یک کپی از یک دشمن معمولی موجود (بدون تغییر HP/damage/timing)، مقایسهٔ matched با AI فعلی، سپس اجرای چند دشمن و profile. اگر رفتار/نگهداشت نسبت به AI فعلی بهبود قابل‌اندازه‌گیری نشان ندهد، افزونه فقط یک گزینهٔ آزمایشی می‌ماند و runtime فعلی حفظ می‌شود.

PR #112 همچنان Draft و unmerged است؛ PR #58، همهٔ PRهای QA و شاخهٔ main بدون تغییر باقی می‌مانند.
