# Kế hoạch giải quyết Feedback (FB1, FB2, FB3) – Module Coordination (`P04`, `P06`)

**Phạm vi:** Tài liệu phác thảo hướng kiểm chứng và giải quyết các điểm feedback liên quan đến **Traffic Coordinator**, **Starvation Freedom (`P06`)**, và **Narrow Aisle Fairness** (không bao gồm `P05` vì thuộc phạm vi thành viên khác).

---

## 1. FB1 – Traffic Coordinator & Giới hạn khi không Re-routing

### Mục tiêu
Chứng minh ranh giới rõ ràng giữa:
1. **Prolonged waiting (Chờ lâu có thể phục hồi):** Giao lộ/ô đường bị chiếm tạm thời, vẫn còn lối thoát $\rightarrow$ `TrafficCoordinator` (`PHASE_FALLBACK`) can thiệp thành công sau `STALL_THRESHOLD` turns.
2. **Actual deadlock (Không thể phục hồi):** Xảy ra vòng chờ khép kín (*circular wait*) khi dùng đường đi tĩnh (*static-path*) và không cho phép tái định tuyến (*no re-routing / no backtracking*) $\rightarrow$ cả P2P lẫn `TrafficCoordinator` đều bất lực.

### Thiết kế bài test đề xuất (`tests/fb1_no_reroute_limitation_test.pml`)
* **Minimap:** 3 ô nối vòng hoặc 2 ô đối đầu:
  * *Cách đơn giản nhất (2 robot đối đầu):* `Cell 0 <---> Cell 1` (hoặc 3 ô `Cell 0 - Cell 1 - Cell 2` tạo vòng 3 robot `R0 -> R1 -> R2 -> R0`).
* **Trạng thái ban đầu:**
  * `R0` ở `Cell 0`, `pending_next[0] = 1` (muốn sang `Cell 1`).
  * `R1` ở `Cell 1`, `pending_next[1] = 0` (muốn sang `Cell 0`).
  * *(Hoặc vòng 3 robot: `R0` ở 0 muốn sang 1, `R1` ở 1 muốn sang 2, `R2` ở 2 muốn sang 0).*
* **Cơ chế chạy:**
  * Trong `PHASE_NEGOTIATE`: P2P không thể cho robot nào đi vì ô đích đều đang có chủ (`cell_owner != NO_ROBOT`).
  * Sau `STALL_THRESHOLD` turns: `TrafficCoordinator` bật `stall_triggered` ở `PHASE_FALLBACK`. Tuy nhiên, vì `TrafficCoordinator` dùng chung Priority Rule `A05` và **không được phép đổi `pending_next`** (không re-route, không lùi), nên dù `R0` thắng ưu tiên, `R0` vẫn không thể tiến vào `Cell 1` nếu không vi phạm safety (va chạm).
* **Kết quả kỳ vọng trên SPIN & Ý nghĩa báo cáo:**
  * `P04` (`p04_stall_detected_all`): **PASS** (chứng minh `TrafficCoordinator` phát hiện đúng tình trạng kẹt).
  * `P06` (`p06_starvation_free_r0`): **FAIL** (chứng minh hệ thống rơi vào deadlock thực sự, không tự thoát được nếu thiếu re-routing/backtracking).

---

## 2. FB2 – Làm rõ "Unrecoverable Circular Wait", Test Baseline vs. Loosen A09 & File Trail

### Làm rõ khái niệm "Unrecoverable Circular Wait"
* **Circular wait** là trạng thái tồn tại một chuỗi robot $R_0, R_1, \dots, R_{k-1}$ ($k \ge 2$) sao cho:
  $$\forall i \in \{0, \dots, k-1\}: \text{pending\_next}[R_i] = \text{robot\_pos}[R_{(i+1) \bmod k}]$$
  (Mỗi robot đều cần đi vào đúng ô mà robot kế tiếp trong vòng đang đứng).
