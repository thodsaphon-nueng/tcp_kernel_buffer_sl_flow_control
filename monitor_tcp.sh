#!/bin/bash
# monitor_tcp_mac.sh - ตรวจสอบ TCP connection state และ buffer (macOS)

PORT=8080

echo "🔍 TCP Connection Monitor (macOS)"
echo "================================="
echo ""

while true; do
    clear
    echo "⏰ $(date '+%Y-%m-%d %H:%M:%S')"
    echo ""

    # แสดง TCP connections ที่ใช้ port ที่ระบุ
    echo "📡 TCP Connections (Port $PORT):"
    echo "--------------------------------"
    # ใช้ grep แบบชัดเจนกว่า ป้องกันเจอพอร์ตคล้ายกัน เช่น 80801
    netstat -anv | grep -E "[.:]$PORT[[:space:]]" | grep ESTABLISHED || echo "No connections found"
    echo ""

    # แสดง Send-Q / Recv-Q
    echo "📊 Buffer Status (Send-Q / Recv-Q):"
    echo "------------------------------------"
    netstat -anv | grep -E "[.:]$PORT[[:space:]]" | awk '{printf "Send-Q: %10s bytes | Recv-Q: %10s bytes | State: %s | Local: %s | Remote: %s\n", $7, $8, $6, $4, $5}'
    echo ""

    # แสดง TCP window และ congestion algorithm
    echo "🪟 TCP Window & Congestion Info:"
    echo "--------------------------------"
    echo "net.inet.tcp.sendspace: $(sysctl -n net.inet.tcp.sendspace)"
    echo "net.inet.tcp.recvspace: $(sysctl -n net.inet.tcp.recvspace)"
    echo "net.inet.tcp.mssdflt:   $(sysctl -n net.inet.tcp.mssdflt)"
    echo "net.inet.tcp.congctl:   $(sysctl -n net.inet.tcp.congctl)"
    echo ""

    echo "💡 คำแนะนำ:"
    echo "   - Send-Q: ข้อมูลที่รอส่งใน kernel buffer ของ sender"
    echo "   - Recv-Q: ข้อมูลที่รออ่านใน kernel buffer ของ receiver"
    echo "   - เมื่อ Recv-Q เต็ม sender จะถูกหน่วงโดย flow control"
    echo ""
    echo "Press Ctrl+C to stop monitoring"

    sleep 2
done
