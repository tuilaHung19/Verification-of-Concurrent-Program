# ĐIỀU PHỐI GIAO THÔNG CHO ROBOT KHO

**Báo cáo dự án – Verification of Concurrent Program Models**  
**Học kỳ:** Winter Term 2026/27  
**Sinh viên phụ trách phần này:** [Họ tên sinh viên]  
**Thành viên nhóm:** [Họ tên 4 thành viên]  
**Giảng viên:** Prof. Dr.-Ing. Ruth Schorr  
**Ngày nộp:** 11 December 2026  
**Vietnamese-German University**

<!-- PAGE BREAK: COVER -->

## Mục lục

1. Giới thiệu và yêu cầu điều phối — 1  
2. Mô hình PROMELA và quyết định thiết kế — 2  
3. Kiểm chứng P04 và P06 — 3  
4. Thảo luận và kết luận — 4  
Tài liệu tham khảo — 5  
Tuyên bố học thuật — 6

<!-- PAGE BREAK: TOC -->

## 1. Giới thiệu và yêu cầu điều phối (Phụ trách: [Họ tên sinh viên])

### 1.1 Mục đích và kiến trúc liên quan (Phụ trách: [Họ tên sinh viên])

Hệ thống mô hình hóa robot lấy hàng trong kho dạng lưới. Robot nhận việc, đi theo đường tĩnh, chờ nếu ô kế tiếp bị chiếm, giao hàng và trở về điểm xuất phát. Kiến trúc gồm các tiến trình Robot, Task Manager, Environment và Traffic Coordinator. Phần này tập trung vào ý định di chuyển và cơ chế dự phòng của Traffic Coordinator; chi tiết các mô-đun còn lại do thành viên phụ trách tương ứng trình bày.

Yêu cầu chức năng liên quan trực tiếp là FR07: robot trao đổi ý định, thương lượng xung đột di chuyển thông thường theo cùng quy tắc ưu tiên và tuân thủ hướng lưu thông ở lối hẹp; FR08: bộ điều phối theo dõi robot đang di chuyển có yêu cầu hợp lệ và khởi động phân xử an toàn khi robot đứng yên đủ K lượt [1]. Trong cấu hình hiện tại, `STALL_THRESHOLD = 3`.

### 1.2 Giả định và thách thức đồng thời (Phụ trách: [Họ tên sinh viên])

Các giả định liên quan gồm bản đồ cố định, đường đi tĩnh không định tuyến lại/lùi, sức chứa một robot mỗi ô, một hướng lưu thông trong lối hẹp, báo cáo tin cậy một lần mỗi lượt và lập lịch công bằng [1]. P06 còn phụ thuộc vào việc đường đi không tạo deadlock không thể phục hồi.

Thách thức đồng thời gồm yêu cầu cùng ô, đổi chỗ trực tiếp và xin vào lối hẹp từ hai hướng; robot và coordinator cùng đọc/ghi trạng thái ý định. Vì vậy phải xác định snapshot, quyền cập nhật `robot_next[]` và thời điểm commit. P04 kiểm tra phát hiện chờ kéo dài; P06 kiểm tra tiến triển di chuyển theo các giả định đã nêu.

<!-- PAGE BREAK: BODY 1 -->

## 2. Mô hình PROMELA và quyết định thiết kế (Phụ trách: [Họ tên sinh viên])

### 2.1 Tương tác giữa tiến trình và pha điều phối (Phụ trách: [Họ tên sinh viên])

Các tiến trình phối hợp qua biến toàn cục và `turn_phase`: robot báo cáo ở `PHASE_REPORT`, chuẩn bị `robot_next` sau thương lượng ở `PHASE_NEGOTIATE`, coordinator phân xử ở `PHASE_FALLBACK`, rồi robot cập nhật vị trí ở `PHASE_COMMIT`. Coordinator chỉ chạy tại pha fallback và đổi sang commit sau khi hoàn tất kiểm tra [2].

