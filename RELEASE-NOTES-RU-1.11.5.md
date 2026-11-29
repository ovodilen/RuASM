# RUASM 1.11.5 — release notes

**Статус:** phase-1 engineering qualification candidate; L6 partial. Formal acceptance не проводилась.

## Изменения

1. CLI: неизвестные аргументы, начинающиеся с `-`, больше не рассматриваются как путь к исходному файлу. Вместо `E_INPUT` компилятор печатает строку usage и завершает работу с ненулевым кодом. Добавлены Linux и Windows regressions для `--not-an-option` и опечатки `--feauteres`.
2. Branch relaxation: удалена недостижимая ветка `cmp rax,64` после `branch_cycle_check`; проверка учитывает фактический контракт функции `0/1`. Число qword bitmap вынесено в `BRANCH_MAP_QWORDS equ 3072` в обеих платформенных оболочках. Длинный regression сдвинут за физическую строку 190000.
3. SETcc/CMOVcc: `isa_match_condition_mnemonic` теперь выполняет только распознавание и возвращает условие/тип через регистры результата. Изменение `op_misc` перенесено в caller и выполняется только после успешного совпадения. `validate_symbol_name` использует matcher без изменения состояния парсера.
4. ISA registry: добавлены 30 фиксированных инструкций без операндов; тест `tests/fixed-opcodes-v1.asm` проверяет побайтный 44-байтовый результат. Имена этих инструкций зарезервированы и не принимаются как метки/EQU.

## Сохранённый контракт

- Неизменяемый предшественник RUASM 1.11.4 (`bootstrap/releases/1.11.4/`) сохранён как историческая граница и проверен на ожидаемый `E_INPUT` для текущего исходника размером 214869 байт; он не является сборщиком текущего компилятора. ROOT SEED 1.0.8 воспроизводит свою парную историческую пару source/binary и строит legacy Stage0. Текущая сходимость RUASM 1.11.5 начинается с закреплённого transition seed и достигает побайтной fixed point Stage1 -> Stage2 -> Stage3.
- Лексическая и грамматическая основа языка не менялась; ISA-реестр расширен с 38 до 68 декларативных записей, включая 30 фиксированных опкодов без операндов в `instructions.no_operand`. Схема фич v30, Statement IR v4 (8-байтная запись: 20-битное смещение, 8-битный kind, 8-битный ISA-индекс), лимит входа 1048575 байт, лимит выхода 4194304 байта. Windows-путь A проверяет неизменяемого предшественника 1.11.4 и его ожидаемый `E_INPUT` на текущем исходнике; затем закреплённый Linux-built seed 1.11.5 собирает Windows fixed point. Подробный журнал — `windows/build.ps1` и `ENGINEERING/CHANGELOG.md`.
- `strings`, character literals, `org`, `align`, sections, `include`, macros, SSE2, listing/map и диагностика с excerpts/expected-vs-actual не входят в этот срез.
- Полнота x86-64 и FASM-эквивалентность не заявляются.

## Подготовочные gates

- `./build.sh`: PASS; ROOT SEED воспроизводит парный исторический source/binary и строит legacy Stage0; предшественник 1.11.4 ожидаемо отвергает текущий исходник с `E_INPUT`; закреплённый transition seed даёт побайтную fixed point Stage1 -> Stage2 -> Stage3.
- `./test.sh`: PASS; полный Linux regression suite и B0 bootstrap.
- `./windows/build-cross.sh`: PASS; PE32+ AMD64 cross-build.
- `./windows/verify-static.sh`: PASS; PE headers, raw/file alignment, executable section, entry point, imports and IAT.
- `./verify-evolution.sh`: PASS; clean replay, restricted-PATH и исторические ROOT/B0 gates пройдены. Исторический self-compile performance log относится к предыдущему candidate; отдельное performance-измерение текущего repair snapshot не заявляется.
- Native PowerShell/Windows и ALT Linux p11 FASM timing/RSS parity для 1.11.5: требуют отдельного recipient run.

## Ограничения принятия

Результат — engineering candidate, а не формально принятый продукт. L0–L3 требуют утверждения; L6 partial; L7 не выполнен; patent/FTO и отдельный legal review не оценены.

## Идентичность комплекта

В рамках полной очистки бренда все 25 пар Linux/Windows-компиляторов в `bootstrap/releases/` и ROOT SEED пересобраны из исходников. Старые байтовые отпечатки не сохранялись; актуальные размеры и SHA-256 текущих компиляторов указаны в `RELEASE/RUASM-1.11.5-MANIFEST.json`. Отдельного каталога `HISTORY` и архива предыдущего комплекта нет.
