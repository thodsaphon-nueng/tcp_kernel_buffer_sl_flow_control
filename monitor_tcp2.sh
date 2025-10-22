#!/bin/bash
# monitor_tcp_macos.sh - TCP Monitor for macOS

echo "🔍 TCP Connection Monitor (macOS version)"
echo "=========================================="
echo ""

# อ่าน buffer size limits (macOS)
RMEM_MAX=$(sysctl -n net.inet.tcp.recvspace 2>/dev/null || echo "65536")
WMEM_MAX=$(sysctl -n net.inet.tcp.sendspace 2>/dev/null || echo "65536")
SOCKBUF_MAX=$(sysctl -n kern.ipc.maxsockbuf 2>/dev/null || echo "8388608")

while true; do
    clear
    echo "⏰ $(date '+%Y-%m-%d %H:%M:%S')"
    echo ""
    
    # แสดง TCP connections ที่ใช้ port 8080
    echo "📡 TCP Connections (Port 8080):"
    echo "--------------------------------"
    netstat -an -p tcp 2>/dev/null | grep "\.8080 " || echo "No connections found"
    echo ""
    
    # แสดง Send-Q และ Recv-Q
    echo "📊 Buffer Status (Send-Q / Recv-Q):"
    echo "------------------------------------"
    netstat -an -p tcp 2>/dev/null | grep "\.8080 " | while read -r proto recv_q send_q local foreign state rest; do
        # คำนวณ %
        SEND_PCT="0.0"
        RECV_PCT="0.0"
        if command -v bc >/dev/null 2>&1; then
            SEND_PCT=$(echo "scale=1; ($send_q / $WMEM_MAX) * 100" | bc 2>/dev/null || echo "0.0")
            RECV_PCT=$(echo "scale=1; ($recv_q / $RMEM_MAX) * 100" | bc 2>/dev/null || echo "0.0")
        fi
        
        printf "Send-Q: %10s / %10s bytes (%6s%%) | Recv-Q: %10s / %10s bytes (%6s%%) | State: %s\n" \
               "$send_q" "$WMEM_MAX" "$SEND_PCT" "$recv_q" "$RMEM_MAX" "$RECV_PCT" "$state"
    done
    
    # ถ้าไม่มี connection ให้แสดงข้อความ
    if ! netstat -an -p tcp 2>/dev/null | grep -q "\.8080 "; then
        echo "No active connections on port 8080"
    fi
    echo ""
    
    # แสดง buffer bar graphs
    echo "📊 Visual Buffer Usage:"
    echo "------------------------"
    netstat -an -p tcp 2>/dev/null | grep "\.8080 " | while read -r proto recv_q send_q local foreign state rest; do
        # สร้าง progress bar (50 chars max)
        SEND_BARS=0
        RECV_BARS=0
        
        if command -v bc >/dev/null 2>&1; then
            SEND_BARS=$(echo "scale=0; ($send_q / $WMEM_MAX) * 50" | bc 2>/dev/null || echo "0")
            RECV_BARS=$(echo "scale=0; ($recv_q / $RMEM_MAX) * 50" | bc 2>/dev/null || echo "0")
        fi
        
        # ป้องกันค่าติดลบหรือเกิน 50
        [ "$SEND_BARS" -lt 0 ] 2>/dev/null && SEND_BARS=0
        [ "$SEND_BARS" -gt 50 ] 2>/dev/null && SEND_BARS=50
        [ "$RECV_BARS" -lt 0 ] 2>/dev/null && RECV_BARS=0
        [ "$RECV_BARS" -gt 50 ] 2>/dev/null && RECV_BARS=50
        
        # สร้าง bar (macOS compatible)
        SEND_BAR=""
        RECV_BAR=""
        for ((i=0; i<SEND_BARS; i++)); do SEND_BAR="${SEND_BAR}█"; done
        for ((i=0; i<RECV_BARS; i++)); do RECV_BAR="${RECV_BAR}█"; done
        
        printf "Send [%-50s] %s bytes\n" "$SEND_BAR" "$send_q"
        printf "Recv [%-50s] %s bytes\n" "$RECV_BAR" "$recv_q"
    done
    echo ""
    
    # แสดง TCP statistics (macOS)
    echo "📈 TCP Statistics:"
    echo "------------------"
    netstat -s -p tcp 2>/dev/null | grep -E "packets sent|packets received|connections established" | head -5
    echo ""
    
    # แสดง buffer configuration (macOS specific)
    echo "⚙️  macOS TCP Buffer Configuration:"
    echo "------------------------------------"
    echo "TCP Receive Space:  $(sysctl -n net.inet.tcp.recvspace 2>/dev/null || echo 'N/A') bytes"
    echo "TCP Send Space:     $(sysctl -n net.inet.tcp.sendspace 2>/dev/null || echo 'N/A') bytes"
    echo "Max Socket Buffer:  $(sysctl -n kern.ipc.maxsockbuf 2>/dev/null || echo 'N/A') bytes"
    echo "TCP Window Scaling: $(sysctl -n net.inet.tcp.rfc1323 2>/dev/null || echo 'N/A') (1=enabled)"
    echo ""
    
    # แสดง process ที่ใช้ port 8080
    echo "🔍 Process using port 8080:"
    echo "----------------------------"
    lsof -i tcp:8080 2>/dev/null || echo "No process found (may need sudo for full info)"
    echo ""
    
    # แสดง connection details
    echo "🔗 Active Connections on port 8080:"
    echo "------------------------------------"
    netstat -an -p tcp 2>/dev/null | grep "\.8080 " | awk '{
        printf "%-6s | Recv-Q: %-8s | Send-Q: %-8s | Local: %-22s | Remote: %-22s | State: %s\n", 
        $1, $2, $3, $4, $5, $6
    }' || echo "No active connections"
    echo ""
    
    # Summary
    ESTABLISHED=$(netstat -an -p tcp 2>/dev/null | grep ESTABLISHED | wc -l | tr -d ' ')
    LISTEN=$(netstat -an -p tcp 2>/dev/null | grep LISTEN | wc -l | tr -d ' ')
    echo "📊 Summary: $ESTABLISHED ESTABLISHED, $LISTEN LISTEN connections"
    echo ""
    
    echo "💡 คำแนะนำ:"
    echo "   - Send-Q: ข้อมูลที่รอส่งใน kernel buffer ของ sender"
    echo "   - Recv-Q: ข้อมูลที่รออ่านใน kernel buffer ของ receiver"
    echo "   - เมื่อ buffer เต็ม sender จะถูก block (flow control)"
    echo "   - macOS: ใช้ netstat (ไม่มี ss command)"
    echo "   - ใช้ 'sudo ./monitor_tcp_macos.sh' เพื่อดูข้อมูล process"
    echo ""
    echo "🎯 Useful Commands:"
    echo "   - netstat -an -p tcp | grep 8080    : ดู connection"
    echo "   - lsof -i tcp:8080                   : ดู process"
    echo "   - sysctl net.inet.tcp                : ดู TCP settings"
    echo ""
    echo "Press Ctrl+C to stop monitoring"
    
    sleep 2
done