* Tính chất **"Unrecoverable"** (không thể phục hồi) xuất phát từ 3 ràng buộc của hệ thống:
  1. **Mutual Exclusion:** Mỗi ô chỉ chứa tối đa 1 robot tại một thời điểm.
  2. **Static Path:** Robot không được tính lại đường đi vòng tránh.
  3. **No Backtracking:** Robot không được lùi lại để nhường đường.
* Hệ quả: Không có bất kỳ thứ tự ưu tiên hay bộ điều phối nào (kể cả P2P hay `TrafficCoordinator`) có thể giải phóng được vòng chờ này. Nếu giả định `A09` loại bỏ sẵn mọi kịch bản có *unrecoverable circular wait* khi verify `P06`, kết quả `PASS` chỉ đúng trong môi trường "được dọn đường trước" chứ chưa phản ánh hết rủi ro của mô hình.

### Thiết kế bài test 2 chế độ (`tests/fb2_a09_comparison_test.pml`)
Dùng cờ biên dịch `#define LOOSEN_A09` (hoặc 2 cấu hình khởi tạo riêng) trên cùng một harness để so sánh trực tiếp:

1. **Tình huống 1 – Baseline (Tuân thủ `A09`):**
   * Cấu hình sao cho không có vòng chờ khép kín (ví dụ `R0` ở 0 muốn sang 1, `R1` ở 1 muốn sang 2, ô 2 trống).
   * Verify `P06`: `.\pan.exe -a -f -N p06_starvation_free_r0` $\rightarrow$ **PASS** (0 errors).
2. **Tình huống 2 – Loosen `A09` (Nới lỏng `A09`, cho phép Circular Wait):**
   * Cho phép `R1` chọn `pending_next[1] = 0` (tạo vòng chờ với `R0` đang ở 0 muốn sang 1), hoặc cho phép các robot chọn đường giao cắt tạo chu trình.
   * Verify `P06`: `.\pan.exe -a -f -N p06_starvation_free_r0` $\rightarrow$ **FAIL** (sinh ra file `.trail`).

### Quy trình xuất & đọc file `.trail` chi tiết để truy ngược lỗi
Khi SPIN báo lỗi ở Tình huống 2, chạy các lệnh sau để xuất log trace đầy đủ:

```powershell
# 1. Sinh verifier từ bài test (bật cờ LOOSEN_A09 nếu dùng #ifdef)
spin -a -DLOOSEN_A09 tests/fb2_a09_comparison_test.pml

# 2. Biên dịch pan.exe
gcc -o pan.exe pan.c

# 3. Chạy kiểm chứng LTL P06 với weak fairness để sinh file .trail
.\pan.exe -a -f -N p06_starvation_free_r0

# 4. Xuất file trail chi tiết kèm giá trị biến toàn cục ra file text để phân tích
spin -t -p -g -l -DLOOSEN_A09 tests/fb2_a09_comparison_test.pml > docs/fb2_p06_counterexample_trail.txt
```

**Cách đọc trace trong `fb2_p06_counterexample_trail.txt` để đưa vào báo cáo:**
* Tìm mốc `<<START OF CYCLE>>` (điểm bắt đầu chu trình lặp vô hạn vi phạm LTL `<> (robot_pos[0] == pending_next[0])`).
* Kiểm tra giá trị các biến tại thời điểm bước vào cycle:
  * `robot_pos[0]` và `pending_next[0]` vs. `robot_pos[1]` và `pending_next[1]` $\rightarrow$ chỉ ra đúng cặp/vòng phụ thuộc khép kín.
  * `wait_count[0]` tăng chạm `STALL_THRESHOLD` và `stall_triggered[0] == 1` $\rightarrow$ chứng minh `TrafficCoordinator` đã kích hoạt nhưng `robot_pos[0]` vẫn đứng yên qua các `PHASE_COMMIT`.

---

## 3. FB3 – Làm rõ vấn đề Starvation ở `NARROW_AISLE` & Thiết kế bài test

