/// Every word the app says, in one file.
///
/// Arabic is the language the students read. Keeping the strings together means
/// changing a phrase, or adding a second language later, never means hunting
/// through screens.
/// عدّ عربي بسيط: الواحد والاتنين ليهم شكل، ومن ٣ لـ١٠ جمع، وأكتر من كده مفرد.
///
/// A small Arabic counter: one and two have their own words, three to ten take
/// the plural, and eleven and up go back to the singular.
String arabicCount(int count, {
  required String one,
  String? two,
  required String few,
  required String many,
}) {
  if (count == 1) return one;
  if (count == 2) return two ?? few;
  if (count >= 3 && count <= 10) return '$count $few';
  return '$count $many';
}

class Strings {
  const Strings._();

  static const String appName = 'ذا تيوتور';

  // الحساب: تسجيل جديد ودخول
  static const String loginTitle = 'لعبتك — حسابك';
  static const String loginTabSignUp = 'تسجيل جديد';
  static const String loginTabSignIn = 'دخول';
  static const String loginName = 'اسمك في اللعبة';
  static const String loginPassword = 'الباسورد';
  static const String loginPasswordAgain = 'الباسورد تاني';
  static const String loginGrade = 'صفك';
  static const String loginSchoolType = 'نوع المدرسة';
  static const String loginSchoolLanguages = 'لغات';
  static const String loginSchoolGovernment = 'حكومة';
  static const String loginButton = 'دخول';
  static const String signUpButton = 'سجّل وابدأ';
  static const String loginHint = 'الاسم والباسورد بتوعك. متقولش حد عليهم.';
  static const String signUpHint =
      'اكتب اسمك واختار باسورد وصفك، وإحنا هنطلعلك رقمك في اللعبة تحفظه.';
  // الرقم بقى عدّاد قصير (١٠، ١١، ١٢ …): أطفال أولى ابتدائي مش بيحفظوا ٦
  // أرقام، واسم «رقم دخول» كان بيلبّس عليهم إنه الباسورد، فبقى «رقمك في اللعبة».
  static const String loginNumber = 'رقمك في اللعبة';
  static const String loginNoHint = 'الرقم اللي التطبيق طلعه لك وقت التسجيل';
  static const String signUpNoTitle = 'ده رقمك في اللعبة';
  static const String signUpNoNote =
      'احفظ الرقم ده. بتدخل بيه مع اسمك والباسورد، ولو مسحت اللعبة أو غيّرت الموبايل هتحتاجه. '
      'هتلاقيه في أي وقت في تاب «أنت».';
  static const String signUpNoCopy = 'انسخ الرقم';
  static const String signUpNoCopied = 'الرقم اتنسخ';
  static const String signUpNoDone = 'تمام، حفظته';
  static const String accountTitle = 'بيانات الدخول';
  static const String accountPassword = 'تغيير الباسورد';
  static const String accountOldPassword = 'الباسورد الحالي';
  static const String accountNewPassword = 'الباسورد الجديد';
  static const String accountPasswordChanged = 'الباسورد اتغيّر.';
  static const String accountPasswordWeak = 'الباسورد لازم ٤ حروف أو أكتر.';
  static const String accountPasswordWrong = 'الباسورد الحالي مش مظبوط.';
  static const String accountSave = 'حفظ';
  // ---- تغيير الاسم (اسم الطالب هو نفسه اسم الدخول) ----
  static const String accountName = 'تغيير الاسم';
  static const String accountNameCurrent = 'اسمك دلوقتي';
  static const String accountNameNew = 'الاسم الجديد';
  static const String accountNameNote =
      'الاسم ده هو اللي بتدخل بيه مع رقمك والباسورد، فبعد التغيير هتدخل بالاسم الجديد.';
  static const String accountNameChanged = 'الاسم اتغيّر.';
  static const String accountNameShort = 'الاسم لازم ٣ حروف على الأقل.';
  static const String accountNameLong = 'الاسم أطول من ٤٠ حرف.';
  static const String accountNameLetters = 'الاسم لازم يكون فيه حروف.';
  static const String accountNameTaken = 'الاسم ده موجود في صفك. جرّب اسم تاني.';
  static const String accountNameSame = 'ده اسمك الحالي بالفعل.';

