// client.rs - ส่งข้อมูล 1 GB
use std::io::Write;
use std::net::TcpStream;
use std::time::Instant;

fn main() {
    println!("🔌 Connecting to server...");
    let mut stream = TcpStream::connect("127.0.0.1:8080")
        .expect("Failed to connect to server");
    
    println!("✅ Connected!");
    println!("📤 Starting to send 1 GB of data...");
    println!();
    
    let chunk_size = 64 * 1024; // 64 KB chunks
    // let chunk_size = 500; // 500 byrte chunks
    let total_size = 1024 * 1024 * 1024u64; // 1 GB
    let chunk = vec![0u8; chunk_size];
    
    let mut sent = 0u64;
    let start = Instant::now();
    
    while sent < total_size {
        let to_send = std::cmp::min(chunk_size as u64, total_size - sent) as usize;
        
        match stream.write(&chunk[..to_send]) {
            Ok(n) => {
                sent += n as u64;
                
                println!("sent : {} | total {}", n, sent);
                
            }
            Err(e) => {
                eprintln!("❌ Error sending: {}", e);
                break;
            }
        }
    }
    
    let elapsed = start.elapsed();
    println!();
    println!("✅ Finished sending {} bytes", sent);
    println!("⏱️  Time: {:.2} seconds", elapsed.as_secs_f64());
    println!("📈 Average speed: {:.2} MB/s", 
             (sent as f64 / 1024.0 / 1024.0) / elapsed.as_secs_f64());
}