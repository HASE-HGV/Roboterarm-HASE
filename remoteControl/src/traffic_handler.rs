use std::net::TcpStream;
use std::net::IpAddr;
use std::net::SocketAddr;
use std::time::Duration;

use crate::utils::{AppError, Data, gap};

pub(crate) fn configure_connection(ip: &str, mode: u8) -> Result<(), AppError> {
    let ip: IpAddr = ip.trim().parse()?;
    let mode_name = match mode {
        1 => "raw",
        2 => "inverse Kinematics (ik)",
        _ => return Err(AppError::InvalidRange),
    };

    println!("ip: {ip}, mode: {mode_name}");
    Ok(())
}

pub(crate) fn connect(data: &Data) -> Result<(), AppError> {
    let ip: IpAddr = data.ip.parse()?;
    let port = data.port;
    let socketaddr = SocketAddr::new(ip, port);
    let timeout = Duration::new(5, 0);

    match TcpStream::connect_timeout(&socketaddr, timeout) {
        Ok(_stream) => {
            gap();
            println!("Connected to the server!");
            Ok(())
        }
        Err(err) => {
            gap();
            println!("Couldn't connect to server...");
            gap();
            Err(AppError::Io(err))
        }
    }
}

pub(crate) fn run_get() -> Result<(), AppError>{
    println!("Please enter the type of information you wish to receive");
    Ok(())
}

pub(crate) fn run_post() -> Result<(), AppError>{
    println!("Please enter the type of information you wish to send");
    Ok(())
}