  // Errors
  static const String errorInvalidCredentials =
      'الاسم أو رقمك في اللعبة أو الباسورد مش مظبوطين.';
  static const String errorLocked =
      'حاولت كتير. استنى ربع ساعة وجرب تاني، أو كلّم المدرّس.';
  static const String errorAmbiguous =
      'في أكتر من طالب بنفس الاسم والرقم. كلّم المدرّس.';
  static const String errorNetwork =
      'مفيش نت دلوقتي. اللي عملته محفوظ على الموبايل وهيروح لوحده لما النت يرجع.';
  static const String errorServer = 'حصلت مشكلة. جرب تاني بعد شوية.';
  static const String errorWrongKey = 'المفتاح مش مظبوط.';
  static const String errorNotConfigured =
      'التطبيق لسه مش متوصل بالسيرفر. افتح ملف الإعدادات وحط الرابط والمفتاح.';

  // Home
  static const String tabPlay = 'العب';
  static const String tabBoard = 'الترتيب';
  static const String tabCharacters = 'مدرسين اللعبة';
  static const String tabSession = 'سيشن';
  static const String tabMe = 'أنت';
  static const String cancel = 'إلغاء';

  // تقرير الأداء
  // تحدي اليوم
  static const String dailyTitle = 'تحدي اليوم';
  static const String dailyEmpty =
      'مفيش أسئلة كفاية لتحدي اليوم. نزّل المحتوى من كارت المحتوى وجرّب تاني.';
  static const String dailyNote = 'سؤال من كل مادة';
  static const String dailyBest = 'أفضل نتيجة';
  static const String dailyPlays = 'مرات اللعب';
  static const String dailyPlay = 'العب';

  static const String announcementOpen = 'افتح اللينك';
  static const String inviteTitle = 'شارك اللعبة مع أصحابك';
  static const String inviteNote = 'ابعتلهم رابط التحميل، واللي يجمع أكتر جنيه يكسب.';
  static const String inviteSend = 'ابعت رابط التحميل';

  /// رابط التحميل الوحيد في التطبيق كله.
  ///
  /// ده المصدر الواحد لأي لينك تحميل: كارت الدعوة في الرئيسية وكارت
  /// «شارك اللعبة» في الإعدادات بيقروا منه الاتنين. قبل كده كانوا لينكين
  /// مختلفين، وواحد منهم كان بيقدّم نسخة قديمة (0.1.0) والناس بتنزّلها.
  ///
  /// `releases/latest` بيفتح على آخر إصدار منشور في ريبو التحميلات، فمش
  /// محتاجين نغيّر الرابط مع كل نسخة — وممنوع نكتب tag ثابت هنا.
  static const String downloadUrl =
      'https://github.com/emadelrefayy/the-tutor-downloads/releases/latest';
  static const String inviteMessage =
      'جرّب لعبة ليلة الامتحان — أسئلة من المنهج وجنيهات. نزّلها من هنا:';
  static const String characterKnowMore = 'اعرف أكتر';
  // ---- جدول المذاكرة: السطر اللي بيلفت نظر الطالب ----
  static const String studyPlanHint =
      'ضيف جدول مذاكرة — خلي اللعبة تفكّرك بأوقات المذاكرة.';
  static const String brandName = 'ذا تيوتور';
  // الجلسة بقت غير صالحة على السيرفر (مش مشكلة نت).
  static const String sessionExpired =
      'انتهت الجلسة — ادخل تاني بالاسم ورقمك والباسورد.';
  static const String settingsTitle = 'الإعدادات';
  static const String settingsTheme = 'ألوان الشاشة';
  static const String settingsThemeNote =
      'دارك للعين في النور الخافت، ولايت في النور العادي، وتلقائي بيتبع إعداد الموبايل.';
  static const String settingsThemeLight = 'لايت';
  static const String settingsThemeDark = 'دارك';
  static const String settingsThemeAuto = 'تلقائي';

