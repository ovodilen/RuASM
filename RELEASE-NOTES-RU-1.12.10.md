# RUASM 1.12.10 — release notes

**Дата:** 2026-12-07. **Статус:** инженерный кандидат.

## Главное изменение

Добавлены стандартные трёхоперандные формы `IMUL dst,src,imm` для r16/r32/r64. Регистровый источник должен совпадать по ширине с приёмником; ширина операнда-памяти определяется шириной приёмника. Используется короткая кодировка `6B /r ib`, если sign-extended imm8 сохраняет значение, иначе полная `69 /r iw` или `69 /r id`. Для r64 полный immediate ограничен signed imm32. Существующие двухоперандная форма и одноперандные Group-3 формы сохранены. `imul rax,5` не поддерживается.

Новый 82-байтовый fixture совпадает побайтно у RUASM, FASM 1.73.35 и GNU `as --64`/`objcopy`.

## Согласованные контракты

- Feature schema v39.
- Grammar 0.29.
- Language Spec 0.39.
- Semantics 0.35.
- Agent Contract 0.40.
- 150 инструкционных написаний, 567 опубликованных operand patterns, 93 declarative descriptors.

## Проверки

- Linux build, full regression, bootstrap/self-host fixed point, contract/ISA/evidence audits and evolution verification: PASS.
- Windows PE cross-build/static audit: PASS.
- Нативные Windows build/self-host и обязательные PowerShell tests: PASS по пользовательскому журналу 2026-12-07; fixed point 66 048 байт, SHA-256 `f4ffaa86f092e80c94e02d60b721d716037f1db54d24f373c13b00bc932e5569`.
- Новая форма IMUL сверена с FASM/GNU `as` на fixture.

## Ограничения

Свежий FASM speed/RSS benchmark для 1.12.10 не выполнялся. Не заявляются полное покрытие x86-64, полная функциональная эквивалентность FASM, доказанное преимущество для ИИ-агентов, готовая ОС-toolchain или юридическая патентная чистота. См. `PROVENANCE.md` и `spec/`.
