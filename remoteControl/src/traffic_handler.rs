use std::env;
use std::io::{Read, Write};
use std::net::{IpAddr, SocketAddr, TcpStream};
use std::time::Duration;

use crate::utils::input;
use crate::utils::{AppError, Data, gap};

const TIMEOUT: Duration = Duration::from_secs(5);

const RAW_FIELDS: usize = 6;
const RAW_FIELDS_WITH_START: usize = 9;
const POSITION_FIELDS: usize = 8;
const POSITION_FIELDS_WITH_START: usize = 11;

const RAW_FORMAT: &str = "base_deg axis1_deg axis2_deg steps_per_rev microstep ccw_positive \
[start_base_deg start_axis1_deg start_axis2_deg]";
const POSITION_FORMAT: &str = "radius_mm base_angle_deg height_mm l1_mm l2_mm steps_per_rev \
microstep ccw_positive [start_base_deg start_axis1_deg start_axis2_deg]";

struct HttpResponse {
    status_line: String,
    status_code: u16,
    body: String,
}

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

fn open_stream(data: &Data) -> Result<TcpStream, AppError> {
    let ip: IpAddr = data.ip.parse()?;
    let socketaddr = SocketAddr::new(ip, data.port);
    let stream = TcpStream::connect_timeout(&socketaddr, TIMEOUT)?;
    stream.set_read_timeout(Some(TIMEOUT))?;
    stream.set_write_timeout(Some(TIMEOUT))?;
    Ok(stream)
}

pub(crate) fn connect(data: &Data) -> Result<(), AppError> {
    match open_stream(data) {
        Ok(_stream) => {
            gap();
            println!("Connected to the server!");
            Ok(())
        }
        Err(err) => {
            gap();
            println!("Couldn't connect to server...");
            gap();
            Err(err)
        }
    }
}

pub(crate) fn run_get(data: &Data) -> Result<(), AppError> {
    println!("Please enter the type of information you wish to receive: status, help, or test");
    gap();

    let choice = input()?;
    let path = match choice.trim().to_ascii_lowercase().as_str() {
        "status" => "/status",
        "help" => "/help",
        "test" | "tests" => "/test",
        other => {
            return Err(AppError::InvalidValue(format!(
                "unknown information type '{other}'; expected status, help, or test"
            )));
        }
    };

    let response = request(data, "GET", path, None)?;
    print_response(response)
}

pub(crate) fn run_post(data: &Data, mode: u8) -> Result<(), AppError> {
    println!("Please enter the type of information you wish to send");
    gap();

    let (path, body) = match mode {
        1 => {
            println!("raw: {RAW_FORMAT}");
            gap();
            let line = input()?;
            ("/raw", build_raw_body(&line)?)
        }
        2 => {
            println!("ik: {POSITION_FORMAT}");
            gap();
            let line = input()?;
            ("/args", build_position_body(&line)?)
        }
        _ => return Err(AppError::InvalidRange),
    };

    let response = request(data, "POST", path, Some(&body))?;
    print_response(response)
}

fn request(
    data: &Data,
    method: &str,
    path: &str,
    body: Option<&str>,
) -> Result<HttpResponse, AppError> {
    let mut stream = open_stream(data)?;
    let ip: IpAddr = data.ip.parse()?;
    let authority = SocketAddr::new(ip, data.port);

    let mut request = format!(
        "{method} {path} HTTP/1.1\r\n\
         Host: {authority}\r\n\
         Connection: close\r\n\
         Accept: application/json\r\n"
    );

    if let Some(token) = env::var("RUSTCTL_SITE_TOKEN")
        .ok()
        .map(|token| token.trim().to_owned())
        .filter(|token| !token.is_empty())
    {
        request.push_str(&format!("Authorization: Bearer {token}\r\n"));
    }

    if let Some(body) = body {
        request.push_str("Content-Type: application/json\r\n");
        request.push_str(&format!("Content-Length: {}\r\n", body.len()));
    }

    request.push_str("\r\n");
    if let Some(body) = body {
        request.push_str(body);
    }

    stream.write_all(request.as_bytes())?;

    let mut bytes = Vec::new();
    stream.read_to_end(&mut bytes)?;
    parse_response(&String::from_utf8_lossy(&bytes))
}

fn parse_response(response: &str) -> Result<HttpResponse, AppError> {
    let (headers, body) = response.split_once("\r\n\r\n").ok_or_else(|| {
        AppError::InvalidValue("malformed HTTP response: missing header terminator".to_owned())
    })?;
    let status_line = headers
        .lines()
        .next()
        .filter(|line| !line.is_empty())
        .ok_or_else(|| {
            AppError::InvalidValue("malformed HTTP response: missing status line".to_owned())
        })?;
    let status_code = status_line
        .split_whitespace()
        .nth(1)
        .and_then(|code| code.parse::<u16>().ok())
        .ok_or_else(|| {
            AppError::InvalidValue(format!("malformed HTTP status line: {status_line}"))
        })?;

    Ok(HttpResponse {
        status_line: status_line.to_owned(),
        status_code,
        body: body.to_owned(),
    })
}

fn print_response(response: HttpResponse) -> Result<(), AppError> {
    gap();
    println!("{}", response.status_line);
    gap();
    println!("{}", response.body);

    if !(200..300).contains(&response.status_code) {
        return Err(AppError::InvalidValue(format!(
            "server returned {}",
            response.status_line
        )));
    }

    Ok(())
}

