//! Utility functions

use std::error::Error;
use std::fmt;

pub type Result<T> = std::result::Result<T, AppError>;

#[derive(Debug)]
pub enum AppError {
    NetworkError(String),
    IOError(std::io::Error),
    JsonError(serde_json::Error),
    ContractError(String),
    WalletError(String),
    ApiError(String),
}

impl fmt::Display for AppError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            AppError::NetworkError(msg) => write!(f, "Network Error: {}", msg),
            AppError::IOError(e) => write!(f, "IO Error: {}", e),
            AppError::JsonError(e) => write!(f, "JSON Error: {}", e),
            AppError::ContractError(msg) => write!(f, "Contract Error: {}", msg),
            AppError::WalletError(msg) => write!(f, "Wallet Error: {}", msg),
            AppError::ApiError(msg) => write!(f, "API Error: {}", msg),
        }
    }
}

impl Error for AppError {}

impl From<std::io::Error> for AppError {
    fn from(e: std::io::Error) -> Self {
        AppError::IOError(e)
    }
}

impl From<serde_json::Error> for AppError {
    fn from(e: serde_json::Error) -> Self {
        AppError::JsonError(e)
    }
}

// Address utilities
pub fn format_address(address: &str) -> String {
    if address.len() < 10 {
        return address.to_string();
    }
    format!("{}...{}", &address[0..6], &address[address.len()-4..])
}

pub fn is_valid_address(address: &str) -> bool {
    if !address.starts_with("0x") && !address.starts_with("0X") {
        return false;
    }
    address.len() == 42 && address[2..].chars().all(|c| c.is_ascii_hexdigit())
}

// Number formatting
pub fn format_ether(value: u128, decimals: u8) -> String {
    let divisor = 10u128.pow(decimals as u32);
    let integer = value / divisor;
    let fractional = value % divisor;
    
    if fractional == 0 {
        format!("{}.0000", integer)
    } else {
        let frac_str = format!("{:0>4}", fractional);
        format!("{}.{}", integer, &frac_str[..4])
    }
}

pub fn format_gas(gas: u64) -> String {
    if gas < 1000 {
        format!("{} gas", gas)
    } else if gas < 1000000 {
        format!("{}k gas", gas / 1000)
    } else {
        format!("{}M gas", gas / 1000000)
    }
}

// Timestamp utilities
pub fn format_timestamp(timestamp: u64) -> String {
    let seconds = timestamp % 60;
    let minutes = (timestamp / 60) % 60;
    let hours = (timestamp / 3600) % 24;
    let days = timestamp / 86400;
    
    if days > 0 {
        format!("{}d {}h {}m {}s", days, hours, minutes, seconds)
    } else if hours > 0 {
        format!("{}h {}m {}s", hours, minutes, seconds)
    } else if minutes > 0 {
        format!("{}m {}s", minutes, seconds)
    } else {
        format!("{}s", seconds)
    }
}

// Progress bar
pub fn render_progress(current: usize, total: usize) -> String {
    if total == 0 {
        return "0%".to_string();
    }
    
    let percentage = (current * 100) / total;
    let filled = (current * 20) / total;
    let empty = 20 - filled;
    
    let filled_str = "█".repeat(filled);
    let empty_str = "░".repeat(empty);
    
    format!("[{}{}] {}%", filled_str, empty_str, percentage)
}

// Menu rendering
pub fn render_menu_item(selected: bool, text: &str) -> String {
    if selected {
        format!("> {}", text)
    } else {
        format!("  {}", text)
    }
}
