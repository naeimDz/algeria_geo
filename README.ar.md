# algeria_geo

**[English](README.md)** | **العربية**

[![CI](https://github.com/naeimDz/algeria_geo/actions/workflows/ci.yml/badge.svg)](https://github.com/naeimDz/algeria_geo/actions/workflows/ci.yml)
[![pub core](https://img.shields.io/pub/v/algeria_geo_core.svg?label=algeria_geo_core)](https://pub.dev/packages/algeria_geo_core)
[![pub flutter](https://img.shields.io/pub/v/algeria_geo.svg?label=algeria_geo)](https://pub.dev/packages/algeria_geo)
[![Live Demo](https://img.shields.io/badge/demo-live%20web-10B981)](https://naeimdz.github.io/algeria_geo/)

حزم Dart وFlutter تعمل بالكامل بدون إنترنت للتقسيم الإداري الجزائري (**69 ولاية**، **538 دائرة مفهرسة**، و**1,541 بلدية**) مع خرائط متجهية واستعلامات جغرافية.

![algeria_geo OKLab Choropleth & Location Picker](https://raw.githubusercontent.com/naeimDz/algeria_geo/main/assets/algeria_geo_preview.png)

![48 / 58 / 69 Administrative Waves & Adjacency Focus](https://raw.githubusercontent.com/naeimDz/algeria_geo/main/assets/algeria_geo_eras.png)

## الحزم

| الحزمة | الوصف |
| :--- | :--- |
| [`algeria_geo_core`](packages/algeria_geo_core) | نواة Pure Dart بدون تبعيات خارجية: جداول الولايات والدوائر والبلديات، البحث ثنائي اللغة والاختصارات الشائعة، ترحيل عناوين `48/58 -> 69`، رسم بياني لجوار الولايات، البحث حسب المسافة، وتحديد الولاية من إحداثيات GPS بدون إنترنت. |
| [`algeria_geo`](packages/algeria_geo) | واجهات Flutter مبنية فوق `algeria_geo_core`: خريطة `AlgeriaMap` التفاعلية، خرائط التدرج اللوني (`AlgeriaColorScale`)، متحكم الكاميرا وتصدير PNG (`AlgeriaMapController`)، ومنتقي `AlgeriaLocationPicker`. |

## التثبيت

لتطبيقات Flutter (تعيد تصدير النواة تلقائياً):

```yaml
dependencies:
  algeria_geo: ^0.1.0
```

لمشاريع Pure Dart (خوادم، أدوات CLI، أو Web/Wasm):

```yaml
dependencies:
  algeria_geo_core: ^0.1.0
```

## أمثلة المشاريع والنسخة الحية

- **[تجربة تفاعلية حية على الويب](https://naeimdz.github.io/algeria_geo/)** — اختبر مباشرةً خريطة الـ 69 ولاية، مقاييس الألوان OKLab، محاكي الترحيل `48/58 -> 69`، والاستعلامات الجغرافية والـ Geofencing بدون إنترنت.
- **[دليل سيناريوهات الاستخدام (Use Cases)](doc/USE_CASES.md)** — شرح عملي متكامل عبر سيناريو منصة توصيل وتجارة إلكترونية يغطي كل ميزات الحزمتين من الخادم إلى تطبيق Flutter.

## ملاحظات حول البيانات والدقة

- **الحدود المتجهية:** المضلعات المدمجة مبسّطة لتحقيق حجم صغير وأداء عالٍ بدون إنترنت، وليست مرجعاً حدودياً رسمياً؛ الإحداثيات الواقعة ضمن ~1–2 كم من الحد الفاصل بين ولايتين قد تُنسب للولاية المجاورة.
- **دوائر ولاية الجزائر (`16`):** تعتمد ولاية الجزائر *مقاطعات إدارية* بدل الدوائر، لذلك تعيد `dairasOf('16')` قائمة فارغة مقابل `538` دائرة مفهرسة لبقية الولايات الـ 68.

## التطوير والاختبار

```bash
flutter pub get
dart run tool/build_geo_data.dart
dart test packages/algeria_geo_core
cd packages/algeria_geo && flutter test
```

## الترخيص والإسناد

- الكود المصدري مرخّص برخصة [MIT](LICENSE).
- البيانات الجغرافية المولّدة في `packages/algeria_geo_core/lib/src/generated/` مشتقة من OpenStreetMap (`© OpenStreetMap contributors`, **ODbL 1.0**) ومصادر MIT مفتوحة. راجع [NOTICE](NOTICE) للتفاصيل.
