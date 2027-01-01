<!-- notes: old text, kept as is -->
# Why `DLL_TXCLK_TAPNUM_90_DEGREES` (0xA) is really 112.5 degrees

K36 (RK3588 eMMC HS400 TX DLL tap), 2026-12-08. Sources:
- RK3588 TRM V1.0 Part 2, pp. 696-700, mostly 697
- blade3c `EMMC_DLL_STATUS1` reads ([`dllregs.sh`](dllregs.sh), [`tap-math-check.py`](tap-math-check.py))
- vendor kernel history (rk-6.1 tree): c15a5d1c916da, bed242ece6e08, ed08d01ec6a94, 69325a369b8ea
- mainline port c6f361cba51c

Commit links:
- vendor c15a5d1c916da (2021-07-29), TX and CMDOUT both 0x8: https://github.com/rockchip-linux/kernel/commit/c15a5d1c916da49f4957630f4eaa2d9194901371
- vendor bed242ece6e08 (2021-12-07), TX 0x8 → 0xA: https://github.com/rockchip-linux/kernel/commit/bed242ece6e0875a6fd3752649c1e0ebe415e6ca
- vendor ed08d01ec6a94 (2022-03-15), TX 0xA → 0x9: https://github.com/rockchip-linux/kernel/commit/ed08d01ec6a94664eed98db7d82c030f2eafce47
- vendor 69325a369b8ea (2022-11-22), per-SoC `hs400_tx_tap`: https://github.com/rockchip-linux/kernel/commit/69325a369b8ea37110e677a5a4810188a011c591
- mainline c6f361cba51c (2022-05-04), port with 0xA: https://github.com/torvalds/linux/commit/c6f361cba51c536e7a6af31973c6a4e5d7e4e2e4

## 1. What a tap number means

The TRM says "Every clock is divided into 32 taps equably. The selected tap number is TX_TAP_NUM+1". Read
naively, field N is tap N+1, at (N+1)/32 of a cycle. The hardware's own delay counter (`EMMC_DLL_STATUS1`) shows
that field N is a delay of **N/32 of a cycle**: tap 1 is the undelayed clock.

```mermaid
flowchart TD
    TRM["TRM p.697: 32 taps per clock cycle<br/>'selected tap number is TX_TAP_NUM+1'"]
    STEP["one step = 360 / 32 = 11.25 degrees"]
    TRM --> STEP
    STEP --> NAIVE["naive reading: field N is a delay of (N+1)/32<br/>0xA = 11 x 11.25 = 123.75 degrees"]
    STEP --> REAL["measured: field N is a delay of N/32<br/>0xA = 10 x 11.25 = 112.5 degrees"]
    LOCK["DLL lock value 43 elements per half cycle<br/>so 86 elements per cycle"]
    LOCK --> MEAS
    MEAS["EMMC_DLL_STATUS1 on blade3c, elements in use:<br/>TX 0x8: 22, TX 0x9: 24, TX 0xA: 27<br/>STRBIN 0x4: 11, STRBIN 0x5: 13, CMDOUT 0x8: 22"]
    MEAS -->|"86 x N / 32, rounded: all 6 match"| REAL
    MEAS -.->|"86 x (N+1) / 32: none match"| NAIVE
    REAL --> TABLE["0x7 = 78.75 / 0x8 = 90 / 0x9 = 101.25<br/>0xA = 112.5 / 0xC = 135 degrees"]
```

So 90 degrees is field **0x8** for every DLL line. `DLL_CMDOUT_TAPNUM_90_DEGREES` (0x8) is named correctly,
and `DLL_TXCLK_TAPNUM_90_DEGREES` (0xA) is not.

## 2. How the TX constant got its wrong name

Both 90-degree constants were born together as 0x8, which really is 90 degrees. Later, only the TX *value* was
retuned. Twice. The name stayed. Mainline ported the snapshot in between.

```mermaid
flowchart TD
    A["2021-07-29 vendor c15a5d1c916da 'support for rk3588'<br/>DLL_TXCLK_TAPNUM_90_DEGREES = 0x8<br/>DLL_CMDOUT_TAPNUM_90_DEGREES = 0x8<br/>both really 90 degrees: names correct"]
    B["2021-12-07 vendor bed242ece6e08 'fix some config for rk3588'<br/>'Set the default tx dll tap value to 0xA for hs400'<br/>TX value 0x8 -> 0xA, name kept<br/>now 112.5 degrees under a 90-degree name"]
    C["2022-03-15 vendor ed08d01ec6a94<br/>'According to the signal test results ... 0x9 for HS400'<br/>TX value 0xA -> 0x9, name kept (101.25 degrees)"]
    D["2022-05-04 mainline c6f361cba51c '[port from vendor BSP]'<br/>ported the Dec 2021 snapshot: TX 0xA<br/>name and value both carried over"]
    E["2022-11-22 vendor 69325a369b8ea (rk3528)<br/>name dropped: per-SoC hs400_tx_tap, rk3588 = 9"]
    F["2023-04 mainline U-Boot a3cab289f6f (Jonas)<br/>per-SoC hs400_txclk_tapnum, rk3588 = 0x9"]
    G["mainline Linux today (until K36)<br/>RK3588 and RK3576 HS400 TX = 0xA = 112.5 degrees<br/>every HS400 write fails on Blade 3"]
    A --> B --> C --> E
    B -->|"BSP snapshot"| D --> G
    C -.->|"never upstreamed"| G
    C --> F
    classDef ok fill:#d4edda,stroke:#2e7d32
    classDef bad fill:#f8d7da,stroke:#c62828
    classDef mid fill:#fff3cd,stroke:#b58900
    class A,C,E,F ok
    class B,D,G bad
```

The CMDOUT constant was never touched, so it is still 0x8 and still really 90 degrees. The TX name records the
**original** value, not a mix-up with CMDOUT.

## 3. Why the off-by-one tap matters on the board

blade3c, HS400 enhanced strobe, 187.5 MHz, one TX tap ≈ 167 ps:

```mermaid
flowchart LR
    T0["0x0 .. 0x7<br/>0 .. 78.75 deg<br/>writes OK"] --> T8["0x8<br/>90 deg<br/>OK"] --> T9["0x9<br/>101.25 deg<br/>OK: last good tap<br/>vendor, U-Boot, K36"] --> TA["0xA<br/>112.5 deg<br/>FAILS: mainline today"] --> TB["0xB .. 0xC<br/>123.75 .. 135 deg<br/>FAIL"]
    classDef ok fill:#d4edda,stroke:#2e7d32
    classDef bad fill:#f8d7da,stroke:#c62828
    class T0,T8,T9 ok
    class TA,TB bad
```

## Consequence for the Heiko reply draft

The draft guesses that the name comes from "a confusion with DLL_CMDOUT_TAPNUM_90_DEGREES (0x8)". The history
says otherwise: the TX constant *was* 0x8 = 90 degrees when it was named (2021-07), next to the CMDOUT one. It
was then retuned to 0xA (2021-12) and 0x9 (2022-03) without a rename, and mainline ported the 0xA snapshot.
