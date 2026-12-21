-- أرت الشخصيات الجديد: ملفات PNG بدل الـwebp القديمة، ولكل شخصية وش
-- (`avatar.png`) بيتحط كأيقونة الطالب في البروفايل والنتيجة.
update v2.characters c
   set art = jsonb_build_object(
         'idle',        'assets/characters/' || c.id || '/idle.png',
         'happy',       'assets/characters/' || c.id || '/happy.png',
         'sad',         'assets/characters/' || c.id || '/sad.png',
         'thinking',    'assets/characters/' || c.id || '/thinking.png',
         'celebrating', 'assets/characters/' || c.id || '/celebrating.png',
         'avatar',      'assets/characters/' || c.id || '/avatar.png'
       )
 where c.id in ('salim', 'mouka', 'roma', 'yahya');
