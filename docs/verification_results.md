# Verification Results

## Level 1 – Standalone Module Verification

### Coordination Module (`tests/coordination_test.pml`)
- **Owner:** Dũng (`feature/coordination`)
- **SPIN Version:** 6.5.1
- **Verification Command:**
  - `spin -a tests/coordination_test.pml`
  - `gcc -o pan.exe pan.c`
  - `.\pan.exe -a -f -N p06_starvation_free_r0`

| Property ID | Property Name | Type | States Stored | Transitions | Depth | Errors | Result |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| **P04** | Prolonged Stall Arbitration | Safety | 64 | 174 | 280 | 0 | **PASS** |
| **P06** | Starvation Freedom | Liveness (`-a -f`) | 64 | 174 | 280 | 0 | **PASS** |