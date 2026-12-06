//! Token Operations TUI - A multi-chain token management tool
//! Supports BEP20, EIP-7702, Native transfers, Claims, and Sponsor-paid transactions

mod app;
mod components;
mod screens;
mod theme;
mod utils;

use std::env;
use clap::Parser;
use tokio::runtime::Runtime;

#[derive(Parser, Debug)]
#[command(name = "sweepbreak")]
#[command(about = "SweepBreak - Multi-chain Token Rescue TUI")]
#[command(author = "SweepBreak Team")]
struct Args {
    /// Network to connect to (ethereum, bsc, polygon, arbitrum, optimism)
    #[arg(short, long, default_value = "bsc")]
    network: String,

    /// Wallet private key (optional, will prompt if not provided)
    #[arg(short, long)]
    private_key: Option<String>,

    /// Enable debug logging
    #[arg(short, long)]
    verbose: bool,
}

fn main() {
    let args = Args::parse();

    let rt = Runtime::new().expect("Failed to create Tokio runtime");

    rt.block_on(run_app(args)).expect("Failed to run app");
}

fn print_sweepbreak_logo() {
    let logo = r#"
   __  __       _   _           _      _   _ 
  |  \/  |     | | | |         | |    | | | |
  | \  / | __ _| |_| |__  _   _| | ___| |_| |
  | |\/| |/ _` | __| '_ \| | | | |/ _ \ __  |
  | |  | | (_| | |_| | | | |_| | |  __/ |_| |
  |_|  |_|\__,_|\__|_| |_|\__,_|_|\___|\__  |
                                         __/ |
                                        |___/ 
   [ BSC / EIP-7702 Rescue ]
"#;
    println!("{}", logo);
}

async fn run_app(args: Args) -> Result<(), Box<dyn std::error::Error>> {
    if args.verbose {
        env::set_var("RUST_LOG", "debug");
    }
    
    let network = args.network.to_lowercase();
    let provider_url = get_provider_url(&network);
    
    print_sweepbreak_logo();
    println!("Network: {}", network);
    println!("Provider: {}", provider_url);
    println!("\nUse arrow keys to navigate | Enter to confirm | q to quit\n");
    
    Ok(())
}

fn get_provider_url(network: &str) -> String {
    match network {
        "ethereum" | "eth" => env::var("ETH_RPC_URL").unwrap_or_else(|_| "https://eth.llamarpc.com".to_string()),
        "bsc" | "binance" => env::var("BSC_RPC_URL").unwrap_or_else(|_| "https://bscrpc.com".to_string()),
        "polygon" => env::var("POLYGON_RPC_URL").unwrap_or_else(|_| "https://polygon.llamarpc.com".to_string()),
        "arbitrum" => env::var("ARBITRUM_RPC_URL").unwrap_or_else(|_| "https://arbitrum.llamarpc.com".to_string()),
        "optimism" => env::var("OPTIMISM_RPC_URL").unwrap_or_else(|_| "https://optimism.llamarpc.com".to_string()),
        _ => network.to_string(),
    }
}
