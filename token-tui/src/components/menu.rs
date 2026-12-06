//! Menu component

pub struct Menu {
    pub items: Vec<String>,
    pub selected: usize,
}

impl Menu {
    pub fn new() -> Self {
        Self {
            items: Vec::new(),
            selected: 0,
        }
    }
    
    pub fn with_items(mut self, items: &[&str]) -> Self {
        self.items = items.iter().map(|s| s.to_string()).collect();
        self
    }
}

impl Default for Menu {
    fn default() -> Self {
        Self::new()
    }
}
