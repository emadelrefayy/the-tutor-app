# skills/

مهارات الشغل المستخدمة في المشروع ده، منسوخة من ريبو **work-skills** (خاص) عند إصدار مثبّت.

| المهارة | الإصدار | إمتى تستخدمها |
|---|---|---|
| `question-bank-authoring/` | v1.0.0 | بناء بنك أسئلة من منهج رسمي: من تنزيل الكتاب لحد بنك معدّي المعيار |
| `quality-gates/` | v1.0.0 | قبل أي تسليم فيه أرقام أو تعديل على بيانات حقيقية |

- المصدر: `https://github.com/emadelrefayy/work-skills`
- الإصدار المثبّت: `v1.0.0` (كوميت `d8b5402`)
- المنهجيتين الكاملتين بالتفاصيل المحلية في `docs/methods/` — النسخة هنا هي القواعد + الأسباب.

**ليه نسخ مش submodule:** الريبو ده عليه GitHub Actions (بناء APK)، والـsubmodule لريبو خاص بيحتاج توكن في الـCI عشان يتعمل checkout، وده بيبوّظ البيلد لو التوكن مش موجود. النسخ مفيهاش نقطة فشل، والنسخة مثبّتة ومسجّلة هنا.

**التحديث:** لما يطلع إصدار جديد في work-skills:

```bash
git clone https://github.com/emadelrefayy/work-skills.git /tmp/work-skills
git -C /tmp/work-skills checkout v1.1.0          # الإصدار الجديد
cp -r /tmp/work-skills/question-bank-authoring /tmp/work-skills/quality-gates skills/
# عدّل رقم الإصدار والكوميت في الجدول فوق، وبعدها كوميت
```
