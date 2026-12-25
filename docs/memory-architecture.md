# معمارية الذاكرة — Memory Architecture

## الموجود

- `SyncedDoc` و`user_docs` للمستندات الطويلة.
- `HeartDoc` للمزاج وNiyyah.
- `AiDoc` للمراجعات/chat/nudges.
- `RecoveryLog` منفصل ومحلي ومحظور من backup.

## ليست memory engine مكتملة

لا يوجد حتى الآن `save_memory/update_memory` عام، ولا HITL queue، ولا `forget_outdated_fact`، ولا retention policy موحدة. هذه مقترحات في المرجع، وليست ميزات منجزة.

## التصميم المستهدف

1. اقتراح memory فقط، لا كتابة تلقائية.
2. user approve/reject/remove لكل sensitive memory.
3. لا raw chat في AI context تلقائيًا.
4. لا `recoveryLog`، ولا موقع دقيق، ولا ملاحظة زلة خاصة في memory أو الدوائر.
5. expiry وreason وsource، مع delete cascade عند حذف الحساب.

## الأمان

أي memory tool يحتاج scope `memory.propose` فقط، لا write مباشر. HITL خارج حلقة النموذج. Audit يسجل tool/turn/risk دون نص حساس.
