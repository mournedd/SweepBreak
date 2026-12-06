//! Modal component

use ratatui::widgets::{Block, Borders, Paragraph, Wrap};
use ratatui::Frame;

pub struct Modal {
    pub title: String,
    pub body: String,
    pub errors: Vec<String>,
}

impl Modal {
    pub fn new(title: &str, body: &str, errors: &[String]) -> Self {
        Self {
            title: title.to_string(),
            body: body.to_string(),
            errors: errors.to_vec(),
        }
    }
}
