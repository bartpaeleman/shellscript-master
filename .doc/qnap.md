# QNAP Hooks (`modules/qnap/qnapmaster.sh`)

Lichtgewicht module die standaard alleen laadt wanneer `OS_TYPE == "QNAP"` (of via `./master --all`).

### Functies
- `containers`: Toont actieve en gestopte containers via `docker` of `system-docker`.
- `cleanup`: Scant `/share` op `@Recycle` en `.@__thumb` en biedt interactieve opschoning.
- `entware`: Voert `opkg update && opkg upgrade` uit.
- `tree [dir]`: Toont de mappenstructuur vanaf `pwd` of een gekozen pad met Tab-autocomplete.

### Gebruik
```bash
./scripter -q containers
./scripter -q cleanup
./scripter -q entware
./scripter -q tree [dir]
```
