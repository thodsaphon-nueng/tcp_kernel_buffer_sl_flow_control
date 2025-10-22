
# 📊 Project INFO

โปรเจคนี้มึความตั้งใจอยากจะสร้าง lab ที่ให้เข้าใจ tcp protoco มากขึ้นหรือแชร์ความรู้ ด้วยใช้ rust ในการเขียน 

สิ่งที่จะได้เรียนรู้

- TCP Flow Control ทำงานยังไง
- Kernel Buffer (Send-Q, Recv-Q) คืออะไร
- TCP Window Size มีผลยังไง
- ทำไม write() ถึงถูก block

แยกเป็น client, server และ มี monitor tool script 


#  TCP Flow Diagram - การไหลของข้อมูลใน Lab

##  Phase 1: เริ่มต้นการเชื่อมต่อ (0-1 วินาทีแรก)

```
CLIENT                          NETWORK                         SERVER
======                          =======                         ======

[Application]                                                   [Application]
    |                                                                |
    | write(1GB)                                                     |
    | "ส่ง 1GB ไป!"                                                  |
    ↓                                                                |
[Send Buffer]     ────────────────────────────────→        [Recv Buffer]
  (16KB-64KB)           TCP Packets (MSS ~1460)              (87KB default)
  ว่าง 99%              ความเร็ว: 500+ MB/s                   ค่อยๆเต็ม...
    ↑                                                                ↓
    |                                                                |
    | write() return เร็วมาก!                                        | read(500 bytes)
    | เพราะ kernel รับไว้ใน buffer แล้ว                              | อ่านแค่นิดเดียว!
    |                                                                ↓
    |                                                          [Sleep 10 นาที]
    |                                                          ไม่อ่านต่อ...
```

**สิ่งที่เกิดขึ้น:**
- Client: `write()` return ทันที เพราะ kernel รับข้อมูลไว้ใน send buffer
- Network: ส่ง TCP packets ไปเร็วมาก
- Server: Recv buffer เริ่มเต็มเพราะอ่านช้า (500 bytes/10 นาที)

**Monitor แสดง:**
```
Send-Q: 0-16384 bytes (ว่างอยู่)
Recv-Q: 0 → 87380 bytes (เริ่มเต็ม!)
TCP Window: 87380 → 60000 → 30000 (ลดลงเรื่อยๆ)
```

---

##  Phase 2: Receiver Buffer เต็ม! (หลัง 1-5 วินาที)

```
CLIENT                          NETWORK                         SERVER
======                          =======                         ======

[Application]                                                   [Application]
    |                                                                |
    | write(1GB)                                                     X read()
    | ยังส่งอยู่...                                                  ไม่อ่าน! (sleep)
    ↓                                                                
[Send Buffer]     ─────X BLOCKED! X─────────────→        [Recv Buffer]
  เริ่มเต็ม!              TCP Window = 0                       **FULL! 87KB**
  16KB → 32KB →          "หยุดส่ง!"                            ┌─────────────┐
  64KB (เต็ม!)            ← ← ← ← ← ←                          │xxxxxxxxxx   │ 
    ↑                   ACK with Window=0                       │xxxxxxxxxx   │
    |                                                            │xxxxxxxxxx   │
    | write() SLOW!                                              └─────────────┘
    | ถูก block!                                                 รอ read()...
    | kernel บอก "รอก่อน buffer เต็ม"
```

**สิ่งที่เกิดขึ้น:**
1. Server recv buffer เต็ม (87KB)
2. Server ส่ง **TCP ACK with Window=0** กลับไป
3. Client kernel เห็น Window=0 → **หยุดส่งข้อมูลออกไป**
4. Client application ยัง `write()` อยู่ → ข้อมูลค้างใน **send buffer**
5. Send buffer เต็ม → **write() ถูก BLOCK!**

**Monitor แสดง:**
```
Send-Q: 16384-65536 bytes (เต็มแล้ว!)
Recv-Q: 87380 bytes (FULL!)
TCP Window: 0 (ห้ามส่ง!)
State: ESTABLISHED
```

---

##  Phase 3: ทุกอย่างหยุดชะงัก (นาทีที่ 1-10)