Coordinator đọc `robot_pos[]`, `robot_next[]`, `pending_next[]`, `wait_count[]` và `rem_dist[]`, không nhận yêu cầu qua channel ở pha fallback. Hàng rào pha giữ snapshot ổn định.

### 2.2 Phát hiện stall, ưu tiên và quyết định bỏ atomic (Phụ trách: [Họ tên sinh viên])

Robot đang di chuyển khi ở trạng thái `MOVE_TO_SHELF`, `MOVE_TO_STATION` hoặc `RETURNING_TO_START` và có yêu cầu hợp lệ. Khi `wait_count[i]` đạt ngưỡng, coordinator bật `stall_triggered[i]`. Nếu bước đi chưa được cấp, nó kiểm tra ô đích bị chiếm, đổi chỗ trực tiếp và xung đột yêu cầu/cấp quyền khác.

Quy tắc A05 ưu tiên `wait_count` lớn hơn, rồi `rem_dist` nhỏ hơn, rồi ID nhỏ hơn [2]. Không xung đột thì coordinator ghi ô đích vào `robot_next[i]`; lối hẹp chỉ nhận lượt vào khi trống hoặc chưa giữ hướng. Các vòng lặp hữu hạn và nhánh `else` bỏ qua trường hợp không áp dụng.

Đã bỏ `atomic` bao toàn bộ coordinator để SPIN duyệt từng phép gán như transition riêng. Robot vẫn chờ `PHASE_COMMIT`, nên không sửa snapshot trong lúc phân xử. Verifier thấy các trạng thái trung gian, nhưng chưa kiểm tra race xuyên qua barrier.

<!-- PAGE BREAK: BODY 2 -->

## 3. Kiểm chứng P04 và P06 (Phụ trách: [Họ tên sinh viên])

### 3.1 Đặc tả và phương pháp (Phụ trách: [Họ tên sinh viên])

P04 kiểm tra hai điều kiện cho mỗi robot i:

`active_moving(i) && wait_count[i] >= STALL_THRESHOLD -> stall_triggered[i]`

Đồng thời, `(state[i] ∈ {IDLE, PICKING, DELIVERING}) -> !stall_triggered[i]`. Verifier kiểm tra assertions tại commit, không chọn never claim.

P06 được mô hình hóa cho từng robot r bằng LTL:

`[] ((pending_next[r] != NO_CELL) -> <> ((robot_pos[r] == pending_next[r]) || (pending_next[r] == NO_CELL)))` [3].

Robot xóa `pending_next` sau khi tới ô yêu cầu; `NO_CELL` xác nhận hoàn tất. P06 chạy với `-a -f` (weak fairness).

### 3.2 Cấu hình test và kết quả (Phụ trách: [Họ tên sinh viên])

Test ba ô: R0 chờ ô giữa bị R1 chiếm; sau ngưỡng 3 lượt, R1 rời đi và R0 được cấp quyền. R2 ở IDLE. Driver mô phỏng bảy lượt [4]. Verifier dùng SPIN 6.5.1/GCC 14.2.0. Kết quả ở Bảng 1.

**Bảng 1. Kết quả kiểm chứng standalone cho P04 và P06**

| Thuộc tính | Kết quả | Trạng thái / chuyển tiếp | Độ sâu | Lỗi |
|---|---:|---:|---:|---:|
| P04 – assertions | PASS | 392 / 392 | 393 | 0 |
| P06 – Robot 0 | PASS | 674 / 2.666 | 785 | 0 |
| P06 – Robot 1 | PASS | 458 / 890 | 785 | 0 |
| P06 – Robot 2 | PASS | 392 / 393 | 785 | 0 |

Các tìm kiếm hoàn tất, không chạm giới hạn độ sâu. P06 của R2 là trường hợp IDLE. Các thuộc tính còn lại (P01–P03, P05, P07 và R01) được tổng hợp trong phần của thành viên phụ trách và bảng kết quả chung của nhóm.

<!-- PAGE BREAK: BODY 3 -->

