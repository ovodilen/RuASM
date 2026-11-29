# RUASM feature contracts

- `ruasm-features-v30.schema.json` and `ruasm-features-v30.example.json` are the current contract for the RUASM 1.11.5 repair snapshot.
- The v29 schema and example are retained as historical compatibility artifacts for consumers of the earlier public package; they are not the current compiler contract.
- Always query the actual compiler with `--features=json`. A saved example documents a representative Linux host response and does not override the running binary.