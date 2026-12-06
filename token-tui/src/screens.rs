//! Screen definitions

use ratatui::widgets::List;

pub enum ScreenType {
    Splash,
    Main,
    Balance,
    Transfer,
    Claim,
    Contract,
    EIP7702,
    Settings,
    Help,
}

pub struct Screen {
    pub screen_type: ScreenType,
}

impl Screen {
    pub fn new(screen_type: ScreenType) -> Self {
        Self { screen_type }
    }
    
    pub fn get_title(&self) -> &str {
        match self.screen_type {
            ScreenType::Splash => "Token Operations TUI",
            ScreenType::Main => "Main Menu",
            ScreenType::Balance => "Token Balance",
            ScreenType::Transfer => "Transfer Tokens",
            ScreenType::Claim => "Claim Tokens",
            ScreenType::Contract => "Contract Interaction",
            ScreenType::EIP7702 => "EIP-7702 Operations",
            ScreenType::Settings => "Settings",
            ScreenType::Help => "Help",
        }
    }
}

pub fn create_main_menu() -> Vec<(&'static str, &'static str)> {
    vec![
        ("B", "Balance - View token balances"),
        ("T", "Transfer - Send tokens"),
        ("C", "Claim - Claim tokens"),
        ("I", "Contract - Interact with contracts"),
        ("E", "EIP-7702 - Account abstraction"),
        ("S", "Settings - Configure options"),
        ("H", "Help - Display help"),
        ("Q", "Quit - Exit application"),
    ]
}

pub fn create_transfer_menu() -> Vec<(&'static str, &'static str)> {
    vec![
        ("N", "Native - Transfer network token"),
        ("B", "BEP20 - Transfer BEP20 tokens"),
        ("E", "ERC20 - Transfer ERC20 tokens"),
        ("S", "Sponsor - Sponsor-paid transfer"),
        ("R", "Return to main menu"),
    ]
}

pub fn create_claim_menu() -> Vec<(&'static str, &'static str)> {
    vec![
        ("A", "AirDrop - Claim airdrop tokens"),
        ("V", "Vesting - Claim vested tokens"),
        ("R", "Reward - Claim reward tokens"),
        ("T", "Transfer - Claim and transfer"),
        ("W", "Without Transfer - Store claim state"),
        ("B", "Batch - Process multiple claims"),
        ("R", "Return to main menu"),
    ]
}