```
CLIENT                          NETWORK                         SERVER
======                          =======                         ======

[Application]                                                   [Application]
    |                                                                |
    | write(1GB)                                                     X read()
    | ค้างอยู่...                                                    😴 SLEEPING
    | **BLOCKED**                                                    10 minutes...
    ↓                                                                
[Send Buffer]                                               [Recv Buffer]
  **FULL!**                                                   **FULL!**
  ┌─────────────┐                                             ┌─────────────┐
  │xxxxxxxxxxxxx│                                             │xxxxxxxxxxxxx│
  │xxxxxxxxxxxxx│      ไม่มีข้อมูลส่ง                        │xxxxxxxxxxxxx│
  │xxxxxxxxxxxxx│      (Window = 0)                           │xxxxxxxxxxxxx│
  └─────────────┘                                             └─────────────┘
       ↑                                                            ↑
       |                                                            |
       | write() รอ...                                              | ไม่ read()
       | ไม่ return!                                                | buffer ยังเต็ม
       | CPU 0%                                                     | CPU 0%
       

**TCP Keep-alive / Window Probe:**

       ?                     ───→ "Window ว่างหรือยัง?"
                             ←─── "ยังเต็มอยู่ (Window=0)"
                          
       (ทุกๆ ~1-2 วินาที จะ probe ดู window)
```

**สิ่งที่เกิดขึ้น:**
- **Client:** `write()` blocked, รอ send buffer ว่าง, ไม่กิน CPU
- **Server:** หลับอยู่, ไม่ `read()`, recv buffer ยังเต็มอยู่
- **TCP Stack:** ส่ง window probe packets เป็นระยะ เพื่อตรวจสอบว่า window เปิดหรือยัง
- **ไม่มีข้อมูลไหล!** ทุกอย่างรอ server อ่านข้อมูลออกไป

**Monitor แสดง:**
```
Send-Q: 65536 bytes (ไม่เปลี่ยน)
Recv-Q: 87380 bytes (ไม่เปลี่ยน)
TCP Window: 0 (ยังปิดอยู่)
Client Speed: 0 MB/s (หยุดชะงัก!)
```

---

##  Phase 4: Server อ่านข้อมูล! (นาทีที่ 10)

```
CLIENT                          NETWORK                         SERVER
======                          =======                         ======

[Application]                                                   [Application]
    |                                                                |
    | write(1GB)                                                     | ตื่นแล้ว!
    | ยังค้างอยู่...                                                 ↓
    |                                                            read(500 bytes)
    ↓                                                            อ่านออกไป!
[Send Buffer]                                               [Recv Buffer]
  **FULL!**             ← ← ← ← ← ← ← ← ←                    ว่างลง 500 bytes!
  รอส่งต่อ...         ACK + Window=500                        ┌─────────────┐
  ┌─────────────┐       "ส่งได้แล้ว 500 bytes!"               │xxxxxxxx     │
  │xxxxxxxxxxxxx│                                             │             │
  │xxxxxxxxxxxxx│       ───────────────────→                  │             │
  │xxxxxxxxxxxxx│        ส่ง 500 bytes                        └─────────────┘
  └─────────────┘                                                   ↓
       ↓                                                            😴
  ว่างลง!                                                     Sleep อีก 10 นาที
       ↓
  write() ค่อยๆ return
  ส่งได้ 500 bytes
```

**สิ่งที่เกิดขึ้น:**
1. Server ตื่นจาก sleep
2. **read(500 bytes)** → recv buffer ว่างลง 500 bytes
3. Server ส่ง **ACK with Window=500** กลับไป
4. Client เห็น Window=500 → **ส่งข้อมูล 500 bytes ออกไป**
5. Client send buffer ว่างลง → **write() ค่อยๆ return**
6. Server หลับต่ออีก 10 นาที → วนซ้ำ!

**Monitor แสดง:**
```
Send-Q: 65536 → 65036 bytes (ว่าง 500 bytes)
Recv-Q: 87380 → 86880 → 87380 bytes (เต็มอีก!)
TCP Window: 0 → 500 → 0 (เปิด-ปิด-เปิด-ปิด...)
Client Speed: 50 bytes/10 minutes (ช้ามาก!)
```

---

## 🔄 วงจรที่ซ้ำไปเรื่อยๆ (จนกว่าจะส่งครบ 1 GB)

