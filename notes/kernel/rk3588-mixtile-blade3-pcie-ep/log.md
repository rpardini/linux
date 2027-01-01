# K34: log

Detail of 2026-11-29 is in [debug.md](debug.md).

## 2026-11-29

- Boards wired (one cable, A↔B). Link Gen3 x2 under SRNS; pci-epf-test and kselftest OK.
- vNTB: BAR2 panics traced to 128-bit stores and dropped WC writes in the RC's low 32-bit window.
- With a 64-bit prefetchable MW, two alignment fixes and the MSI doorbell: about 3.5 Gbit/s each way.
- Remote DMA v10 and ntb_transport fixes v4 tested; script + unit written.
- Plan (user): Tested-by on the lists, and ask Koichiro for the out-of-tree eDMA transport.
- User: parked.

## 2026-11-30

- The user replied to Koichiro by hand. Kernel userpatches committed to armbian-build as 4 commits.
