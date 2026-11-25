---
name: roblox-autobattler-swarm
description: Kỹ năng điều phối Swarm 4 tầng (Orchestrator Carbon High, Explorers Agent High, 16 Workers Hydrogen Medium/xHigh, 4 Reviewers Argon High) để lập trình hoàn chỉnh dự án Roblox Anime Multiverse Squad Auto-Battler (v1.0) không xung đột file và tối ưu token.
---

# SKILL: ĐIỀU PHỐI SWARM DỰ ÁN ANIME MULTIVERSE SQUAD AUTO-BATTLER

Khi người dùng kích hoạt kỹ năng này hoặc yêu cầu triển khai dự án từ `@SWARM_MISSION.md`, **Orchestrator** bắt buộc thực thi đúng phân quyền Model, mức suy nghĩ (Thinking Level) và quy trình 4 Pha dưới đây.

---

## 1. BẢNG ĐỊNH TUYẾN MODEL & MỨC SUY NGHĨ (TOKEN OPTIMIZATION MATRIX)

Tuyệt đối không dùng sai Model hoặc nâng mức suy nghĩ vượt quá cấu hình sau để bảo toàn ngân sách token mà vẫn đạt độ chính xác tối đa ở các lõi bảo mật:

| Tầng Chức Vụ | Số Lượng | Model Chỉ Định | Mức Suy Nghĩ | Danh Sách Tác Nhân Áp Dụng |
| :--- | :---: | :--- | :---: | :--- |
| **Orchestrator** *(Agent Trưởng)* | $1$ | `Carbon` | `High` | `Orchestrator-Main` |
| **Explorers** *(Đội Trinh Sát)* | $2$ | `Agent` | `High` | `Explorer-01`, `Explorer-02` |
| **Workers Chuẩn** *(Tiết kiệm Token)* | $8$ | `Hydrogen` | `Medium` | `Worker-03`, `Worker-05`, `Worker-06`, `Worker-09`, `Worker-10`, `Worker-14`, `Worker-15`, `Worker-16` |
| **Workers Lõi Khó** *(Bảo mật & Toán)* | $8$ | `Hydrogen` | `xHigh` | `Worker-01`, `Worker-02`, `Worker-04`, `Worker-07`, `Worker-08`, `Worker-11`, `Worker-12`, `Worker-13` |
| **Reviewers** *(Đội Kiểm Duyệt)* | $4$ | `Argon` | `High` | `Reviewer-01`, `Reviewer-02`, `Reviewer-03`, `Reviewer-04` |

---

## 2. NGUYÊN TẮC BẤT BIẾN KHI GIAO VIỆC CHO SUB-AGENTS

1. **Khóa Quyền Sở Hữu File (`Strict File Ownership`):**
   * Mỗi Worker chỉ được phép tạo mới và ghi vào **đúng file được gán riêng** cho Worker đó trong `@SWARM_MISSION.md`.
   * Cấm bất kỳ Worker nào tự ý sửa đổi các file dùng chung trong `src/shared/` sau khi Pha 0 đã khóa sổ.
2. **Tiết Kiệm Ngữ Cảnh Đầu Vào (`Context Slicing`):**
   * Nhờ kết quả tóm tắt của 2 `Explorers` (`Agent High`), khi gọi mỗi `Worker`, Orchestrator **chỉ truyền**:
     1. Nội dung các file hợp đồng trong `src/shared/` (`Types.luau`, `Remotes.luau`, `StatCalculator.luau` và phần `GameConfig.luau` liên quan).
     2. Đặc tả nhiệm vụ riêng của đúng Worker đó.
   * Không truyền code của các Worker khác sang nhau để giảm thiểu tiêu hao token đầu vào.
3. **Chuẩn Code Luau Nghiêm Ngặt:**
   * Mọi file `.luau` bắt buộc mở đầu bằng `--!strict`.
   * Chỉ sử dụng thư viện `task` (`task.wait`, `task.spawn`, `task.delay`, `task.defer`, `task.cancel`), cấm hàm cũ `wait()`, `spawn()`, `delay()`.
   * Viết hoàn chỉnh $100\%$ logic thực thi, cấm để lại chú thích `-- TODO` hoặc viết rút gọn bảng dữ liệu.

---

## 3. QUY TRÌNH VẬN HÀNH 4 PHA (EXECUTION PROTOCOL)

### PHA 0: TRINH SÁT & KHÓA HỢP ĐỒNG CHUNG (`Orchestrator` + `2 Explorers`)
1. **Gọi song song `Explorer-01` & `Explorer-02` (`Agent` - `High`):**
   * `Explorer-01`: Quét toàn bộ workspace hiện tại, kiểm tra cài đặt `rojo`, kiểm tra cây thư mục `src/` và báo cáo các file đã có sẵn (nếu có).
   * `Explorer-02`: Đọc toàn bộ `@SWARM_MISSION.md`, trích xuất danh sách kiểm tra $27$ Unit gốc + $15$ bản Tiến hóa, danh sách RemoteEvents/Functions và lập bản đồ phụ thuộc giao diện hàm (`ServiceRegistry`) cho $16$ Workers.
2. **`Orchestrator` (`Carbon` - `High`) trực tiếp khởi tạo và khóa sổ bộ khung gốc:**
   * `default.project.json`
   * `src/shared/Types.luau` *(bao gồm cả định nghĩa `ServiceRegistry` để các Service trên Server gọi nhau chuẩn kiểu dữ liệu)*
   * `src/shared/GameConfig.luau` *(đầy đủ $27$ Unit gốc, $15$ bản Tiến hóa, $3$ Map, Boss $10\text{s}$, Khu Mine, Lò rèn $+10$, Trial $25\text{p}$, Raid $10\text{p}$, $5$ nhánh Thành tựu, Monetization)*
   * `src/shared/Remotes.luau` *(khởi tạo Remotes, Schema Validator & Rate-Limiter $\le 5\text{ click/s}$)*
   * `src/shared/StatCalculator.luau` *(toàn bộ công thức toán học tính chỉ số)*

