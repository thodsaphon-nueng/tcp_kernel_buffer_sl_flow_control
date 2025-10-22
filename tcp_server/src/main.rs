use std::io::Read;
use std::net::{TcpListener, TcpStream};
use std::thread;
use std::time::Duration;

fn handle_client(mut stream: TcpStream) {
    println!("✅ Client connected: {}", stream.peer_addr().unwrap());
    
    let mut buffer = [0u8; 500]; // อ่านทีละ 500 bytes เท่านั้น
    let mut total_read = 0u64;
    
    loop {
        match stream.read(&mut buffer) {
            Ok(0) => {
                println!("🏁 Connection closed. Total received: {} bytes", total_read);
                break;
            }
            Ok(n) => {
                total_read += n as u64;
                println!("📥 Read {} bytes (total: {} bytes)", n, total_read);
                
                // Sleep 10 นาที เพื่อให้ kernel buffer เต็ม!
                println!("😴 Sleeping for 10 minutes...");
                thread::sleep(Duration::from_secs(600));
            }
            Err(e) => {
                eprintln!("❌ Error reading: {}", e);
                break;
            }
        }
    }
}

fn main() {
    let listener = TcpListener::bind("127.0.0.1:8080")
        .expect("Failed to bind to port 8080");
    
    println!("🚀 TCP Server listening on 127.0.0.1:8080");
    println!("📝 Will read 500 bytes then sleep 10 minutes each time");
    println!();
    
    for stream in listener.incoming() {
        match stream {
            Ok(stream) => {
                thread::spawn(move || {
                    handle_client(stream);
                });
            }
            Err(e) => {
                eprintln!("❌ Error accepting connection: {}", e);
            }
        }
    }
}