### Làm rõ vấn đề (Tại sao Priority Rule `A05` vẫn có thể bị Starvation?)
* **Luật của `NARROW_AISLE`:** Lối đi hẹp 1 làn, 2 chiều, nhưng tại một thời điểm chỉ cho phép **1 chiều** đi vào. Các robot **cùng chiều** có thể đi nối đuôi nhau (*convoy / single-file*).
* **Kịch bản gây nghẽn (Opposite-Direction Starvation):**
  * Robot `R0` muốn đi chiều **Trái $\to$ Phải**, đang đứng chờ ở cửa trái của `NARROW_AISLE`.
  * Trong `NARROW_AISLE` đang có `R1` đi chiều **Phải $\to$ Trái**. Vì đang mở chiều Phải $\to$ Trái nên `R0` phải đợi.
  * Khi `R1` sắp ra (hoặc vừa ra), robot `R2` cũng đi chiều **Phải $\to$ Trái** tới cửa phải.
  * **Điểm chết người:** Nếu luật điều phối chỉ kiểm tra *"lối hẹp đang mở chiều Phải $\to$ Trái và còn chỗ nối đuôi"* rồi cho `R2` đi vào tiếp, sau đó `R1`/`R3` lại quay vòng đi Phải $\to$ Trái liên tục $\rightarrow$ **luồng Phải $\to$ Trái không bao giờ cạn**.
  * Kết quả: Dù `wait_count[0]` của `R0` lớn hơn rất nhiều so với `R2` (đáng lẽ `R0` phải thắng theo `A05`), `R0` vẫn bị bỏ đói vô hạn (*starvation*) vì lối hẹp không chịu đóng cửa nhận khách mới để đổi chiều.

### Thiết kế bài test cho FB3 (`tests/fb3_narrow_aisle_fairness_test.pml`)
**Lưu ý quan trọng khi thiết kế map:** Phải tách ô chờ của `R0` khỏi ô thoát của `R1, R2` để **không bị nhầm sang circular wait (head-on deadlock)**.

* **Minimap đề xuất (5 ô):**
  * `Cell 1 <-> Cell 2`: Đoạn `NARROW_AISLE` (2 ô).
  * `Cell 0`: Cửa chờ bên trái nối vào `Cell 1` (dành cho `R0` đi `LEFT_TO_RIGHT`).
  * `Cell 4`: Cửa thoát bên trái nối với `Cell 1` (dành cho `R1, R2` đi `RIGHT_TO_LEFT` thoát ra, không đụng `R0` ở `Cell 0`).
  * `Cell 3`: Cửa bên phải nối vào `Cell 2` (nơi `R1, R2` đi vào và `R0` đi ra).

```text
  [Cell 0: R0 chờ] ──┐
                     ├──> [Cell 1 (Narrow)] <──> [Cell 2 (Narrow)] <──> [Cell 3: Cửa phải]
  [Cell 4: Lối ra] <─┘
```

* **Kịch bản chạy trong `TestDriver`:**
  * `R0` đứng tại `Cell 0`, luôn giữ `pending_next[0] = 1` (xin vào `NARROW_AISLE` theo chiều `LEFT_TO_RIGHT`).
  * `R1` và `R2` liên tục đi theo chiều `RIGHT_TO_LEFT` (`Cell 3 -> Cell 2 -> Cell 1 -> Cell 4`, sau đó reset về `Cell 3` để mô phỏng dòng xe đối diện tới liên tục).
* **Kiểm chứng bằng `P06` (`p06_starvation_free_r0`):**
  * **Trường hợp chưa có cơ chế đóng cổng (Drain):** SPIN sẽ báo **FAIL** (`R1`, `R2` luân phiên chiếm lối hẹp mãi mãi, `wait_count[0]` tăng liên tục nhưng `R0` không bao giờ vào được `Cell 1`).
  * **Trường hợp bổ sung cơ chế Fair Access (nếu team chọn fix):** Khi phát hiện có robot ngược chiều (`R0`) đang chờ với ưu tiên cao hơn (hoặc `wait_count` vượt ngưỡng), `TrafficCoordinator`/Aisle controller **chặn không cho robot cùng chiều mới (`R2`) vào `Cell 2`**, đợi `R1` thoát hẳn ra `Cell 4` rồi đổi chiều cho `R0` vào `Cell 1` $\rightarrow$ chạy lại `P06` sẽ **PASS**.