```
    ┌─────────────────────────────────────────────────┐
    │                                                 │
    │  1. Server sleep 10 นาที                       │
    │     └─→ Recv buffer FULL                       │
    │         └─→ TCP Window = 0                     │
    │             └─→ Client BLOCKED                 │
    │                                                 │
    │  2. Server ตื่น → read 500 bytes               │
    │     └─→ Recv buffer ว่าง 500 bytes            │
    │         └─→ TCP Window = 500                   │
    │             └─→ Client ส่งได้ 500 bytes        │
    │                                                 │
    │  3. กลับไปขั้นที่ 1                            │
    │                                                 │
    └─────────────────────────────────────────────────┘
    
เวลาที่ใช้ส่งครบ 1 GB:
= (1GB / 500 bytes per cycle) × 10 minutes
= (1,073,741,824 / 500) × 10 minutes
= 2,147,484 cycles × 10 minutes
= 21,474,840 minutes
≈ **40 ปี!** 😱
```

---

## 📈 กราฟแสดง Buffer และ Window ตามเวลา

```
Buffer Usage (KB)
    100│                                                    
       │  Recv-Q (Server)                                 
     87├───┐┌───┐┌───┐┌───┐                              
       │   ││   ││   ││   │                              
     50│   ││   ││   ││   │                              
       │   ││   ││   ││   │                              
      0└───┘└───┘└───┘└───┘──────────────→ Time
        
     65├┐  ┌┐  ┌┐  ┌┐  ┌                                
       ││  ││  ││  ││  │ Send-Q (Client)                
     32││  ││  ││  ││  │                                
       ││  ││  ││  ││  │                                
      0└┘  └┘  └┘  └┘  └───────────────→ Time


TCP Window (KB)
     87├┐                                                  
       ││                                                  
     50││                                                  
       ││                                                  
      0└┘┌─┐┌─┐┌─┐┌─┐──────────────→ Time
         ^   ^   ^   ^
         read() ทุกครั้ง window เปิดชั่วขณะ


Client write() Speed
  500MB/s ┐                                               
       │↓│ Drop อย่างรวดเร็ว!                          
       │ │                                               
    0 └─┴────────────────────────────→ Time
        จากนั้นหยุดชะงัก (blocked)
```

---

## 🎯 สรุป Flow ทั้งหมด

```
┌─────────────────────────────────────────────────────────────┐
│                    TCP FLOW CONTROL                         │
│                                                             │
│  Application          Kernel              Network          │
│     Layer            Buffers               Layer           │
│                                                             │
│  CLIENT SIDE:                                              │
│  ┌──────┐          ┌─────────┐         ┌─────────┐       │
│  │write()│ ──────→ │ Send-Q  │ ──────→ │ TCP/IP  │ ───→  │
│  └──────┘          │(64KB)   │         │ Stack   │       │
│     ↑              └─────────┘         └─────────┘       │
│     │                   ↑                    ↑            │
│     │                   │                    │            │
│     └───── BLOCK ───────┴──── Window=0 ─────┘            │
│                                                             │
│                                                             │
│  SERVER SIDE:                                              │
│  ┌──────┐          ┌─────────┐         ┌─────────┐       │
│  │read()│ ←────── │ Recv-Q  │ ←────── │ TCP/IP  │ ←───  │
│  └──────┘          │(87KB)   │         │ Stack   │       │
│     ↓              └─────────┘         └─────────┘       │
│     │                   ↓                    │            │
│     │                  FULL                  │            │
│     │                   │                    │            │
│     └──── read() ───────┴── Window=0 ───────┘            │
│          ช้า!            SEND                             │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

**Key Points:**
1. ✅ `write()` ไม่ได้ส่งข้อมูลตรงไป network - มันเขียนลง **kernel send buffer**
2. ✅ `read()` ไม่ได้อ่านจาก network - มันอ่านจาก **kernel recv buffer**  
3. ✅ TCP Flow Control ใช้ **Window Size** บอกว่ารับได้อีกกี่ bytes
4. ✅ เมื่อ Window=0 → sender ต้อง**หยุดส่ง** → `write()` **BLOCKED**
5. ✅ นี่คือเหตุผลที่ต้องใช้ **async I/O** หรือ **buffering** ใน production!
