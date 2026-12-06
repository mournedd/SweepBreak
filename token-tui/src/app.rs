//! Application state and event handling

use std::collections::HashMap;

pub struct App {
    pub screen: crate::screens::Screen,
    pub theme: crate::theme::Theme,
    pub network: String,
    pub provider_url: String,
    pub private_key: Option<String>,
    pub gas_station_url: String,
    pub verbose: bool,
    pub account: Option<String>,
    pub chain_id: Option<u64>,
    pub gas_price: Option<u64>,
    pub balance: HashMap<String, u128>,
    pub help_visible: bool,
    pub status_bar: String,
}

impl App {
    pub fn new(
        provider_url: &str,
        private_key: Option<String>,
        _abi_path: Option<String>,
        gas_station_url: &str,
        verbose: bool,
    ) -> Self {
        Self {
            screen: crate::screens::Screen::new(crate::screens::ScreenType::Splash),
            theme: crate::theme::Theme::default(),
            network: "unknown".to_string(),
            provider_url: provider_url.to_string(),
            private_key,
            gas_station_url: gas_station_url.to_string(),
            verbose,
            account: None,
            chain_id: None,
            gas_price: None,
            balance: HashMap::new(),
            help_visible: false,
            status_bar: "Ready".to_string(),
        }
    }
    
    pub fn set_network(&mut self, network: &str) {
        self.network = network.to_string();
    }
    
    pub fn set_provider(&mut self, url: &str) {
        self.provider_url = url.to_string();
    }
    
    pub fn set_account(&mut self, account: &str) {
        self.account = Some(account.to_string());
    }
    
    pub fn set_chain_id(&mut self, chain_id: u64) {
        self.chain_id = Some(chain_id);
    }
    
    pub fn set_gas_price(&mut self, gas_price: u64) {
        self.gas_price = Some(gas_price);
    }
    
    pub fn set_balance(&mut self, token: &str, balance: u128) {
        self.balance.insert(token.to_string(), balance);
    }
    
    pub fn toggle_help(&mut self) {
        self.help_visible = !self.help_visible;
    }
    
    pub fn update_status(&mut self, message: &str) {
        self.status_bar = message.to_string();
    }
}