## 4. Thảo luận và kết luận (Phụ trách: [Họ tên sinh viên])

### 4.1 Giới hạn và tác động của giả định (Phụ trách: [Họ tên sinh viên])

Kết quả P04 cho thấy coordinator đặt cờ stall đúng theo điều kiện trong test; nó không khẳng định mọi deadlock đều khôi phục được. Khi robot tạo vòng chờ khép kín, ưu tiên A05 không thể tự giải phóng ô đang bị chiếm. Do mô hình không cho định tuyến lại hoặc lùi, một yêu cầu có thể không bao giờ trở nên khả thi. Vì vậy, P06 chỉ có ý nghĩa trong phạm vi đường đi và giả định fairness đã nêu; không nên diễn giải PASS thành bảo đảm starvation freedom vô điều kiện.

Kiểm tra lối hẹp trong nhánh fallback ngăn robot vào khi lối đang bị chiếm theo hướng khác, nhưng test coordination hiện dùng ô trung gian thường. Quy tắc ưu tiên cục bộ cũng chưa thể hiện chính sách drain/fair-access ngăn luồng cùng chiều tiếp tục đi vào khi robot ngược chiều chờ. Do đó báo cáo không tuyên bố đã kiểm chứng starvation ở lối hẹp; cần một test chuyên biệt để đánh giá giới hạn này.

Bỏ `atomic` giúp SPIN xem các bước nội bộ của fallback riêng rẽ. Tuy nhiên, barrier `turn_phase` giữ nguyên tính loại trừ theo pha: coordinator vẫn chạy trên snapshot đã chốt trước đó. Đây là quyết định đồng bộ hóa quan trọng khi diễn giải kết quả, vì verifier chưa xét race giữa coordinator và robot cập nhật yêu cầu trong fallback.

### 4.2 Kết luận (Phụ trách: [Họ tên sinh viên])

Phần Coordination bổ sung cơ chế fallback cho robot bị chặn đủ lâu: phát hiện stall, xét xung đột, áp dụng A05 và chuyển sang commit nếu bước đi an toàn theo mô hình. P04 và ba công thức P06 đều hoàn tất với 0 lỗi trong test standalone. Kết quả xác nhận hành vi của kịch bản đã kiểm tra dưới các giả định đã nêu; circular wait, starvation ở lối hẹp và concurrency xuyên qua hàng rào pha vẫn là giới hạn cần trình bày riêng.

<!-- PAGE BREAK: BODY 4 -->

## Tài liệu tham khảo

[1] Nhóm dự án, “Đặc tả hệ thống và yêu cầu chức năng FR07–FR08,” tài liệu ngữ cảnh dự án, 2026.

[2] [Họ tên sinh viên], “Traffic Coordinator và quy tắc ưu tiên A05,” `promela/traffic_coordinator.pml` và `promela/protocol.pml`, Winter Term 2026/27.

[3] [Họ tên sinh viên], “Đặc tả thuộc tính P04 và P06,” `promela/properties/coordination_properties.pml`, Winter Term 2026/27.

[4] [Họ tên sinh viên], “Test standalone cho Traffic Coordinator,” `promela/tests/coordination_test.pml`; kết quả SPIN trong `docs/verification_results.md`, Winter Term 2026/27.

<!-- PAGE BREAK: REFERENCES -->

## Tuyên bố học thuật

*(Giữ nguyên văn bản tiếng Anh theo yêu cầu của giảng viên. Tất cả thành viên cần ký.)*

I hereby declare that I am responsible for my identified contributions to the project report, the PROMELA model, the formal specifications, and the verification results. I have clearly acknowledged all sources and external assistance used in preparing my contributions, including the use of generative AI tools.

Generative AI tools may have been used to support my work. However, I have critically reviewed and verified all AI-generated content included in my contributions. I understand the submitted work and take full responsibility for its correctness.

I have properly cited all material taken from other sources, whether quoted directly or paraphrased. I further declare that this project report and the submitted code have not previously been submitted as part of another examination.