fn build_raw_body(line: &str) -> Result<String, AppError> {
    let fields = split_fields(line, RAW_FIELDS, RAW_FIELDS_WITH_START, "raw")?;
    let steps_per_rev = count(fields[3], "steps_per_rev")?;
    let microstep = count(fields[4], "microstep")?;
    validate_motor_settings(steps_per_rev, microstep)?;

    let mut body = format!(
        "{{\"base_deg\":{},\"axis1_deg\":{},\"axis2_deg\":{},\
         \"steps_per_rev\":{steps_per_rev},\"microstep\":{microstep},\"ccw_positive\":{}",
        number(fields[0], "base_deg")?,
        number(fields[1], "axis1_deg")?,
        number(fields[2], "axis2_deg")?,
        direction(fields[5], "ccw_positive")?,
    );
    body.push_str(&start_position_json(&fields, RAW_FIELDS)?);
    body.push('}');

    Ok(body)
}

fn build_position_body(line: &str) -> Result<String, AppError> {
    let fields = split_fields(line, POSITION_FIELDS, POSITION_FIELDS_WITH_START, "ik")?;
    let steps_per_rev = count(fields[5], "steps_per_rev")?;
    let microstep = count(fields[6], "microstep")?;
    validate_motor_settings(steps_per_rev, microstep)?;

    let mut body = format!(
        "{{\"radius_mm\":{},\"base_angle_deg\":{},\"height_mm\":{},\
         \"l1_mm\":{},\"l2_mm\":{},\"steps_per_rev\":{steps_per_rev},\
         \"microstep\":{microstep},\"ccw_positive\":{}",
        number(fields[0], "radius_mm")?,
        number(fields[1], "base_angle_deg")?,
        number(fields[2], "height_mm")?,
        number(fields[3], "l1_mm")?,
        number(fields[4], "l2_mm")?,
        direction(fields[7], "ccw_positive")?,
    );
    body.push_str(&start_position_json(&fields, POSITION_FIELDS)?);
    body.push('}');

    Ok(body)
}

fn split_fields<'a>(
    line: &'a str,
    required: usize,
    with_start: usize,
    name: &str,
) -> Result<Vec<&'a str>, AppError> {
    let fields: Vec<&str> = line.split_whitespace().collect();
    if fields.len() != required && fields.len() != with_start {
        return Err(AppError::InvalidValue(format!(
            "expected {required} or {with_start} values for {name}, got {}",
            fields.len()
        )));
    }

    Ok(fields)
}

fn start_position_json(fields: &[&str], offset: usize) -> Result<String, AppError> {
    if fields.len() == offset {
        return Ok(String::new());
    }

    Ok(format!(
        ",\"start_base_deg\":{},\"start_axis1_deg\":{},\"start_axis2_deg\":{}",
        number(fields[offset], "start_base_deg")?,
        number(fields[offset + 1], "start_axis1_deg")?,
        number(fields[offset + 2], "start_axis2_deg")?,
    ))
}

fn number(value: &str, field: &str) -> Result<String, AppError> {
    let parsed: f64 = value
        .parse()
        .map_err(|_| AppError::InvalidValue(format!("{field} must be a number, got {value:?}")))?;
    if !parsed.is_finite() {
        return Err(AppError::InvalidValue(format!(
            "{field} must be finite, got {value:?}"
        )));
    }

    Ok(format!("{parsed}"))
}

fn count(value: &str, field: &str) -> Result<u64, AppError> {
    value.parse().map_err(|_| {
        AppError::InvalidValue(format!(
            "{field} must be a non-negative integer, got {value:?}"
        ))
    })
}

fn direction(value: &str, field: &str) -> Result<&'static str, AppError> {
    match value.to_ascii_lowercase().as_str() {
        "0" | "false" => Ok("false"),
        "1" | "true" => Ok("true"),
        _ => Err(AppError::InvalidValue(format!(
            "{field} must be 0/1 or true/false, got {value:?}"
        ))),
    }
}

fn validate_motor_settings(steps_per_rev: u64, microstep: u64) -> Result<(), AppError> {
    if steps_per_rev == 0 {
        return Err(AppError::InvalidValue(
            "steps_per_rev must be positive".to_owned(),
        ));
    }
    if !matches!(microstep, 1 | 2 | 4 | 8 | 16) {
        return Err(AppError::InvalidValue(
            "microstep must be one of 1, 2, 4, 8, or 16".to_owned(),
        ));
    }

    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn raw_body_matches_api_format() {
        assert_eq!(
            build_raw_body("0 25 30 200 16 true").unwrap(),
            "{\"base_deg\":0,\"axis1_deg\":25,\"axis2_deg\":30,\"steps_per_rev\":200,\
             \"microstep\":16,\"ccw_positive\":true}"
        );
    }

    #[test]
    fn position_body_accepts_start_position() {
        assert_eq!(
            build_position_body("100 0 50 200 200 200 16 1 0 10 20").unwrap(),
            "{\"radius_mm\":100,\"base_angle_deg\":0,\"height_mm\":50,\"l1_mm\":200,\
             \"l2_mm\":200,\"steps_per_rev\":200,\"microstep\":16,\"ccw_positive\":true,\
             \"start_base_deg\":0,\"start_axis1_deg\":10,\"start_axis2_deg\":20}"
        );
    }

    #[test]
    fn rejects_invalid_microstep() {
        assert!(build_raw_body("0 25 30 200 3 true").is_err());
    }

    #[test]
    fn rejects_non_finite_number() {
        assert!(build_raw_body("NaN 25 30 200 16 true").is_err());
    }

    #[test]
    fn parses_http_response() {
        let response = parse_response("HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\n{}")
            .expect("response should parse");

        assert_eq!(response.status_code, 200);
        assert_eq!(response.body, "{}");
    }
}