---

### PHA 1: PHÁT LỆNH ĐỒNG LOẠT 16 WORKERS CHẠY SONG SONG
Ngay khi Pha 0 hoàn tất $100\%$, `Orchestrator` kích hoạt song song $16$ Workers theo đúng cấu hình Model:

* ** Cụm `Hydrogen` (`xHigh`) — 8 Workers Lõi Khó & Bảo Mật:**
  * `Worker-01` $\rightarrow$ `src/server/Data/ProfileManager.luau`
  * `Worker-02` $\rightarrow$ `src/server/Data/InventoryService.luau`
  * `Worker-04` $\rightarrow$ `src/server/Combat/CombatService.luau`
  * `Worker-07` $\rightarrow$ `src/server/Progression/GachaService.luau`
  * `Worker-08` $\rightarrow$ `src/server/Progression/EvolutionService.luau`
  * `Worker-11` $\rightarrow$ `src/server/WorldModes/ForgeService.luau`
  * `Worker-12` $\rightarrow$ `src/server/WorldModes/DungeonModeService.luau`
  * `Worker-13` $\rightarrow$ `src/server/Economy/MonetizationService.luau`

* ** Cụm `Hydrogen` (`Medium`) — 8 Workers Tiêu Chuẩn:**
  * `Worker-03` $\rightarrow$ `src/server/Data/AchievementService.luau`
  * `Worker-05` $\rightarrow$ `src/server/Combat/EnemyAIService.luau`
  * `Worker-06` $\rightarrow$ `src/server/Combat/SkillAndReviveService.luau`
  * `Worker-09` $\rightarrow$ `src/server/Progression/CraftAndMapService.luau`
  * `Worker-10` $\rightarrow$ `src/server/WorldModes/MineService.luau`
  * `Worker-14` $\rightarrow$ `src/client/UI/CoreAndInventoryUI.luau`
  * `Worker-15` $\rightarrow$ `src/client/UI/FeaturePanelsUI.luau`
  * `Worker-16` $\rightarrow$ `src/client/Visuals/WorldAndVFXController.luau` & `src/server/Bootstrap/MockWorldBuilder.luau`

---

### PHA 2: KIỂM DUYỆT CHÉO BỞI 4 REVIEWERS (`Argon` - `High`)
Sau khi các Workers hoàn thành file được giao, kích hoạt song song $4$ Reviewers (`Argon` - `High`):

* **`Reviewer-01` (Kiểm duyệt Dữ liệu & Kinh tế):** Kiểm tra đầu ra của `Worker-01`, `Worker-02`, `Worker-03`, `Worker-13`. Xác minh Session-Locking, khóa `IsLocked` chống xóa nhầm, `ProcessReceipt` chống trùng đơn và giới hạn cứng $5$ lần/ngày cho gói Reset Tiềm năng B+ ($2.000$ Robux).
* **`Reviewer-02` (Kiểm duyệt Chiến đấu & Hiệu năng 12 Người):** Kiểm tra đầu ra của `Worker-04`, `Worker-05`, `Worker-06`. Xác minh chặn cứng $> 5\text{ click/s}$ trên Server, Boss hồi sinh $10\text{s}$, Unit hồi sinh $15\text{s}/30\text{s}$, không rò rỉ kết nối `Heartbeat`.
* **`Reviewer-03` (Kiểm duyệt Gacha, Tiến hóa, Rèn $+10$ & Dungeon):** Kiểm tra đầu ra của `Worker-07`, `Worker-08`, `Worker-09`, `Worker-10`, `Worker-11`, `Worker-12`. Xác minh giao dịch nguyên tử chống nhân đôi vật phẩm (Anti-Dupe), $5$ kết quả đập đồ $+10$, Búa chống xịt $1$ lần, Trial $25\text{p}$ & Raid $10\text{p}$.
* **`Reviewer-04` (Kiểm duyệt Giao diện Dark Mode, Mobile UX & Mock World):** Kiểm tra đầu ra của `Worker-14`, `Worker-15`, `Worker-16`. Xác minh khớp $100\%$ tên Remote trong `Remotes.luau`, co giãn `UIScale` chuẩn Mobile, Settings giảm lag hoạt động tức thì và `MockWorldBuilder` tự lùi lại khi có Model thật của Builder.

> *Quy tắc xử lý lỗi ở Pha 2:* Nếu Reviewer phát hiện lỗi kiểu dữ liệu, lệch tên hàm hoặc lỗ hổng bảo mật, Reviewer xuất danh sách lỗi chính xác theo dòng để đúng Worker phụ trách file đó sửa lại ngay.

---

### PHA 3: ĐẤU NỐI TRUNG TÂM & BUILD NGHIỆM THU (`Orchestrator` - `Carbon High`)
1. `Orchestrator` viết $2$ file khởi chạy trung tâm đấu nối toàn bộ hệ thống theo đúng thứ tự phụ thuộc:
   * `src/server/Main.server.luau`
   * `src/client/Main.client.luau`
2. Chạy lệnh kiểm tra đóng gói trên Terminal (nếu máy đã cài Rojo):
   ```bash
   rojo build default.project.json -o AutoBattler_v1.rbxlx
   ```
3. Xuất báo cáo tổng kết bàn giao toàn bộ dự án sẵn sàng bấm **Play** trong Roblox Studio.