  static const String settingsSound = 'الصوت';
  static const String settingsSoundNote = 'نغمة قصيرة على الصح، وتنبيه على الغلط.';
  static const String settingsSubjects = 'المواد في الجولات';
  static const String settingsSubjectsNote =
      'اقفل أي مادة مش عايزها تظهر في الجولات ولا السلم ولا تحدي اليوم.';
  static const String settingsSaveSafe = 'تقدمك محفوظ على السيرفر';
  static const String settingsSaveSafeNote =
      'مسح التطبيق أو تغيير الموبايل مش بيضيّع رصيدك ولا سجلك.';
  static const String settingsGrade = 'السنة الدراسية';
  static const String settingsGradeNote = 'صفك بيجي من المدرّس، مش من الموبايل.';
  static const String settingsReset = 'مسح أرقام الموبايل';
  static const String settingsResetNote = 'تمسح الأخطاء وأرقام الموبايل من الجهاز';
  static const String settingsResetAsk =
      'هتمسح الأخطاء المحفوظة، وأرقام الجولات، وتحدي اليوم، وأفضل حصالة من الموبايل. الرصيد والسجل على السيرفر مش هيتأثروا.';
  static const String settingsResetDone = 'اللي على الموبايل اتمسح.';
  // ---- إعادة الربط بالداتابيز (كان اسمها «إعادة الضبط») ----
  static const String settingsReconnect = 'إعادة ربط بالداتابيز';
  static const String settingsReconnectNote =
      'بيشوف الاتصال من جديد، ومين أونلاين ومين أوفلاين';
  static const String reconnectTitle = 'إعادة الربط بالداتابيز';
  static const String reconnectDo = 'اربط من جديد';
  static const String reconnectChecking = 'بيشوف الاتصال…';
  static const String reconnectOnline = 'متصل';
  static const String reconnectOffline = 'مش متصل';
  static const String reconnectDoneOnline = 'الاتصال تمام.';
  static const String reconnectDoneOffline =
      'لسه مفيش اتصال. اتأكد من النت وجرّب تاني.';
  static const String reconnectWhoTitle = 'مين أونلاين دلوقتي';
  static const String reconnectNobody = 'مفيش حد تاني أونلاين دلوقتي.';
  static const String reconnectGradeOnly =
      'اللي بيظهر هنا طلبة صفك بس، واللي فاتح اللعبة دلوقتي.';
  static const String reconnectUpdated = 'آخر تحديث';
  static const String reconnectYourStatus = 'حالة جهازك';
  static const String settingsAbout = 'عن اللعبة';
  static const String settingsAboutNote = 'الهدف والمصادر والأرقام';
  static const String settingsAboutBody =
      'بتلعب أسئلة من منهجك، وكل إجابة صح بتاخد جنيهات. الرصيد والترتيب بيتحسبوا على السيرفر، '
      'فالتقدم بتاعك محفوظ ومش بيضيع لو غيّرت الموبايل.';
  // ---- صفحة «عن اللعبة» ----
  static const String aboutGoalTitle = 'هدف اللعبة';
  static const String aboutGoalBody =
      'اللعبة دي للمراجعة قبل الامتحان. بتلعب أسئلة من منهج الوزارة، وكل إجابة صح بتاخد جنيه، '
      'والرصيد بيتحسب على السيرفر مش على الموبايل.';
  static const String aboutSourcesTitle = 'المصادر';
  static const String aboutSourcesBody =
      'الأسئلة مبنية على كتب وزارة التربية والتعليم المصرية (نسخ PDF المنشورة) ومراجعة على الكتاب نفسه. '
      'مفيش سؤال مؤلَّف ولا مترجم، وكل سؤال مبني على محتوى الكتاب، والسؤال اللي مش واضح بيتشال ومش بيتخمّن.';
  static const String aboutHowTitle = 'بتتحسب إزاي';
  static const String aboutHowBody =
      'الإجابة الصح = جنيه. الإجابة الغلط بتتحفظ في «الأخطاء» وتقدر تراجعها في أي وقت. '
      'الرصيد والترتيب على السيرفر، فتغيير الموبايل أو مسح التطبيق مش بيضيّع تقدمك.';
  static const String aboutContentTitle = 'المحتوى';
  static const String aboutContentQuestions = 'سؤال';
  static const String aboutContentGrades = 'من أولى ابتدائي لستة ابتدائي';
  static const String aboutVersionTitle = 'الإصدار';
  static const String settingsContent = 'أسئلة على الموبايل';
  static const String settingsVersion = 'الإصدار';
  static const String contentTitle = 'المحتوى';
  static const String contentRefreshNow = 'نزّل المحتوى الكامل دلوقتي';
  static const String contentDownloading = 'بينزّل المحتوى…';

  // ---- التكريم ----
  static const String honourTitle = 'تكريم الأسبوع';
  static const String honourYouAreIt = 'إنت مكرَّم الأسبوع';
  static const String honourClassmates = 'مكرَّمين في صفك:';
  static const String honourPhotoPending =
      'صورتك مع المدرّس لحد ما يوافق عليها.';
  static String honourUntil(String date) => 'التكريم لحد $date';

