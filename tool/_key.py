# مفتاح service_role بيتقرا من متغيّر بيئة، مش من الكود.
#
#   export SUPABASE_SERVICE_ROLE='...'
#
# المفتاح ده ما بيتكتبش في الريبو ولا في أي ملف بيتحوّل لجيت، وبيتستخدم بس في
# سكربتات تحميل المحتوى اللي بتتشغّل من جهاز المطوّر.

import os
import sys


def service_key():
    key = os.environ.get('SUPABASE_SERVICE_ROLE', '').strip()
    if not key:
        sys.exit('محتاج المفتاح في المتغيّر SUPABASE_SERVICE_ROLE.\n'
                 'export SUPABASE_SERVICE_ROLE=\'...\'')
    return key
