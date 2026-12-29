# إعداد قاعدة البيانات (Firebase) لتطبيق WhatsUp

يستخدم التطبيق **Firebase** (Auth + Cloud Firestore + Storage + Cloud Messaging) + قاعدة بيانات محلية **Isar** لحفظ الرسائل على الجهاز.

## الملفات الجاهزة المضافة للمشروع
- `firebase.json` — ربط القواعد والفهارس بـ Firebase CLI
- `firestore.rules` — قواعد حماية Firestore للمجموعات: `users`, `chats/{userId}/messages`, `fcmTokens`
- `firestore.indexes.json` — فهارس البحث برقم الهاتف (`phone.rawNumber`, `phone.number`)
- `storage.rules` — قواعد حماية Firebase Storage (حد أقصى `25 MB` للملف للمستخدمين المسجلين فقط)

## ربط مشروع Firebase الخاص بك (اختياري)
1. افتح https://console.firebase.google.com/ وأنشئ مشروعًا جديدًا.
2. فعّل:
   - **Authentication → Sign-in method → Phone**
   - **Cloud Firestore → Create Database**
   - **Storage → Get Started**
3. أضف تطبيق Android بـ package name: `com.tauseef.whatsappclone` وحمّل `google-services.json` وضعه في `android/app/google-services.json`.
4. لرفع القواعد والفهارس مباشرة:
   ```bash
   npm install -g firebase-tools
   firebase login
   firebase use <your-project-id>
   firebase deploy --only firestore:rules,firestore:indexes,storage
   ```
5. لتوليد `lib/firebase_options.dart` لمشروعك:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
