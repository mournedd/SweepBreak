//! Table component

pub struct Table {
    pub headers: Vec<String>,
    pub rows: Vec<Vec<String>>,
}

impl Table {
    pub fn new() -> Self {
        Self {
            headers: Vec::new(),
            rows: Vec::new(),
        }
    }
    
    pub fn set_headers(&mut self, headers: &[&str]) {
        self.headers = headers.iter().map(|s| s.to_string()).collect();
    }
    
    pub fn set_rows(&mut self, rows: &[Vec<&str>]) {
        self.rows = rows
            .iter()
            .map(|row| row.iter().map(|s| s.to_string()).collect())
            .collect();
    }
}

impl Default for Table {
    fn default() -> Self {
        Self::new()
    }
}
