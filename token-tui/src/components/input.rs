//! Input component

pub struct Input {
    pub label: String,
    pub value: String,
    pub focused: bool,
}

impl Input {
    pub fn new(label: &str) -> Self {
        Self {
            label: label.to_string(),
            value: String::new(),
            focused: false,
        }
    }
    
    pub fn set_value(&mut self, value: &str) {
        self.value = value.to_string();
    }
    
    pub fn get_value(&self) -> &str {
        &self.value
    }
}

impl Default for Input {
    fn default() -> Self {
        Self::new("")
    }
}
