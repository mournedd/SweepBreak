//! Text component

pub struct Text {
    pub lines: Vec<String>,
    pub title: Option<String>,
}

impl Text {
    pub fn new() -> Self {
        Self {
            lines: Vec::new(),
            title: None,
        }
    }
    
    pub fn set_lines(&mut self, lines: &[&str]) {
        self.lines = lines.iter().map(|s| s.to_string()).collect();
    }
    
    pub fn set_title(&mut self, title: &str) {
        self.title = Some(title.to_string());
    }
}

impl Default for Text {
    fn default() -> Self {
        Self::new()
    }
}