  /// زرار «جدول المذاكرة» اللي حلّ مكان زرار السنة الدراسية.
  static const String studyPlanButton = 'جدول المذاكرة';
  static const String studyPlanButtonNote = 'وصف الجدول وضبط الفيتشر';

  // ---- تحديث اللعبة من جوه التطبيق ----
  static const String updateTitle = 'تحديث اللعبة';
  static const String updateNote =
      'بيشوف آخر نسخة منشورة، وينزّلها وينصّبها من غير ما تفتح المتصفح. '
      'حسابك وجنيهاتك وأخطاؤك مش هيتأثروا.';
  static const String updateCurrentLabel = 'النسخة اللي عندك';
  static const String updateLatestLabel = 'آخر نسخة';
  static const String updateChecking = 'بيشوف فيه نسخة جديدة…';
  static const String updateUpToDate = 'إنت على آخر نسخة.';
  static const String updateCheckNow = 'افحص دلوقتي';
  static const String updateDownload = 'نزّل التحديث';
  static const String updateDownloading = 'بينزّل التحديث…';

  /// النسبة جنب الشريط: «٣٨٪». علامة النسبة بتترسم LTR عشان مكانها ما يتقلبش.
  static String updatePercent(int percent) => '$percent%';
  static const String updateInstall = 'تنصيب';
  static const String updateSizeLabel = 'الحجم';

  /// الكلام المهم قبل أي تنصيب: أندرويد بيسأل مرة واحدة، والبيانات بتفضل.
  /// ده بيظهر للطالب في شاشة التحديث نفسها قبل ما يدوس، مش بعد ما يتلخبط.
  static const String updatePermissionNote =
      'أول مرة أندرويد هيسألك: «تسمح للتطبيق إنه ينصّب تطبيقات؟» — دوس «سماح». '
      'بعد كده التنصيب بيمشي لوحده. النسخة الجديدة بتتثبت فوق القديمة، '
      'فحسابك وجنيهاتك وأخطاؤك بتفضل زي ما هي.';
  static const String updateConfirmTitle = 'تنزيل التحديث';
  static const String updateCheckFailed =
      'معرفتش أشوف التحديث. اتأكد من النت وجرّب تاني.';
  static const String updateDownloadFailed =
      'التنزيل مش كمل. جرّب تاني، والملف الناقص مش هيتنصّب.';
  static const String updateOpenBrowserFailed =
      'مش قادر أفتح شاشة التنصيب ولا المتصفح. جرّب من الإعدادات تاني.';
  static const String updateBannerTitle = 'فيه نسخة جديدة من اللعبة';
  static const String updateBannerBody = 'نزّلها من الإعدادات — مش هتمسح حسابك.';
  static const String updateBannerOpen = 'افتح الإعدادات';
  static const String updateCancel = 'مش دلوقتي';

  static String updateAvailableNamed(String name) => 'فيه نسخة جديدة ($name)';

  static const String updateConfirmLead = 'هننزّل النسخة الجديدة:';

  /// باقي كلام التنزيل، من غير اسم النسخة (بيتعرض لوحده LTR).
  static const String updateConfirmTail =
      'بعد التنزيل أندرويد هيسألك مرة واحدة تسمح بالتنصيب — دوس «سماح». '
      'البيانات مش هتتمسح.';

  /// «١٨.٥ ميجا» — الحجم اللي الطالب بيفهمه، مش بايتات.
  static String megabytes(int bytes) {
    if (bytes <= 0) return '—';
    final mb = bytes / (1024 * 1024);
    final text = mb.toStringAsFixed(mb >= 10 ? 0 : 1);
    return '$text ميجا';
  }

