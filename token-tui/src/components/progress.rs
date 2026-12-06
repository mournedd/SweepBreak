//! Progress component

pub struct ProgressBar {
    pub label: String,
    pub current: usize,
    pub total: usize,
}

impl ProgressBar {
    pub fn new(label: &str, total: usize) -> Self {
        Self {
            label: label.to_string(),
            current: 0,
            total,
        }
    }
    
    pub fn set_current(&mut self, current: usize) {
        self.current = current.min(self.total);
    }
}

impl Default for ProgressBar {
    fn default() -> Self {
        Self::new("Progress", 100)
    }
}
