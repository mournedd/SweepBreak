//! Main event loop and drawing logic

use crate::app::App;
use crate::screens::ScreenType;
use crate::theme::Theme;
use ratatui::layout::{Layout, Constraint, Direction};
use ratatui::widgets::{Block, Borders, Paragraph, Wrap, List, ListItem};
use ratatui::Frame;

pub fn draw_ui(frame: &mut Frame, app: &mut App) {
    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([Constraint::Length(3), Constraint::Min(0), Constraint::Length(3)].as_ref())
        .split(frame.size());
    
    draw_header(frame, chunks[0], app);
    draw_content(frame, chunks[1], app);
    draw_footer(frame, chunks[2], app);
}

fn draw_header(frame: &mut Frame, area: ratatui::layout::Rect, app: &App) {
    let title = format!(" token-tui | {} | {}", app.network, app.provider_url);
    let title_paragraph = Paragraph::new(title).style(ratatui::style::Style::default());
    frame.render_widget(title_paragraph, area);
}

fn draw_content(frame: &mut Frame, area: ratatui::layout::Rect, app: &App) {
    match &app.screen.screen_type {
        ScreenType::Splash => draw_splash(frame, area, app),
        ScreenType::Main => draw_main(frame, area),
        ScreenType::Balance => draw_balance(frame, area, app),
        ScreenType::Transfer => draw_transfer(frame, area),
        ScreenType::Claim => draw_claim(frame, area),
        ScreenType::Contract => draw_contract(frame, area),
        ScreenType::EIP7702 => draw_eip7702(frame, area),
        ScreenType::Settings => draw_settings(frame, area, app),
        ScreenType::Help => draw_help(frame, area),
    }
}

fn draw_splash(frame: &mut Frame, area: ratatui::layout::Rect, _app: &App) {
    let title = r"
 ______  _____  _____  _____  _____ 
|  __ \|  __ \|  __ \|  __ \|  __ \
| |__) | |__) | |__) | |__) | |__) |
|  _  /|  ___/|  _  /|  _  /|  _  /
| | \ \| |    | | \ \| | \ \| | \ \
|_|  \_\_|    |_|  \_\_|  \_\_|  \_\
";
    let version = "v0.1.0";
    let subtitle = "Multi-chain Token Operations TUI";
    let welcome = format!("\n{}\n\n{}\n{}\n", title, subtitle, version);
    let welcome_paragraph = Paragraph::new(welcome);
    let instructions = "Press any key to continue...";
    let instructions_paragraph = Paragraph::new(instructions);
    
    let layout = Layout::default()
        .direction(Direction::Vertical)
        .constraints([Constraint::Min(0), Constraint::Length(1)].as_ref())
        .split(area);
    
    frame.render_widget(welcome_paragraph, layout[0]);
    frame.render_widget(instructions_paragraph, layout[1]);
}

fn draw_main(frame: &mut Frame, area: ratatui::layout::Rect) {
    let menu_items = vec![
        ("B", "Balance - View token balances"),
        ("T", "Transfer - Send tokens"),
        ("C", "Claim - Claim tokens"),
        ("I", "Contract - Interact with contracts"),
        ("E", "EIP-7702 - Account abstraction"),
        ("S", "Settings - Configure options"),
        ("H", "Help - Display help"),
        ("Q", "Quit - Exit application"),
    ];
    
    let items: Vec<ListItem> = menu_items.iter()
        .enumerate()
        .map(|(i, &(key, desc))| {
            let text = format!("[{}] {}", key, desc);
            ListItem::new(text)
        })
        .collect();
    
    let list = List::new(items)
        .block(Block::default().title("Main Menu").borders(Borders::ALL));
    
    frame.render_widget(list, area);
}

fn draw_balance(frame: &mut Frame, area: ratatui::layout::Rect, app: &App) {
    let mut rows = Vec::new();
    for (token, balance) in &app.balance {
        rows.push(vec![token.clone(), format_ether(*balance, 18)]);
    }
    
    let table = ratatui::widgets::Table::new(
        rows.iter().map(|r| ratatui::widgets::Row::new(r.iter().map(|c| c.to_string()))),
        [Constraint::Length(30), Constraint::Length(20)],
    )
    .header(ratatui::widgets::Row::new(["Token", "Balance"]))
    .block(Block::default().title("Token Balances").borders(Borders::ALL));
    
    frame.render_widget(table, area);
}

