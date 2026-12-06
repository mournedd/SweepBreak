//! Theme definitions for the TUI

use ratatui::style::{Color, Style, Modifier};

pub struct Theme {
    pub primary: Color,
    pub secondary: Color,
    pub accent: Color,
    pub background: Color,
    pub text: Color,
    pub error: Color,
    pub success: Color,
    pub warning: Color,
    pub disabled: Color,
    pub active: Modifier,
}

impl Theme {
    pub fn light() -> Self {
        Self {
            primary: Color::White,
            secondary: Color::LightBlue,
            accent: Color::Cyan,
            background: Color::Black,
            text: Color::White,
            error: Color::Red,
            success: Color::Green,
            warning: Color::Yellow,
            disabled: Color::Gray,
            active: Modifier::BOLD,
        }
    }
    
    pub fn dark() -> Self {
        Self::light()
    }
    
    pub fn default() -> Self {
        Self::dark()
    }
    
    pub fn get_primary_style(&self) -> Style {
        Style::default()
            .fg(self.primary)
            .add_modifier(self.active)
    }
    
    pub fn get_secondary_style(&self) -> Style {
        Style::default()
            .fg(self.secondary)
    }
    
    pub fn get_accent_style(&self) -> Style {
        Style::default()
            .fg(self.accent)
    }
    
    pub fn get_error_style(&self) -> Style {
        Style::default()
            .fg(self.error)
            .add_modifier(self.active)
    }
    
    pub fn get_success_style(&self) -> Style {
        Style::default()
            .fg(self.success)
            .add_modifier(self.active)
    }
    
    pub fn get_warning_style(&self) -> Style {
        Style::default()
            .fg(self.warning)
            .add_modifier(self.active)
    }
}

impl Default for Theme {
    fn default() -> Self {
        Self::dark()
    }
}