  /// رقم مقروء: ٨٨٧٤ → «8,874». الأرقام اللاتينية أوضح في العربي مع الفاصلة.
  static String number(int value) {
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  /// «صفك الخامس · 8,874 سؤال» على كارت المحتوى.
  static String contentGradeLine(String gradeName, int count) =>
      'صفك $gradeName · ${number(count)} سؤال';

  /// عدد أسئلة صف على شاشة الصفوف.
  static String gradeCount(int count) => '${number(count)} سؤال';

  // ---- زرار «شارك اللعبة» ----
  static const String shareGame = 'شارك اللعبة';
  static const String shareGameHint = 'ابعت اللينك لصاحبك على واتساب أو أي حاجة';

  /// نص المشاركة: جملة قصيرة + لينك التحميل.
  static const String shareGameText =
      'العب «ذا تيوتور» — أسئلة من كتب الوزارة المصرية. نزّلها من هنا: '
      '$downloadUrl';

  /// تقدّم التحميل المجزّأ: «نزّل ٣٠٠٠ من ٨٨٧٤».
  static String contentDownloadProgress(int done, int total) =>
      'نزّل $done من $total';

  /// التحميل وقف في النص: نقول وقف عند أنهي دفعة، ونطمّن إن القديم شغال.
  static String contentDownloadStopped(int done, int total) =>
      'وقف عند $done من $total — المحتوى القديم لسه شغال';

  /// الدفعة اللي بتتنزّل دلوقتي: «بينزّل الدفعة ٧ من ٩».
  static String contentDownloadPage(int page, int pages) =>
      'بينزّل الدفعة $page من $pages';

  /// الفاضل: «فاضل ٣٣٤٧ سؤال».
  static String contentDownloadLeft(int left) => 'فاضل $left سؤال';

  /// بعد ما كل الدفعات تخلص: «المحتوى كامل ٨٨٧٤ سؤال».
  static String contentComplete(int count) => 'المحتوى كامل $count سؤال';

  /// النسبة في المية.
  static String contentDownloadPercent(int percent) => '$percent%';
  static const String contentNeedsNet =
      'محتواك الكامل هينزل أول ما النت يشتغل.';
  static const String homeStatsTitle = 'إحصائياتك';
  static const String reportTitle = 'تقرير الأداء';
  static const String reportLastRound = 'آخر جولة';
  static const String reportRounds = 'عدد الجولات';
  static const String reportSavedMistakes = 'أخطاء محفوظة على الموبايل';
  static const String reportOverall = 'الإجمالي';
  static const String reportAnswered = 'اتجاوب';
  static const String reportPoints = 'جنيه';
  static const String reportDays = 'أيام';
  static const String reportHintsFree = 'تلميحات مجانية';
  static const String reportHintsPaid = 'تلميحات مدفوعة';
  static const String reportSubjects = 'كل مادة لوحدها';
  static const String reportLessons = 'دروس محتاجة مراجعة';
  static const String reportMistakesNote =
      'الأخطاء المحفوظة على الموبايل، بتتسجل لما السيرفر يقول إن الإجابة غلط.';
  static const String reportTestYourself = 'اختبر نفسك';
  static const String reportClearMistakes = 'امسح الأخطاء';
  static const String reportClearMistakesAsk =
      'هتمسح كل الأخطاء المحفوظة على الموبايل. الرصيد والسجل على السيرفر مش هيتأثروا.';
  static const String reportMistakesCleared = 'الأخطاء اتمسحت.';
  static const String reportShareParent = 'شارك مع ولي الأمر';
  static const String reportEmpty = 'لسه مفيش إجابات متسجلة. العب جولة وبعدها التقرير هيبان.';
  static const String reportUnavailable = 'مش قادر أجيب التقرير دلوقتي. جرّب تاني لما النت يرجع.';
  static const String greeting = 'أهلاً';

  // Balance
  static const String balanceLabel = 'حصالتك';
  static const String balanceSynced = 'متزامن';
  static const String balancePending = 'مستني النت';

  // Practice round
  // Round modes, the difficulty of the question, and the two little chips
  static const String modeQuick = 'جولة سريعة';
  static const String modeDaily = 'تحدي اليوم';
  static const String modeMistakes = 'مراجعة أخطائي';
  static const String difficultyEasy = 'سهل';
  static const String difficultyMedium = 'متوسط';
  static const String difficultyHard = 'صعب';
  static const String playFifty = 'شيل اتنين';
  static const String playImageMissing = 'الرسم مش موجود على الموبايل.';
  static const String playImageDemo = 'ديمو الصور';
  static const String playImageDemoNote = 'أسئلة فيها رسم فوق النص';
  static const String playHintFree = 'تلميح مجاني';
  static const String playHintPaid = 'تلميح −٥';
  static const String playHintNeedsFive = 'محتاج ٥ جنيه';
  static const String playHintNone = 'مفيش تاني';
  static const String playSkip = 'تخطي';
  static const String playSkipped = 'تخطيت';
  static const String playStreak = 'متتالية';
  static const String playBestStreak = 'أفضل متتالية';

  static const String playQuestionOf = 'سؤال';
  static const String playOf = 'من';
  static const String playCorrect = 'صح!';
  static const String playWrong = 'مش صح';
  static const String playNext = 'السؤال اللي بعده';
  static const String playFinish = 'خلصت الجولة';
  static const String playScore = 'جبت';
  static const String playCorrectCount = 'صح';
  static const String playWrongCount = 'غلط';
  static const String playAccuracy = 'الدقة';
  static const String playMissedTitle = 'أسئلة أخطأت فيها:';
  static const String playReviewMistakes = 'راجع أخطائي';
  static const String playBestPurse = 'أفضل حصالة';
  static const String playShare = 'شارك النتيجة';
  static const String playShareFailed =
      'مش لاقي واتساب على الموبايل. نزّله وجرب تاني.';
  static const String playAgain = 'من الأول';
  static const String playEmpty = 'مفيش محتوى على الموبايل لسه.';
  static const String playNoContentForGrade = 'محتواك لسه ما وصلش';
  static const String playNoContentForGradeNote =
      'بنك أسئلة صفك بيتضاف أول ما يجهز. لحد ساعتها تقدر تشوف الترتيب والمدرسين، والجولة بتفتح لما الأسئلة توصل.';
  /// فوتر الرئيسية: كلمة «Developer» + لوك-أب هيرو سمارت الذهبي (اللي فيه رأس
  /// الأسد والكلمة، من غير أي دايرة).
  ///
  /// ليه لوك-أب ومش أسد مدوّر + نص؟ لأن الصورة الذهبية للكلمة طلعت بيكسلات
  /// ناقصة في المقاس الصغير، والقرار إن الأسد والكلمة ييجوا من أصل واحد
  /// (عماد، ٢٦ ديسمبر ٢٠٢٦).
  static const String footerCredit = 'Developer';

  /// لوك-أب هيرو سمارت الذهبي بخط أسود رفيع مدموج في الصورة نفسها — عشان
  /// يبان على الخلفية. الخط في الأصل مش في الكود: رسم الصورة ٤ مرات بفلتر
  /// أسود بيبطّي الشاشة وبيعمل حواف غير مستوية.
  ///
  /// نسختين، لأن الخلفية مختلفة (اختيار عماد، ٢٦ ديسمبر ٢٠٢٦):
  /// - الفاتح: خط ٠.٢٥px منطقي عند ارتفاع ٣٤px — أقل حاجة لسه بتفصل الذهبي
  ///   عن الخلفية الفاتحة #F3F8FE.
  /// - الغامق: خط ٠.٥px منطقي عند نفس الارتفاع.
  /// الأصل من غير خط لسه موجود في assets/icon/hero_smart_lockup.png للرجوع.
  static const String footerLogoLight =
      'assets/icon/hero_smart_lockup_outline_light.png';
  static const String footerLogoDark =
      'assets/icon/hero_smart_lockup_outline_dark.png';
  static const String playHint = 'مساعدة';
  static const String playHintNote = 'المساعدة بتشيل اختيار غلط، والسيرفر بيخصم تمنها من جنيه السؤال.';
  static const String playSaving = 'بيتبعت للسيرفر...';
  static const String playServerPoints = 'جنيه الجولة من السيرفر';
  static const String playScoreNote =
      'الجنيه ده اللي السيرفر حسابه من إجاباتك، وكل سؤال له جنيهه — فمش لازم يساوي عدد الصح.';
  static const String playWriteAnswer = 'اكتب الإجابة';
  static const String playTermOne = 'الترم الأول';
  static const String playTermTwo = 'الترم الثاني';
  static const String playCheck = 'تحقّق';
  static const String playPickSubject = 'اختار مادة من تحت وابدأ جولة.';
  static const String playQuickRound = 'جولة سريعة';

  /// زر الرئيسية اللي بيفتح شاشة المواد، زي القديمة.
  static const String playNow = 'يلا نلعب';
  static const String subjectsTitle = 'المواد';
  static const String playQuickRoundNote = '١٠ أسئلة من مادة عشوائية';
  static const String playQuickRoundNone = 'مفيش مادة فيها أسئلة على الموبايل لسه.';
  static const String playOtherSubject = 'مادة تانية';

  // The school year screen
  static const String gradeTitle = 'السنة الدراسية';
  static const String gradeMine = 'صفّك';
  static const String gradePickNote =
      'أسئلة صفك هي اللي على الموبايل. الصف بيجي من السيرفر، ولو مش مظبوط كلّم المدرّس يعدّله.';
  static const String gradeLocked = 'الصف بيتحدد من المدرّس مش من الموبايل.';
  static const String gradeSubjects = 'مواد';
  static const String gradeQuestions = 'سؤال';

  /// The six grades, in the words the students use.
  static const List<String> gradeNames = [
    'الصف الأول',
    'الصف الثاني',
    'الصف الثالث',
    'الصف الرابع',
    'الصف الخامس',
    'الصف السادس',
  ];

  static String gradeName(int grade) =>
      grade >= 1 && grade <= gradeNames.length
          ? gradeNames[grade - 1]
          : 'الصف $grade';

  // Subjects the grade studies, and what is still on its way
  static const String offeringsTitle = 'مواد';
  static const String offeringsHint =
      'كل مواد صفك. اللي بنك أسئلته لسه ما نزلش، عليه علامة.';
  static const String comingSoon = 'قريبًا';
  static const String downloading = 'بيتنزّل';
  static const String notOnDevice = 'مش على الموبايل';
  static const String offeringsChecking =
      'بنتأكد من السيرفر فيه إيه جديد… الأرقام اللي تحت هي اللي على الموبايل دلوقتي.';
  static const String offeringsOffline =
      'مش قادرين نسأل السيرفر دلوقتي، فالأرقام دي اللي على الموبايل بس — ممكن يكون فيه أكتر.';
  static const String termOne = 'الترم الأول';
  static const String termTwo = 'الترم الثاني';
  static const String packGradeChanged =
      'صفك على السيرفر مختلف عن الصف اللي في التطبيق، فمحتوى صفك ما نزلش. اعمل خروج وادخل تاني، وهينزل محتوى صفك الصح.';
  static const String packDownloadFailed =
      'مش قادرين ننزّل محتوى صفك دلوقتي. جرّب تاني لما النت يرجع.';
  static const String packRetry = 'جرّب تاني';
  static const String offeringsLanguageStandIn =
      'النسخة الإنجليزية لسه مش متوفرة — دي العربي';
  static const String offeringsTermHint =
      'اختار الترم الأول، وبعدها اختار المادة اللي عايز تلعبها.';
  static const String offeringsTermQuestions = 'سؤال';
  static const String offeringsStart = 'العب';
  static const String boardUnit = 'جنيه';

  // السلم
  static const String ladderTitle = 'السلم';
  // الرقم ٥ بالخط العربي بيتكتب دايرة، وعلى الخط الصغير بيبان زي الصفر
  // (المدرّس قراها ٠٠٠)، فالسطر الصغير ده بأرقام عادية.
  static const String ladderButtonNote = '11 مستوى · 500 جنيه لو وصلت للقمة';
  static const String ladderRules =
      '١١ مستوى بيصعبوا بالتدريج. غلطة واحدة بتوقف الجولة كلها، واللي بيوقف ما بيكسبش حاجة. توصل للقمة تاخد ٥٠٠ جنيه. معاك تلميحين في الجولة كلها.';
  static const String ladderStart = 'ابدأ السلم';
  static const String ladderLevel = 'المستوى';
  static const String ladderHints = 'تلميحات:';
  static const String ladderSkip = 'تخطي';
  static const String ladderTop = 'القمة';
  static const String ladderTopped = 'وصلت للقمة!';
  static const String ladderPoints = 'رصيدك';
  static const String ladderBonus = 'مكافأة السلم';
  static const String ladderFailed = 'الجولة وقفت';
  static const String ladderFailedNote =
      'غلطة واحدة بتوقف السلم، والجولة اللي بتقف ما بتاخدش أي جنيه.';
  static const String ladderAgain = 'سلم جديد';
  static const String ladderUnavailable =
      'مش قادرين نبدأ السلم دلوقتي. جرّب تاني بعد شوية.';
  static const String ladderNeedsBank =
      'السلم محتاج بنك أسئلة صفك ينزل على الموبايل الأول. نزّله من شاشة المواد وجرّب تاني.';

  // هدف النهاردة
  static const String goalTitle = 'هدف النهاردة';
  static const String goalOf = 'من';
  // وحدة الهدف اليومي: بقى بالأسئلة (١٥ سؤال)، مش بالنقاط.
  static const String goalUnit = 'سؤال';

  // وحدة الفلوس في اللعبة. منفصلة عن وحدة الهدف عشان ما يتلخبطوش.
  static const String moneyUnit = 'جنيه';
  static const String goalDone = 'خلصت هدف النهاردة';
  static const String goalRemaining = 'فاضل';

  // Board
  static const String boardTitle = 'الترتيب';
  static const String boardOverall = 'كل الصفوف';
  static const String boardOverallNote =
      'لوحة كل الصفوف: فيها أولاد من كل سنة مع بعض، فهي مش مقارنة عادلة.';
  static const String boardGrade = 'الصف';
  static const String boardEmpty = 'مفيش نتايج لسه.';
  static const String boardRefresh = 'تحديث';
  static const String boardWeekNote =
      'الترتيب بجنيه الأسبوع اللي السيرفر حسابه من الإجابات. الرصيد اللي على الموبايل مش داخل فيه.';

  // Characters
  static const String charactersTitle = 'مدرسين اللعبة';
  static const String characterIntroTitle = 'أهلاً، أنا';
  static const String characterIntroBody = 'هكون معاك في الجولات، وهشجعك على كل إجابة.';
  static const String characterIntroOk = 'يلا نبدأ';
  static const String charactersSubtitle = 'كل مدرّس في اللعبة ليه مادة وحكاية.';

  // Dashboard
  static const String dashboardTitle = 'لوحة المدرّس';
  static const String dashboardKeyLabel = 'مفتاح المدرّس';
  static const String dashboardOpen = 'افتح اللوحة';
  static const String dashboardNumber = 'الرقم';
  static const String dashboardBalance = 'الرصيد';
  static const String dashboardPin = 'الرقم السري';
  static const String dashboardPinSet = 'متعمل';
  static const String dashboardPinMissing = 'لسه ما اختارش';
  static const String dashboardOnline = 'متصلين دلوقتي';
  static const String dashboardAddStudent = 'إضافة طالب';
  static const String dashboardResetPin = 'تصفير الرقم السري';
  static const String dashboardNoDelete =
      'مفيش حذف هنا بالقصد: الطالب بيتوقف مش بيتمسح.';

  // Dashboard tabs
  static const String dashboardLoginNo = 'رقم اللعبة';
  static const String dashboardLoginMissing = 'لسه ما اتولّدش';
  static const String dashboardCopy = 'نسخ';
  static const String dashboardCopied = 'رقم اللعبة اتنسخ';
  static const String dashboardSchoolGovernment = 'حكومة';
  static const String dashboardSchoolLanguages = 'لغات';
  static const String dashboardTabStudents = 'الطلبة';
  static const String dashboardTabWeek = 'جنيه الأسبوع';
  static const String dashboardTabHonour = 'لوحة الشرف';

  // Week board
  static const String dashboardWeekEmpty = 'مفيش جنيه لسه في الأسبوع ده.';
  static const String dashboardWeekPoints = 'جنيه';
  static const String dashboardDays = 'أيام';
  static const String dashboardCorrect = 'صح';
  static const String dashboardWeekNote =
      'الجنيه ده هو نفس جنيه لوحة الطالب، محسوب على السيرفر من الإجابات.';

  // Honour board
  static const String dashboardHonourPending = 'صور مستنية موافقتك';
  static const String dashboardHonourNothingPending =
      'مفيش صورة مستنية موافقتك دلوقتي.';
  static const String dashboardHonourAll = 'كل المداخل';
  static const String dashboardHonourEmpty = 'مفيش مداخل شرف لسه.';
  static const String dashboardApprove = 'موافقة';
  static const String dashboardReject = 'رفض';
  static const String dashboardConsent = 'تسجيل إذن ولي الأمر';
  static const String dashboardConsentHint = 'مرجع الإذن (ورقة أو تاريخ)';
  static const String dashboardNoConsent = 'مفيش إذن مسجل لولي الأمر';
  static const String dashboardOf = 'من';
  static const String dashboardGrant = 'منح تكريم';
  static const String dashboardGrantHint = 'الطالب عمل إيه؟';
  static const String dashboardGrantPick = 'اختار طالب';
  static const String dashboardRejectReason = 'سبب الرفض (اختياري)';
  static const String dashboardPhotoPending = 'مستنية موافقة';
  static const String dashboardPhotoApproved = 'مقبولة';
  static const String dashboardPhotoRejected = 'مرفوضة';
  static const String dashboardPhotoNone = 'بلا صورة';
  static const String dashboardPhotoWithdrawn = 'مسحوبة';
  static const String dashboardCancel = 'إلغاء';
  static const String dashboardConfirm = 'تمام';
  static const String dashboardSaved = 'اتحفظ';
}