fn draw_transfer(frame: &mut Frame, area: ratatui::layout::Rect) {
    let menu_items = vec![
        ("N", "Native - Transfer network token"),
        ("B", "BEP20 - Transfer BEP20 tokens"),
        ("E", "ERC20 - Transfer ERC20 tokens"),
        ("S", "Sponsor - Sponsor-paid transfer"),
        ("R", "Return to main menu"),
    ];
    
    let items: Vec<ListItem> = menu_items.iter()
        .enumerate()
        .map(|(i, &(key, desc))| {
            let text = format!("[{}] {}", key, desc);
            ListItem::new(text)
        })
        .collect();
    
    let list = List::new(items)
        .block(Block::default().title("Transfer Options").borders(Borders::ALL));
    
    frame.render_widget(list, area);
}

fn draw_claim(frame: &mut Frame, area: ratatui::layout::Rect) {
    let menu_items = vec![
        ("A", "AirDrop - Claim airdrop tokens"),
        ("V", "Vesting - Claim vested tokens"),
        ("R", "Reward - Claim reward tokens"),
        ("T", "Transfer - Claim and transfer"),
        ("W", "Without Transfer - Store claim state"),
        ("B", "Batch - Process multiple claims"),
        ("R", "Return to main menu"),
    ];
    
    let items: Vec<ListItem> = menu_items.iter()
        .enumerate()
        .map(|(i, &(key, desc))| {
            let text = format!("[{}] {}", key, desc);
            ListItem::new(text)
        })
        .collect();
    
    let list = List::new(items)
        .block(Block::default().title("Claim Options").borders(Borders::ALL));
    
    frame.render_widget(list, area);
}

fn draw_contract(frame: &mut Frame, area: ratatui::layout::Rect) {
    let text = Paragraph::new("Contract Interaction Mode")
        .block(Block::default().title("Contract Interaction").borders(Borders::ALL));
    
    frame.render_widget(text, area);
}

fn draw_eip7702(frame: &mut Frame, area: ratatui::layout::Rect) {
    let text = Paragraph::new("EIP-7702 Account Abstraction")
        .block(Block::default().title("EIP-7702 Operations").borders(Borders::ALL));
    
    frame.render_widget(text, area);
}

fn draw_settings(frame: &mut Frame, area: ratatui::layout::Rect, app: &App) {
    let not_set = "Not set".to_string();
    let account_str = app.account.as_ref().unwrap_or(&not_set);
    let chain_id_str = format!("{}", app.chain_id.unwrap_or(0));
    let gas_price_str = format!("{} gwei", app.gas_price.unwrap_or(0));
    let settings = vec![
        ("Network", &app.network),
        ("Provider", &app.provider_url),
        ("Gas Station", &app.gas_station_url),
        ("Account", &account_str),
        ("Chain ID", &chain_id_str),
        ("Gas Price", &gas_price_str),
    ];
    
    let items: Vec<ListItem> = settings.iter()
        .map(|(k, v)| {
            let text = format!("{}: {}", k, v);
            ListItem::new(text)
        })
        .collect();
    
    let list = List::new(items)
        .block(Block::default().title("Settings").borders(Borders::ALL));
    
    frame.render_widget(list, area);
}

fn draw_help(frame: &mut Frame, area: ratatui::layout::Rect) {
    let help_text = r"
Help - Key Bindings

Navigation:
  Arrow Keys / HJKL - Move selection
  Enter - Confirm action
  Backspace - Remove character
  Esc - Return to previous menu

Main Menu:
  B - Balance
  T - Transfer
  C - Claim
  I - Contract
  E - EIP-7702
  S - Settings
  H - Help
  Q - Quit

Press any key to return
";
    
    let text = Paragraph::new(help_text)
        .wrap(Wrap { trim: true })
        .block(Block::default().title("Help").borders(Borders::ALL));
    
    frame.render_widget(text, area);
}

fn draw_footer(frame: &mut Frame, area: ratatui::layout::Rect, app: &App) {
    let status = format!(" Status: {} ", app.status_bar);
    let status_paragraph = Paragraph::new(status);
    
    let keys = " Q: Quit | H: Help ";
    let keys_paragraph = Paragraph::new(keys);
    
    let layout = Layout::default()
        .direction(Direction::Horizontal)
        .constraints([Constraint::Length(30), Constraint::Min(0)].as_ref())
        .split(area);
    
    frame.render_widget(status_paragraph, layout[0]);
    frame.render_widget(keys_paragraph, layout[1]);
}

fn format_ether(value: u128, decimals: u8) -> String {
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
