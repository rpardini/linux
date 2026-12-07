# Check the RK3588 eMMC DLL tap math (K36, reply to Heiko): register decode, element counts, degrees.
# Inputs are the blade3c dllregs.sh read of 2026-12-07 (HS400 ES, 187.5 MHz). Run: python3 -I tap-math-check.py
from fractions import Fraction as F
import math
ok=True
def chk(name, got, want):
    global ok
    good = got == want
    ok &= good
    print(f"{'OK ' if good else 'BAD'} {name}: {got!r} (draft/claim: {want!r})")

print("== register decode (board read, dllregs.sh)")
S0, S1, TX, CMD, STR = 0x0016012B, 0x000B0118, 0x29000009, 0x39000008, 0x09000004
lock_val = S0 & 0xff; lock = (S0>>8)&1; cmd_elems = (S0>>16)&0xff
tx_elems = S1 & 0xff; rx_elems = (S1>>8)&0xff; strb_elems = (S1>>16)&0xff
chk("STATUS0 DLL_LOCK bit", lock, 1)
chk("STATUS0 DLL_LOCK_VALUE", lock_val, 43)
chk("STATUS0 CMDOUT delay elements", cmd_elems, 22)
chk("STATUS1 TXCLK delay elements", tx_elems, 24)
chk("STATUS1 STRBIN delay elements", strb_elems, 11)
print(f"    (STATUS1 RXCLK elements = {rx_elems}, not used in the draft)")
chk("TXCLK TX_TAP_NUM [4:0]", TX & 0x1f, 0x9)
chk("CMDOUT CMDOUT_TAP_NUM [4:0]", CMD & 0x1f, 0x8)
chk("STRBIN STRBIN_TAP_NUM [4:0]", STR & 0x1f, 0x4)
chk("TXCLK TAP_VALUE_SEL bit25 clear (HW tap value)", (TX>>25)&1, 0)

print("== tap value: TRM p.696-697 (DLL_LOCK_VALUE*2)%256")
tapval = (lock_val*2) % 256
chk("elements per cycle", tapval, 86)

print("== degrees per tap")
chk("360/32", F(360,32), F(45,4))  # 11.25
chk("11.25 as float", float(F(360,32)), 11.25)
chk("naive 0xa = tap 11 -> 11*11.25", float(11*F(360,32)), 123.75)

print("== element counts: draft lines 33-35")
draft = {"TXCLK":(0x9,24,"24.2",27), "CMDOUT":(0x8,22,"21.5",24), "STRBIN":(0x4,11,"10.75",13)}
for name,(N,meas,txt,alt) in draft.items():
    exact = F(tapval*N,32); exact_alt = F(tapval*(N+1),32)
    shown = f"{float(exact):.2f}".rstrip('0').rstrip('.')
    # draft rounds 24.1875 to 24.2, keeps 21.5 and 10.75 exact
    print(f"    {name}: 86*{N}/32 = {float(exact)} ; 86*{N+1}/32 = {float(exact_alt)}")
    chk(f"{name} N/32 value as written", round(float(exact), len(txt.split('.')[1])), float(txt))
    chk(f"{name} (N+1)/32 'would be' (nearest)", math.floor(float(exact_alt)+0.5), alt)
    chk(f"{name} measured from register", {"TXCLK":tx_elems,"CMDOUT":cmd_elems,"STRBIN":strb_elems}[name], meas)

print("== which model + rounding fits all three measurements?")
rules = {"nearest(half-up)": lambda x: math.floor(x+F(1,2)), "floor": math.floor, "ceil": math.ceil}
meas = {0x9:tx_elems, 0x8:cmd_elems, 0x4:strb_elems}
for model, off in (("N/32",0),("(N+1)/32",1)):
    for rname, r in rules.items():
        fits = all(r(F(tapval*(N+off),32)) == m for N,m in meas.items())
        print(f"    {model:9} {rname:17} -> {'FITS' if fits else 'no'}")

print("== phase of each field value under N/32 (draft lines 41-47, 50-55)")
deg = lambda N: float(N*F(360,32))
for N,want in ((0x0,0.0),(0x7,78.75),(0x8,90.0),(0x9,101.25),(0xa,112.5),(0xc,135.0)):
    chk(f"0x{N:x} -> degrees", deg(N), want)
chk("tap k sits at (k-1)/32: tap 32 (N=31)", F(31,32), F(32-1,32))
chk("tap 1 (N=0) undelayed", F(0,32), 0)
print("== DT conversion N = degrees*32/360 (draft lines 54-55)")
for d,N in ((90,8),(101.25,9),(112.5,10)):
    chk(f"N({d})", F(d).limit_denominator(1000)*32/360, N)

print("== sanity: element delay vs TRM 36-68 ps (not in draft)")
for f in (187.5e6, 200e6):
    ps = 1/f/tapval*1e12
    print(f"    {f/1e6} MHz: {ps:.1f} ps/element, tap = {ps*tapval/32:.1f} ps, in 36-68 range: {36<=ps<=68}")
print("\nALL CHECKS OK" if ok else "\nSOME CHECKS FAILED")
